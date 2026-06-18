# PRD Scaffold v0 — 사용 가이드

추상적인 제품 아이디어를 완성된 PRD와 동작하는 코드베이스로 변환하는 Claude Code 하네스입니다.

---

## 빠른 시작

```bash
# 1. 제품 아이디어를 파일에 작성
echo "당신의 아이디어..." > workspace/input-plan.txt

# 2. 프로젝트 루트에서 Claude Code 실행
claude

# 3. 트리거 명령 입력
> generate PRD
```

---

## 파이프라인 흐름

```
input-plan.txt
    ↓
[1] Socratic     → enriched-plan.md    (자율 추론으로 plan 보강)
    ↓
[2] PM           → pm-analysis.md      (에픽 + 우선순위 백로그)
    ↓
[3] Engineer     → engineer-analysis.md (기술 타당성 + 스택 추천)
    ↓
[4] User         → user-analysis.md    (사용자 저니 + UX 기준)
    ↓
[5] Devil        → devil-critique.md   (적대적 비판 3~10개)
    ↓
[6] Slop Checker → slop-report.md      (불필요한 기능 제거)
    ↓
[7] Synthesis    → PRD.md + prd.json   (최종 PRD 생성)
    ↓
[8] Ralph Loop   → 코드베이스          (스토리별 one-shot 개발)
```

---

## 생성되는 파일

| 파일 | 설명 |
|------|------|
| `workspace/PRD.md` | 인간이 읽을 수 있는 한국어 PRD |
| `workspace/prd.json` | Ralph loop이 처리하는 구조화된 백로그 |
| `workspace/enriched-plan.md` | 소크라테스 에이전트의 보강된 plan |
| `workspace/pm-analysis.md` | PM 에이전트의 백로그 분석 |
| `workspace/slop-report.md` | 제거된 기능 및 이유 |
| `workspace/devil-critique.md` | 적대적 비판 및 분쟁 항목 |
| `ralph/progress.txt` | Ralph loop의 append-only 실행 로그 |

---

## 중간 파일 디버깅

파이프라인이 예상과 다르게 동작하면 `workspace/` 디렉토리의 중간 파일을 검토합니다:

- **소크라테스가 이상한 가정을 함** → `enriched-plan.md`의 Open Assumptions 섹션 확인
- **PM이 잘못된 기능을 P0으로 설정** → `pm-analysis.md`에서 우선순위 직접 수정 후 Phase 6부터 재실행
- **기능이 예상치 않게 제거됨** → `slop-report.md`에서 제거 이유 확인
- **Devil이 너무 많이 제거를 권고함** → `devil-critique.md`에서 미해결 분쟁 확인

---

## Ralph 독립 실행

PRD.md와 prd.json이 이미 있는 경우 Ralph만 실행:

```bash
# 프로젝트 루트(workspace/가 있는 디렉토리)에서 실행
RALPH_WORKSPACE_DIR="$(pwd)/workspace" bash .scaffold/v0/ralph/ralph.sh

# 최대 이터레이션 조정 (기본 50)
RALPH_WORKSPACE_DIR="$(pwd)/workspace" RALPH_MAX_ITERATIONS=20 bash .scaffold/v0/ralph/ralph.sh
```

---

## prd.json 수동 조정

Ralph 실행 전 `workspace/prd.json`을 직접 편집할 수 있습니다:
- `passes: true` → Ralph가 해당 스토리를 건너뜀
- `disputed: true` → Ralph가 해당 스토리를 건너뜀 (수동 해결 필요)
- `priority` 변경 → 구현 순서 조정 (P0 먼저)

---

## 파일 구조

```
.scaffold/v0/
├── CLAUDE.md              ← Claude Code 메인 진입점
├── guide/
│   ├── agents/            ← 6개 에이전트 시스템 프롬프트
│   ├── flows/             ← 오케스트레이션 스크립트
│   └── templates/         ← PRD.md + prd.json 템플릿
├── guardrail/
│   └── agent-book.md      ← 에이전트 행동 규칙 플레이북
└── ralph/
    ├── ralph.sh           ← Ralph loop (claude CLI)
    ├── prompt.md          ← 구현 컨텍스트 프롬프트
    └── progress.txt       ← 실행 로그
```

---

## 필요한 것

- Claude Code CLI (`claude` 명령어)
- `jq` (ralph.sh용): `brew install jq` 또는 `apt install jq`
- git (ralph의 커밋 기능용, 선택사항)
