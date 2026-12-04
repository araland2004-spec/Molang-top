class_name TouchJoystick
extends Control
## 폰용 가상 조이스틱: 화면 왼쪽 아래 아무 데나 누르면 그 자리에 조이스틱이 생겨요.
## 다른 손가락 두 개는 카메라 핀치 줌으로 넘겨요.

signal changed(value: Vector2)

const RADIUS := 70.0

var player: Player
var camera_rig: CameraRig

var _finger := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO
var _value := Vector2.ZERO


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and _finger == -1 and _in_stick_zone(st.position):
			_finger = st.index
			_origin = st.position
			_knob = st.position
			_set_value(Vector2.ZERO)
			get_viewport().set_input_as_handled()
			return
		if not st.pressed and st.index == _finger:
			_finger = -1
			_set_value(Vector2.ZERO)
			get_viewport().set_input_as_handled()
			return
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _finger:
			var off := (sd.position - _origin).limit_length(RADIUS)
			_knob = _origin + off
			_set_value(off / RADIUS)
			get_viewport().set_input_as_handled()
			return
	if camera_rig and (event is InputEventScreenTouch or event is InputEventScreenDrag):
		var idx: int = event.get("index")
		if idx != _finger and camera_rig.handle_pinch(event):
			get_viewport().set_input_as_handled()


func _in_stick_zone(pos: Vector2) -> bool:
	var size_v := get_viewport_rect().size
	return pos.x < size_v.x * 0.55 and pos.y > size_v.y * 0.3


func _set_value(v: Vector2) -> void:
	_value = v
	if player:
		player.touch_input = v
	changed.emit(v)
	queue_redraw()


func _draw() -> void:
	if _finger == -1:
		return
	draw_circle(_origin, RADIUS, Color(1, 1, 1, 0.18))
	draw_arc(_origin, RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.5), 3.0, true)
	draw_circle(_knob, 30.0, Color(1, 1, 1, 0.6))
