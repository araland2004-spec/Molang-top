class_name Hud
extends CanvasLayer
## 화면 UI: 종자 인벤토리 줄, 상호작용 안내 + 버튼(폰), 알림, 조작 안내, 터치 조이스틱.

signal interact_pressed

var _main: Node3D
var _state: GameState
var _player: Player
var _rig: CameraRig
var _inv: HBoxContainer
var _prompt_panel: PanelContainer
var _prompt: Label
var _button: Button
var _toast: Label
var _toast_t := 0.0
var _marker: Label
var _marker_pos := Vector3.ZERO
var _marker_on := false
var _touch := false


func setup(main: Node3D, state: GameState, player: Player, rig: CameraRig) -> void:
	_main = main
	add_to_group("hud")
	_state = state
	_player = player
	_rig = rig
	_touch = DisplayServer.is_touchscreen_available()
	# 폰에서는 글자·버튼이 너무 작아서 UI 전체를 키워요 (3D 화면은 그대로)
	if _touch:
		get_window().content_scale_factor = 1.6

	var joystick := TouchJoystick.new()
	joystick.player = player
	joystick.camera_rig = rig
	add_child(joystick)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# 위: 종자 인벤토리
	_inv = HBoxContainer.new()
	_inv.position = Vector2(12, 10)
	_inv.add_theme_constant_override("separation", 8)
	root.add_child(_inv)

	# 아래 가운데: 상호작용 안내
	_prompt_panel = PanelContainer.new()
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt_panel.offset_bottom = -24
	_prompt_panel.add_theme_stylebox_override("panel", _box(Color(0.1, 0.12, 0.12, 0.62), 14))
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.visible = false
	root.add_child(_prompt_panel)
	_prompt = Label.new()
	_prompt.add_theme_font_size_override("font_size", 20)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_panel.add_child(_prompt)

	# 오른쪽 아래: 상호작용 버튼 (폰에서 누르는 용, PC 에서도 클릭 가능)
	_button = Button.new()
	_button.text = "●"
	_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_button.custom_minimum_size = Vector2(96, 96)
	_button.offset_right = -24
	_button.offset_bottom = -28
	_button.add_theme_font_size_override("font_size", 22)
	_button.add_theme_stylebox_override("normal", _box(Color(1, 0.97, 0.88, 0.85), 48))
	_button.add_theme_stylebox_override("hover", _box(Color(1, 1, 0.94, 0.95), 48))
	_button.add_theme_stylebox_override("pressed", _box(Color(0.95, 0.88, 0.7, 0.95), 48))
	_button.add_theme_stylebox_override("disabled", _box(Color(1, 1, 1, 0.25), 48))
	_button.add_theme_color_override("font_color", Color(0.25, 0.3, 0.28))
	_button.focus_mode = Control.FOCUS_NONE
	_button.visible = false
	_button.pressed.connect(func(): interact_pressed.emit())
	root.add_child(_button)

	# 알림
	_toast = Label.new()
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = 70
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 20)
	_toast.add_theme_color_override("font_color", Color(1, 1, 1))
	_toast.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	_toast.add_theme_constant_override("shadow_offset_x", 1)
	_toast.add_theme_constant_override("shadow_offset_y", 2)
	_toast.modulate.a = 0.0
	root.add_child(_toast)

	# 대상 위 표시
	_marker = Label.new()
	_marker.text = "▼"
	_marker.add_theme_font_size_override("font_size", 22)
	_marker.add_theme_color_override("font_color", Color(1, 0.95, 0.7))
	_marker.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	_marker.add_theme_constant_override("shadow_offset_y", 1)
	_marker.visible = false
	root.add_child(_marker)

	# 조작 안내
	var help := Label.new()
	help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	help.offset_left = 12
	help.offset_bottom = -10
	help.add_theme_font_size_override("font_size", 13)
	help.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	help.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.4))
	help.add_theme_constant_override("shadow_offset_y", 1)
	if _touch:
		help.text = "왼쪽을 끌어 이동 · 두 손가락으로 줌 · 위의 종자/흙을 눌러 고르기"
	else:
		help.text = "이동 WASD · 달리기 Shift · 상호작용 Space · 종자/흙 고르기 Tab·숫자 · 회전 Q/E · 줌 휠"
	root.add_child(help)


func _box(c: Color, radius: int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.set_corner_radius_all(radius)
	b.content_margin_left = 16
	b.content_margin_right = 16
	b.content_margin_top = 8
	b.content_margin_bottom = 8
	return b


func refresh_inventory() -> void:
	for c in _inv.get_children():
		c.queue_free()
	# 물뿌리개
	var can := PanelContainer.new()
	can.add_theme_stylebox_override("panel", _box(Color(0.12, 0.3, 0.38, 0.75) if _state.water > 0 else Color(0.45, 0.2, 0.15, 0.8), 12))
	var cl := Label.new()
	cl.text = "물 %d/%d" % [_state.water, _state.rules.watering_can_capacity]
	cl.add_theme_font_size_override("font_size", 15)
	cl.add_theme_color_override("font_color", Color(0.9, 0.97, 1.0))
	can.add_child(cl)
	_inv.add_child(can)
	var keys := _state.owned_keys()
	if keys.is_empty():
		var empty := Label.new()
		empty.text = "  종자·흙 없음"
		empty.add_theme_font_size_override("font_size", 15)
		empty.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
		empty.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.4))
		empty.add_theme_constant_override("shadow_offset_y", 1)
		_inv.add_child(empty)
	for i in keys.size():
		var key: StringName = keys[i]
		var is_soil := String(key).begins_with(GameState.SOIL_PREFIX)
		var nm := ""
		var tint := Color.WHITE
		if is_soil:
			var sd := _state.get_soil(StringName(String(key).trim_prefix(GameState.SOIL_PREFIX)))
			nm = ("흙: " + sd.display_name.split(" (")[0]) if sd else String(key)
			tint = sd.tint if sd else tint
		else:
			var d := _state.get_def(key)
			nm = d.display_name.split(" (")[0] if d else String(key)
			tint = d.tint if d else tint
		var chip := Button.new()
		chip.focus_mode = Control.FOCUS_NONE
		chip.text = "%s ×%d" % [nm, _state.count_of(key)]
		if not _touch and i < 9:
			chip.text = "%d  %s" % [i + 1, chip.text]
		var sel := key == _state.selected
		var light := tint.get_luminance() > 0.45
		var fc := Color(0.18, 0.2, 0.2) if light else Color(1, 1, 1)
		chip.add_theme_stylebox_override("normal", _chip(tint, sel, is_soil))
		chip.add_theme_stylebox_override("hover", _chip(tint, true, is_soil))
		chip.add_theme_stylebox_override("pressed", _chip(tint, true, is_soil))
		chip.add_theme_color_override("font_color", fc)
		chip.add_theme_color_override("font_hover_color", fc)
		chip.add_theme_color_override("font_pressed_color", fc)
		chip.add_theme_font_size_override("font_size", 15)
		chip.pressed.connect(func(): _state.select(key))
		_inv.add_child(chip)
	# 꽃 수확 수
	var total := 0
	for k in _state.flowers:
		total += int(_state.flowers[k])
	if total > 0:
		var fl := Label.new()
		fl.text = "  꽃 %d" % total
		fl.add_theme_font_size_override("font_size", 15)
		fl.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
		fl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.4))
		fl.add_theme_constant_override("shadow_offset_y", 1)
		_inv.add_child(fl)


func _chip(tint: Color, selected: bool, square := false) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = Color(tint.r, tint.g, tint.b, 0.92 if selected else 0.55)
	b.set_corner_radius_all(4 if square else 12)
	b.content_margin_left = 12
	b.content_margin_right = 12
	b.content_margin_top = 6
	b.content_margin_bottom = 6
	if selected:
		b.border_color = Color(1, 1, 1, 0.95)
		b.set_border_width_all(3)
	return b


func set_prompt(text: String, enabled: bool) -> void:
	var on := text != ""
	_prompt_panel.visible = on
	_marker_on = on
	_button.visible = on and _touch
	_button.disabled = not enabled
	if on:
		var key := "" if _touch else ("[Space] " if enabled else "")
		_prompt.text = key + text
		_prompt.add_theme_color_override("font_color", Color(1, 1, 1) if enabled else Color(1, 1, 1, 0.65))


func set_marker(world_pos: Vector3) -> void:
	_marker_pos = world_pos


func toast(text: String) -> void:
	_toast.text = text
	_toast_t = 3.0


func _process(delta: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= delta
		_toast.modulate.a = clampf(_toast_t / 0.5, 0.0, 1.0)
	var cam := get_viewport().get_camera_3d()
	if _marker_on and cam:
		var p := _marker_pos + Vector3(0, 1.1 + sin(Time.get_ticks_msec() / 250.0) * 0.08, 0)
		if cam.is_position_behind(p):
			_marker.visible = false
		else:
			var sp := cam.unproject_position(p)
			_marker.visible = true
			_marker.position = sp - _marker.size * 0.5
	else:
		_marker.visible = false
