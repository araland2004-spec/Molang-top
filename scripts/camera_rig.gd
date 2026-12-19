class_name CameraRig
extends Node3D
## 루마섬처럼 위에서 비스듬히 내려다보며 캐릭터를 부드럽게 따라가는 카메라.
## - 마우스 휠 / 두 손가락 벌리기: 줌
## - Q / E: 45도씩 돌리기

@export var pitch_deg := 52.0
@export var distance := 15.0
@export var min_distance := 8.0
@export var max_distance := 26.0
@export var follow_speed := 6.0
@export var fov := 34.0

var target: Node3D
## 타이틀 화면에서 섬을 천천히 돌며 보여주기
var orbit := false
var yaw := 0.0
var camera: Camera3D

var _target_yaw := 0.0
var _target_distance := 15.0
var _touches := {}       # index -> 위치 (핀치 줌용)
var _pinch_start := 0.0
var _pinch_dist_start := 0.0


func _ready() -> void:
	top_level = true
	camera = Camera3D.new()
	camera.fov = fov
	camera.near = 0.3
	camera.far = 300.0
	add_child(camera)
	camera.make_current()
	# 햇빛에 떠다니는 아주 옅은 알갱이 (서정적인 공기)
	var motes := Fx.make_glimmer(Color(1.0, 0.97, 0.88, 0.5), 36, 1.0)
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(9, 2.5, 7)
	motes.lifetime = 7.0
	# 시작할 때 이미 떠다니던 것처럼 — 예전엔 시작 뒤 7초 동안 아직 안 나온 알갱이들이 한곳에 겹쳐
	# 주인공 머리 위에 검은 동그라미로 보였어요 (구름 그림자가 아니었음, 2026-12-16)
	motes.preprocess = motes.lifetime
	motes.initial_velocity_min = 0.05
	motes.initial_velocity_max = 0.18
	motes.spread = 180.0
	motes.scale_amount_min = 0.03
	motes.scale_amount_max = 0.06
	motes.position = Vector3(0, 1.5, 0)
	motes.local_coords = false
	add_child(motes)
	_target_distance = distance
	if target:
		global_position = target.global_position
	_apply()


## 북쪽이 화면 위로 오는 기본 방향으로 바로 (수첩 지도와 같은 방향). 놀이를 시작할 때 불러요
func reset_yaw() -> void:
	yaw = 0.0
	_target_yaw = 0.0


func zoom_by(amount: float) -> void:
	_target_distance = clampf(_target_distance + amount, min_distance, max_distance)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(-1.5)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(1.5)
	elif event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		zoom_by((1.0 - mg.factor) * 10.0)
	if event.is_action_pressed("cam_left"):
		_target_yaw += PI / 4.0
	elif event.is_action_pressed("cam_right"):
		_target_yaw -= PI / 4.0


## 터치 조이스틱이 안 쓰는 손가락 두 개로 핀치 줌
func handle_pinch(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
		else:
			_touches.erase(st.index)
		if _touches.size() == 2:
			_pinch_dist_start = _touch_span()
			_pinch_start = _target_distance
		return _touches.size() >= 2
	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if _touches.has(sd.index):
			_touches[sd.index] = sd.position
		if _touches.size() == 2 and _pinch_dist_start > 10.0:
			var ratio := _pinch_dist_start / maxf(_touch_span(), 1.0)
			_target_distance = clampf(_pinch_start * ratio, min_distance, max_distance)
			return true
	return false


func _touch_span() -> float:
	var pts: Array = _touches.values()
	if pts.size() < 2:
		return 0.0
	var a: Vector2 = pts[0]
	var b: Vector2 = pts[1]
	return a.distance_to(b)


func _process(delta: float) -> void:
	if target:
		var goal := target.global_position + Vector3(0, 0.6, 0)
		global_position = global_position.lerp(goal, 1.0 - exp(-follow_speed * delta))
	if orbit:
		_target_yaw += delta * 0.08
	elif InputMap.has_action("zoom_in"):
		var z := Input.get_axis("zoom_in", "zoom_out")   # 게임패드 오른쪽 스틱
		if absf(z) > 0.05:
			zoom_by(z * delta * 12.0)
	# 각도를 이어서 세니 그냥 lerp — 예전엔 lerp_angle 이라 Q/E(LB/RB)를 빨리 다섯 번 누르면 가까운 쪽인 반대로 돌았어요 (2026-12-20)
	yaw = lerpf(yaw, _target_yaw, 1.0 - exp(-8.0 * delta))
	distance = lerpf(distance, _target_distance, 1.0 - exp(-8.0 * delta))
	_apply()


func _apply() -> void:
	# 폰 세로 화면이면 좌우가 너무 좁아지지 않게 가로 기준 화각으로 바꿔요
	var vp := get_viewport().get_visible_rect().size
	if vp.y > vp.x:
		camera.keep_aspect = Camera3D.KEEP_WIDTH
		camera.fov = fov * 1.1
	else:
		camera.keep_aspect = Camera3D.KEEP_HEIGHT
		camera.fov = fov
	rotation = Vector3(0, yaw, 0)
	var p := deg_to_rad(pitch_deg)
	camera.position = Vector3(0, sin(p) * distance, cos(p) * distance)
	camera.rotation = Vector3(-p, 0, 0)
