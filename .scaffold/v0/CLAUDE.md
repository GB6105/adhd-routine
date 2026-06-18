# PRD Generation Harness — v0

@guardrail/agent-book.md

## 이 하네스란

추상적인 제품 아이디어(`workspace/input-plan.txt`)를 받아서 7개의 A2A 에이전트가
순차적으로 분석한 뒤, 완성된 PRD(PRD.md + prd.json)를 생성하고 Ralph loop으로
one-shot 개발을 실행하는 Claude Code 하네스입니다.

**Observer**: 각 Phase 완료 후 의사결정을 `workspace/observer-log.jsonl`에 기록하고,
파이프라인 완료 시 `workspace/observer-log.html`로 변환합니다.

## 필수 조건

실행 전 `workspace/input-plan.txt`에 제품 아이디어를 작성하십시오.
파일이 없으면 즉시 중단하고 사용자에게 알립니다.

## 트리거

사용자가 **"generate PRD"**, **"prd"**, **"run scaffold"**, **"PRD 생성"** 중 하나를 입력하면:

---

### Setup

1. `workspace/input-plan.txt` 존재 여부 확인
   - 없으면: "workspace/input-plan.txt 파일이 없습니다. 제품 아이디어를 이 파일에 작성하고 다시 실행해 주세요." 출력 후 중단
2. `workspace/` 디렉토리가 없으면 생성
3. `guardrail/agent-book.md`를 읽고 모든 Universal Rules를 내면화
4. `workspace/observer-log.jsonl`이 이미 존재하면 삭제 후 재시작 (멱등성)

---

### Phase 1 — Socratic Agent

`guide/agents/socratic.md`를 읽고 해당 에이전트 역할을 완전히 채택합니다.

- 읽기: `workspace/input-plan.txt`
- 작업: 3-pass 자율 추론 (질문 생성 → 증거 스캔 → 기본값 적용)
- 쓰기: `workspace/enriched-plan.md` (Mermaid 추론 다이어그램 포함)
- 검증: `## Enriched Plan` 헤딩이 없으면 재수행

**Observer Hook — Phase 1 완료**:
`guide/agents/observer.md`를 읽고 observer 역할을 채택합니다.
- `workspace/enriched-plan.md`를 읽어 Open Assumptions 추출
- `workspace/observer-log.jsonl`에 `{"phase":1,"agent":"socratic",...}` 이벤트 append
- 역할 해제 후 Phase 2로 진행

---

### Phase 2 — PM Agent

`guide/agents/pm.md`를 읽고 PM 역할을 채택합니다.

- 읽기: `workspace/enriched-plan.md`
- 작업: 에픽 구조화, 사용자 스토리 작성, P0/P1/P2 우선순위 할당
- 쓰기: `workspace/pm-analysis.md`
- 검증: `- [ ]` 스토리가 1개 이상 없으면 재수행

**Observer Hook — Phase 2 완료**:
`guide/agents/observer.md`를 읽고 observer 역할을 채택합니다.
- `workspace/pm-analysis.md`를 읽어 에픽/스토리 수 및 우선순위 결정 추출
- `workspace/observer-log.jsonl`에 `{"phase":2,"agent":"pm",...}` 이벤트 append
- 역할 해제 후 Phase 3으로 진행

---

### Phase 3 — Engineer Agent

`guide/agents/engineer.md`를 읽고 엔지니어 역할을 채택합니다.

- 읽기: `workspace/enriched-plan.md`, `workspace/pm-analysis.md`
- 작업: 기술 스택 추천, 스토리별 위험 평가, 블로커 식별, prd.json용 빌드 명령어 도출
- 쓰기: `workspace/engineer-analysis.md`

**Observer Hook — Phase 3 완료**:
`guide/agents/observer.md`를 읽고 observer 역할을 채택합니다.
- `workspace/engineer-analysis.md`를 읽어 기술 스택 선택 및 리스크 플래그 추출
- `workspace/observer-log.jsonl`에 `{"phase":3,"agent":"engineer",...}` 이벤트 append
- 역할 해제 후 Phase 4로 진행

---

### Phase 4 — User Agent

`guide/agents/user.md`를 읽고 사용자 역할을 채택합니다.

- 읽기: `workspace/pm-analysis.md`
- 작업: 사용자 저니 작성, UX 수용 기준 추가, 마찰 지점 식별
- 쓰기: `workspace/user-analysis.md`

**Observer Hook — Phase 4 완료**:
`guide/agents/observer.md`를 읽고 observer 역할을 채택합니다.
- `workspace/user-analysis.md`를 읽어 마찰 지점 및 수용 기준 추출
- `workspace/observer-log.jsonl`에 `{"phase":4,"agent":"user",...}` 이벤트 append
- 역할 해제 후 Phase 5로 진행

---

### Phase 5 — Devil Agent

`guide/agents/devil.md`를 읽고 Devil's Advocate 역할을 채택합니다.

- 읽기: 이전 모든 `workspace/*.md` 파일
- 작업: 3~10개의 구체적 챌린지 작성 (가정/범위/모순/타당성/가치 도전)
- 쓰기: `workspace/devil-critique.md`
- 검증: 챌린지가 3개 미만이면 재수행, 10개 초과면 중요도 낮은 것 제거

**Observer Hook — Phase 5 완료**:
`guide/agents/observer.md`를 읽고 observer 역할을 채택합니다.
- `workspace/devil-critique.md`를 읽어 챌린지 목록 추출
- `workspace/observer-log.jsonl`에 `{"phase":5,"agent":"devil",...}` 이벤트 append
- 역할 해제 후 Phase 6로 진행

---

### Phase 6 — AI Slop Checker

`guide/agents/slop-checker.md`를 읽고 Slop Checker 역할을 채택합니다.

- 읽기: 모든 `workspace/*.md` 파일
- 작업: 출처 테스트 → 교차 참조 테스트 → 가치 테스트 (3단계 Slop 제거)
- 쓰기: `workspace/slop-report.md`

**Observer Hook — Phase 6 완료**:
`guide/agents/observer.md`를 읽고 observer 역할을 채택합니다.
- `workspace/slop-report.md`를 읽어 통과/강등/제거/ESCALATE 판정 추출
- `workspace/observer-log.jsonl`에 `{"phase":6,"agent":"slop-checker",...}` 이벤트 append
- 역할 해제 후 Phase 7로 진행

---

### Phase 7 — PRD Synthesis

오케스트레이터 역할로 돌아옵니다 (에이전트 페르소나 해제).

- 읽기: 모든 `workspace/*.md` 파일
- `guide/templates/PRD.template.md` 구조를 따라 한국어로 `workspace/PRD.md` 작성
- `guide/templates/prd.template.json` 스키마를 따라 `workspace/prd.json` 작성:
  - slop-report.md를 통과한 P0/P1 스토리만 포함
  - 모든 스토리 `passes: false`
  - devil-critique.md 미해결 분쟁 → `disputed: true`
  - slop-report.md 제거 기능 → `slop_removed` 배열
  - engineer-analysis.md 빌드 명령어 → `tech_stack`
  - `metadata.generated_at` → 현재 ISO 8601 타임스탬프

**Observer Hook — Phase 7 완료**:
`guide/agents/observer.md`를 읽고 observer 역할을 채택합니다.
- `workspace/PRD.md`와 `workspace/prd.json`을 읽어 최종 통계 추출
- `workspace/observer-log.jsonl`에 `{"phase":7,"agent":"synthesis",...}` 이벤트 append
- 이어서 pipeline complete 이벤트 (`{"phase":8,"agent":"pipeline",...}`) append
- 역할 해제

**Observer HTML 생성**:
```bash
bash .scaffold/v0/observer/generate-html.sh "$(pwd)/workspace"
```
완료 후: `workspace/observer-log.html` 브라우저에서 열람 가능

---

### Phase 8 — Ralph 실행

사용자에게 다음을 출력합니다:

```
PRD 생성이 완료되었습니다.

- workspace/PRD.md: 인간이 읽을 수 있는 PRD (한국어)
- workspace/prd.json: Ralph 실행용 백로그
- workspace/observer-log.html: 파이프라인 의사결정 로그 (브라우저에서 열람)

Ralph loop을 지금 실행할까요? (yes/no)
```

- "yes" / "예" / "실행" → `RALPH_WORKSPACE_DIR="$(pwd)/workspace" bash .scaffold/v0/ralph/ralph.sh` 실행
- "no" / "아니오" / "나중에" → 중단, 수동 실행 안내:
  `RALPH_WORKSPACE_DIR="$(pwd)/workspace" bash .scaffold/v0/ralph/ralph.sh`

---

## 흐름 상세 참조

@guide/flows/prd-generation.md
