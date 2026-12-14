class_name DialogueBox
extends CanvasLayer
## 이야기 글상자 (내레이션). 여러 줄을 한 장씩 보여주고, Space·Enter·클릭·A 로 넘겨요.
## 보여주는 동안 게임 시간이 멈춰요. 글자가 한 자씩 나타나요.

signal finished

var _lines: Array = []
var _i := 0
var _shown := 0.0
var _label: Label
var _more: Label
var _title: Label
var _panel: PanelContainer
var _on_done: Callable


func _ready() -> void:
	add_to_group("dialogue_box")   # 글상자가 열려 있는 동안 알림 시간을 멈추려고 (hud.gd)
	layer = 8
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.06, 0.07, 0.35)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_advance())
	add_child(dim)
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.offset_bottom = -40
	_panel.custom_minimum_size = Vector2(560, 150)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.97, 0.94, 0.86, 0.97)
	sb.border_color = Color(0.72, 0.62, 0.48)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	# 글상자 위를 눌러도 넘어가게 (컨테이너가 클릭·터치를 먹어서 바깥만 눌러야 넘어가던 것)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(v)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 14)
	_title.add_theme_color_override("font_color", Color(0.45, 0.55, 0.47))
	v.add_child(_title)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 19)
	_label.add_theme_color_override("font_color", Color(0.27, 0.24, 0.2))
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size = Vector2(500, 60)
	v.add_child(_label)
	_more = Label.new()
	_more.add_theme_font_size_override("font_size", 13)
	_more.add_theme_color_override("font_color", Color(0.45, 0.41, 0.35))
	_more.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(_more)


var _hint_ver := -1


func is_open() -> bool:
	return visible


func show_lines(lines: Array, title := "", on_done := Callable()) -> void:
	if lines.is_empty():
		if on_done.is_valid():
			on_done.call()
		return
	_lines = lines
	_i = 0
	_shown = 0.0
	_title.text = title
	_title.visible = title != ""
	_on_done = on_done
	# 화면 너비에 맞추기 (폰 세로 화면에서 넘치지 않게)
	var vp := get_viewport().get_visible_rect().size
	var w := minf(620.0, vp.x - 32.0)
	_panel.custom_minimum_size = Vector2(w, 150)
	_label.custom_minimum_size = Vector2(w - 56.0, 60)
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -w * 0.5
	_panel.offset_right = w * 0.5
	_panel.offset_bottom = -40
	_panel.offset_top = -40 - 150
	visible = true
	_set_pause(true)
	_refresh()


func _set_pause(on: bool) -> void:
	var main := get_tree().get_first_node_in_group("main")
	if main:
		main.call("set_pause", "dialogue", on)


func _refresh() -> void:
	_label.text = String(_lines[_i])
	_label.visible_characters = int(_shown)
	_write_more()


## 아래 '다음·닫기' 안내 — 지금 입력 장치의 버튼 이름으로
func _write_more() -> void:
	_hint_ver = InputHints.version
	var touch := DisplayServer.is_touchscreen_available()
	var last := _i >= _lines.size() - 1
	_more.text = ("눌러서 " if touch else ("A — " if InputHints.pad else "Space · 클릭 — ")) + ("닫기" if last else "다음")


func _process(delta: float) -> void:
	if not visible or _i >= _lines.size():
		return
	# 글상자가 열린 채 키보드·마우스 ↔ 게임패드를 바꾸면 안내도 바로 바꿔요 — 예전엔 다음 줄로 넘어갈 때까지
	# 예전 장치 키('Space · 클릭' / 'A')가 남아 있었어요 (2026-12-15)
	if _hint_ver != InputHints.version:
		_write_more()
	var total := String(_lines[_i]).length()
	if _shown < total:
		_shown = minf(total, _shown + delta * 32.0)
		_label.visible_characters = int(_shown)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var go := false
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).physical_keycode
		go = k in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_F, KEY_ESCAPE]
	elif event is InputEventJoypadButton and event.pressed:
		go = (event as InputEventJoypadButton).button_index in [JOY_BUTTON_A, JOY_BUTTON_B]
	if go:
		get_viewport().set_input_as_handled()
		_advance()


func _advance() -> void:
	if not visible or _i >= _lines.size():
		return
	var total := String(_lines[_i]).length()
	if _shown < total:
		_shown = total
		_label.visible_characters = -1
		return
	_i += 1
	Sfx.play("click")
	if _i >= _lines.size():
		visible = false
		_set_pause(false)
		finished.emit()
		if _on_done.is_valid():
			_on_done.call()
		return
	_shown = 0.0
	_refresh()
