class_name Menus
extends CanvasLayer
## 타이틀(새로 하기 · 이어하기 · 설정 · 끝내기), 설정 창, 일시정지 메뉴.
## 루마섬처럼 타이틀 뒤로 섬이 천천히 돌아가요.

signal new_game_pressed
signal continue_pressed
signal resume_pressed
signal save_and_title_pressed

const PAPER := Color(0.97, 0.94, 0.86)
const INK := Color(0.27, 0.24, 0.2)
const INK_SOFT := Color(0.45, 0.41, 0.35)
const GREEN := Color(0.42, 0.55, 0.47)

var has_save := false
var _title_root: Control
var _pause_root: Control
var _pause_reason: Label
var _settings_root: Control
var _confirm_root: Control
var _continue_btn: Button
var _first_focus: Button


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_title()
	_build_pause()
	_build_settings()
	_build_confirm()
	hide_all()


func hide_all() -> void:
	_title_root.visible = false
	_pause_root.visible = false
	_settings_root.visible = false
	_confirm_root.visible = false


func is_open() -> bool:
	return _title_root.visible or _pause_root.visible or _settings_root.visible or _confirm_root.visible


func show_title() -> void:
	hide_all()
	_continue_btn.disabled = not has_save
	# 저장이 없으면 건너뛰게 — 예전엔 십자키 ↓·Tab 으로 꺼진 '이어하기' 에 멈추고, 고른 색이 칠해져 글자가 안 보였어요 (2026-12-16)
	_continue_btn.focus_mode = Control.FOCUS_ALL if has_save else Control.FOCUS_NONE
	_title_root.visible = true
	(_continue_btn if has_save else _first_focus).grab_focus()


## reason: 저절로 멈췄을 때 까닭 한 줄 (away_pause.gd). 직접 멈췄으면 비움
func show_pause(reason := "") -> void:
	hide_all()
	_pause_reason.text = reason
	_pause_reason.visible = reason != ""
	_pause_root.visible = true
	(_pause_root.find_child("Resume", true, false) as Button).grab_focus()


func title_visible() -> bool:
	return _title_root.visible


# ---------- 꾸미기 ----------

func _btn(text: String, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(260, 48)
	b.add_theme_font_size_override("font_size", 19)
	var base := GREEN if primary else Color(0.92, 0.88, 0.78)
	for s in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(14)
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		match s:
			"hover", "focus":
				sb.bg_color = base.lightened(0.12)
				sb.border_color = Color(1, 1, 1, 0.9)
				sb.set_border_width_all(2)
			"pressed":
				sb.bg_color = base.darkened(0.1)
			"disabled":
				sb.bg_color = Color(0.85, 0.82, 0.76, 0.6)
			_:
				sb.bg_color = base
		b.add_theme_stylebox_override(s, sb)
	var fc := Color(1, 1, 1) if primary else INK
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, fc)
	b.add_theme_color_override("font_disabled_color", Color(0.6, 0.57, 0.52))
	b.pressed.connect(func(): Sfx.play("click"))
	return b


func _card(min_size: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.custom_minimum_size = min_size
	var sb := StyleBoxFlat.new()
	sb.bg_color = PAPER
	sb.border_color = Color(0.72, 0.62, 0.48)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 20
	sb.content_margin_bottom = 22
	sb.shadow_color = Color(0, 0, 0, 0.25)
	sb.shadow_size = 12
	p.add_theme_stylebox_override("panel", sb)
	return p


func _label(text: String, size := 16, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


# ---------- 타이틀 ----------

func _build_title() -> void:
	_title_root = Control.new()
	_title_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_title_root)
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.95, 0.94, 0.9, 0.18)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_root.add_child(shade)

	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 12)
	_title_root.add_child(col)

	var logo := _label("Flora Isle", 54, Color(1, 1, 1))
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_color_override("font_shadow_color", Color(0.2, 0.3, 0.28, 0.6))
	logo.add_theme_constant_override("shadow_offset_x", 2)
	logo.add_theme_constant_override("shadow_offset_y", 3)
	col.add_child(logo)
	var sub := _label("WHITE CANOPY 이야기 · 가제", 15, Color(1, 1, 1, 0.92))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	sub.add_theme_constant_override("shadow_offset_y", 1)
	col.add_child(sub)
	col.add_child(_label(" ", 18))

	_first_focus = _btn("새로 하기", true)
	_first_focus.pressed.connect(func():
		if has_save:
			_confirm_root.visible = true
			(_confirm_root.find_child("No", true, false) as Button).grab_focus()
		else:
			new_game_pressed.emit())
	col.add_child(_first_focus)
	_continue_btn = _btn("이어하기", true)
	_continue_btn.pressed.connect(func(): continue_pressed.emit())
	col.add_child(_continue_btn)
	var settings := _btn("설정")
	settings.pressed.connect(func(): _open_settings(_title_root))
	col.add_child(settings)
	if OS.get_name() != "Web":
		var quit := _btn("끝내기")
		quit.pressed.connect(func(): get_tree().quit())
		col.add_child(quit)
	for c in col.get_children():
		if c is Control:
			(c as Control).size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var ver := _label("프로토타입 · 2026-12", 12, Color(1, 1, 1, 0.8))
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ver.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ver.offset_right = -14
	ver.offset_bottom = -10
	ver.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.4))
	ver.add_theme_constant_override("shadow_offset_y", 1)
	_title_root.add_child(ver)


func _build_confirm() -> void:
	_confirm_root = Control.new()
	_confirm_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_confirm_root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.35)
	_confirm_root.add_child(dim)
	var card := _card(Vector2(420, 0))
	_confirm_root.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)
	v.add_child(_label("새로 시작할까요?", 20))
	var w := _label("저장된 진행이 지워져요.", 15, INK_SOFT)
	v.add_child(w)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var no := _btn("돌아가기")
	no.name = "No"
	no.custom_minimum_size = Vector2(170, 44)
	no.pressed.connect(func():
		_confirm_root.visible = false
		_first_focus.grab_focus())
	row.add_child(no)
	var yes := _btn("새로 하기", true)
	yes.custom_minimum_size = Vector2(170, 44)
	yes.pressed.connect(func():
		_confirm_root.visible = false
		new_game_pressed.emit())
	row.add_child(yes)


# ---------- 일시정지 ----------

func _build_pause() -> void:
	_pause_root = Control.new()
	_pause_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_pause_root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.06, 0.08, 0.08, 0.45)
	_pause_root.add_child(dim)
	var card := _card(Vector2(340, 0))
	_pause_root.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)
	var t := _label("잠시 멈춤", 22)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	_pause_reason = _label("", 14, INK_SOFT)
	_pause_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_reason.visible = false
	v.add_child(_pause_reason)
	var resume := _btn("계속하기", true)
	resume.name = "Resume"
	resume.pressed.connect(func(): resume_pressed.emit())
	v.add_child(resume)
	var settings := _btn("설정")
	settings.pressed.connect(func(): _open_settings(_pause_root))
	v.add_child(settings)
	var back := _btn("저장하고 타이틀로")
	back.pressed.connect(func(): save_and_title_pressed.emit())
	v.add_child(back)
	var note := _label("잠잘 때 자동으로 저장돼요.", 12, INK_SOFT)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(note)


# ---------- 설정 ----------

var _settings_back: Control
var _settings_back_focus: Control   # 설정을 닫으면 다시 포커스할 버튼 (게임패드·키보드)


func _open_settings(from: Control) -> void:
	_settings_back = from
	_settings_back_focus = get_viewport().gui_get_focus_owner()
	from.visible = false
	_settings_root.visible = true
	_fit_settings_card()
	_refresh_settings()
	# 게임패드·키보드로 바로 고를 수 있게 첫 줄의 지금 값에 포커스
	_focus_first_option()


func _close_settings() -> void:
	Settings.save_settings()
	_settings_root.visible = false
	if _settings_back:
		_settings_back.visible = true
	if is_instance_valid(_settings_back_focus) and _settings_back_focus.is_visible_in_tree():
		_settings_back_focus.grab_focus()


func _focus_first_option() -> void:
	for key in ["screen", "ui", "volume", "day"]:
		if not _opt_rows.has(key):
			continue
		var cur = _get_value(key)
		for pair in _opt_rows[key]:
			if typeof(pair[1]) == typeof(cur) and pair[1] == cur:
				(pair[0] as Button).grab_focus()
				return
		(_opt_rows[key][0][0] as Button).grab_focus()
		return


var _opt_rows := {}
var _settings_card: PanelContainer
const SETTINGS_CARD_WIDTH := 520.0


## 좁은 화면(폰 세로)에서는 설정 창을 화면 폭에 맞추고, 줄 안의 버튼은 다음 줄로 넘겨요
## (2026-12-09 고침: 예전엔 폰 세로에서 창 왼쪽·오른쪽이 화면 밖으로 잘렸어요)
func _fit_settings_card() -> void:
	if _settings_card == null:
		return
	var vw := get_viewport().get_visible_rect().size.x
	_settings_card.custom_minimum_size.x = minf(SETTINGS_CARD_WIDTH, maxf(240.0, vw - 24.0))
	_recenter_settings_card.call_deferred()


func _recenter_settings_card() -> void:
	if _settings_card:
		_settings_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)


func _build_settings() -> void:
	_settings_root = Control.new()
	_settings_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_settings_root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.06, 0.08, 0.08, 0.45)
	_settings_root.add_child(dim)
	var card := _card(Vector2(SETTINGS_CARD_WIDTH, 0))
	_settings_card = card
	_settings_root.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)
	v.add_child(_label("설정", 22))

	var touch := DisplayServer.is_touchscreen_available()
	if OS.get_name() != "Web" and not touch:
		_add_option(v, "screen", "화면", [["창", false], ["전체화면", true]])
	_add_option(v, "ui", "글자·UI 크기", [["작게", 0.85], ["보통", 1.0], ["크게", 1.2]])
	_add_option(v, "volume", "소리 크기", [["끔", 0.0], ["작게", 0.4], ["보통", 0.8], ["크게", 1.0]])
	_add_option(v, "day", "하루 길이", [["보통", 1.0], ["느긋하게 ×1.5", 1.5], ["아주 느긋하게 ×2", 2.0]])
	if OS.get_name() != "Web" and not touch:   # 폰·웹은 화면을 벗어나면 게임이 통째로 멈춰서 필요 없어요
		_add_option(v, "away", "다른 창을 볼 때", [["멈춤", true], ["그대로 진행", false]])
	var note := _label("하루 길이를 늘리면 시간 압박이 줄어요. 지금 소리는 임시 효과음이에요.", 12, INK_SOFT)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)
	var close := _btn("닫기", true)
	close.pressed.connect(_close_settings)
	v.add_child(close)


func _add_option(parent: VBoxContainer, key: String, title: String, choices: Array) -> void:
	var row := HFlowContainer.new()   # 좁으면 버튼이 다음 줄로
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)
	parent.add_child(row)
	var l := _label(title, 16)
	l.custom_minimum_size = Vector2(130, 0)
	row.add_child(l)
	var btns: Array = []
	for c in choices:
		var b := Button.new()
		b.text = c[0]
		b.add_theme_font_size_override("font_size", 14)
		b.custom_minimum_size = Vector2(0, 36)
		var val = c[1]
		b.pressed.connect(func():
			_set_value(key, val)
			if key == "ui":
				_fit_settings_card()
			_refresh_settings())
		row.add_child(b)
		btns.append([b, val])
	_opt_rows[key] = btns


func _get_value(key: String):
	match key:
		"screen":
			return Settings.fullscreen
		"ui":
			return Settings.ui_scale
		"volume":
			return Settings.volume
		"day":
			return Settings.day_length
		"away":
			return Settings.pause_when_away
	return null


func _set_value(key: String, val) -> void:
	match key:
		"screen":
			Settings.fullscreen = val
		"ui":
			Settings.ui_scale = val
		"volume":
			Settings.volume = val
		"day":
			Settings.day_length = val
		"away":
			Settings.pause_when_away = val
	Settings.apply(get_window())


func _refresh_settings() -> void:
	for key in _opt_rows:
		var cur = _get_value(key)
		for pair in _opt_rows[key]:
			var b: Button = pair[0]
			var on: bool = is_equal_approx(float(pair[1]), float(cur)) if typeof(cur) == TYPE_FLOAT else pair[1] == cur
			for s in ["normal", "hover", "pressed", "focus"]:
				var sb := StyleBoxFlat.new()
				sb.set_corner_radius_all(10)
				sb.content_margin_left = 12
				sb.content_margin_right = 12
				sb.bg_color = GREEN if on else Color(0.9, 0.86, 0.76)
				if s in ["hover", "focus"]:
					sb.bg_color = sb.bg_color.lightened(0.1)
					sb.border_color = Color(1, 1, 1, 0.9)
					sb.set_border_width_all(2)
				b.add_theme_stylebox_override(s, sb)
			var fc := Color(1, 1, 1) if on else INK
			for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				b.add_theme_color_override(c, fc)


func _input(event: InputEvent) -> void:
	InputHints.note(event)   # 키 안내를 마지막 입력 장치에 맞춰요
	# PC: F11 또는 Alt+Enter 로 창 ↔ 전체화면 (어디서든)
	if event is InputEventKey and event.pressed and not event.echo and OS.get_name() != "Web" and not DisplayServer.is_touchscreen_available():
		var ke := event as InputEventKey
		if ke.physical_keycode == KEY_F11 or (ke.alt_pressed and ke.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]):
			_set_value("screen", not Settings.fullscreen)
			Settings.save_settings()
			if _settings_root.visible:
				_refresh_settings()
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("ui_cancel"):
		if _settings_root.visible:
			_close_settings()
			get_viewport().set_input_as_handled()
		elif _confirm_root.visible:
			_confirm_root.visible = false
			_first_focus.grab_focus()
			get_viewport().set_input_as_handled()
		elif _pause_root.visible:
			resume_pressed.emit()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause_menu") and _pause_root.visible:
		# 연 버튼(게임패드 Menu · P)으로 닫기도 — 예전엔 다시 눌러도 그대로라 B 나 '계속하기' 로만 닫혔어요 (2026-12-18)
		resume_pressed.emit()
		get_viewport().set_input_as_handled()
