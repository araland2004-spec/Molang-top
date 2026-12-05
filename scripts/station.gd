class_name Station
extends Node3D
## 집 안 가구: kind = "craft"(조리대: 꽃으로 음식·음료 만들기) / "counter"(판매대: 마을 사람들에게 팔기)
## 임시 모습(상자). 집 내부 에셋이 오면 모습만 바꾸면 돼요.

@export var kind := "craft"


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("station")
	var top := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.3, 0.75, 0.6) if kind == "craft" else Vector3(0.6, 0.8, 1.6)
	top.mesh = box
	top.position.y = box.size.y * 0.5
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.62, 0.46, 0.34) if kind == "craft" else Color(0.7, 0.58, 0.42)
	m.roughness = 0.9
	top.material_override = m
	add_child(top)
	var deco := MeshInstance3D.new()
	if kind == "craft":
		var pot := CylinderMesh.new()
		pot.top_radius = 0.16
		pot.bottom_radius = 0.13
		pot.height = 0.2
		deco.mesh = pot
		deco.position = Vector3(-0.3, 0.86, 0)
	else:
		var jar := SphereMesh.new()
		jar.radius = 0.11
		jar.height = 0.24
		deco.mesh = jar
		deco.position = Vector3(0, 0.92, 0.4)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.85, 0.9, 0.88) if kind == "craft" else Color(0.95, 0.75, 0.8)
	deco.material_override = dm
	add_child(deco)
	var col := StaticBody3D.new()
	col.collision_layer = 2
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size
	cs.shape = shape
	cs.position.y = box.size.y * 0.5
	col.add_child(cs)
	add_child(col)


func interact_label(state: GameState) -> String:
	if kind == "craft":
		return "조리대 — 꽃으로 만들기 (꽃 %d송이)" % state.total_flowers()
	var n := 0
	for k in state.products:
		n += int(state.products[k])
	return "판매대 — 팔 물건 %d개" % n


func can_interact(_state) -> bool:
	return true


func action_minutes(_state) -> int:
	return 0


func interact(_state) -> String:
	return ""   # main 이 메뉴를 열어요
