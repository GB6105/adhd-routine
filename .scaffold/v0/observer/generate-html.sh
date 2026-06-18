#!/usr/bin/env bash
# generate-html.sh — observer-log.jsonl → observer-log.html
# 사용법: bash generate-html.sh [workspace-dir]
# 기본값: 스크립트 위치 기준 ../workspace

set -euo pipefail

OBSERVER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORKSPACE_DIR="${1:-$OBSERVER_DIR/../workspace}"
WORKSPACE_DIR="$(cd "$WORKSPACE_DIR" && pwd)"

JSONL="$WORKSPACE_DIR/observer-log.jsonl"
OUTPUT="$WORKSPACE_DIR/observer-log.html"

if [[ ! -f "$JSONL" ]]; then
  echo "ERROR: observer-log.jsonl not found at $JSONL" >&2
  echo "PRD 파이프라인을 먼저 실행하세요." >&2
  exit 1
fi

if ! command -v jq &>/dev/null; then
  echo "ERROR: jq not found. Install: brew install jq OR apt install jq" >&2
  exit 1
fi

# ── JSON 데이터 추출 ──────────────────────────────────────────
EVENTS_JSON=$(jq -s '.' "$JSONL")
PROJECT_NAME=$(jq -r '.[0].agent // "Unknown Project"' <<< "$EVENTS_JSON")
GENERATED_AT=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

# 집계 메트릭
TOTAL_PHASES=$(jq 'length' <<< "$EVENTS_JSON")
TOTAL_DECISIONS=$(jq '[.[].decisions | length] | add // 0' <<< "$EVENTS_JSON")
TOTAL_DISPUTES=$(jq '[.[].disputes | length] | add // 0' <<< "$EVENTS_JSON")

# prd.json 메트릭 (있으면)
TOTAL_STORIES=0
P0_COUNT=0
P1_COUNT=0
SLOP_REMOVED=0
if [[ -f "$WORKSPACE_DIR/prd.json" ]]; then
  TOTAL_STORIES=$(jq '.user_stories | length' "$WORKSPACE_DIR/prd.json" 2>/dev/null || echo 0)
  P0_COUNT=$(jq '[.user_stories[] | select(.priority == "P0")] | length' "$WORKSPACE_DIR/prd.json" 2>/dev/null || echo 0)
  P1_COUNT=$(jq '[.user_stories[] | select(.priority == "P1")] | length' "$WORKSPACE_DIR/prd.json" 2>/dev/null || echo 0)
  SLOP_REMOVED=$(jq '.slop_removed | length' "$WORKSPACE_DIR/prd.json" 2>/dev/null || echo 0)
fi

# ── HTML 생성 ─────────────────────────────────────────────────
cat > "$OUTPUT" <<HTMLEOF
<!DOCTYPE html>
<html lang="ko">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>PRD Pipeline Observer Log</title>
<script src="https://cdn.jsdelivr.net/npm/mermaid@10/dist/mermaid.min.js"></script>
<style>
  :root {
    --bg: #0f1117;
    --surface: #1a1d27;
    --surface2: #22263a;
    --border: #2e3250;
    --accent: #6c63ff;
    --accent2: #00d9ff;
    --text: #e2e8f0;
    --text-muted: #8892a4;
    --green: #22c55e;
    --yellow: #eab308;
    --red: #ef4444;
    --orange: #f97316;
  }
  * { box-sizing: border-box; margin: 0; padding: 0; }
  body {
    font-family: 'Pretendard', 'Noto Sans KR', -apple-system, sans-serif;
    background: var(--bg);
    color: var(--text);
    line-height: 1.6;
    padding: 24px;
  }
  h1 { font-size: 1.5rem; font-weight: 700; color: var(--accent2); margin-bottom: 4px; }
  h2 { font-size: 1.1rem; font-weight: 600; color: var(--text); margin-bottom: 12px; }
  h3 { font-size: 0.9rem; font-weight: 600; color: var(--text-muted); text-transform: uppercase; letter-spacing: 0.05em; margin-bottom: 8px; }
  .meta { color: var(--text-muted); font-size: 0.85rem; margin-bottom: 32px; }
  .grid-4 { display: grid; grid-template-columns: repeat(4, 1fr); gap: 12px; margin-bottom: 32px; }
  .metric-card {
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 8px;
    padding: 16px;
    text-align: center;
  }
  .metric-card .value { font-size: 2rem; font-weight: 700; color: var(--accent); }
  .metric-card .label { font-size: 0.8rem; color: var(--text-muted); margin-top: 4px; }
  .section { margin-bottom: 32px; }
  .diagram-wrap {
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 8px;
    padding: 24px;
    overflow-x: auto;
  }
  .phase-grid { display: grid; gap: 12px; }
  .phase-card {
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 8px;
    overflow: hidden;
  }
  .phase-header {
    display: flex;
    align-items: center;
    gap: 12px;
    padding: 12px 16px;
    cursor: pointer;
    user-select: none;
    background: var(--surface2);
  }
  .phase-header:hover { background: var(--border); }
  .phase-badge {
    background: var(--accent);
    color: white;
    font-size: 0.7rem;
    font-weight: 700;
    padding: 2px 8px;
    border-radius: 12px;
    min-width: 32px;
    text-align: center;
  }
  .phase-agent { font-weight: 600; font-size: 0.95rem; flex: 1; }
  .phase-summary { color: var(--text-muted); font-size: 0.85rem; }
  .phase-ts { color: var(--text-muted); font-size: 0.75rem; margin-left: auto; }
  .phase-body { padding: 16px; display: none; }
  .phase-body.open { display: block; }
  .decisions-list { list-style: none; display: grid; gap: 6px; }
  .decision-item {
    display: flex;
    gap: 8px;
    align-items: flex-start;
    padding: 8px 10px;
    border-radius: 6px;
    background: var(--surface2);
    font-size: 0.85rem;
  }
  .dtype {
    font-size: 0.7rem;
    font-weight: 700;
    padding: 2px 6px;
    border-radius: 4px;
    white-space: nowrap;
    margin-top: 1px;
  }
  .dtype-priority { background: #1e3a5f; color: var(--accent2); }
  .dtype-exclude  { background: #3f1515; color: var(--red); }
  .dtype-remove   { background: #3f1515; color: var(--red); }
  .dtype-add      { background: #14361e; color: var(--green); }
  .dtype-flag     { background: #3d2f00; color: var(--yellow); }
  .dtype-challenge{ background: #2d1f00; color: var(--orange); }
  .dtype-escalate { background: #2d1a2e; color: #c084fc; }
  .decision-content { flex: 1; }
  .decision-item strong { color: var(--text); }
  .decision-item span { color: var(--text-muted); }
  .metrics-row { display: flex; flex-wrap: wrap; gap: 8px; margin-top: 12px; }
  .metric-pill {
    background: var(--surface2);
    border: 1px solid var(--border);
    border-radius: 20px;
    padding: 3px 10px;
    font-size: 0.78rem;
    color: var(--text-muted);
  }
  .metric-pill strong { color: var(--accent2); }
  .timeline { position: relative; padding-left: 24px; }
  .timeline::before {
    content: '';
    position: absolute;
    left: 7px;
    top: 0;
    bottom: 0;
    width: 2px;
    background: var(--border);
  }
  .tl-item {
    position: relative;
    margin-bottom: 16px;
    padding: 10px 14px;
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 8px;
  }
  .tl-item::before {
    content: '';
    position: absolute;
    left: -20px;
    top: 14px;
    width: 10px;
    height: 10px;
    border-radius: 50%;
    background: var(--accent);
    border: 2px solid var(--bg);
  }
  .tl-header { display: flex; justify-content: space-between; margin-bottom: 4px; }
  .tl-agent { font-weight: 600; font-size: 0.85rem; color: var(--accent2); }
  .tl-ts { font-size: 0.75rem; color: var(--text-muted); }
  .tl-summary { font-size: 0.85rem; color: var(--text-muted); }
  .dispute-card {
    background: var(--surface);
    border: 1px solid #3f2020;
    border-radius: 8px;
    padding: 12px 16px;
    margin-bottom: 8px;
    font-size: 0.85rem;
  }
  .dispute-card .item { font-weight: 600; color: var(--red); margin-bottom: 4px; }
  .dispute-card .reason { color: var(--text-muted); }
  .empty-state { color: var(--text-muted); font-size: 0.85rem; padding: 16px; text-align: center; }
  details summary { cursor: pointer; }
</style>
</head>
<body>

<h1>PRD Pipeline Observer Log</h1>
<p class="meta">생성: ${GENERATED_AT} &nbsp;|&nbsp; 이벤트: ${TOTAL_PHASES}개 &nbsp;|&nbsp; 의사결정: ${TOTAL_DECISIONS}개</p>

<!-- 메트릭 요약 -->
<div class="grid-4">
  <div class="metric-card">
    <div class="value" id="m-stories">${TOTAL_STORIES}</div>
    <div class="label">총 스토리</div>
  </div>
  <div class="metric-card">
    <div class="value" id="m-p0" style="color:var(--green)">${P0_COUNT}</div>
    <div class="label">P0 스토리</div>
  </div>
  <div class="metric-card">
    <div class="value" id="m-slop" style="color:var(--red)">${SLOP_REMOVED}</div>
    <div class="label">Slop 제거</div>
  </div>
  <div class="metric-card">
    <div class="value" id="m-disputes" style="color:var(--yellow)">${TOTAL_DISPUTES}</div>
    <div class="label">분쟁 항목</div>
  </div>
</div>

<!-- 파이프라인 다이어그램 -->
<div class="section">
  <h2>파이프라인 플로우</h2>
  <div class="diagram-wrap">
    <div class="mermaid">
sequenceDiagram
    participant I as Input Plan
    participant S as Socratic
    participant PM as PM
    participant E as Engineer
    participant U as User
    participant D as Devil
    participant SC as Slop Checker
    participant P as PRD Synthesis
    participant R as Ralph Loop

    I->>S: input-plan.txt
    Note over S: 3-pass 자율 추론
    S->>PM: enriched-plan.md
    Note over PM: 에픽 구조화 + 우선순위
    PM->>E: pm-analysis.md
    Note over E: 기술 타당성 평가
    E->>U: engineer-analysis.md
    Note over U: UX 저니 + 수용 기준
    U->>D: user-analysis.md
    Note over D: 적대적 챌린지 3~10개
    D->>SC: devil-critique.md
    Note over SC: AI Slop 제거 검증
    SC->>P: slop-report.md
    Note over P: PRD.md + prd.json 합성
    P->>R: prd.json
    Note over R: One-shot 구현 루프
    </div>
  </div>
</div>

<!-- Phase 카드 -->
<div class="section">
  <h2>Phase별 의사결정</h2>
  <div class="phase-grid" id="phase-grid"></div>
</div>

<!-- 결정 타임라인 -->
<div class="section">
  <h2>의사결정 타임라인</h2>
  <div class="timeline" id="timeline"></div>
</div>

<!-- 분쟁 트래커 -->
<div class="section">
  <h2>분쟁 항목</h2>
  <div id="disputes"></div>
</div>

<script>
mermaid.initialize({ startOnLoad: true, theme: 'dark' });

const EVENTS = ${EVENTS_JSON};

const DTYPE_CLASS = {
  priority: 'dtype-priority',
  exclude:  'dtype-exclude',
  remove:   'dtype-remove',
  add:      'dtype-add',
  flag:     'dtype-flag',
  challenge:'dtype-challenge',
  escalate: 'dtype-escalate',
};

function agentLabel(agent) {
  const map = {
    socratic: 'Phase 1 — Socratic',
    pm: 'Phase 2 — PM',
    engineer: 'Phase 3 — Engineer',
    user: 'Phase 4 — User',
    devil: 'Phase 5 — Devil',
    'slop-checker': 'Phase 6 — Slop Checker',
    synthesis: 'Phase 7 — PRD Synthesis',
    pipeline: 'Pipeline Complete',
  };
  return map[agent] || agent;
}

function fmtTs(ts) {
  if (!ts) return '';
  try { return new Date(ts).toLocaleString('ko-KR'); } catch { return ts; }
}

// innerHTML 삽입 전 HTML 특수문자 이스케이프 (예: '< 200ms' 렌더링 깨짐/주입 방지)
function esc(v) {
  return String(v == null ? '' : v)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

// Phase 카드
const grid = document.getElementById('phase-grid');
EVENTS.forEach((ev, i) => {
  const card = document.createElement('div');
  card.className = 'phase-card';

  const decisionsHTML = (ev.decisions || []).map(d => {
    const cls = DTYPE_CLASS[d.type] || 'dtype-flag';
    return \`<li class="decision-item">
      <span class="dtype \${cls}">\${esc(d.type)}</span>
      <div class="decision-content">
        <strong>\${esc(d.item || '')}</strong>
        \${d.value ? \`<span> → \${esc(d.value)}</span>\` : ''}
        \${d.reason ? \`<br><span>\${esc(d.reason)}</span>\` : ''}
      </div>
    </li>\`;
  }).join('');

  const metricsHTML = Object.entries(ev.metrics || {}).map(([k, v]) =>
    \`<span class="metric-pill"><strong>\${esc(v)}</strong> \${esc(k)}</span>\`
  ).join('');

  card.innerHTML = \`
    <div class="phase-header" onclick="this.nextElementSibling.classList.toggle('open')">
      <span class="phase-badge">\${esc(ev.phase || i+1)}</span>
      <span class="phase-agent">\${esc(agentLabel(ev.agent))}</span>
      <span class="phase-summary">\${esc(ev.summary || '')}</span>
      <span class="phase-ts">\${esc(fmtTs(ev.timestamp))}</span>
    </div>
    <div class="phase-body">
      \${decisionsHTML ? \`<h3>의사결정</h3><ul class="decisions-list">\${decisionsHTML}</ul>\` : '<p class="empty-state">이 Phase에 기록된 의사결정이 없습니다.</p>'}
      \${metricsHTML ? \`<div class="metrics-row">\${metricsHTML}</div>\` : ''}
    </div>
  \`;
  grid.appendChild(card);
});

// 타임라인
const timeline = document.getElementById('timeline');
EVENTS.forEach(ev => {
  const item = document.createElement('div');
  item.className = 'tl-item';
  item.innerHTML = \`
    <div class="tl-header">
      <span class="tl-agent">\${esc(agentLabel(ev.agent))}</span>
      <span class="tl-ts">\${esc(fmtTs(ev.timestamp))}</span>
    </div>
    <div class="tl-summary">\${esc(ev.summary || '')}</div>
  \`;
  timeline.appendChild(item);
});
if (!EVENTS.length) timeline.innerHTML = '<p class="empty-state">타임라인 데이터가 없습니다.</p>';

// 분쟁 트래커
const disputesEl = document.getElementById('disputes');
const allDisputes = EVENTS.flatMap(ev =>
  (ev.decisions || []).filter(d => d.type === 'escalate')
    .map(d => ({ agent: ev.agent, ...d }))
);
const rawDisputes = EVENTS.flatMap(ev =>
  (ev.disputes || []).map(item => ({ agent: ev.agent, item, reason: '' }))
);
const combined = [...allDisputes, ...rawDisputes];
if (combined.length) {
  combined.forEach(d => {
    const card = document.createElement('div');
    card.className = 'dispute-card';
    card.innerHTML = \`
      <div class="item">\${esc(d.item || '알 수 없음')} <span style="color:var(--text-muted);font-size:0.8rem">(\${esc(agentLabel(d.agent))})</span></div>
      \${d.reason ? \`<div class="reason">\${esc(d.reason)}</div>\` : ''}
    \`;
    disputesEl.appendChild(card);
  });
} else {
  disputesEl.innerHTML = '<p class="empty-state">분쟁 항목이 없습니다.</p>';
}
</script>
</body>
</html>
HTMLEOF

echo "HTML 생성 완료: $OUTPUT"
