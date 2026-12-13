class_name WildCritter
extends Node3D
## 마을 밖에서 마주치는 생물 장애물 [제안 2026-12-08 — 부드러운 전투].
## - 평소엔 제자리 둘레를 천천히 굴러다니고, 주인공이 가까이(마을 밖) 오면 굴러와 부딪혀요 → 기운 -1.
##   (2026-12-09 사용자 결정: 전투 대신 불편함 — 지금 데이터는 damage 0: 다가와 곁에 머물며 둘레 공기를 다시 탁하게 함,
##    오염은 CritterData 「오염」 값으로 Pollution 이 계산해요)
## - 도구(괭이·삽·곡괭이)를 들고 상호작용하면 쳐서 밀어내고, 정한 횟수만큼 치면 흩어져 재료가 남아요.
## - 걷는 칸(Level.walkable_heights)으로만 움직여서 물·벽·1칸 넘는 턱은 못 넘어요. 마을 안으로는 안 들어가요.
## 종류·수치는 CritterData(data/critters/*.tres), 나타나는 곳·수는 CombatRules (Activities 가 매일 놓아요).

var data: CritterData
var critter_id := ""
var level: Level
var hits_left := 2
var home := Vector3.ZERO
var town := Vector3.ZERO
var town_radius := 13.0

var _body: Node3D
var _mat: StandardMaterial3D
var _wander_goal := Vector3.ZERO
var _wander_t := 0.0
var _push := Vector3.ZERO
var _flash := 0.0
var _t := 0.0
var _hit_cool := 0.0
var _gone := false
var _rng := RandomNumberGenerator.new()

const TOOLS := ["hoe", "shovel", "pickaxe"]


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("wild_critter")
	_rng.seed = hash(critter_id)
	hits_left = data.hits if data else 2
	_build()
	_wander_goal = global_position


func _build() -> void:
	_body = Node3D.new()
	add_child(_body)
	var s := data.size if data else 0.45
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = data.body_color if data else Color(0.78, 0.72, 0.6)
	_mat.roughness = 1.0
	var spot := StandardMaterial3D.new()
	spot.albedo_color = data.spot_color if data else Color(0.6, 0.66, 0.5)
	# 덤불과 포자가 엉긴 뭉치: 큰 공 + 작은 혹 몇 개 (임시 모습)
	_ball(_body, Vector3(0, s * 0.5, 0), s * 0.5, _mat)
	for i in 6:
		var a := TAU * i / 6.0 + 0.9
		var up := 0.62 + 0.18 * (i % 2)
		_ball(_body, Vector3(cos(a) * s * 0.42, s * up, sin(a) * s * 0.42), s * 0.15, spot)
	_ball(_body, Vector3(0, s * 1.0, 0), s * 0.13, spot)
	for side in [-1, 1]:
		var eye := StandardMaterial3D.new()
		eye.albedo_color = Color(0.12, 0.1, 0.09)
		_ball(_body, Vector3(side * s * 0.17, s * 0.62, s * 0.47), s * 0.08, eye)


func _ball(parent: Node3D, pos: Vector3, r: float, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 10
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


func _main() -> Node:
	return get_tree().get_first_node_in_group("main")


func _in_village(p: Vector3) -> bool:
	return Vector2(p.x - town.x, p.z - town.z).length() < town_radius


## 칸으로 움직일 수 있는가 (걷는 칸, 높이 차 0.45 이하, 마을 밖)
func _can_stand(p: Vector3) -> bool:
	if level == null:
		return true
	var k := Vector2i(floori(p.x), floori(p.z))
	if not level.walkable_heights.has(k):
		return false
	if absf(float(level.walkable_heights[k]) - global_position.y) > 0.45:
		return false
	return not _in_village(p) and not _hits_prop(p)


## 큰 바위·나무·집 안으로 들어가지 않게 (2026-12-14: 걷는 칸만 봐서 바위를 뚫고 지나갔음).
## 지금 자리부터 이미 걸려 있으면(놓인 자리가 바위 옆) 빠져나갈 수 있게 막지 않아요.
func _hits_prop(p: Vector3) -> bool:
	if level == null or not level.has_method("blocked_at"):
		return false
	var r := 0.22
	return level.blocked_at(p, r) and not level.blocked_at(global_position, r)


func _process(delta: float) -> void:
	if _gone or get_tree().paused:
		return
	_t += delta
	_hit_cool = maxf(0.0, _hit_cool - delta)
	var spd := data.speed if data else 1.8
	var m := _main()
	var night := false
	if m and m.get("clock"):
		night = m.clock.hour() >= 20 or m.clock.hour() < 5
	if night and data:
		spd *= data.night_speed_multiplier
	var move := Vector3.ZERO
	var pl := _player()
	var chasing := false
	if _push.length() > 0.05:
		move = _push
		_push = _push.lerp(Vector3.ZERO, 1.0 - exp(-6.0 * delta))
	elif pl and m and not bool(m.get("indoors")) and not bool(m.get("_sleeping")):
		var to := pl.global_position - global_position
		var d := Vector2(to.x, to.z).length()
		if d < (data.sight if data else 5.0) and not _in_village(pl.global_position) and absf(to.y) < 1.0:
			chasing = true
			move = Vector3(to.x, 0, to.z).normalized() * spd
			var dmg := data.damage if data else 1
			if d < 0.55:
				if dmg <= 0:
					move = Vector3.ZERO   # 싸우지 않는 뭉치: 곁에 붙어 머물며 공기만 탁하게 해요 (2026-12-09)
				elif _hit_cool <= 0.0:
					_hit_cool = 1.0
					m.call("hurt_player", dmg, global_position)
					_push = -Vector3(to.x, 0, to.z).normalized() * 3.0
	if not chasing and _push.length() <= 0.05:
		_wander_t -= delta
		if _wander_t <= 0.0 or Vector2(_wander_goal.x - global_position.x, _wander_goal.z - global_position.z).length() < 0.2:
			_wander_t = _rng.randf_range(1.5, 4.0)
			_wander_goal = home + Vector3(_rng.randf_range(-2.5, 2.5), 0, _rng.randf_range(-2.5, 2.5))
		var tw := _wander_goal - global_position
		tw.y = 0
		if tw.length() > 0.2:
			move = tw.normalized() * (data.wander_speed if data else 0.7)
	if move.length() > 0.0:
		var nxt := global_position + move * delta
		if _can_stand(nxt):
			global_position = nxt
		elif _can_stand(Vector3(nxt.x, global_position.y, global_position.z)):
			global_position.x = nxt.x
		elif _can_stand(Vector3(global_position.x, global_position.y, nxt.z)):
			global_position.z = nxt.z
		else:
			_wander_t = 0.0
			_push = Vector3.ZERO
		# 가는 쪽을 보고 통통 튀어요
		_body.rotation.y = lerp_angle(_body.rotation.y, atan2(move.x, move.z), 1.0 - exp(-8.0 * delta))
		_body.position.y = absf(sin(_t * (9.0 if chasing else 5.0))) * 0.08
	# 숨 쉬듯 부풀었다 줄었다 + 맞으면 하얗게 번쩍
	var s := 1.0 + sin(_t * 4.0) * 0.04
	_body.scale = Vector3(s, 2.0 - s, s)
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 4.0)
		_mat.emission_enabled = true
		_mat.emission = Color(1, 1, 0.9) * _flash
	else:
		_mat.emission_enabled = false


func _has_tool(state: GameState) -> bool:
	return state.selected_tool() in TOOLS


func interact_label(state: GameState) -> String:
	var nm := (data.display_name if data else "포자뭉치").split(" (")[0]
	if not _has_tool(state):
		return "%s — 괭이·삽·곡괭이를 들고 쫓아내요" % nm
	return "쫓아내기: %s (%d번 더)" % [nm, hits_left]


func can_interact(state: GameState) -> bool:
	return not _gone and _has_tool(state)


func action_minutes(_state = null, _rules = null) -> int:
	return 0


## 도구로 한 번 치기 → 밀려나고, 다 치면 흩어져 재료를 남겨요
func interact(state: GameState) -> String:
	if not can_interact(state):
		return ""
	hits_left -= 1
	_flash = 1.0
	var pl := _player()
	if pl:
		var away := global_position - pl.global_position
		away.y = 0
		_push = away.normalized() * 4.5 if away.length() > 0.01 else Vector3.ZERO
	Sfx.play("soil_land", 1.3)
	Fx.burst(get_parent(), global_position + Vector3(0, 0.3, 0), "dust", 0.8)
	if hits_left > 0:
		return "톡! 포자뭉치가 밀려났어요"
	return _scatter(state)


func _scatter(state: GameState) -> String:
	_gone = true
	remove_from_group("interactable")
	var got := PackedStringArray()
	var drops: Array = data.drops if data else []
	for d in drops:
		if randf() <= float(d[3]):
			var n := randi_range(int(d[1]), int(d[2]))
			if n > 0:
				state.add_item(String(d[0]), n)
				got.append("%s %d" % [state.item_name(String(d[0])), n])
	Fx.burst(get_parent(), global_position + Vector3(0, 0.4, 0), "leaf", 1.3)
	Sfx.play("pickup")
	var tw := create_tween()
	tw.tween_property(_body, "scale", Vector3.ONE * 0.01, 0.25)
	tw.tween_callback(queue_free)
	var act = get_tree().get_first_node_in_group("activities")
	if act:
		act.call("on_critter_gone", critter_id)
	var nm := (data.display_name if data else "포자뭉치").split(" (")[0]
	return ("%s 흩어 버렸어요 — %s" % [Josa.eul(nm), ", ".join(got)]) if not got.is_empty() else "%s 흩어 버렸어요" % Josa.eul(nm)
