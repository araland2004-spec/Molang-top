class_name HomeInterior
extends Node3D
## 주인공 집 안 (임시 방). 사용자 집 내부 에셋이 오면 이 방 모습만 바꾸면 돼요.
## 들어있는 것: 침대(잠자리), 조리대, 판매대, 나가는 문. 위치는 아래 상수로.

const PALETTE := preload("res://assets/meshlib/nature_meshlib.tres")
const REST := preload("res://scenes/rest_spot.tscn")
const W := 7       # x: -3..3
const D := 6       # z: -3..2
const SPAWN := Vector3(0, 0.1, 1.4)


func _ready() -> void:
	_build_room()
	var rest := REST.instantiate()
	rest.name = "Bed"
	rest.position = Vector3(-2.0, 0, -2.0)
	add_child(rest)
	var craft := Station.new()
	craft.kind = "craft"
	craft.name = "Workbench"
	craft.position = Vector3(1.6, 0, -2.55)
	add_child(craft)
	var counter := Station.new()
	counter.kind = "counter"
	counter.name = "Counter"
	counter.position = Vector3(2.55, 0, 0.3)
	add_child(counter)
	var exit := Door.new()
	exit.door_id = "home_exit"
	exit.name = "ExitDoor"
	exit.position = Vector3(0, 0, 2.5)
	exit.rotation.y = PI
	add_child(exit)


func spawn_point() -> Vector3:
	return global_position + SPAWN


func _build_room() -> void:
	var floor_id := PALETTE.find_item_by_name("Block_Sand_Solid_01")
	var wall_id := PALETTE.find_item_by_name("Block_Stone_Light_02")
	for z in range(-3, 3):
		for x in range(-3, 4):
			_block(floor_id, Vector3(x, -1, z))
			var edge_back := z == -3
			var edge_side := x == -3 or x == 3
			if edge_back or edge_side:
				for y in 2:
					_block(wall_id, Vector3(x, y, z - (0.0 if not edge_back else 1.0)) if edge_back else Vector3(x + (-1 if x == -3 else 1), y, z))
	# 충돌: 바닥 + 벽 + 앞쪽(문 빼고)
	var body := StaticBody3D.new()
	body.collision_layer = 4 | 2
	add_child(body)
	_box(body, Vector3(0, -1, -0.5), Vector3(W + 2, 2, D + 2))
	_box(body, Vector3(0, 1.5, -3.5 - 0.5), Vector3(W + 2, 3, 1))
	_box(body, Vector3(-4.0, 1.5, -0.5), Vector3(1, 3, D + 2))
	_box(body, Vector3(4.0, 1.5, -0.5), Vector3(1, 3, D + 2))
	_box(body, Vector3(-2.2, 1.5, 3.0), Vector3(3.6, 3, 0.4))
	_box(body, Vector3(2.2, 1.5, 3.0), Vector3(3.6, 3, 0.4))
	_box(body, Vector3(0, 1.5, 3.3), Vector3(1.2, 3, 0.2))


func _block(id: int, cell: Vector3) -> void:
	if id < 0:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = PALETTE.get_item_mesh(id)
	mi.transform = Transform3D(Basis(), cell + Vector3(0, 0.5, 0)) * PALETTE.get_item_mesh_transform(id)
	add_child(mi)


func _box(body: StaticBody3D, pos: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = pos
	body.add_child(cs)
