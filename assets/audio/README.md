# 소리 파일 넣는 곳

몰랑탑 사운드 기획 v0.1 의 ID 를 **소문자 파일 이름**으로 넣으면 `scripts/snd.gd`(autoload `Snd`)가 자동으로 그 파일을 울려요. 파일이 없으면 지금의 합성음이 대신 나요.

- `bgm/` — 배경 음악 OGG(Vorbis, 44.1kHz 스테레오, Loop 켜기): `bgm_home.ogg` · `bgm_play.ogg` · `bgm_daily.ogg` · `bgm_result.ogg` · `bgm_night.ogg`
- `sfx/` — 효과음·징글 OGG 또는 WAV(44.1kHz 모노, -3dB 아래)
  - UI: `ui_tap` · `ui_tap_big` · `ui_tab` · `ui_toggle` · `ui_open` · `ui_close` · `ui_buy` · `ui_error` · `ui_reward`
  - 몰랑이: `mol_poke_1`~`mol_poke_3` · `mol_hop` · `mol_heart`
  - 플레이: `pl_throw` · `pl_land` · `pl_merge_s` · `pl_merge_m` · `pl_merge_l` · `pl_shiny` · `pl_combo` · `pl_warning` · `pl_merge_2048`(2048 「도잉」) · `pl_merge_opal`(4096 이상 「또잉」)
  - 아이템: `it_shake` · `it_hammer` · `it_undo` · `it_tilt` · `it_x2`
  - 징글: `jg_stage_clear` · `jg_new_record` · `jg_game_over` · `jg_awaken` · `jg_box_open` · `jg_rare` · `jg_league_up`

배경 음악은 화면마다 바뀌어요(0.8초 교차): 홈 `bgm_home`(밤 21~6시엔 `bgm_night` 가 있으면 그것) · 무한·스테이지 `bgm_play` · 오늘의 판 `bgm_daily`(없으면 `bgm_play`) · 끝났을 때 `bgm_result`(한 번만 울리고 홈 음악으로). 파일이 하나도 없으면 지금처럼 잔잔한 곡(시간대에 맞춰). 「음악」 창에서 곡을 직접 고르면 그 곡을 계속 들어요. 루프는 코드가 켜 줘요.

볼륨 기본값: 배경 음악 60%, 효과음 80% (`Save.d["vol_bgm"]`, `Save.d["vol_sfx"]`).

## 지금 연결된 ID (2026-12-06 5시)
파일을 넣으면 바로 그 소리로 바뀌는 곳: `pl_throw` · `pl_merge_s`(5 이하)·`pl_merge_m`(9 이하)·`pl_merge_l`(그 위, 연쇄마다 +2반음) · `it_hammer` · `it_undo` · `it_shake` · `it_tilt` · `it_x2` · `mol_poke_1~3` · `ui_toggle`(스테이지 창 아이템 고르기) · `ui_tap`(말풍선) · `ui_reward`(퀘스트·목표 보상·레벨 업) · `jg_box_open` · `jg_awaken`.
2026-12-06 10시 추가: 모든 버튼 `ui_tap`(큰 버튼 `ui_tap_big`, 탭·아래 독 `ui_tab`, 설정 토글 `ui_toggle`, 닫기 `ui_close`) · 창 열기 `ui_open` · 아이템 사기 `ui_buy` · 젤리 모자람 `ui_error` · `pl_shiny` · `pl_combo` · `jg_stage_clear` · `jg_new_record` · `jg_game_over` · `jg_rare` · `jg_league_up`.
2026-12-06 9시: `pl_warning`(양쪽 반원이 많이 눌림) · `pl_land`(던진 몰랑이가 처음 닿을 때 한 번).
2026-12-06 11시: `mol_hop`(섬에서 이따금, 가끔 두어 번 겹침) · `mol_heart`(누르면 하트 뜰 때). 이제 모든 ID 가 연결됐어요.
2026-12-10: 합치기 소리 손봄(스위치 `merge_sfx_v2`). 연쇄 1~10 은 5음 음계 `0·2·4·7·9·12·14·16·19·21` 반음씩 올라가요(`pl_merge_s/m/l` 파일도 이 반음만큼 높여 울림). 2048 은 `pl_merge_2048`, 4096 이상은 `pl_merge_opal` 파일이 있으면 그 파일(높이 그대로), 없으면 합성 스프링 소리(`synth.gd` `spring`).
