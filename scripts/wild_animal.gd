class_name WildAnimal
extends Node3D
## 마을 둘레를 천천히 돌아다니는 동물 [제안 2026-12-09 — 사용자 요청].
## 마을 사람처럼 둘레의 오염된 공기·물을 저절로 맑게 해요(계산은 Pollution 이 해요). 싸우지 않고,
## 주인공이 가까이 오면 살짝 비켜요. 걷는 칸(Level.walkable_heights)으로만, 1칸 넘는 턱은 못 넘어요.
## 종류·수치는 AnimalData(data/animals/*.tres), 수와 자리는 PollutionRules 「동물」. 모습은 임시(네 발 짐승, 날개 없음).

var data: AnimalData
var level: Level
var pollution: Pollution
var home := Vector3.ZERO
var seed_value := 0

var _body: Node3D
var _legs: Array[Node3D] = []
var _goal := Vector3.ZERO
var _goal_t := 0.0
var _idle_t := 0.0
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("wild_animal")
	_rng.seed = seed_value
	_t = _rng.randf() * 10.0
	_build()
	_goal = global_position


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	return m


func _part(parent: Node3D, mesh: Mesh, m: Material, pos: Vector3, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.scale = scl
	parent.add_child(mi)
	return mi


func _sphere(r: float) -> SphereMesh:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	return sm


## 임시 모습: 둥근 몸 + 머리 + 짧은 네 다리 + 귀 + 꼬리 (털 많은 작은 초식 짐승 느낌)
func _build() -> void:
	var s := data.size if data else 0.5
	var body_m := _mat(data.body_color if data else Color(0.86, 0.82, 0.74))
	var acc_m := _mat(data.accent_color if data else Color(0.62, 0.7, 0.62))
	var eye_m := _mat(Color(0.12, 0.1, 0.09))
	_body = Node3D.new()
	add_child(_body)
	_part(_body, _sphere(s * 0.5), body_m, Vector3(0, s * 0.62, 0), Vector3(0.85, 0.72, 1.15))
	var head := _part(_body, _sphere(s * 0.3), body_m, Vector3(0, s * 0.92, s * 0.5))
	_part(head, _sphere(s * 0.12), acc_m, Vector3(0, -s * 0.06, s * 0.24))   # 코끝
	for side in [-1, 1]:
		_part(head, _sphere(s * 0.05), eye_m, Vector3(side * s * 0.13, s * 0.06, s * 0.23))
		var ear := CapsuleMesh.new()
		ear.radius = s * 0.07
		ear.height = s * 0.3
		var e := _part(head, ear, acc_m, Vector3(side * s * 0.16, s * 0.26, -s * 0.04))
		e.rotation.z = -side * 0.5
	_part(_body, _sphere(s * 0.13), acc_m, Vector3(0, s * 0.72, -s * 0.6))   # 꼬리
	var leg := CylinderMesh.new()
	leg.top_radius = s * 0.08
	leg.bottom_radius = s * 0.07
	leg.height = s * 0.36
	for p in [Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1)]:
		var pivot := Node3D.new()
		pivot.position = Vector3(p.x * s * 0.24, s * 0.36, p.y * s * 0.3)
		_body.add_child(pivot)
		_part(pivot, leg, body_m, Vector3(0, -s * 0.18, 0))
		_legs.append(pivot)


func _can_stand(p: Vector3) -> bool:
	if level == null:
		return true
	var k := Vector2i(floori(p.x), floori(p.z))
	if not level.walkable_heights.has(k):
		return false
	if pollution and pollution.is_blocked(p):
		return false   # 짙은 탁기 안으로는 안 들어가요
	if absf(float(level.walkable_heights[k]) - global_position.y) > 0.45:
		return false
	return not _hits_prop(p)


## 다음에 갈 곳: 처음 자리 둘레 몇 군데 중에서, 정도에 따라 오염된 쪽을 골라요
func _pick_goal() -> void:
	var r := data.wander_radius if data else 5.0
	var best := home
	var best_v := -1.0
	var seek := _rng.randf() < (data.seek_polluted if data else 0.5)
	for i in 6:
		var c := home + Vector3(_rng.randf_range(-r, r), 0, _rng.randf_range(-r, r))
		if not level or not level.walkable_heights.has(Vector2i(floori(c.x), floori(c.z))):
			continue
		var v := pollution.value_at(c) if (seek and pollution) else _rng.randf()
		if v > best_v:
			best_v = v
			best = c
	_goal = best
	_goal_t = _rng.randf_range(4.0, 9.0)


## 큰 바위·나무·집 안으로 들어가지 않게 (2026-12-14: 걷는 칸만 봐서 바위를 뚫고 지나갔음).
## 지금 자리부터 이미 걸려 있으면(놓인 자리가 바위 옆) 빠져나갈 수 있게 막지 않아요.
func _hits_prop(p: Vector3) -> bool:
	if level == null or not level.has_method("blocked_at"):
		return false
	var r := 0.22
	return level.blocked_at(p, r) and not level.blocked_at(global_position, r)


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_t += delta
	var move := Vector3.ZERO
	var spd := data.wander_speed if data else 0.8
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	var shy := data.shy_distance if data else 1.6
	if pl and pl.visible:
		var away := global_position - pl.global_position
		away.y = 0
		if away.length() < shy and absf(pl.global_position.y - global_position.y) < 1.0:
			move = (away.normalized() if away.length() > 0.01 else Vector3.RIGHT) * spd * 1.8
			_idle_t = 0.0
	if move == Vector3.ZERO:
		if _idle_t > 0.0:
			_idle_t -= delta
		else:
			_goal_t -= delta
			var to := _goal - global_position
			to.y = 0
			if _goal_t <= 0.0:
				_pick_goal()
			elif to.length() < 0.25:
				_idle_t = _rng.randf_range(2.0, 6.0)   # 멈춰서 둘레를 맑게 하는 동안
				_pick_goal()
			else:
				move = to.normalized() * spd
	var walking := false
	if move.length() > 0.0:
		var nxt := global_position + move * delta
		if _can_stand(nxt):
			global_position = nxt
			walking = true
		elif _can_stand(Vector3(nxt.x, global_position.y, global_position.z)):
			global_position.x = nxt.x
			walking = true
		elif _can_stand(Vector3(global_position.x, global_position.y, nxt.z)):
			global_position.z = nxt.z
			walking = true
		else:
			_goal_t = 0.0
		if walking:
			global_position.y = float(level.walkable_heights.get(Vector2i(floori(global_position.x), floori(global_position.z)), global_position.y)) if level else global_position.y
			_body.rotation.y = lerp_angle(_body.rotation.y, atan2(move.x, move.z), 1.0 - exp(-6.0 * delta))
	# 걸으면 다리를 앞뒤로, 서 있으면 숨 쉬듯
	for i in _legs.size():
		var ph := _t * 9.0 + (PI if i in [1, 2] else 0.0)
		_legs[i].rotation.x = sin(ph) * 0.5 if walking else lerpf(_legs[i].rotation.x, 0.0, 0.2)
	_body.position.y = absf(sin(_t * 9.0)) * 0.03 if walking else 0.0
	var b := 1.0 + sin(_t * 2.2) * 0.02
	_body.scale = Vector3(1.0, b, 1.0)
