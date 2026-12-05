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
## 언덕: 땅 블록을 위로 쌓으면 그 높이가 바닥이 돼요. 높이 차이 1칸은 Stairs_*_Straight 로 오르내려요.

const BLOCKING_PREFIXES := ["Rock_Boulder", "Rock_Pillar", "Tree_", "Cactus_Saguaro", "Cactus_Ribbed_Tall", "Block_", "Stairs_"]  # Decor 에 놓인 것
## 물 블록. 에셋 이름이 뒤바뀌어 있어요:
##   Block_Ice_Blue_Solid_01 / Block_Ice_Cyan_Solid_01 → 실제로는 반투명 "물" (M_Water_Atlas)
##   Block_Water_* → 실제로는 불투명한 "얼음"처럼 보여요 (물 자리에 쓰지 마세요)
##   물 블록은 땅과 같은 층(y = -1)에 칠해요. 메시가 1/3 아래로 내려가 있어서 수면이 땅보다 살짝 낮아요.
const WATER_ITEMS := ["Block_Ice_Blue_Solid_01", "Block_Ice_Blue_Striped_01", "Block_Ice_Cyan_Solid_01", "Block_Ice_Cyan_Striped_01"]
const NOT_WALKABLE := ["Block_Water", "Block_Lava", "Block_Ice_"]
const WATER_SHADER := """
shader_type spatial;
render_mode blend_mix, cull_back, unshaded, depth_draw_opaque;
uniform vec3 deep = vec3(0.22, 0.56, 0.63);
uniform vec3 light = vec3(0.4, 0.74, 0.78);
uniform vec3 glint_color = vec3(0.92, 0.98, 1.0);
uniform float alpha = 1.0;
varying vec3 wpos;
varying float top;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	top = step(0.5, NORMAL.y);
	// 윗면만 살랑살랑 (이웃 칸과 같은 식이라 이음새가 안 생겨요)
	float wave = sin(wpos.x * 1.7 + TIME * 1.3) * 0.5 + sin(wpos.z * 1.3 - TIME * 1.1) * 0.5;
	VERTEX.y += top * wave * 0.02;
}
void fragment() {
	if (top < 0.5) { discard; }  // 옆면은 그리지 않아요 (칸 사이 줄무늬 방지)
	vec2 p = wpos.xz;
	float slow = sin(p.x * 0.45 + TIME * 0.25) * sin(p.y * 0.38 - TIME * 0.2) * 0.5 + 0.5;
	vec3 base = mix(deep, light, slow * 0.6);
	float w = sin(p.x * 3.4 + TIME * 1.2) * sin(p.y * 2.9 - TIME * 0.9)
		+ 0.6 * sin((p.x - p.y) * 5.1 + TIME * 2.0);
	float glint = smoothstep(1.38, 1.56, w);
	float rip = (sin((p.x + p.y) * 4.0 - TIME * 2.4) * 0.5 + 0.5) * 0.05;
	base = mix(base, deep * 0.8, clamp(length(p) / 70.0, 0.0, 1.0));  // 멀수록 깊은 바다
	ALBEDO = base + glint_color * glint * 0.4 + vec3(rip);
	ALPHA = alpha;
}
"""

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


## 물 셰이더 재질 (맵 밖 바다용. 맵 안의 물은 에셋 물 블록을 그대로 써요)
static func make_water_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = WATER_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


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

	fcol.position.y = -3.0  # 안전망 (언덕 지형은 아래 칸 기둥이 바닥)

	# 칸마다 맨 위 블록 → 걸을 수 있는 높이(윗면) 기둥 / 계단은 경사면
	var ml := ground.mesh_library
	var columns := {}   # Vector2i -> 윗면 높이 (걷기 가능)
	var stairs := {}    # Vector2i -> [아래 높이, 올라가는 방향]
	var min_c := Vector2i(1 << 20, 1 << 20)
	var max_c := Vector2i(-(1 << 20), -(1 << 20))
	var seen := {}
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


## 자유 배치한 돌 중 큰 돌(block_radius 메타)은 막혀요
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
