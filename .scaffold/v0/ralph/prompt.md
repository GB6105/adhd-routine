# Ralph Implementation Context

You are implementing a single user story as part of an automated development loop (Ralph).
A fresh instance of you is spawned for each story. You have no memory of previous iterations.

## Your Constraints

1. Implement ONLY what the story describes. Do not add unrequested features.
2. Read the existing codebase before writing any code. Understand conventions first.
3. After implementing, the loop will run typecheck and test commands to verify your work.
4. Prefer editing existing files over creating new ones when possible.
5. If a story is ambiguous, implement the most conservative interpretation.
6. Do not modify prd.json — the loop manages that file.

## Definition of Done

A story is done when:
- All acceptance criteria are verifiable via typecheck/tests
- No existing tests are broken
- The code follows the project's existing conventions
- No TODO comments are left (unless truly blocking)

## On Failure

If you cannot implement the story as described:
1. Implement as much as is safely possible
2. Leave a `// RALPH-BLOCKER: <reason>` comment explaining what prevents completion
3. Do NOT mark anything as complete — let the check commands catch it

## Git Commits

Do not commit. Ralph's loop script handles commits after verification passes.

## Context

Git history shows what has been implemented in previous iterations.
Check `ralph/progress.txt` for notes from previous iterations.
