class_name Level
extends Node3D
## 손으로 만드는 레벨 씬의 루트 (levels/*.tscn).
## 구성:
##   Ground   (GridMap) 땅 블록. 걸을 수 있는 땅은 y = -1 층 (블록 윗면이 높이 0).
##            물·용암 블록이거나 비어 있는 칸은 못 지나가요. y = -2 층은 물·절벽 아래 채움.
##   Decor    (GridMap) 장식. y = 0 층에 놓으면 땅 위에 서요. 바위 기둥·큰 바위·나무·선인장은 막혀요.
##   PlayerSpawn (Marker3D) 시작 위치
##   Plots, SeedSpots (Node3D) 화단·종자 씬 인스턴스
##   Props    (Node3D) 자유 배치 자연물 (scenes/props/*.tscn, NatureProp). 나무·큰 바위는 씬 안에 자기 충돌이 있어서 따로 만들 필요 없음
## 충돌은 실행할 때 GridMap 을 읽어서 자동으로 만들어요 → 에디터에서 칠하기만 하면 돼요.
## 언덕: 땅 블록을 위로 쌓으면 그 높이가 바닥이 돼요. 높이 차이 1칸은 Stairs_*_Straight 로 오르내려요.

const BLOCKING_PREFIXES := ["Rock_Boulder", "Rock_Pillar", "Tree_", "Cactus_Saguaro", "Cactus_Ribbed_Tall", "Block_", "Stairs_"]  # Decor 에 놓인 것
## 물 블록. 에셋 이름이 뒤바뀌어 있어요:
##   Block_Ice_Blue_Solid_01 / Block_Ice_Cyan_Solid_01 → 실제로는 반투명 "물" (M_Water_Atlas)
##   Block_Water_* → 실제로는 불투명한 "얼음"처럼 보여요 (물 자리에 쓰지 마세요)
##   물 블록은 땅과 같은 층(y = -1)에 칠해요. 메시가 1/3 아래로 내려가 있어서 수면이 땅보다 살짝 낮아요.
const WATER_ITEMS := ["Block_Ice_Blue_Solid_01", "Block_Ice_Blue_Striped_01", "Block_Ice_Cyan_Solid_01", "Block_Ice_Cyan_Striped_01"]
const NOT_WALKABLE := ["Block_Water", "Block_Lava", "Block_Ice_"]
@onready var ground: GridMap = $Ground
## 칸 → 걸을 수 있는 높이 (build_colliders 가 채워요)
var walkable_heights := {}
@onready var decor: GridMap = $Decor


## 계단 아이템이 올라가는 방향 (회전 없을 때, XZ 단위 벡터). 메시의 가장 높은 면이 있는 쪽.
static func stair_up_local(ml: MeshLibrary, id: int) -> Vector3:
	var mesh := ml.get_item_mesh(id)
	if mesh == null:
		return Vector3.FORWARD
	var xf := ml.get_item_mesh_transform(id)
	var faces := mesh.get_faces()
	var top := -INF
	for v in faces:
		top = maxf(top, (xf * v).y)
	var sum := Vector3.ZERO
	var n := 0
	for v in faces:
		var w := xf * v
		if w.y > top - 0.05:
			sum += Vector3(w.x, 0, w.z)
			n += 1
	if n == 0:
		return Vector3.FORWARD
	var d := sum / n
	# 가장 가까운 축 방향으로
	if absf(d.x) > absf(d.z):
		return Vector3(signf(d.x), 0, 0)
	return Vector3(0, 0, signf(d.z))


## 칸마다 맨 위 땅 블록의 y (없으면 -999)
func top_y(x: int, z: int) -> int:
	for y in range(6, -3, -1):
		if ground.get_cell_item(Vector3i(x, y, z)) >= 0:
			return y
	return -999


func get_spawn() -> Vector3:
	var m := get_node_or_null("PlayerSpawn") as Node3D
	return m.global_position if m else Vector3(0, 0.2, 0)


## 그리기 횟수 줄이기 (실행할 때만 — 씬 파일은 그대로). 폰 웹·Steam Deck 용
##  - GridMap 을 8칸 대신 16칸 덩이로 묶어 그려요 (더 크게 하면 안 보이는 곳까지 그려서 오히려 무거움)
##  - Props 의 자연물은 재질별로 합쳐요 (prop_batcher.gd)
func optimize_drawing() -> void:
	ground.cell_octant_size = 16
	decor.cell_octant_size = 16
	var props := get_node_or_null("Props") as Node3D
	if props:
		PropBatcher.batch(props, self)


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

	fcol.position.y = -3.0  # 안전망 (언덕 지형은 아래 칸 기둥이 바닥)

	# 칸마다 맨 위 블록 → 걸을 수 있는 높이(윗면) 기둥 / 계단은 경사면
	var ml := ground.mesh_library
	var columns := {}   # Vector2i -> 윗면 높이 (걷기 가능)
	var stairs := {}    # Vector2i -> [아래 높이, 올라가는 방향]
	var min_c := Vector2i(1 << 20, 1 << 20)
	var max_c := Vector2i(-(1 << 20), -(1 << 20))
	var seen := {}
	var prev := walkable_heights   # 다시 만들 때: 바뀌기 바로 전의 걷는 높이
	for c in ground.get_used_cells():
		var k := Vector2i(c.x, c.z)
		if seen.has(k):
			continue
		seen[k] = true
		min_c = Vector2i(mini(min_c.x, c.x), mini(min_c.y, c.z))
		max_c = Vector2i(maxi(max_c.x, c.x), maxi(max_c.y, c.z))
		var ty := top_y(c.x, c.z)
		var cell := Vector3i(c.x, ty, c.z)
		var nm := ml.get_item_name(ground.get_cell_item(cell))
		if nm.begins_with("Stairs_"):
			var basis := ground.get_basis_with_orthogonal_index(ground.get_cell_item_orientation(cell))
			var up := basis * stair_up_local(ml, ground.get_cell_item(cell))
			stairs[k] = [ty, up]
			columns[k] = ty
		elif _is_walkable(nm):
			columns[k] = ty + 1
	# 흙을 깔거나 땅이 푸르러지는 연출 중인 칸은 맨 위 블록이 잠깐 비어 있어요 → 전 높이 그대로 (게임 중 땅은 낮아지지 않아요).
	# 예전엔 그 순간 물길이 열리면 그 칸이 '빈 칸' 으로 잡혀, 다시 이어할 때까지 보이지 않는 벽이 됐어요 (2026-12-18)
	for k in prev:
		if int(columns.get(k, -999)) < int(prev[k]):
			columns[k] = prev[k]
			stairs.erase(k)
	walkable_heights = columns

	# 걷는 기둥: 같은 높이끼리 줄 단위로 이어 붙여요 (모양 수 줄이기)
	for z in range(min_c.y, max_c.y + 1):
		var start := -999999
		var sh := 0
		for x in range(min_c.x, max_c.x + 2):
			var k := Vector2i(x, z)
			var h: int = columns.get(k, -999)
			if start != -999999 and h != sh:
				_add_column(floor_body, start, x - 1, z, sh)
				start = -999999
			if h != -999 and start == -999999:
				start = x
				sh = h
	for k in stairs:
		_add_ramp(floor_body, k, stairs[k][0], stairs[k][1])

	# 걸을 수 없는 칸(물·빈칸)은 높은 벽 (바깥 두 칸 여유)
	var pad := 2
	for z in range(min_c.y - pad, max_c.y + pad + 1):
		var start := -999999
		for x in range(min_c.x - pad, max_c.x + pad + 2):
			var blocked := x <= max_c.x + pad and not columns.has(Vector2i(x, z))
			if blocked and start == -999999:
				start = x
			elif not blocked and start != -999999:
				_add_box(walls, start, x - 1, z)
				start = -999999

	_rock_colliders(props)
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
		col.position = Vector3(p.x, c.y + 1.5, p.z)
		props.add_child(col)


## 게임 중 땅 블록이 바뀌었을 때(생명체 물길이 열림 등) 충돌·걷는 칸·길 그래프를 다시 만들어요
func rebuild_colliders() -> void:
	for n in ["AutoWalls", "AutoProps", "AutoFloor"]:
		var old := get_node_or_null(n)
		if old:
			remove_child(old)
			old.queue_free()
	_nav = null
	build_colliders()


## 예전 방식 호환: `Rocks` 노드(메시 복사 + block_radius 메타)의 큰 돌은 막혀요.
## 시작 거주지는 2026-12-06 에 `Props` 의 자연물 씬으로 옮겨서 지금은 `Rocks` 가 없어요
## (bake_start_settlement.gd 로 다시 구우면 `Rocks` 가 다시 생겨요).
func _rock_colliders(props: StaticBody3D) -> void:
	var rocks := get_node_or_null("Rocks")
	if rocks == null:
		return
	for r in rocks.get_children():
		if not r.has_meta("block_radius"):
			continue
		var cyl := CylinderShape3D.new()
		cyl.radius = float(r.get_meta("block_radius"))
		cyl.height = 3.0
		var col := CollisionShape3D.new()
		col.shape = cyl
		var p: Vector3 = (r as Node3D).position
		col.position = Vector3(p.x, floorf(p.y + 0.5) + 1.5, p.z)
		props.add_child(col)


func _add_column(body: StaticBody3D, x0: int, x1: int, z: int, h: int) -> void:
	var a := ground.map_to_local(Vector3i(x0, 0, z))
	var b := ground.map_to_local(Vector3i(x1, 0, z))
	var box := BoxShape3D.new()
	var bottom := -2.0
	box.size = Vector3((x1 - x0 + 1) * ground.cell_size.x, h - bottom, ground.cell_size.z)
	var col := CollisionShape3D.new()
	col.shape = box
	col.position = Vector3((a.x + b.x) * 0.5, (h + bottom) * 0.5, a.z)
	body.add_child(col)


## 계단 칸: 아래 높이 y0 에서 up 방향으로 1칸 올라가는 경사면
func _add_ramp(body: StaticBody3D, k: Vector2i, y0: int, up: Vector3) -> void:
	var c := ground.map_to_local(Vector3i(k.x, 0, k.y))
	var side := Vector3(up.z, 0, -up.x) * 0.5
	var lo := -up * 0.5
	var hi := up * 0.5
	var pts := PackedVector3Array([
		lo + side, lo - side, hi + side, hi - side,
		hi + side + Vector3.UP, hi - side + Vector3.UP])
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(c.x, y0, c.z)
	body.add_child(col)


func _add_box(body: StaticBody3D, x0: int, x1: int, z: int) -> void:
	var a := ground.map_to_local(Vector3i(x0, 0, z))
	var b := ground.map_to_local(Vector3i(x1, 0, z))
	var box := BoxShape3D.new()
	box.size = Vector3((x1 - x0 + 1) * ground.cell_size.x, 8.0, ground.cell_size.z)
	var col := CollisionShape3D.new()
	col.shape = box
	col.position = Vector3((a.x + b.x) * 0.5, 2.0, a.z)
	body.add_child(col)


# ---------------- 길 찾기 (생명체 동행용, 2026-12-07) ----------------
# build_colliders 가 만든 걷는 칸(walkable_heights)과 계단으로 칸 단위 그래프를 만들어요.
# 같은 높이 이웃끼리 이어지고, 계단은 낮은 쪽·높은 쪽으로만 드나들고, 높은 곳에서 낮은 곳으로는
# 뛰어내릴 수 있어요(한 방향). 나무·큰 바위·집 같은 막는 물체(충돌 층 1)가 있는 칸은 빼요.
# 레벨을 고치면 실행할 때 다시 만들어지니 따로 굽지 않아요.

var _nav: AStar3D
var _nav_ids := {}      # Vector2i -> 점 번호
var _stair_up := {}     # Vector2i -> 올라가는 방향 (Vector2i)
const NAV_SNAP := 1.5   # 이만큼(m) 안에 걷는 칸이 없으면 길 없음 (집 안 등)


## 막는 물체가 바뀌었어요(짙은 탁기가 걷힘) → 다음에 길을 찾을 때 그래프를 다시 만들어요
func forget_nav() -> void:
	_nav = null


## 칸 k 의 한쪽 면(d 방향)으로 드나들 때의 높이. 계단 옆면은 못 드나듦(-999)
func _side_height(k: Vector2i, d: Vector2i) -> int:
	var h: int = walkable_heights[k]
	if not _stair_up.has(k):
		return h
	var up: Vector2i = _stair_up[k]
	if d == up:
		return h + 1
	if d == -up:
		return h
	return -999


func _nav_build() -> void:
	_nav = AStar3D.new()
	_nav_ids.clear()
	_stair_up.clear()
	var ml := ground.mesh_library
	for k in walkable_heights:
		var cell := Vector3i(k.x, top_y(k.x, k.y), k.y)
		# 흙을 깔거나 땅이 푸르러지는 연출 중엔 그 칸이 잠깐 비어 있어요(-1) — 예전엔 그때 길을 찾으면 오류가 쏟아졌어요 (2026-12-18)
		var it := ground.get_cell_item(cell)
		var nm := ml.get_item_name(it) if it >= 0 else ""
		if nm.begins_with("Stairs_"):
			var basis := ground.get_basis_with_orthogonal_index(ground.get_cell_item_orientation(cell))
			var up := basis * stair_up_local(ml, it)
			_stair_up[k] = Vector2i(roundi(up.x), roundi(up.z))
	var space := get_world_3d().direct_space_state
	var probe := SphereShape3D.new()
	probe.radius = 0.28
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = probe
	q.collision_mask = 1
	var next_id := 0
	for k in walkable_heights:
		var p := _nav_point_pos(k)
		q.transform = Transform3D(Basis(), p + Vector3(0, 0.5, 0))
		if space and not space.intersect_shape(q, 1).is_empty():
			continue   # 나무·바위·집이 있는 칸
		_nav.add_point(next_id, p)
		_nav_ids[k] = next_id
		next_id += 1
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for k in _nav_ids:
		for d in dirs:
			var n: Vector2i = k + d
			if not _nav_ids.has(n):
				continue
			var ha := _side_height(k, d)
			var hb := _side_height(n, -d)
			if ha == -999 or hb == -999:
				continue
			if ha >= hb:   # 같은 높이 또는 뛰어내리기 (올라가는 쪽은 반대편에서 이어 줌)
				_nav.connect_points(_nav_ids[k], _nav_ids[n], false)
		# 대각선: 평지끼리, 옆 두 칸도 같은 높이로 비어 있을 때만 (모서리 가로지르기 방지)
		if _stair_up.has(k):
			continue
		var h: int = walkable_heights[k]
		for dg in [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var n: Vector2i = k + dg
			var s1 := Vector2i(k.x + dg.x, k.y)
			var s2 := Vector2i(k.x, k.y + dg.y)
			var ok := true
			for c in [n, s1, s2]:
				if not _nav_ids.has(c) or _stair_up.has(c) or walkable_heights[c] != h:
					ok = false
					break
			if ok:
				_nav.connect_points(_nav_ids[k], _nav_ids[n], false)


func _nav_point_pos(k: Vector2i) -> Vector3:
	var p := ground.to_global(ground.map_to_local(Vector3i(k.x, 0, k.y)))
	var h := float(walkable_heights[k]) + (0.5 if _stair_up.has(k) else 0.0)
	return Vector3(p.x, h, p.z)


func _nav_cell_of(p: Vector3) -> int:
	var m := ground.local_to_map(ground.to_local(p))
	var k := Vector2i(m.x, m.z)
	if _nav_ids.has(k):
		return _nav_ids[k]
	var id := _nav.get_closest_point(p)
	if id < 0 or _nav.get_point_position(id).distance_to(p) > NAV_SNAP:
		return -1
	return id


## from → to 걸어서 가는 길 (칸 가운데 점들, 바닥 높이). 길이 없으면 빈 배열
func nav_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	if walkable_heights.is_empty():
		return PackedVector3Array()
	if _nav == null:
		_nav_build()
	var a := _nav_cell_of(from)
	var b := _nav_cell_of(to)
	if a < 0 or b < 0:
		return PackedVector3Array()
	return _nav.get_point_path(a, b)


## p 자리(바닥 높이)에 나무·큰 바위·집·게시판 같은 막는 물체(충돌 층 1·2)가 있는가 —
## 걷는 칸만 보는 들짐승·포자뭉치가 바위·집을 뚫고 지나가지 않게 (2026-12-14)
var _block_q: PhysicsShapeQueryParameters3D

func blocked_at(p: Vector3, radius := 0.22) -> bool:
	if not is_inside_tree():
		return false
	var space := get_world_3d().direct_space_state
	if space == null:
		return false
	if _block_q == null:
		_block_q = PhysicsShapeQueryParameters3D.new()
		_block_q.shape = SphereShape3D.new()
		_block_q.collision_mask = 1 | 2
	(_block_q.shape as SphereShape3D).radius = radius
	_block_q.transform = Transform3D(Basis(), p + Vector3(0, 0.5, 0))
	return not space.intersect_shape(_block_q, 1).is_empty()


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
