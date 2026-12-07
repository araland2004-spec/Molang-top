# AI 간 인계

맨 위가 최신. 한 줄 = 한 번 넘김. 자세한 건 업무 카드([TASK_QUEUE.md](TASK_QUEUE.md))에 쓰고 여기엔 짧게.

형식: `날짜 시각(KST) | 업무 ID | 보낸 쪽 → 받는 쪽 | 상태 | 한 줄 (결과·고칠 점·커밋)`

GPT 의견은 GitHub Issue(라벨 `gpt-review`)가 기본 통로예요. GPT 가 저장소·Issue 에 직접 못 쓰면 아래 형식의 줄을 만들어 주고, 사용자가 Issue 로 올리거나 Claude 대화에 「HANDOFF 에 추가해 줘」로 넘겨요.

| 날짜 시각 | 업무 | 보냄 → 받음 | 상태 | 내용 |
|---|---|---|---|---|
| 2026-12-07 | ST-261207-01 | Claude Code → 새벽 개발 예약 | DEV_DONE | 협업 시스템 v2.1(자율 개발) 문서 main 반영, 새벽 개발 예약을 Sonnet·v2.1 프롬프트로 수정. 12-08 06시 첫 아침 보고서 |
| 2026-12-07 | MT-261207-01 | Claude Code → GPT UI QA실 | READY | 인계 테스트: 결과 카드 「섬 수입」 줄 기획·디자인 검수 → `gpt-review` Issue 로 |
| 2026-12-07 | ST-261207-01 | Claude Code → 사용자 | QA_PENDING | 협업 시스템 v2 초안 작성, 결정 필요 항목은 SETUP_PLAN_v2.md |
