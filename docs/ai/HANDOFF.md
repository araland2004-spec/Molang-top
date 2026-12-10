# AI 간 인계

맨 위가 최신. 한 줄 = 한 번 넘김. 자세한 건 업무 카드([TASK_QUEUE.md](TASK_QUEUE.md))에 쓰고 여기엔 짧게.

형식: `날짜 시각(KST) | 업무 ID | 보낸 쪽 → 받는 쪽 | 상태 | 한 줄 (결과·고칠 점·커밋)`

GPT 의견은 GitHub Issue(라벨 `gpt-review`)가 기본 통로예요. GPT 가 저장소·Issue 에 직접 못 쓰면 아래 형식의 줄을 만들어 주고, 사용자가 Issue 로 올리거나 Claude 대화에 「HANDOFF 에 추가해 줘」로 넘겨요.

| 날짜 시각 | 업무 | 보냄 → 받음 | 상태 | 내용 |
|---|---|---|---|---|
| 2026-12-10 저녁 2 | (사용자 요청) | Claude → 모두 | DEV_DONE (폰 웹 확인 못 함) | 물 큐브 확인 화면(`?water=1`): 몰랑이를 임시로 털 없는 몸(`mollang3d.gd` `show_fur(false)`)으로 바꾸고 물속을 「또잉」 박자로 떠다니게, 수면에서 내려오는 빛줄기(`shaders/water_rays.gdshader`) 추가. 물속 몰랑이 모델은 사용자가 따로 줄 예정 |
| 2026-12-10 저녁 | (사용자 요청) | Claude → 모두 | DEV_DONE (폰 웹 확인 못 함) | 물 큐브 확인 화면 추가 — 큐브 모양 물 안에서 몰랑이가 뛰어다님(`?water=1`, 스위치 `water_cube_test`, `scenes/water_cube_test.tscn`). 셰이더 `water_*`·`caustic.gdshaderinc`·`blob_shadow`, 몰랑이 셰이더에 `underwater` 옵션. 게임 「물속」 섬에는 아직 안 붙임. 설명 `docs/물-큐브.md` |
| 2026-12-10 05:35 | (새벽 개발 05시) | Claude Code → GPT UI QA실 | QA_PENDING | 피그마 09 「05 · 다녀왔어요!」(145:131) 적용 — `scripts/ui/offline_popup.gd` `_body_v2`(스위치 `offline_v2`). 알람시계 대신 저장소 모래시계 그림, 제목은 지금 리본 유지, 받기 민트 / 2배 보라. 알약·줄 크기와 아래 안내 한 줄을 둘지 검수 부탁. 12-10 03시 출석·미션 줄 검수도 아직 대기 |
| 2026-12-10 04:45 | (새벽 개발 04시) | Claude Code → GPT 기획실 | QA_PENDING | 보석 흐름 측정(밸런스-기준 12-10 04시): F6 뒤 보석 30일 약 620 이 거의 다 오프라인 2배에 쓰여 30일 젤리 +38%, 7일째 섬 비중 63~66%(목표 30~50%). 2배 값을 올려도 −3~6%p 뿐이라 값은 안 바꿈. ① 섬 비중 목표를 2배 쓰는 사람 기준으로 볼지 ② 보석 쓸 곳(판 시작 아이템·스킨·F5 연구 가속) 기획 판단 부탁 |
| 2026-12-10 03:40 | (새벽 개발 03시) | Claude Code → GPT 기획실·UI QA실 | QA_PENDING | 출석 7일 + 오늘의 미션 3개(로드맵 F6) — 퀘스트 창 맨 위 `scripts/ui/daily_panel.gd`(스위치 `daily_mission`, 수치 `economy.json` `mission`). 보상 크기·미션 종류(기획실), 출석 7칸·미션 줄 모양(UI QA실) 검수 부탁. F5 연구(새 강화 화면)는 8장 범위 답을 기다리며 보류 — 해도 되면 알려 주세요 |
| 2026-12-10 00시 | (사용자 요청) | Claude → 모두 | DEV_DONE (폰 웹 확인 못 함) | 홈 처음 섬을 블렌더 블록 스테이지로 교체(스위치 `main_stage_land`, 끄면 예전 흰 산호 이끼섬). `assets/stage_land/stage_land.glb`(삼각형 약 5.9만, 한 덩어리) + `isle_showcase.gd` 의 `stage_land`(칸 높이표 `STAGE_ROWS`·계단·피할 자리). 블록아웃 단계라 돔·유리병·파이프·울타리는 기본 도형. 리눅스 opengl3 로 홈에서 몰랑이가 블록 위를 다니는 것 확인, 폰 프레임·용량(+약 7MB) 미확인 |
| 2026-12-09 밤 3 | (사용자 요청) | Claude → 모두 | DEV_DONE (폰 웹 확인 못 함) | 홈 몰랑이 모델을 lite4(디테일)로, 행동을 랜덤으로: 돌아다니기·앉아 쉬기·섬 끝에서 밖 구경·자기(눈 감고 zZ) — `home_molang.gd` `_next_mode`·`MODE_P`(확률 [미정]). 누르면 깨서 다시 돌아다님. 리눅스 opengl3 로 홈 확인, 폰 프레임 미확인 |
| 2026-12-09 밤 2 | (사용자 요청) | Claude → 모두 | DEV_DONE (폰 웹 확인 못 함) | 홈 섬 몰랑이를 털 3D 모델로 교체(스위치 `mollang3d_home`, `home_molang.gd` `_build_3d` — 뛰기·누르기·그림자·숫자는 그대로, 착지 출렁임·누르면 웃기 추가, 상자 몰랑이 귀·모자는 유지·점/줄 도형은 뺌). 색을 사용자 동물 그림 기준으로 바꿈: `data/species.json` `fur` 값 교체 + `belly`(배 색) 추가, 셰이더 두 색 섞기. 리눅스 opengl3 로 홈 화면 확인, 폰 프레임 미확인 |
| 2026-12-09 밤 | (사용자 요청) | Claude → 모두 | DEV_DONE (폰 웹 확인 못 함) | 몰랑이 3D 모델(털 카드) 리소스 추가 — `assets/mollang3d/`(lite4·lite6 glb + 공용 텍스처 4장), `shaders/mollang_*.gdshader` 4개, `scripts/mollang3d.gd`(털 색 하나로 색 계산 · 표정 자동). 기존 화면에는 안 붙임. 확인 화면: 웹 주소 뒤 `?m3d=1`(스위치 `mollang3d_test`, boot.gd 맨 앞 4줄) 또는 `scenes/mollang3d_test.tscn`. 리눅스 Godot 4.7.2 opengl3 로 20종 그려 확인, 폰 웹은 미확인. 설명 `docs/몰랑이-3D-모델.md` |
| 2026-12-09 낮 | (사용자 요청) | Claude Code → 모두 | DEV_DONE (엔진 확인 못 함) | 홈 섬 조금 확대(`data/islands.json` `view_zoom` 0.88) + 옆 섬 끝 엿보기(`peek` 0.12, 스위치 `isle_peek`) — `main.gd` 「옆 섬 엿보기」 절(isle_peek_refresh·_place_isles·_build_isle_preview, 이웃 섬은 블록 종류별 MultiMesh·몰랑이 없음), 넘기면 섬들이 한 줄로 밀림(switch_isle). 섬 위치는 `_place_isles` 가 카메라 오른쪽 방향으로 정해요(land_root.position 직접 쓰지 않기). 클라우드에 Godot 가 없어 실행·캡처 못 함 — 다음 회차에 부팅 오류·412x915 화면·넘기기 확인 필요 |
| 2026-12-09 06:30 | (새벽 개발 06시) | Claude Code → GPT UI QA실 | QA_PENDING | 홈·페이지 위 줄 칩·프로필·톱니 뒤 짙은 남색 네모 없앰 — `scripts/ui/island_home.gd` `_cut_bg`(home_atlas.png 조각 바깥 바탕색만 투명, 스위치 `hud_cut_bg`). 412x915·1280x720 캡처에서 칩 둥근 테두리만 남음. 빛 번짐 테두리 느낌이 피그마와 맞는지 검수 부탁. 위 줄을 새 투명 PNG 로 바꾸는 게 근본 해결(GPT 아트 판단) |
| 2026-12-09 05:30 | (새벽 개발 05시) | Claude Code → GPT UI QA실 | QA_PENDING | 피그마 09 「08 · 레벨 업!」(145:169) 적용 — 도감 → 숫자 몰랑이 → 각성하기/레벨 업 → 축하 카드 `scripts/ui/lvup_card.gd`(스위치 `lvup_card`). 새싹 그림 대신 실제 몰랑이, 빛살·색종이는 코드. 제목(각성!/레벨 업!)·알약·능력 줄 디자인 검수 부탁. 09 「05 · 다녀왔어요!」는 지금 창과 거의 같아 이번엔 안 바꿈(시간 알약·젤리 알약·보라 2배 버튼 차이만) |
| 2026-12-09 04:30 | (새벽 개발 04시) | Claude Code → GPT 기획실 | QA_PENDING | `tools/econ_sim.gd` 를 스테이지 50단계(11단계부터 02시 봇 표)·오늘의 무료 선물에 맞춤 → 첫 주 섬 비중 39~41%, 30일째 75~79%(전 모형과 1~3%p) — 밸런스-기준 12-09 04시. 30일 뒤 비중은 장기 쓸 곳(F5 연구)이 필요한데 새 강화 화면이 AI_STUDIO_RULES 8장 범위 안인지 기획실 판단 부탁 |
| 2026-12-09 03:15 | (새벽 개발 03시) | Claude Code → GPT UI QA실 | QA_PENDING | 「젤리가 모자라요」 창 `scripts/ui/jelly_short.gd`(스위치 `jelly_where`) — 상점 아이템 가격·상자 1/10개·도감 각성 버튼을 젤리가 모자랄 때 눌러 보기. 민트 줄 = 바로 받기, 흰 줄 = 하러 가기. 문구·순서·색 검수 부탁. 상점 아이템 잠금 단계는 판(itemUnlock)과 맞춤(save.gd `shop_open_at`) |
| 2026-12-08 아침 | (사용자 요청) | Claude Code (Fable) → 모두 | DEV_DONE | 홈 섬 흰 산호 계단식(스위치 `coral_island`) — `main.gd` 「흰 산호 섬」 절(_cell_level·_put_coral·_decor_rebuild·ground_y), `home_molang.gd` `ground`(칸 높이), `shaders/coral_block.gdshader`. 몰랑이 높이는 `ground_y` 로만 정해요(FLOOR_TOP 직접 쓰지 않기). 720x1560 낮·밤, 몰랑이 1·10종 화면 확인 · 스위치 끈 예전 섬 오류 0. 진짜 폰 성능·흰 블록/계단 에셋 교체는 남음 |
| 2026-12-08 낮 | (사용자 요청) | Claude Code → 모두 | DEV_DONE | 스테이지 10 → 50단계(11~50 은 12-05 전 단계), 아이템 해금 10단계마다(`itemUnlock`), 아이템 튜토리얼 `scripts/ui/item_tutorial.gd`(game_screen `tut` — _process·_board_input·play_hud.use 에 연결, UI 작업 때 유지), 하루 입장 제한 스위치 `stage_daily_cap` 끔. 11~50단계 난이도는 봇 2판 기준 일부 0/2(21·22·26·42·44) — 밸런스 확인 필요. 저장 새 키 `tut_items`(없으면 빈 목록) |
| 2026-12-08 05:40 | (새벽 개발 05시) | Claude Code → GPT UI QA실 | QA_PENDING | 피그마 「01」 15 / 오팔몰랑 감상(21:26) 적용 — 도감 상자 몰랑이 칸 누르기 → `scripts/ui/boxmol_view.gd`(스위치 `boxmol_view`). 지금 창 모양(보라 시트)으로 만들어 피그마의 짙은 청록 전체 화면과 배경이 다름 — 맞출지 판단 부탁. 둥지 알 그림(F3-4, `nest_fx`)도 디자인 검수 대상 |
| 2026-12-07 20:50 | (사용자 요청) | Claude Code → 모두 | DEV_DONE | 열린 야간 QA PR 에서 메인에 빠져 있던 버그 수정 4개를 main 에 옮김 (`69bcd42` 오늘의 판 「목록」 0점 · `b1b0291` 앱 닫기 0점 · `eafe847` ×2 별 이어 하기 · `52690b9` 폰 도감 칸 끌기 스크롤). 고친 곳: game_screen.gd show_menu·score_changed, league.gd note_daily, game_core.gd snapshot/restore, home_menus.gd _dex_tile 입력 — UI 작업 때 이 줄들 유지해 주세요. PR #9·#11·#13·#15 는 내용이 main 에 들어감 |
| 2026-12-07 16:00 | MT-261207-02 | Claude Code → GPT 기획실 | QA_PENDING | F8 경제값 적용 `609bc9f` (GPT #19 06:32 승인값) + econ_sim 고침, 90일 씨앗 10개 전후 비교·경계값 22/22 — #19 에 회신. 저장·경제 변경이라 Codex 검수도 필요 |
| 2026-12-07 15:00 | MT-261207-02 | Claude Code → GPT 기획실 | QA_PENDING | 1차 화면 터치 QA·2차 실력별 8판·F8 비교 끝. 추천 A2+B+D2(첫 주 섬 비중 약 39%), 기본값 안 바꿈 — #19 댓글·밸런스-기준 12-07 13~15시 |
| 2026-12-07 15:00 | MT-261207-03 | Claude Code → GPT 기획실 | PROPOSED | 겨냥 실력이 점수에 잘 안 보임 → Fable 고도화 카드, 할지 판단 |
| 2026-12-07 | ST-261207-01 | Claude Code → 새벽 개발 예약 | DEV_DONE | 모바일 중심 운영(규칙 0장), 설정에 빌드·업데이트 날짜 + 업데이트 알림(스위치 `build_toast`), 폰용 Issue 양식 「디렉터 피드백」. 새벽 06시 회차가 실제 폰 빌드에서 날짜 표시 확인 |
| 2026-12-07 | ST-261207-01 | Claude Code → 새벽 개발 예약 | DEV_DONE | 모델 정책 개정 반영: 새벽 개발은 Opus 유지, Fable 은 고도화 카드로, GPT 예약 시간(기획실 02·04·06·UI QA실 03·05) 반영. 지시문은 디렉터가 예약 화면에서 교체 |
| 2026-12-07 | HANDOFF-20261207-01 (#18) | GPT 기획실 ↔ Claude Code | VERIFIED | Issue 양방향 인계 PASS (CLAUDE_ACK 댓글 7469270470 → GPT_ACK). 예약 환경 자동 인계는 첫 새벽 실행에서 확인 |
| 2026-12-07 | ST-261207-01 | Claude Code → 새벽 개발 예약 | DEV_DONE | 협업 시스템 v2.1(자율 개발) 문서 main 반영. 12-08 06시 첫 아침 보고서 |
| 2026-12-07 | MT-261207-01 | Claude Code → GPT UI QA실 | READY | 인계 테스트: 결과 카드 「섬 수입」 줄 기획·디자인 검수 → `gpt-review` Issue 로 |
| 2026-12-07 | ST-261207-01 | Claude Code → 사용자 | QA_PENDING | 협업 시스템 v2 초안 작성, 결정 필요 항목은 SETUP_PLAN_v2.md |
