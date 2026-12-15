class_name Npc
extends Node3D
## 마을 사람 (임시 모습: 둥근 몸 + 머리 + 모자). 말 걸면 main 이 대화·퀘스트를 처리해요.
## 대사는 data/npcs.json (npc_id 로 찾아요).

@export var npc_id := "elder"
@export var display_name := "마을 사람"
@export var body_color := Color(0.6, 0.55, 0.5)
@export var hat_color := Color(0.9, 0.85, 0.7)

var _model: Node3D
var _t := 0.0
var _tag: Label3D
## 날짜 이야기 이벤트가 기다릴 때 머리 위 '!' (main._refresh_event_marks)
var _mark: Label3D
var _mark_on := false
var _tags_on := true
## 이름표가 보이는 거리 (m). 멀리 있는 사람 이름표가 화면 가장자리에서 HUD 글자와 겹치지 않게 가까울 때만 보여요
const TAG_SHOW_DIST := 9.0
const TAG_FADE := 2.0

## 하루 일과 [제안] (data/schedules/<npc_id>.tres — 없으면 처음 자리에 그대로 있어요)
const SCHEDULE_PATH := "res://data/schedules/%s.tres"
## 걷다가 주인공이 이만큼(m) 안에 막아서면 잠깐 기다려요
const WAIT_NEAR_PLAYER := 0.9
## 주인공이 앞에서 이만큼(초) 넘게 비켜 주지 않으면 그냥 지나가요 (사람끼리는 부딪히지 않아요)
const WAIT_MAX_SECONDS := 3.0
var _wait_t := 0.0
var schedule: NpcSchedule
## 레벨에 놓인 처음 자리 (일과의 "start"). 사람이 걸어 다녀도 마을 한가운데 기준은 이 자리로 (activities)
var home_position := Vector3.ZERO
var _spot: StringName = &""
var _path := PackedVector3Array()
var _path_i := 0
var _warned := {}


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("npc")
	_t = randf() * TAU
	home_position = global_position
	var sp := SCHEDULE_PATH % String(npc_id)
	if ResourceLoader.exists(sp):
		schedule = load(sp) as NpcSchedule
	_build()


func _build() -> void:
	_model = Node3D.new()
	add_child(_model)
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.24
	cap.height = 0.62
	body.mesh = cap
	body.position.y = 0.33
	body.material_override = _mat(body_color)
	_model.add_child(body)
	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.26
	sph.height = 0.48
	head.mesh = sph
	head.position.y = 0.86
	head.material_override = _mat(Color(0.96, 0.88, 0.78))
	_model.add_child(head)
	var hat := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.16
	cyl.bottom_radius = 0.3
	cyl.height = 0.16
	hat.mesh = cyl
	hat.position.y = 1.1
	hat.material_override = _mat(hat_color)
	_model.add_child(hat)
	for sx in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var e := SphereMesh.new()
		e.radius = 0.035
		e.height = 0.07
		eye.mesh = e
		eye.position = Vector3(0.09 * sx, 0.88, 0.235)
		eye.material_override = _mat(Color(0.15, 0.13, 0.12))
		_model.add_child(eye)
	# 이름표
	var lb := Label3D.new()
	lb.name = "NameTag"
	lb.text = display_name
	lb.font_size = 40
	lb.pixel_size = 0.006
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.no_depth_test = true
	lb.outline_size = 10
	lb.position.y = 1.45
	var f := load("res://assets/fonts/NotoSansKR-Medium-ui.otf")
	if f:
		lb.font = f
	add_child(lb)
	_tag = lb
	var mk := Label3D.new()
	mk.name = "EventMark"
	mk.text = "!"
	mk.font_size = 96
	mk.pixel_size = 0.006
	mk.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mk.no_depth_test = true
	mk.outline_size = 14
	mk.modulate = Color(1.0, 0.82, 0.3)
	mk.outline_modulate = Color(0.42, 0.3, 0.12)
	mk.position.y = 2.15
	if f:
		mk.font = f
	mk.visible = false
	add_child(mk)
	_mark = mk


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m


func _process(delta: float) -> void:
	_t += delta
	_model.position.y = absf(sin(_t * 2.2)) * 0.03
	# 가까이 오면 주인공 쪽을 봐요
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if _tag and _tag.visible:
		var a := 1.0
		if pl:
			var d := Vector2(pl.global_position.x - global_position.x, pl.global_position.z - global_position.z).length()
			a = clampf((TAG_SHOW_DIST - d) / TAG_FADE, 0.0, 1.0)
		_tag.modulate.a = a
		_tag.outline_modulate.a = a
	if _mark and _mark.visible:
		_mark.position.y = 2.15 + sin(_t * 3.0) * 0.06
	if is_walking():
		_walk(delta, pl)
	elif pl and pl.global_position.distance_to(global_position) < 3.0:
		var to := pl.global_position - global_position
		_model.rotation.y = lerp_angle(_model.rotation.y, atan2(to.x, to.z), 1.0 - exp(-6.0 * delta))


# ---------------- 하루 일과 ----------------

## main 이 시계가 움직일 때·퀘스트가 바뀔 때 불러요.
## snap = 잠에서 깸·불러오기·새로 하기처럼 시간이 건너뛰었을 때 → 걸어가지 않고 그 자리로 바로
func update_schedule(day_minutes: int, quests_done: Array, snap := false) -> void:
	var want: StringName = &"start"
	if schedule and (schedule.requires_quest == "" or quests_done.has(schedule.requires_quest)):
		want = schedule.spot_at(day_minutes)
	if want == _spot and not snap:
		return
	_spot = want
	var to := spot_position(want)
	_path = PackedVector3Array()
	_path_i = 0
	if snap:
		global_position = to
		return
	var lv := _level()
	var path := lv.nav_path(global_position, to) if lv else PackedVector3Array()
	if path.size() < 2:
		global_position = to   # 걸어갈 길이 없으면 (자리가 걷는 칸이 아님 등) 바로 그 자리로
		return
	path[path.size() - 1] = to   # 마지막은 칸 가운데가 아니라 자리 그대로
	_path = path
	_path_i = 1


func is_walking() -> bool:
	return _path_i > 0 and _path_i < _path.size()


## 지금 가 있는(가는) 자리 이름 — NpcSpot.display_name, 처음 자리는 일과의 start_name (일과가 없으면 "")
func current_spot_name() -> String:
	return spot_name(_spot)


## 일과 자리(spot) → 사람이 읽는 이름
func spot_name(id: StringName) -> String:
	if id == &"" or id == &"start":
		return schedule.start_name if schedule else ""
	for s in get_tree().get_nodes_in_group("npc_spot"):
		if s.spot_id == id:
			return String(s.display_name) if s.display_name != "" else String(s.spot_id)
	return ""


## 이 시각 사이(오늘 0시부터 분)에 어디 있는지 — [[시작 분, 자리 이름], …]. 일과가 없거나 아직 시작 전이면 처음 자리 하나
func whereabouts(from_min: int, to_min: int, quests_done: Array) -> Array:
	if schedule == null or (schedule.requires_quest != "" and not quests_done.has(schedule.requires_quest)):
		return [[from_min, spot_name(&"start")]]
	var out: Array = []
	for it: Array in schedule.spots_between(from_min, to_min):
		out.append([it[0], spot_name(it[1])])
	return out


## 일과의 자리 이름 → 위치. "start"(또는 빈 이름)는 레벨에 놓인 처음 자리
func spot_position(id: StringName) -> Vector3:
	if id == &"" or id == &"start":
		return home_position
	for s in get_tree().get_nodes_in_group("npc_spot"):
		if s.spot_id == id:
			return (s as Node3D).global_position
	if not _warned.has(id):
		_warned[id] = true
		push_warning("마을 사람 '%s' 의 일과 자리 '%s' 가 레벨 NpcSpots 에 없어요 — 처음 자리에 있을게요" % [npc_id, id])
	return home_position


func _walk(delta: float, pl: Node3D) -> void:
	var tgt := _path[_path_i]
	var flat := Vector3(tgt.x - global_position.x, 0.0, tgt.z - global_position.z)
	if pl and _player_blocks(pl, flat) and _wait_t < WAIT_MAX_SECONDS:
		_wait_t += delta
		var to := pl.global_position - global_position
		_model.rotation.y = lerp_angle(_model.rotation.y, atan2(to.x, to.z), 1.0 - exp(-6.0 * delta))
		return   # 주인공이 앞을 막으면 잠깐 서서 봐요
	var spd: float = schedule.walk_speed if schedule else 1.6
	var step: float = spd * delta
	var p := global_position
	if flat.length() <= step:
		p.x = tgt.x
		p.z = tgt.z
		_path_i += 1
	else:
		p += flat.normalized() * step
	p.y = move_toward(p.y, tgt.y, spd * delta)   # 계단·언덕
	global_position = p
	if flat.length() > 0.01:
		_model.rotation.y = lerp_angle(_model.rotation.y, atan2(flat.x, flat.z), 1.0 - exp(-8.0 * delta))
	_model.position.y = absf(sin(_t * 7.0)) * 0.07   # 걸을 땐 콩콩


## 주인공이 가까이(WAIT_NEAR_PLAYER) 그리고 가는 쪽 앞에 서 있을 때만 막힌 것으로 봐요.
## (2026-12-09 고침: 예전엔 거리만 봐서, 말을 건 뒤 뒤나 옆에 서 있기만 해도 사람이 그 자리에 계속 멈춰 있었어요)
func _player_blocks(pl: Node3D, walk_dir: Vector3) -> bool:
	var off := Vector2(pl.global_position.x - global_position.x, pl.global_position.z - global_position.z)
	var d := off.length()
	if d >= WAIT_NEAR_PLAYER:
		_wait_t = 0.0
		return false
	var dir := Vector2(walk_dir.x, walk_dir.z)
	if d < 0.05 or dir.length() < 0.01:
		return true
	return dir.normalized().dot(off / d) > 0.35


func _level() -> Level:
	var n := get_parent()
	while n and not (n is Level):
		n = n.get_parent()
	return n as Level


func interact_label(_state) -> String:
	var f := get_tree().get_first_node_in_group("friendship") if is_inside_tree() else null
	if f:
		return "이야기하기: %s  %s" % [display_name, f.call("hearts_text", npc_id)]
	return "이야기하기: %s" % display_name


func can_interact(_state) -> bool:
	return true


func action_minutes(_state) -> int:
	return 5


func interact(_state) -> String:
	return ""   # main 이 대화로 처리해요


## 이름표 보이기 (타이틀 화면에서는 메뉴와 겹치지 않게 숨겨요)
func set_name_tag_visible(on: bool) -> void:
	var lb := get_node_or_null("NameTag")
	if lb:
		lb.visible = on
	_tags_on = on
	_update_mark()


## 이야기 이벤트 표시 켜고 끄기
func set_event_mark(on: bool) -> void:
	_mark_on = on
	_update_mark()


func has_event_mark() -> bool:
	return _mark != null and _mark.visible


func _update_mark() -> void:
	if _mark:
		_mark.visible = _mark_on and _tags_on
