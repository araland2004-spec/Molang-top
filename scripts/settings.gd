class_name Settings
extends RefCounted
## 게임 설정 (user://settings.cfg 에 저장). 타이틀과 일시정지 메뉴의 '설정'에서 바꿔요.

const PATH := "user://settings.cfg"

static var fullscreen := false
## UI 크기 배율 (0.85 작게 / 1.0 보통 / 1.2 크게)
static var ui_scale := 1.0
## 전체 소리 크기 0..1 (지금은 코드로 만든 임시 효과음 `Sfx` 에만 — 배경음은 아직 없음)
static var volume := 0.8
## 시간 흐름 배율 (1.5 = 하루가 1.5배 길어짐, 느긋하게) [제안: 시간 압박이 부담스러운 사람용]
static var day_length := 1.0
## 다른 창을 보는 동안(Alt+Tab 등) 게임을 잠시 멈출지 [제안]
static var pause_when_away := true
static var _loaded := false


static func load_settings() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	fullscreen = bool(cf.get_value("display", "fullscreen", fullscreen))
	ui_scale = float(cf.get_value("display", "ui_scale", ui_scale))
	volume = float(cf.get_value("audio", "volume", volume))
	day_length = float(cf.get_value("game", "day_length", day_length))
	pause_when_away = bool(cf.get_value("game", "pause_when_away", pause_when_away))


static func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("display", "fullscreen", fullscreen)
	cf.set_value("display", "ui_scale", ui_scale)
	cf.set_value("audio", "volume", volume)
	cf.set_value("game", "day_length", day_length)
	cf.set_value("game", "pause_when_away", pause_when_away)
	cf.save(PATH)


static func apply(window: Window) -> void:
	var touch := DisplayServer.is_touchscreen_available()
	# 폰에서는 글자·버튼이 너무 작아서 기본 1.6배
	window.content_scale_factor = (1.6 if touch else 1.0) * ui_scale
	if OS.get_name() != "Web" and not touch:
		# 전체화면 ↔ 창이 실제로 바뀔 때만 — 예전엔 창을 최대화해 두고 소리 같은 다른 설정을 바꾸거나
		# '저장하고 타이틀로' 만 눌러도 창이 처음 크기로 줄었어요 (2026-12-18)
		var now_full := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
		if now_full != fullscreen:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	# 다른 창에서 게임패드를 쓸 때 이 게임이 같이 움직이지 않게 (멈추지 않기로 했으면 그대로 받아요)
	Input.ignore_joypad_on_unfocused_application = pause_when_away
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
