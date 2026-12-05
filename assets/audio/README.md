# 소리 파일 넣는 곳

몰랑탑 사운드 기획 v0.1 의 ID 를 **소문자 파일 이름**으로 넣으면 `scripts/snd.gd`(autoload `Snd`)가 자동으로 그 파일을 울려요. 파일이 없으면 지금의 합성음이 대신 나요.

- `bgm/` — 배경 음악 OGG(Vorbis, 44.1kHz 스테레오, Loop 켜기): `bgm_home.ogg` · `bgm_play.ogg` · `bgm_daily.ogg` · `bgm_result.ogg` · `bgm_night.ogg`
- `sfx/` — 효과음·징글 OGG 또는 WAV(44.1kHz 모노, -3dB 아래)
  - UI: `ui_tap` · `ui_tap_big` · `ui_tab` · `ui_toggle` · `ui_open` · `ui_close` · `ui_buy` · `ui_error` · `ui_reward`
  - 몰랑이: `mol_poke_1`~`mol_poke_3` · `mol_hop` · `mol_heart`
  - 플레이: `pl_throw` · `pl_land` · `pl_merge_s` · `pl_merge_m` · `pl_merge_l` · `pl_shiny` · `pl_combo` · `pl_warning`
  - 아이템: `it_shake` · `it_hammer` · `it_undo` · `it_tilt` · `it_x2`
  - 징글: `jg_stage_clear` · `jg_new_record` · `jg_game_over` · `jg_awaken` · `jg_box_open` · `jg_rare` · `jg_league_up`

볼륨 기본값: 배경 음악 60%, 효과음 80% (`Save.d["vol_bgm"]`, `Save.d["vol_sfx"]`).

## 지금 연결된 ID (2026-12-06 5시)
파일을 넣으면 바로 그 소리로 바뀌는 곳: `pl_throw` · `pl_merge_s`(5 이하)·`pl_merge_m`(9 이하)·`pl_merge_l`(그 위, 연쇄마다 +2반음) · `it_hammer` · `it_undo` · `it_shake` · `it_tilt` · `it_x2` · `mol_poke_1~3` · `ui_toggle`(스테이지 창 아이템 고르기) · `ui_tap`(말풍선) · `ui_reward`(퀘스트·목표 보상·레벨 업) · `jg_box_open` · `jg_awaken`.
나머지 ID 는 아직 부르는 곳이 없어요(로드맵 B 「효과음 연결」에서 이어 붙여요).
