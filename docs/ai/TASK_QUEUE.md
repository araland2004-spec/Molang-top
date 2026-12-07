# 업무 큐

규격·상태는 [AI_STUDIO_RULES.md](AI_STUDIO_RULES.md) 3~5장. 위가 급한 것. DONE 이 된 카드는 한 달 뒤 `## 끝난 업무` 아래로 줄여 옮겨요(한 줄: ID · 제목 · 커밋).

로드맵 체크리스트([야간개발-로드맵.md](../야간개발-로드맵.md))는 그대로 긴 할 일 목록이에요. 여러 AI 가 넘겨받아야 하는 업무만 여기 카드로 만들어요.

## 진행 중·대기

### MT-261207-02 · 물리 머지 플레이 검증 + F8 경제·성장 개선 (GPT 기획실 #19)
- 프로젝트: 몰랑탑 · 요청: GPT 기획실 (Issue #19, 지시 v2.3) · 담당: Claude Code (Opus) · 우선순위: P1
- 상태: IN_PROGRESS · 기준 커밋: 165a659 · 사용자 승인 필요: 아니요 (보상·농장 기본값 변경·세계관 전환은 승인 전 비교 실험만)
- 목적: 핵심 퍼즐(70%)이 주인공이 되도록 — 실제 플레이로 기준선을 재고, 경제(섬 비중·저점수 보상 0)를 비교 실험
- 요구사항: [#19](https://github.com/araland2004-spec/molang-top/issues/19) 1차(안정화·실제 UI 조작·모바일 QA) → 2차(실력 0.3/0.6/0.9 같은 씨앗 8판 이상, 저점수 보상, F8 A~D 비교 실험) — 로드맵 F8 과 통합
- 완료 기준: #19 「인계 완료 기준」 — 실행 결과·SHA·테스트 증거·남은 문제를 #19 에 회신 → QA_PENDING → GPT 독립 검수
- 관련 파일: data/economy.json, data/growth.json, data/features.json, tools/balance_bot.gd, tools/econ_sim.gd, docs/밸런스-기준.md, docs/야간개발-플레이QA.md (+ 1차에서 찾은 버그의 파일)
- 잠금: Claude Code (대화형) · 2026-12-07 13:22 KST · 잠금표 ClaudeCode-2612071322 · 고칠 파일: docs/밸런스-기준.md, docs/야간개발-플레이QA.md, docs/자동개발-결정기록.md, tools/econ_sim.gd, tools/balance_bot.gd, 1차 버그 파일
- 결과: (진행 중)
- 다음 담당: GPT 기획실 (검수)

### ST-261207-01 · AI 스튜디오 협업 시스템 v2 적용 (이 초안)
- 프로젝트: 스튜디오 운영 · 요청: 사용자 · 담당: Claude Code · 우선순위: P1
- 상태: DEV_DONE · 기준 커밋: 6b9bee6 · 사용자 승인 필요: 아니요 (v2.1 로 사용자가 진행 지시, 2026-12-07)
- 목적: GPT·Claude·Codex 가 저장소 기록으로 일을 넘겨받게
- 요구사항: [SETUP_PLAN_v2.md](SETUP_PLAN_v2.md)
- 완료 기준: 문서 main 반영 → 새벽 개발 예약 수정 → 2026-12-08 새벽 실행이 v2.1 규칙대로 돌고 아침 보고서·Issue 가 생김 → 소규모 인계 테스트(SETUP_PLAN 8장) 1회 통과
- 관련 파일: docs/ai/*, CLAUDE.md, AGENTS.md
- 결과: 초안 작성, Codex 검토 1회 (SETUP_PLAN 7장), v2.1 자율 개발로 고침, 모델 정책 개정(새벽 개발 Opus 유지·Fable 고도화 카드), #18 인계 왕복 PASS. 새벽 지시문 교체는 디렉터가 예약 화면에서 (결정 기록 2026-12-07)
- 다음 담당: 새벽 개발 예약 (12-08 02~06시) → 디렉터 아침 확인

### MT-261207-01 · [인계 테스트용] 결과 카드 「섬 수입」 줄 기획·디자인 일치 검수
- 프로젝트: 몰랑탑 · 요청: Claude Code · 담당: GPT UI QA실 · 우선순위: P2
- 상태: READY · 기준 커밋: 82b9ae3 · 사용자 승인 필요: 아니요
- 목적: 새 인계 흐름 시험 — 이미 main 에 있는 작은 기능을 GPT 가 검수하고 결과를 넘겨줌
- 요구사항: 결정 기록 12-07 06시 「섬 수입 약 N분치」 줄이 지침 1-2·아트-UI-가이드 기준(글자 18 이상 등)에 맞는지
- 완료 기준: GitHub Issue(라벨 `gpt-review`, 제목 `[MT-261207-01] …`) 또는 HANDOFF 에 `VERIFIED` / `REVISION_REQUIRED: <고칠 점>` → 미통과면 새벽 개발이 고치고 다시 QA_PENDING
- 관련 파일: scripts/ui/idle_link.gd
- 다음 담당: GPT UI QA실

## 끝난 업무
(아직 없음)
