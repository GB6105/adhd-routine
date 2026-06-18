# Flow: PRD Generation — 단계별 오케스트레이션

> 이 파일은 CLAUDE.md의 오케스트레이션 레퍼런스입니다.
> 각 Phase의 상세 지침을 포함합니다.

---

## Observer 패턴

각 Phase 완료 직후 orchestrator는 **Observer Hook**을 실행합니다:

1. `guide/agents/observer.md`를 읽고 observer 역할 채택
2. 방금 생성된 output 파일을 읽어 핵심 결정 추출
3. `workspace/observer-log.jsonl`에 JSON 이벤트 한 줄 append
4. 역할 해제 후 다음 Phase 진행

**HTML 생성**: Phase 7 완료 후:
```bash
bash .scaffold/v0/observer/generate-html.sh "$(pwd)/workspace"
# → workspace/observer-log.html
```

---

## 사전 점검 (Setup Check)

시작 전 다음을 확인합니다:
- [ ] `workspace/` 디렉토리 존재 (없으면 생성)
- [ ] `workspace/input-plan.txt` 존재 및 내용 비어 있지 않음
- [ ] `guardrail/agent-book.md` 로드 완료
- [ ] `workspace/observer-log.jsonl` 초기화 (기존 파일 삭제 후 재시작)

`workspace/input-plan.txt`가 없으면 즉시 중단하고 사용자에게 알립니다:
> "workspace/input-plan.txt 파일이 없습니다. 추상적인 제품 아이디어를 이 파일에 작성하고 다시 실행해 주세요."

---

## Phase 1: Socratic Agent

**시스템 프롬프트 파일**: `guide/agents/socratic.md`
**읽기**: `workspace/input-plan.txt`
**쓰기**: `workspace/enriched-plan.md` (Mermaid 추론 다이어그램 포함)
**완료 신호**: 파일이 존재하고 `## Enriched Plan` 헤딩을 포함

1. `guide/agents/socratic.md`를 읽고 해당 역할을 완전히 채택합니다
2. `workspace/input-plan.txt`를 읽습니다
3. 3-pass 자율 추론 (질문 생성 → 증거 스캔 → 기본값 적용)을 수행합니다
4. `workspace/enriched-plan.md`를 작성합니다 (마지막에 `### 추론 시퀀스 다이어그램` 섹션 포함)
5. 완료 신호 확인: `## Enriched Plan` 헤딩이 없으면 재수행합니다

**Observer Hook**: `guide/agents/observer.md` 채택 → enriched-plan.md 읽어 이벤트 기록 → observer-log.jsonl append

---

## Phase 2: PM Agent

**시스템 프롬프트 파일**: `guide/agents/pm.md`
**읽기**: `workspace/enriched-plan.md`
**쓰기**: `workspace/pm-analysis.md`
**완료 신호**: 파일에 `- [ ]` 형태의 스토리가 1개 이상 존재

1. `guide/agents/pm.md`를 읽고 PM 역할을 채택합니다
2. `workspace/enriched-plan.md`를 읽습니다
3. 에픽 구조화 → 사용자 스토리 작성 → P0/P1/P2 우선순위 할당을 수행합니다
4. `workspace/pm-analysis.md`를 작성합니다
5. 완료 신호 확인: P0 스토리가 없으면 재수행합니다

**Observer Hook**: `guide/agents/observer.md` 채택 → pm-analysis.md 읽어 에픽/스토리 수 이벤트 기록

---

## Phase 3: Engineer Agent

**시스템 프롬프트 파일**: `guide/agents/engineer.md`
**읽기**: `workspace/enriched-plan.md`, `workspace/pm-analysis.md`
**쓰기**: `workspace/engineer-analysis.md`
**완료 신호**: 파일 존재 및 기술 스택 추천 섹션 포함

1. `guide/agents/engineer.md`를 읽고 엔지니어 역할을 채택합니다
2. enriched-plan.md와 pm-analysis.md를 읽습니다
3. 기술 스택 추천 → 스토리별 위험 평가 → 블로커 식별을 수행합니다
4. `workspace/engineer-analysis.md`를 작성합니다 (prd.json용 빌드 명령어 포함)

**Observer Hook**: `guide/agents/observer.md` 채택 → engineer-analysis.md 읽어 기술 스택/리스크 이벤트 기록

---

## Phase 4: User Agent

**시스템 프롬프트 파일**: `guide/agents/user.md`
**읽기**: `workspace/pm-analysis.md`
**쓰기**: `workspace/user-analysis.md`
**완료 신호**: 파일 존재 및 사용자 저니 섹션 포함

1. `guide/agents/user.md`를 읽고 사용자 역할을 채택합니다
2. pm-analysis.md를 읽습니다
3. 사용자 저니 작성 → UX 수용 기준 추가 → 마찰 지점 식별을 수행합니다
4. `workspace/user-analysis.md`를 작성합니다

**Observer Hook**: `guide/agents/observer.md` 채택 → user-analysis.md 읽어 마찰 지점/수용 기준 이벤트 기록

---

## Phase 5: Devil Agent

**시스템 프롬프트 파일**: `guide/agents/devil.md`
**읽기**: 모든 이전 workspace/*.md 파일
**쓰기**: `workspace/devil-critique.md`
**완료 신호**: 파일에 챌린지가 3~10개 존재

1. `guide/agents/devil.md`를 읽고 악마의 변호인 역할을 채택합니다
2. enriched-plan.md, pm-analysis.md, engineer-analysis.md, user-analysis.md를 모두 읽습니다
3. 5가지 챌린지 유형으로 3~10개의 구체적 챌린지를 작성합니다
4. `workspace/devil-critique.md`를 작성합니다
5. 완료 신호 확인: 챌린지가 3개 미만이면 재수행, 10개 초과면 우선순위가 낮은 것을 제거합니다

**Observer Hook**: `guide/agents/observer.md` 채택 → devil-critique.md 읽어 챌린지 목록 이벤트 기록

---

## Phase 6: AI Slop Checker

**시스템 프롬프트 파일**: `guide/agents/slop-checker.md`
**읽기**: 모든 workspace/*.md 파일
**쓰기**: `workspace/slop-report.md`
**완료 신호**: 파일 존재 및 "최종 범위 요약" 섹션 포함

1. `guide/agents/slop-checker.md`를 읽고 Slop Checker 역할을 채택합니다
2. 모든 workspace/*.md 파일을 읽습니다
3. 3단계 제거 프로세스 (출처 테스트 → 교차 참조 → 가치 테스트)를 수행합니다
4. `workspace/slop-report.md`를 작성합니다

**Observer Hook**: `guide/agents/observer.md` 채택 → slop-report.md 읽어 통과/제거/ESCALATE 이벤트 기록

---

## Phase 7: PRD Synthesis

**역할**: 오케스트레이터 (에이전트 역할 해제)
**읽기**: 모든 workspace/*.md 파일
**쓰기**: `workspace/PRD.md`, `workspace/prd.json`
**완료 신호**: 두 파일이 모두 존재

### PRD.md 작성 규칙
- `guide/templates/PRD.template.md` 구조를 정확히 따릅니다
- 한국어로 작성합니다
- slop-report.md에서 제거된 기능은 포함하지 않습니다
- devil-critique.md의 미해결 분쟁은 "분쟁 항목" 섹션에 포함합니다
- 분쟁 해결 제안을 포함합니다

### prd.json 작성 규칙
- `guide/templates/prd.template.json` 스키마를 정확히 따릅니다
- **모든 스토리의 `passes: false`** (Ralph가 처리할 것)
- slop-report.md의 통과된 P0/P1 스토리만 포함 (P2는 선택적)
- slop-report.md의 ESCALATE 항목: 협의된 우선순위로 포함 + `disputed: true`
- devil-critique.md의 미해결 분쟁 항목: `disputed: true`
- slop-report.md의 제거된 기능: `slop_removed` 배열에 기록
- engineer-analysis.md의 빌드 명령어로 `tech_stack` 채우기
- `metadata.generated_at`: 현재 ISO 8601 타임스탬프

---

**Observer Hook (Phase 7)**: `guide/agents/observer.md` 채택 → PRD.md + prd.json 읽어 최종 통계 이벤트 기록 + pipeline complete 이벤트 기록

**HTML 생성**:
```bash
bash .scaffold/v0/observer/generate-html.sh "$(pwd)/workspace"
```
→ `workspace/observer-log.html` 생성

---

## Phase 8: Ralph 실행

1. 사용자에게 알립니다:
   > "PRD 생성이 완료되었습니다.
   > - workspace/PRD.md: 인간용 PRD (한국어)
   > - workspace/prd.json: Ralph 실행용 백로그 (N개 스토리: P0 A개, P1 B개)
   > Ralph loop을 지금 실행할까요?"

2. 사용자가 "예" 또는 "yes" 또는 "실행"이라고 하면: `cd .scaffold/v0/ralph && bash ralph.sh`
3. 사용자가 "아니오" 또는 "no" 또는 "나중에"라고 하면: 중단하고 수동 실행 방법을 안내합니다:
   > `cd .scaffold/v0/ralph && bash ralph.sh`
   > 또는 최대 이터레이션 조정: `RALPH_MAX_ITERATIONS=20 bash ralph.sh`
