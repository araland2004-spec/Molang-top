# AI 스튜디오 협업 시스템 v2 — 조사 결과와 적용 계획

> **2026-12-07 모델 정책 개정** [사용자 결정]: Claude 대화형 = Sonnet 5.5, Claude Code 일반 개발·실행 QA = **Opus 5.5**, 고도화 = Fable(선택), 독립 검수 = Codex(조건부). **새벽 개발 예약은 Opus 유지(Sonnet 으로 바꾸지 않음)**, 02~06시 유지·07시 없음. GPT 예약은 기획실 02·04·06시, 독립 UI QA실 03·05시로 이미 수정됨. 아래 3·4장의 「Sonnet」 내용은 이 개정으로 바뀌었어요.

작성 2026-12-07 · Claude Code · 업무 [ST-261207-01](TASK_QUEUE.md) · **v2.1 로 적용함** (2026-12-07, 사용자 지시: 사후 검토 중심 자율 개발). 2·3장은 v2.0 조사 당시 기록이에요.

---

## 1. 조사한 것

### 저장소
- GitHub `araland2004-spec/Molang-top` main `6b9bee6`. 문서 체계가 이미 잘 돌아가요: `CLAUDE.md` → `docs/자동개발-지침.md`(방향·자동 결정 규칙), `자동개발-결정기록.md`, `야간개발-로드맵.md`, `야간개발-기록.md`(커밋·되돌리기), `야간개발-플레이QA.md`, `밸런스-기준.md`, `아트-UI-가이드.md`, `devlog/` 날짜별. 저장소에 `AGENTS.md` 는 없음.
- 테스트 도구: `tools/stage_bot.gd`·`balance_bot.gd`·`econ_sim.gd`·`qa_capture.gd`, Actions `build`(main push → Pages)·`stage-qa`(매일 03시 KST 봇).
- 브랜치: `qa/날짜`(야간 QA PR), `docs/auto-dev-guide`(PR #16, 내용은 이미 main 에 들어감), `flora-isle`, `proto/pet-trainer`, `ara`, `gunsoon`, `claude/*` 여러 개.

### 로컬 PC
- `D:\Molang\Develop` 은 **git 저장소가 아니고** 12-05 무렵 복사본이에요(main 보다 많이 뒤처짐: `docs/` 에 문서 1개, `devlog/` 없음). godot-mcp 가 만든 `CLAUDE.md`·`AGENTS.md`·`.mcp.json` 이 있어요. **건드리지 않았어요.**
- Codex 플러그인: 설치·로그인 확인(codex-cli 0.149.1, ChatGPT 로그인), Review Gate 꺼짐.

### Claude 예약 작업 (클라우드)
보이는 20개 중 켜져 있는 것 3개(나머지 17개는 이미 끝난 1회짜리 「PR #N 점검」 — 자동으로 꺼져 있어 정리할 필요 없음):

| 이름 | 시각(KST) | 모델 | 하는 일 |
|---|---|---|---|
| 몰랑탑 새벽 개발 (2~6시 매시간 · 머지×방치 자동) `trig_012fdq3U5igrbuq6PEnZdnGZ` | 02~06시 :02 | **Opus 5.5** | 매번 플레이 QA → 버그 → 로드맵 한 조각 → **main 에 바로 push** → 빌드 확인. 실행당 13~21분 |
| Flora Isle 야간 QA·개발 `trig_01Pcd3yoibb7a8NC3XSUifPK` | 02~06시 :07 | Opus 5.5 | flora-isle 브랜치 |
| 센터 로얄 프로토타입 매일 개발 `trig_01E7e9yFjiv1PJyJvjjvhc5k` | 04:13 | Opus 5.5 | proto/pet-trainer |

- 새벽 개발 프롬프트가 말하는 **03:17 「작업 기록」, 03:25 「야간 QA·버그 수정」** 예약은 목록에 안 보였어요. 목록 API 가 다음 쪽을 요청해도 같은 20개만 돌려줘서 **확인 불가** — `qa/2026-12-07` 브랜치·`devlog/2026-12-06.md` 가 있으니 돌고 있는 것으로 보여요. https://claude.ai/code/routines 에서 직접 확인해 주세요.
- GPT 예약 작업은 Claude 가 보거나 고칠 수 없어요(가정하지 않음).

## 2. 지금 체계와 v2 요청이 부딪히는 곳

| # | 지금 | v2 요청 | 제안 |
|---|---|---|---|
| 1 | 「묻지 말고 정해서」 **매시간 main 에 바로 push**, 밸런스 수치 ±20% 스스로 변경 | 밸런스 수치 변경·main 반영은 **사용자 승인** | **결정 필요 1** |
| 2 | 새벽 개발 = Opus 5.5 | 일상 개발·QA 는 Sonnet | Sonnet 5.5 로 (결정 필요 2) |
| 3 | 02~06시, 매 시간 같은 순환 | 02~07시, 시간마다 초점이 다름 + 07시 최종 빌드·보고 | 같은 예약 하나를 고쳐서 씀 (4장) |
| 4 | 예약 프롬프트: 「피그마 쓰지 마 — 요금제 한도」 | GPT 가 Figma↔화면 검수 | Claude 예약은 계속 Figma 안 씀, 검수는 GPT 몫 |
| 5 | 플레이 QA 가 새벽 개발·야간 QA·Actions stage-qa 세 곳에서 겹침 | 바뀐 것 위주, 전체 반복 검수 줄이기 | 새벽 개발은 stage-qa 결과를 재사용, 전체 QA 는 02시 한 번만 |
| 6 | 인계는 사람이 채팅으로 | 저장소 기록으로 자동 인계 | `docs/ai/` 카드·HANDOFF (이 브랜치) |
| 7 | GPT → 저장소 쓰기 통로 없음 | GPT 검수 결과를 Claude 에 인계 | **결정 필요 4** |

## 3. 정해진 것 (v2.1, 2026-12-07 사용자 지시)

| v2.0 의 결정 필요 | v2.1 결정 |
|---|---|
| 1. main 반영·밸런스 승인 | **자율.** 밸런스·경제·기능·main 반영·개발 빌드 배포는 승인 없이. 일률적인 ±20% 제한 없앰(전후 값·근거 기록). 승인은 실제 비용·정식 상용 출시·계정 권한 변경만 |
| 2. 새벽 개발 모델 | ~~Sonnet 5.5~~ → **Opus 5.5 유지** (모델 정책 개정). Fable 은 고도화에 선택, Codex 는 조건부 |
| 3. 07시 추가 | **안 함.** 02~06시 그대로, **06시 마지막 회차가 최신 빌드 확인 + 아침 보고서** |
| 4. GPT → 저장소 통로 | **GitHub 공용 문서 + Issues**(라벨 `gpt-review`). 디렉터 피드백은 `director-feedback`·`morning-report` Issue 댓글 |
| 5. 로컬 `D:\Molang\Develop` | **2026-12-07 git 저장소로 바꿈** — 예전 복사본은 `D:\Molang\_archive\Develop_snapshot_20261205` 에 보관(지우지 않음). 몰랑탑 로컬 작업 기준 경로는 `D:\Molang` |

## 4. 예약 작업에 실제로 바꾼 것

새 예약은 만들지 않고 기존 「몰랑탑 새벽 개발」(`trig_012fdq3U5igrbuq6PEnZdnGZ`) 하나만 고쳐요. 새 프롬프트 전문은 [archive/새벽개발-프롬프트-v2.1.md](archive/새벽개발-프롬프트-v2.1.md). 이전 설정은 결정 기록에, 이전 프롬프트 전문은 [archive/새벽개발-프롬프트-v2.1이전.md](archive/새벽개발-프롬프트-v2.1이전.md) 에 남겨 바로 되돌릴 수 있어요.

| 바꾼 것 | 전 | 후 |
|---|---|---|
| 모델 | `claude-opus-5-5` | **그대로 `claude-opus-5-5`** (개정 전 계획은 Sonnet 이었음) |
| 이름 | 몰랑탑 새벽 개발 (2~6시 매시간 · 머지×방치 자동) | 몰랑탑 새벽 개발 (2~6시 · v2.1 자율) — 선택 |
| cron | `CRON_TZ=Asia/Seoul 2 2-6 * * *` | 그대로 |
| 프롬프트 | v2.0 이전 | 아래 차이 |

프롬프트에 더하거나 바꾼 것:
- 맨 위: v2.1 자율 개발 원칙(승인 없이 할 것 / 승인 필요한 것), 공통 규칙 `docs/ai/AI_STUDIO_RULES.md`.
- 「사용자 결정」 줄: 「제안만」 → 근거 없이 뒤집지 않되, 측정 근거가 있으면 전후 기록 후 바꿀 수 있음. 디렉터 직접 피드백은 그대로 따름.
- 준비 1-1: 우선순위(① `director-feedback`·`morning-report` 댓글 ② 플레이 불가 버그 ③ `gpt-review`·READY 카드·HANDOFF ④ 미해결·고도화 ⑤ 로드맵), 라벨이 없으면 만들기, 처리하면 커밋 해시 댓글 후 닫기, 카드 잡기 규칙.
- 준비 1-2: 시간별 초점 02 QA / 03 개발 / 04 플레이 테스트 / 05 UI / 06 재검증·빌드·보고. 바뀐 것 없으면 반복 분석 대신 미해결·고도화.
- 고치기 5: 고도화 대상이거나 두 번 실패하면 「고도화 필요(Fable)」 카드(사유·업무 명세·관련 파일·재현·완료 기준)로 넘기거나 「로컬 Codex 검수 필요」로 적고 넘어감. 저장·경제·확률·랭킹·판 물리 커밋은 「로컬 Codex 검수 필요」 표시.
- 밸런스: ±20% 제한 → 없음(전후 값·근거·되돌릴 값 기록, `[사용자 결정]` 수치는 근거 없이 안 바꿈).
- 판 물리: 「크게 바꾸지 마」 → 스위치 뒤 실험, 기본값 변경은 봇 전후 측정과 함께.
- 지킬 것: 비밀값 금지, 새 예약 만들지 않기.
- 올리기 4: `USAGE_LOG.md` 한 줄, 기준 커밋 기록.
- 06시 아침 보고서: `docs/ai/MORNING_REPORT.md` + Issue `morning-report` (devlog/ 는 작업 기록 예약 몫이라 안 씀).

그대로 둔 것: Flora Isle·센터 로얄 예약(이번 범위 밖, Opus 그대로), 03:17 작업 기록·03:25 야간 QA(목록에서 안 보여 못 건드림 — https://claude.ai/code/routines 에서 확인 권장).
예약의 시스템 프롬프트(Cowork 가 넣은 긴 기본 안내, 「선택된 모델은 Opus」 문구 포함)는 Cowork 가 관리하는 값이라 손대지 않았어요. 모델이 Opus 그대로라 이 문구와도 맞아요.

## 5. CLAUDE.md·AGENTS.md

- `CLAUDE.md` 에 한 줄 추가: 공용 지침 `docs/ai/AI_STUDIO_RULES.md` 와 인계 파일. 나머지 줄은 그대로(이 브랜치에 반영됨).
- `AGENTS.md` 새로(Codex 가 읽음): 독립 검토자 역할, 읽을 문서, 검토 범위와 출력 형식. **코드 수정·push 금지**(이 브랜치에 반영됨).
- 로컬 `D:\Molang\Develop` 은 이제 저장소 클론이에요. godot-mcp 도구 파일(`.mcp.json`·`.claude/`·`addons/godot_mcp/`)과 개인 메모 `CLAUDE.local.md` 는 `.git/info/exclude` 로 커밋에서 빠져요. godot-mcp 가 `CLAUDE.md`·`AGENTS.md` 에 표시 블록을 다시 넣거나 `project.godot` 에 플러그인을 켜면 그 변경은 커밋하지 마세요(로컬 전용).

## 6. GPT 방에 전달할 변경 지침

GPT 예약 작업은 GPT 에서 사용자가 직접 고쳐 주세요. 세 방 공통으로 맨 위에:

```
[공통] 몰랑탑 AI 스튜디오 v2. 기준 문서: https://github.com/araland2004-spec/Molang-top 의
docs/ai/AI_STUDIO_RULES.md, docs/ai/TASK_QUEUE.md, docs/ai/HANDOFF.md, docs/자동개발-지침.md.
- 매번 HANDOFF.md 최신 줄과 TASK_QUEUE.md 에서 「다음 담당」이 내 방인 카드부터 봐.
- 결과는 GitHub Issue 로 올려: 라벨 `gpt-review`, 제목 `[업무 ID] <한 줄>`(업무 ID 가 없으면 `[GPT 기획실] …`), 본문에 판정·근거·고칠 점. GitHub 에 직접 못 쓰면 이 형식의 줄을 따로 적어(사용자가 Issue 로 올림):
  HANDOFF | <날짜 시각 KST> | <업무 ID> | GPT <방 이름> → <받는 쪽> | <상태> | <한 줄>
- 디렉터의 아침 피드백(`morning-report` Issue 댓글)과 06시 아침 보고서(docs/ai/MORNING_REPORT.md)를 먼저 읽어.
  상태는 VERIFIED(통과) / REVISION_REQUIRED(미통과: 고칠 점 번호 매겨서) / PROPOSED(새 제안) 중 하나.
- 새 업무를 제안할 땐 TASK_QUEUE 카드 형식(ID: MT-YYMMDD-NN)으로 써. v2.1 은 자율 개발이라 밸런스·기능은 승인 없이 Claude 가 반영해 — 「사용자 승인 필요: 예」는 실제 비용·정식 출시·계정 권한만.
- 같은 문제로 Claude 와 3번 넘게 주고받지 마. 3번째엔 Claude 가 근거가 나은 쪽으로 정해 진행하고 결정 기록에 남겨.
- 기능이 돌아가는 것만으로 통과 주지 마. 기획 의도·화면 기준까지 맞아야 VERIFIED.
```

| 방 | 예약(KST) | 추가 지침 |
|---|---|---|
| **기획실** (총괄 PD) | 02·04·06시 — 02시 기획↔구현 일치 분석, 04시 밸런스 검증, 06시 최종 기획서 통합 | 02시: 어젯밤 `docs/야간개발-기록.md` 새 줄과 결정 기록 `확인 전` 줄을 지침 1장·로드맵과 비교, 어긋난 것마다 HANDOFF 줄. 04시: `밸런스-기준.md` 측정 기록 맨 위 숫자로 목표 대비 판정, 수치 변경은 제안 카드(승인 필요: 예). 06시: 그날 결론을 기획 문서 하나에 모아 「다음 READY 카드 1~3개」 제안 |
| **UI 제작실** (아트 디렉터) | 예약 없음(대화형) — UI 디자인·리소스 | 새 화면·리소스가 `아트-UI-가이드.md`(글자 18 이상, 누를 곳 88 이상, 폴드 접힘·펼침)에 맞는지. 새 에셋이 필요하면 카드로(파일 이름·크기·저장 위치 `assets/ui/...` 까지) |
| **독립 UI QA실** | 03·05시 — UI 디자인·리소스 검수, 디자인↔구현 비교 | Figma `Z0DEBTtNfLnp9mza9sJIYl` 해당 화면과 웹 https://araland2004-spec.github.io/Molang-top/ (또는 커밋의 스크린샷)를 비교, QA_PENDING 카드마다 VERIFIED / REVISION_REQUIRED |

시간 맞춤: GPT 02~06시는 Claude 와 같은 시각에 돌아서 **그날 밤 Claude 결과가 아니라 전날 밤 결과**를 봐요. GPT 가 Issue 를 일찍 올리면 같은 밤 뒤 회차(03~06시)가 반영하고, 늦으면 낮 작업이나 다음 밤이 반영해요.

## 7. Claude ↔ Codex 연결 테스트

2026-12-07, 이 PC 의 Claude Code 에서 `codex-companion adversarial-review --base main --scope branch` 로 이 브랜치(문서만)를 1회 검토 → **연결 정상**(로그인·스레드 시작·저장소 읽기·결과 회수). 판정 `needs-attention`, 지적 5개:

| 지적 | 처리 |
|---|---|
| [high] 잠금 잡기가 원자적이지 않음 | 반영 — 잠금을 `TASK_QUEUE.md` 한 파일·main push 하나로, 거절되면 rebase 없이 다시 확인 (규칙 5장 2) |
| [high] 만료 잠금에 fencing 없음 | 반영 — 잠금표 + push 직전 확인, 빼앗겼으면 `handoff/` 브랜치로 (5장 4·5) |
| [high] main 직접 push 와 승인 규칙이 함께 있음 | 반영 — 결정 전엔 지금 규칙이 우선이라고 못박음 (8장). 정책 자체는 결정 필요 1 |
| [medium] 안 보이는 03:17·03:25 예약 | 반영 — 적용 전 조건으로 (4장) |
| [medium] 예약 변경 권한·감사 | 일부 반영 — 예약 변경마다 결정 기록에 전→후·승인·되돌리기 (9장). **Review Gate 켜기 권고는 반영 안 함** — 사용자 요청이 「기본 꺼 둠」 |


## 8. 소규모 인계 테스트 계획 (1회)

1. `MT-261207-01` 은 READY 로 올려 둠.
2. GPT UI QA실이 그 카드를 검수해 `gpt-review` Issue `[MT-261207-01] …` 를 올림(못 쓰면 사용자가 HANDOFF 줄을 Issue 로).
3. 미통과면 다음 새벽 개발이 카드를 잡아 IN_PROGRESS·잠금 → 고침 → QA_PENDING → HANDOFF 줄.
4. 통과 기준: ① 카드 상태가 규칙대로 바뀜 ② 잠금이 남지 않음 ③ HANDOFF 에 왕복 2줄 이상 ④ 다른 예약 작업과 파일 충돌 없음 ⑤ 걸린 시간이 USAGE_LOG 에.
5. 통과하면 카드를 DONE 으로, 안 되면 어디서 끊겼는지 QA 기록에.

## 9. 적용 가능성·비용·제한

- **적용함**: 저장소 문서 체계, 새벽 개발 예약 수정(모델·이름·프롬프트). **가능**: Codex 수동 검토(이 PC 에서 Claude Code 로 부를 때만).
- **안 되는 것**: 클라우드 예약 작업 안에서 Codex 부르기(Codex 는 이 PC 에 설치·로그인돼 있어 클라우드 실행에서는 못 씀) → 예약은 「Codex 검수 권장」 표시만, 실제 검수는 사용자가 PC 에서 `/codex:review` 또는 `/codex:adversarial-review`. GPT 예약 수정. 예약 목록 다음 쪽 보기(API 가 같은 쪽 반환).
- **비용**: 새벽 개발은 Opus 유지라 모델 비용은 그대로예요(정확한 금액·토큰은 확인 불가). 시간별 초점으로 02시 외에는 전체 QA 를 안 돌려 실행 시간이 짧아질 것으로 기대 — 실제는 적용 후 USAGE_LOG 의 걸린 시간으로 비교해요.
- **위험**: 문서가 늘어 예약 작업이 읽을 양이 늘어남 → 카드·HANDOFF 는 짧게, 끝난 카드는 한 달 뒤 한 줄로 줄이기.
