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
@onready var decor: GridMap = $Decor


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
