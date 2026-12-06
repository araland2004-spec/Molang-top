extends Node3D
## 따라다니는 공생 생명체 (임시 더미 모습). 마법 대신 식물과 동물의 특징을 표현.
## 색·움직임 값은 CreatureData(data/creatures/*.tres)에서 와요.
##
## 동행 움직임 [제안] (2026-12-07):
## - 플레이어가 **지나온 길(발자국)** 을 그대로 따라와서 나무·벽 모서리를 가로지르지 않아요.
## - 플레이어가 잠깐 멈추면 근처를 콩콩 돌아다니고, 서면 플레이어 쪽을 봐요.
## - 바닥 높이(언덕·계단·집 안)를 따라가고, 물 위·벽 너머로는 가지 않아요.
## - 너무 멀어지면(문·잠) 플레이어 뒤로 순간 이동.
var data: CreatureData
var target: Node3D
var body: Node3D
var elapsed := 0.0

const TRAIL_STEP := 0.25        # 발자국 간격 (m)
const TRAIL_MAX := 80
const FLOOR_MASK := 4           # level.gd floor_body / 집 안 바닥
const BLOCK_MASK := 1 | 2       # 나무·바위 + 물가·빈 칸 벽

var _trail: Array[Vector3] = []   # 오래된 것이 앞
var _still_t := 0.0
var _wander_goal := Vector3.ZERO
var _has_wander := false
var _wander_wait := 0.0
var _moving := false
var _heading := 0.0
var _hop_t := 0.0
var _rng := RandomNumberGenerator.new()


func setup(player: Node3D) -> void:
	target = player


func _p(name: String, fallback: float) -> float:
	return float(data.get(name)) if data and data.get(name) != null else fallback


func _ready() -> void:
	_rng.randomize()
	body = Node3D.new()
	add_child(body)
	var body_c := data.body_color if data else Color(0.45, 0.78, 0.70)
	var sprout_c := data.sprout_color if data else Color(0.79, 0.90, 0.68)
	var foot_c := data.foot_color if data else Color(0.61, 0.85, 0.76)
	_part(Vector3(0, 0.22, 0), Vector3(0.26, 0.22, 0.24), body_c)
	_part(Vector3(0, 0.40, 0), Vector3(0.11, 0.16, 0.08), sprout_c)
	for side in [-1, 1]:
		_part(Vector3(side * 0.09, 0.25, 0.19), Vector3(0.035, 0.045, 0.025), Color(0.12, 0.20, 0.20))
		_part(Vector3(side * 0.16, 0.07, 0), Vector3(0.09, 0.06, 0.10), foot_c)


func _part(at: Vector3, size: Vector3, tint: Color) -> void:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.6
	mi.material_override = mat
	mi.position = at
	mi.scale = size
	body.add_child(mi)


## 지금 따라가는 중인지(테스트·디버그용)
func is_moving() -> bool:
	return _moving


func _physics_process(delta: float) -> void:
	if not is_instance_valid(target):
		return
	visible = target.visible
	var tpos := target.global_position
	var follow := _p("follow_distance", 1.3)

	# 너무 멀면 플레이어 뒤로
	if global_position.distance_to(tpos) > _p("teleport_distance", 9.0):
		_snap_behind(tpos, follow)
		return

	# 발자국 기록
	if _trail.is_empty() or _trail[_trail.size() - 1].distance_to(tpos) >= TRAIL_STEP:
		_trail.append(tpos)
		if _trail.size() > TRAIL_MAX:
			_trail.pop_front()

	var tv: Vector3 = target.get("velocity") if target.get("velocity") != null else Vector3.ZERO
	if Vector2(tv.x, tv.z).length() > 0.3:
		_still_t = 0.0
		_has_wander = false
	else:
		_still_t += delta

	var goal := global_position
	var go := false
	# 1) 지나온 길 따라가기: 남은 길이 follow_distance 보다 길 때만 다음 발자국으로
	while _trail.size() > 1 and _path_len_from(0) > follow and global_position.distance_to(_trail[0]) < 0.12:
		_trail.pop_front()
	# 플레이어가 되돌아와 옆을 지나가면 지난 길을 끝까지 돌지 않고 가까운 발자국으로 건너뛰어요
	for k in range(_trail.size() - 1, 0, -1):
		if global_position.distance_to(_trail[k]) < 0.7 and not _blocked(global_position, _trail[k]):
			for _j in k:
				_trail.pop_front()
			break
	var near_player := global_position.distance_to(tpos) < follow * 0.9 and not _blocked(global_position, tpos)
	if _trail.size() > 1 and _path_len_from(0) > follow and not near_player:
		goal = _trail[0]
		go = true
	elif _still_t > _p("idle_delay", 2.5):
		# 2) 멈춰 있으면 근처 돌아다니기
		if not _has_wander:
			_wander_wait -= delta
			if _wander_wait <= 0.0:
				_pick_wander(tpos)
				_wander_wait = _rng.randf_range(1.5, 3.5)
		if _has_wander:
			goal = _wander_goal
			go = global_position.distance_to(goal) > 0.1
			if not go:
				_has_wander = false
				# 돌아다니고 나면 발자국은 플레이어 자리부터 다시
				_trail = [tpos]

	_moving = go
	var flat_to := Vector3(goal.x - global_position.x, 0, goal.z - global_position.z)
	if go and flat_to.length() > 0.001:
		var dist_player := global_position.distance_to(tpos)
		var speed := _p("move_speed", 4.2) * (1.0 if _has_wander else clampf(dist_player / maxf(follow, 0.1) * 0.8, 0.8, 2.0))
		if _has_wander:
			speed *= 0.45
		var step := minf(speed * delta, flat_to.length())
		var nxt := global_position + flat_to.normalized() * step
		if _has_wander and _blocked(global_position, nxt):
			_has_wander = false
		else:
			global_position.x = nxt.x
			global_position.z = nxt.z
			_heading = atan2(flat_to.x, flat_to.z)
		# 높이: 따라가는 중이면 발자국 높이 쪽으로
		global_position.y = lerpf(global_position.y, goal.y, 1.0 - exp(-12.0 * delta))
	else:
		# 서 있으면 플레이어 쪽을 봐요
		var to_p := tpos - global_position
		if Vector2(to_p.x, to_p.z).length() > 0.3:
			_heading = atan2(to_p.x, to_p.z)
	# 바닥에 붙이기
	var fy = _floor_y(global_position)
	if fy != null:
		global_position.y = lerpf(global_position.y, fy, 1.0 - exp(-15.0 * delta))
	rotation.y = lerp_angle(rotation.y, _heading, 1.0 - exp(-10.0 * delta))


func _process(delta: float) -> void:
	if body == null:
		return
	elapsed += delta
	if _moving:
		_hop_t += delta * 9.0
		var h := absf(sin(_hop_t))
		body.position.y = 0.02 + h * _p("hop_height", 0.09)
		var squash := 1.0 - (1.0 - h) * 0.12   # 땅에 닿을 때 살짝 납작
		body.scale = Vector3(1.0 / sqrt(squash), squash, 1.0 / sqrt(squash))
	else:
		_hop_t = 0.0
		body.position.y = 0.03 + sin(elapsed * 3.0) * 0.02
		body.scale = body.scale.lerp(Vector3.ONE, 1.0 - exp(-10.0 * delta))


## i 번째 발자국부터 플레이어까지의 길이
func _path_len_from(i: int) -> float:
	var total := 0.0
	for k in range(i, _trail.size() - 1):
		total += _trail[k].distance_to(_trail[k + 1])
	return total


func _snap_behind(tpos: Vector3, follow: float) -> void:
	var fwd := Vector3(0, 0, 1)
	if target.has_method("facing"):
		var f: Vector2 = target.call("facing")
		fwd = Vector3(f.x, 0, f.y)
	var spot := tpos - fwd * follow * 0.7
	if _blocked(tpos, spot) or _floor_y(spot) == null:
		spot = tpos
	global_position = spot
	_trail = [tpos]
	_has_wander = false
	_still_t = 0.0


func _pick_wander(tpos: Vector3) -> void:
	var r := _p("wander_radius", 1.6)
	for _i in 6:
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(0.6, r)
		var p := tpos + Vector3(cos(a) * d, 0, sin(a) * d)
		var fy = _floor_y(p)
		if fy == null or absf(float(fy) - tpos.y) > 0.4:
			continue   # 물 위·낭떠러지·계단 위아래는 피함
		p.y = fy
		if _blocked(tpos, p) or _blocked(global_position, p):
			continue
		_wander_goal = p
		_has_wander = true
		return


## 바닥 높이 (없으면 null — 물·빈 칸)
func _floor_y(p: Vector3):
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space == null:
		return null
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p + Vector3(0, -2.5, 0), FLOOR_MASK)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return null
	return hit.position.y


## a → b 사이에 나무·바위·물가 벽이 있는지 (무릎 높이)
func _blocked(a: Vector3, b: Vector3) -> bool:
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space == null:
		return false
	var up := Vector3(0, 0.3, 0)
	var q := PhysicsRayQueryParameters3D.create(a + up, b + up, BLOCK_MASK)
	return not space.intersect_ray(q).is_empty()
