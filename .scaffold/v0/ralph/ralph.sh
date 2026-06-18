#!/usr/bin/env bash
# ralph.sh — Ralph Loop for PRD-driven development
# Uses: claude CLI (Claude Code)
# Reads: workspace/prd.json  (default: ../workspace, override via RALPH_WORKSPACE_DIR)
# Writes: progress.txt (append), workspace/prd.json (updates passes field)
# Terminates: all stories pass OR max iterations reached

set -euo pipefail

# ── Configuration ──────────────────────────────────────────────
RALPH_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Allow callers to pin the workspace when running Claude from a different cwd.
# e.g.  RALPH_WORKSPACE_DIR=/home/user/myproject/workspace bash ralph.sh
WORKSPACE_DIR="${RALPH_WORKSPACE_DIR:-$RALPH_DIR/../workspace}"
PRD_JSON="$WORKSPACE_DIR/prd.json"
PROGRESS_LOG="$RALPH_DIR/progress.txt"
PROMPT_FILE="$RALPH_DIR/prompt.md"
MAX_ITERATIONS="${RALPH_MAX_ITERATIONS:-50}"
ITERATION=0

# ── Validation ─────────────────────────────────────────────────
if [[ ! -f "$PRD_JSON" ]]; then
  echo "ERROR: prd.json not found at $PRD_JSON" >&2
  echo "Run 'generate PRD' in Claude Code first to create workspace/prd.json" >&2
  exit 1
fi

if ! command -v claude &>/dev/null; then
  echo "ERROR: claude CLI not found." >&2
  echo "Install from: https://claude.ai/claude-code" >&2
  exit 1
fi

if ! command -v jq &>/dev/null; then
  echo "ERROR: jq not found." >&2
  echo "Install: brew install jq  OR  apt install jq" >&2
  exit 1
fi

# ── Helpers ────────────────────────────────────────────────────
log() {
  local msg="[$(date -u +%Y-%m-%dT%H:%M:%SZ)] $*"
  echo "$msg"
  echo "$msg" >> "$PROGRESS_LOG"
}

get_next_story() {
  # Select highest-priority incomplete non-disputed story
  # Priority order: P0 > P1 > P2, then first in array order
  jq -r '
    .user_stories
    | map(select(.passes == false and .disputed == false))
    | sort_by(
        if .priority == "P0" then 0
        elif .priority == "P1" then 1
        else 2 end
      )
    | first
    | .id // empty
  ' "$PRD_JSON"
}

get_story_prompt() {
  local story_id="$1"
  local project_name
  local tech_info
  local story_details
  local progress_notes=""

  project_name=$(jq -r '.project.name' "$PRD_JSON")
  tech_info=$(jq -r '
    .project.tech_stack |
    "Framework: \(.framework // "unknown")\nLanguage: \(.language // "unknown")\nTest: \(.test_command // "none")\nTypecheck: \(.typecheck_command // "none")\nLint: \(.lint_command // "none")"
  ' "$PRD_JSON")
  story_details=$(jq -r --arg id "$story_id" '
    .user_stories[]
    | select(.id == $id)
    | "Story ID: \(.id)\nPriority: \(.priority)\nTitle: \(.title)\nAs a: \(.as_a)\nI want to: \(.i_want)\nSo that: \(.so_that)\n\nAcceptance Criteria:\n" +
      (.acceptance_criteria | map("  - " + .) | join("\n")) +
      (if .implementation_notes != "" then "\n\nPrevious Notes: \(.implementation_notes)" else "" end)
  ' "$PRD_JSON")

  # Include last 20 lines of progress log if it exists and has content
  if [[ -f "$PROGRESS_LOG" ]] && [[ -s "$PROGRESS_LOG" ]]; then
    progress_notes=$(tail -20 "$PROGRESS_LOG")
  fi

  cat "$PROMPT_FILE"
  echo ""
  echo "---"
  echo ""
  echo "## Project: $project_name"
  echo ""
  echo "## Tech Stack"
  echo "$tech_info"
  echo ""
  echo "## Current Story to Implement"
  echo "$story_details"
  echo ""
  if [[ -n "$progress_notes" ]]; then
    echo "## Recent Progress Log (last 20 lines)"
    echo "$progress_notes"
    echo ""
  fi
}

mark_story_passes() {
  local story_id="$1"
  local tmp
  tmp=$(mktemp)
  jq --arg id "$story_id" '
    .user_stories |= map(
      if .id == $id then .passes = true else . end
    )
  ' "$PRD_JSON" > "$tmp" && mv "$tmp" "$PRD_JSON"
}

update_story_notes() {
  local story_id="$1"
  local notes="$2"
  local tmp
  tmp=$(mktemp)
  jq --arg id "$story_id" --arg notes "$notes" '
    .user_stories |= map(
      if .id == $id then .implementation_notes = $notes else . end
    )
  ' "$PRD_JSON" > "$tmp" && mv "$tmp" "$PRD_JSON"
}

all_stories_done() {
  local undone
  undone=$(jq '[.user_stories[] | select(.passes == false and .disputed == false)] | length' "$PRD_JSON")
  [[ "$undone" -eq 0 ]]
}

count_remaining() {
  jq '[.user_stories[] | select(.passes == false and .disputed == false)] | length' "$PRD_JSON"
}

run_checks() {
  local test_cmd typecheck_cmd lint_cmd
  test_cmd=$(jq -r '.project.tech_stack.test_command // empty' "$PRD_JSON")
  typecheck_cmd=$(jq -r '.project.tech_stack.typecheck_command // empty' "$PRD_JSON")
  lint_cmd=$(jq -r '.project.tech_stack.lint_command // empty' "$PRD_JSON")

  local all_pass=true

  if [[ -n "$typecheck_cmd" && "$typecheck_cmd" != "null" ]]; then
    log "Running typecheck: $typecheck_cmd"
    if bash -c "$typecheck_cmd" >> "$PROGRESS_LOG" 2>&1; then
      log "Typecheck PASS"
    else
      log "Typecheck FAIL"
      all_pass=false
    fi
  fi

  if [[ -n "$test_cmd" && "$test_cmd" != "null" ]]; then
    log "Running tests: $test_cmd"
    if bash -c "$test_cmd" >> "$PROGRESS_LOG" 2>&1; then
      log "Tests PASS"
    else
      log "Tests FAIL"
      all_pass=false
    fi
  fi

  if [[ -n "$lint_cmd" && "$lint_cmd" != "null" ]]; then
    log "Running lint: $lint_cmd"
    if bash -c "$lint_cmd" >> "$PROGRESS_LOG" 2>&1; then
      log "Lint PASS"
    else
      log "Lint FAIL (non-blocking)"
      # lint failures are non-blocking
    fi
  fi

  $all_pass
}

# ── Main Loop ──────────────────────────────────────────────────
log "=== Ralph Loop START ==="
log "PRD: $PRD_JSON"
log "Max iterations: $MAX_ITERATIONS"

TOTAL=$(jq '.user_stories | length' "$PRD_JSON")
INITIAL_REMAINING=$(count_remaining)
log "Total stories: $TOTAL | To implement: $INITIAL_REMAINING"

while ! all_stories_done; do
  if [[ $ITERATION -ge $MAX_ITERATIONS ]]; then
    log "HALT: Max iterations ($MAX_ITERATIONS) reached"
    break
  fi

  ITERATION=$((ITERATION + 1))
  REMAINING=$(count_remaining)
  log "--- Iteration $ITERATION / $MAX_ITERATIONS | $REMAINING stories remaining ---"

  # Select next story
  STORY_ID=$(get_next_story)
  if [[ -z "$STORY_ID" ]]; then
    log "No more actionable stories (remaining may all be disputed)"
    break
  fi

  log "Implementing: $STORY_ID"

  # Build the full prompt
  CLAUDE_PROMPT=$(get_story_prompt "$STORY_ID")

  # Run claude to implement the story
  if claude --print "$CLAUDE_PROMPT" 2>> "$PROGRESS_LOG"; then
    log "Claude completed implementation for $STORY_ID"

    # Run verification checks
    if run_checks; then
      mark_story_passes "$STORY_ID"
      log "PASS: $STORY_ID marked passes=true"

      # Commit the work
      if git -C "$(pwd)" rev-parse --git-dir > /dev/null 2>&1; then
        git add -A && git commit -m "ralph: implement $STORY_ID

Automated implementation via Ralph loop (iteration $ITERATION)" 2>> "$PROGRESS_LOG" || \
          log "WARNING: git commit failed (no changes or not a git repo)"
      fi
    else
      log "RETRY: $STORY_ID checks failed — will retry in next iteration"
      update_story_notes "$STORY_ID" "Checks failed at iteration $ITERATION. Retrying."
    fi
  else
    log "ERROR: claude CLI failed on $STORY_ID (iteration $ITERATION)"
    update_story_notes "$STORY_ID" "claude CLI error at iteration $ITERATION."
  fi

done

# ── Final Report ───────────────────────────────────────────────
TOTAL=$(jq '.user_stories | length' "$PRD_JSON")
PASSED=$(jq '[.user_stories[] | select(.passes == true)] | length' "$PRD_JSON")
DISPUTED=$(jq '[.user_stories[] | select(.disputed == true)] | length' "$PRD_JSON")
REMAINING=$(count_remaining)

log "=== Ralph Loop END ==="
log "Total: $TOTAL | Passed: $PASSED | Remaining: $REMAINING | Disputed: $DISPUTED"
log "Iterations used: $ITERATION / $MAX_ITERATIONS"

if all_stories_done; then
  log "STATUS: ALL STORIES COMPLETE — <promise>COMPLETE</promise>"
  echo ""
  echo "✓ Ralph loop complete. All stories implemented."
else
  log "STATUS: INCOMPLETE — $REMAINING stories remain"
  echo ""
  echo "Ralph loop ended with $REMAINING stories remaining."
  echo "Check progress.txt for details."
  if [[ $DISPUTED -gt 0 ]]; then
    echo "$DISPUTED disputed stories were skipped (resolve in prd.json)."
  fi
fi
