class_name Level
extends Node3D
## 손으로 만드는 레벨 씬의 루트 (levels/*.tscn).
## 구성:
##   Ground   (GridMap) 땅 블록. 걸을 수 있는 땅은 y = -1 층 (블록 윗면이 높이 0).
##            물·용암 블록이거나 비어 있는 칸은 못 지나가요. y = -2 층은 물·절벽 아래 채움.
##   Decor    (GridMap) 장식. y = 0 층에 놓으면 땅 위에 서요. 바위 기둥·큰 바위·나무·선인장은 막혀요.
##   PlayerSpawn (Marker3D) 시작 위치
##   Plots, SeedSpots (Node3D) 화단·종자 씬 인스턴스
## 충돌은 실행할 때 GridMap 을 읽어서 자동으로 만들어요 → 에디터에서 칠하기만 하면 돼요.
## [미정] 언덕(층 높이)·계단 오르기는 아직 안 돼요 — y = 0 층에 놓은 땅 블록은 벽이 돼요.

const BLOCKING_PREFIXES := ["Rock_Boulder", "Rock_Pillar", "Tree_", "Cactus_Saguaro", "Cactus_Ribbed_Tall", "Block_", "Stairs_"]
const NOT_WALKABLE := ["Block_Water", "Block_Lava"]

@onready var ground: GridMap = $Ground
@onready var decor: GridMap = $Decor


func get_spawn() -> Vector3:
	var m := get_node_or_null("PlayerSpawn") as Node3D
	return m.global_position if m else Vector3(0, 0.2, 0)


func build_colliders() -> void:
	var walls := StaticBody3D.new()
	walls.name = "AutoWalls"
	walls.collision_layer = 2
	walls.collision_mask = 0
	add_child(walls)
	var props := StaticBody3D.new()
	props.name = "AutoProps"
	props.collision_layer = 1
	props.collision_mask = 0
	add_child(props)
	var floor_body := StaticBody3D.new()
	floor_body.name = "AutoFloor"
	floor_body.collision_layer = 4
	floor_body.collision_mask = 0
	add_child(floor_body)
	var fcol := CollisionShape3D.new()
	fcol.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(fcol)

	# 걸을 수 있는 칸 모으기
	var walkable := {}
	var min_c := Vector2i(1 << 20, 1 << 20)
	var max_c := Vector2i(-(1 << 20), -(1 << 20))
	for c in ground.get_used_cells():
		min_c = Vector2i(mini(min_c.x, c.x), mini(min_c.y, c.z))
		max_c = Vector2i(maxi(max_c.x, c.x), maxi(max_c.y, c.z))
		if c.y != -1:
			continue
		var item_name := ground.mesh_library.get_item_name(ground.get_cell_item(c))
		if _is_walkable(item_name):
			walkable[Vector2i(c.x, c.z)] = true
	# 높이 0 이상에 놓인 땅 블록(언덕)은 일단 막힘
	for c in ground.get_used_cells():
		if c.y >= 0:
			walkable.erase(Vector2i(c.x, c.z))

	# 걸을 수 없는 칸은 줄 단위로 이어 붙인 벽으로 (바깥 두 칸 여유)
	var pad := 2
	for z in range(min_c.y - pad, max_c.y + pad + 1):
		var start := -999999
		for x in range(min_c.x - pad, max_c.x + pad + 2):
			var blocked := x <= max_c.x + pad and not walkable.has(Vector2i(x, z))
			if blocked and start == -999999:
				start = x
			elif not blocked and start != -999999:
				_add_box(walls, start, x - 1, z)
				start = -999999

	# 막는 장식
	for c in decor.get_used_cells():
		var nm := decor.mesh_library.get_item_name(decor.get_cell_item(c))
		if not _is_blocking(nm):
			continue
		var r := 0.42
		if nm.begins_with("Tree_"):
			r = 0.3
		elif nm.begins_with("Rock_Boulder"):
			r = 0.5
		elif nm.begins_with("Block_") or nm.begins_with("Stairs_"):
			r = 0.5
		var cyl := CylinderShape3D.new()
		cyl.radius = r
		cyl.height = 3.0
		var col := CollisionShape3D.new()
		col.shape = cyl
		var p := decor.map_to_local(c)
		col.position = Vector3(p.x, 1.5, p.z)
		props.add_child(col)


func _add_box(body: StaticBody3D, x0: int, x1: int, z: int) -> void:
	var a := ground.map_to_local(Vector3i(x0, 0, z))
	var b := ground.map_to_local(Vector3i(x1, 0, z))
	var box := BoxShape3D.new()
	box.size = Vector3((x1 - x0 + 1) * ground.cell_size.x, 3.0, ground.cell_size.z)
	var col := CollisionShape3D.new()
	col.shape = box
	col.position = Vector3((a.x + b.x) * 0.5, 1.5, a.z)
	body.add_child(col)


func _is_walkable(item_name: String) -> bool:
	if item_name == "":
		return false
	for p in NOT_WALKABLE:
		if item_name.begins_with(p):
			return false
	return true


func _is_blocking(item_name: String) -> bool:
	for p in BLOCKING_PREFIXES:
		if item_name.begins_with(p):
			return true
	return false
