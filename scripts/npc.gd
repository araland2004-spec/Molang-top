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


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("npc")
	_t = randf() * TAU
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
	if pl and pl.global_position.distance_to(global_position) < 3.0:
		var to := pl.global_position - global_position
		_model.rotation.y = lerp_angle(_model.rotation.y, atan2(to.x, to.z), 1.0 - exp(-6.0 * delta))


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
