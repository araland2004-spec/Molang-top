class_name Player
extends CharacterBody3D
## 루마섬 느낌의 더미 캐릭터 (큰 머리 · 짧은 팔다리 · 배낭 · 머리 위 새싹).
## 모델은 코드로 만든 기본 도형이라, 나중에 진짜 모델로 바꾸면 돼요.

@export var walk_speed := 4.2
@export var run_speed := 7.0
@export var accel := 12.0
@export var turn_speed := 12.0

var camera_rig: CameraRig
var touch_input := Vector2.ZERO   # 터치 조이스틱 값 (-1..1)

var _model: Node3D
var _body: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _sprout: Node3D
var _ghost: MeshInstance3D       # 나무 뒤에 가려지면 보이는 실루엣
var _phase := 0.0
var _t := 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)


func _ready() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.3
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.65
	add_child(col)
	floor_snap_length = 0.3
	collision_layer = 8
	collision_mask = 1 | 2 | 4   # 나무·바위 + 물가 벽 + 바닥
	_build_model()
	_build_ghost()


func get_move_input() -> Vector2:
	var v := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if touch_input.length() > v.length():
		v = touch_input
	return v.limit_length(1.0)


func _physics_process(delta: float) -> void:
	var input := get_move_input()
	var yaw := camera_rig.yaw if camera_rig else 0.0
	var dir := Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, yaw)
	var running := Input.is_action_pressed("sprint") or touch_input.length() > 0.95
	var speed := run_speed if running else walk_speed
	var target_vel := dir * speed
	var hv := Vector3(velocity.x, 0.0, velocity.z).lerp(target_vel, 1.0 - exp(-accel * delta))
	velocity.x = hv.x
	velocity.z = hv.z
	if not is_on_floor():
		velocity.y -= _gravity * delta
	move_and_slide()
	if dir.length() > 0.05:
		var target_rot := atan2(-dir.x, -dir.z)
		_model.rotation.y = lerp_angle(_model.rotation.y, target_rot, 1.0 - exp(-turn_speed * delta))


func _process(delta: float) -> void:
	_t += delta
	var hspeed := Vector2(velocity.x, velocity.z).length()
	var amt := clampf(hspeed / walk_speed, 0.0, 1.4)
	_phase += delta * (3.0 + hspeed * 2.2)
	var swing := sin(_phase) * 0.75 * minf(amt, 1.0)
	_leg_l.rotation.x = swing
	_leg_r.rotation.x = -swing
	_arm_l.rotation.x = -swing * 0.9
	_arm_r.rotation.x = swing * 0.9
	var bob := absf(sin(_phase)) * 0.07 * minf(amt, 1.0)
	var idle := 1.0 - minf(amt * 2.0, 1.0)
	var breathe := sin(_t * 2.4) * 0.02 * idle
	_body.position.y = bob
	_body.scale = Vector3(1.0 - breathe * 0.5, 1.0 + breathe, 1.0 - breathe * 0.5)
	_body.rotation.x = -0.12 * minf(amt, 1.2)
	_sprout.rotation.z = sin(_t * 3.0 + _phase) * 0.15 + swing * 0.2
	_update_ghost()


## 카메라와 캐릭터 사이에 나무·바위가 있으면 실루엣을 보여줘요 (루마섬처럼 가려도 위치가 보이게)
func _update_ghost() -> void:
	if camera_rig == null or camera_rig.camera == null:
		return
	var from := camera_rig.camera.global_position
	var to := global_position + Vector3(0, 0.8, 0)
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	_ghost.visible = not hit.is_empty()
	_ghost.rotation.y = _model.rotation.y


func _build_ghost() -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	m.albedo_color = Color(1.0, 0.95, 0.75, 0.45)
	m.render_priority = 1
	_ghost = MeshInstance3D.new()
	_ghost.name = "Ghost"
	var cap := _capsule(0.26, 0.9)
	_ghost.mesh = cap
	_ghost.material_override = m
	_ghost.position.y = 0.55
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var head := MeshInstance3D.new()
	head.mesh = _sphere(0.34)
	head.material_override = m
	head.position.y = 0.55
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.add_child(head)
	_ghost.visible = false
	add_child(_ghost)


# ---------------- 더미 모델 ----------------

func _build_model() -> void:
	var skin := _mat(Color(1.0, 0.86, 0.76))
	var shirt := _mat(Color(0.36, 0.72, 0.66))
	var pants := _mat(Color(0.96, 0.9, 0.76))
	var hair := _mat(Color(0.48, 0.3, 0.2))
	var shoe := _mat(Color(0.38, 0.25, 0.2))
	var dark := _mat(Color(0.12, 0.1, 0.12))
	var cheek := _mat(Color(1.0, 0.6, 0.62))
	var leaf := _mat(Color(0.45, 0.8, 0.35))
	var bag := _mat(Color(0.78, 0.52, 0.3))

	_model = Node3D.new()
	_model.name = "Model"
	add_child(_model)
	_body = Node3D.new()
	_model.add_child(_body)

	# 다리
	_leg_l = _pivot(_body, Vector3(-0.11, 0.3, 0))
	_leg_r = _pivot(_body, Vector3(0.11, 0.3, 0))
	for leg in [_leg_l, _leg_r]:
		_part(leg, _capsule(0.075, 0.28), pants, Vector3(0, -0.1, 0))
		_part(leg, _sphere(0.095), shoe, Vector3(0, -0.24, -0.03), Vector3(1.0, 0.7, 1.3))

	# 몸통 · 바지
	_part(_body, _sphere(0.26), pants, Vector3(0, 0.36, 0), Vector3(1.0, 0.6, 0.95))
	_part(_body, _capsule(0.24, 0.6), shirt, Vector3(0, 0.56, 0))

	# 팔
	_arm_l = _pivot(_body, Vector3(-0.28, 0.76, 0))
	_arm_r = _pivot(_body, Vector3(0.28, 0.76, 0))
	_arm_l.rotation.z = -0.15
	_arm_r.rotation.z = 0.15
	for arm in [_arm_l, _arm_r]:
		_part(arm, _capsule(0.07, 0.3), shirt, Vector3(0, -0.12, 0))
		_part(arm, _sphere(0.075), skin, Vector3(0, -0.29, 0))

	# 배낭
	_part(_body, _box(Vector3(0.36, 0.38, 0.18)), bag, Vector3(0, 0.62, 0.25))
	_part(_body, _box(Vector3(0.38, 0.1, 0.2)), shoe, Vector3(0, 0.79, 0.25))

	# 머리
	var head := _pivot(_body, Vector3(0, 1.08, 0))
	_part(head, _sphere(0.34), skin, Vector3.ZERO)
	_part(head, _sphere(0.36), hair, Vector3(0, 0.12, 0.04), Vector3(1.0, 0.72, 1.0))
	_part(head, _sphere(0.05), dark, Vector3(-0.12, -0.04, -0.31), Vector3(0.8, 1.25, 0.5))
	_part(head, _sphere(0.05), dark, Vector3(0.12, -0.04, -0.31), Vector3(0.8, 1.25, 0.5))
	_part(head, _sphere(0.05), cheek, Vector3(-0.2, -0.12, -0.26), Vector3(1.2, 0.6, 0.4))
	_part(head, _sphere(0.05), cheek, Vector3(0.2, -0.12, -0.26), Vector3(1.2, 0.6, 0.4))

	# 머리 위 새싹 (꽃 게임 표시)
	_sprout = _pivot(head, Vector3(0, 0.36, 0.02))
	_part(_sprout, _capsule(0.022, 0.16), leaf, Vector3(0, 0.06, 0))
	var leaf_l := _part(_sprout, _sphere(0.08), leaf, Vector3(-0.07, 0.14, 0), Vector3(1.5, 0.3, 0.8))
	leaf_l.rotation.z = 0.4
	var leaf_r := _part(_sprout, _sphere(0.08), leaf, Vector3(0.07, 0.15, 0), Vector3(1.5, 0.3, 0.8))
	leaf_r.rotation.z = -0.4


func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	parent.add_child(mi)
	return mi


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	return m


func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 20
	s.rings = 10
	return s


func _capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = maxf(h, r * 2.0)
	c.radial_segments = 16
	c.rings = 4
	return c


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b
