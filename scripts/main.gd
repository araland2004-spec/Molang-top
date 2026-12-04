extends Node3D
## Flora Isle 프로토타입: 섬을 코드로 만들고, 더미 캐릭터가 돌아다닐 수 있게 해요.
## - 땅: Nature_Assets.glb 의 블록을 1m 타일로 깔아요 (풀 · 모래 · 흙 화단 · 물).
## - 장식: 나무 · 덤불 · 꽃 · 버섯 · 돌 · 야자수 · 갈대.
## - 구름: 하늘 높이 떠서 그림자만 섬 위로 지나가요.

const TILE := 1.0
const GRID := 44
const WORLD_SCALE := 2.13   # 블록(약 0.47) → 약 1m 타일
const SEED := 20261204

const WATER_TOP := -0.38

enum T { WATER, SAND, GRASS, DIRT }

const SAND_BLOCKS := ["Block_Sand_Solid_01", "Block_Sand_Layered_Wavy_01", "Block_Sand_Layered_Wavy_02"]
const GRASS_BLOCKS := ["Block_Grass_Green_Layered_01", "Block_Grass_Green_Wavy_01"]
const GRASS_ALT_BLOCKS := ["Block_Grass_Lime_Layered_01", "Block_Grass_Lime_Wavy_01"]
const DIRT_BLOCKS := ["Block_Dirt_Layered_01", "Block_Dirt_Layered_02"]
const WATER_BLOCKS := ["Block_Water_Ripple_01", "Block_Water_Solid_01"]

const TREES := [
	"Tree_Round_Green_01", "Tree_Round_Lime_01", "Tree_Round_Green_01",
	"Tree_Branching_Green_01", "Tree_Branching_Lime_01",
	"Tree_Pine_Green_01", "Tree_Pine_Lime_01", "Tree_Pine_Teal_01",
]
const PALMS := ["Tree_Palm_01", "Tree_Palm_02", "Tree_Palm_03", "Tree_Palm_04"]
const BOULDERS := ["Rock_Boulder_Gray_01", "Rock_Boulder_Gray_02", "Rock_Boulder_Gray_03", "Rock_Boulder_Gray_04"]
const BUSHES := ["Plant_Bush_Green_01", "Plant_Bush_Green_02", "Plant_Bush_Lime_01", "Plant_Bush_Lime_02", "Plant_Bush_DarkGreen_01"]
const TUFTS := [
	"Grass_Tuft_Green_01", "Grass_Tuft_Green_02", "Grass_Tuft_Green_03",
	"Grass_Tuft_Lime_01", "Grass_Tuft_Lime_02", "Grass_Tuft_Lime_04",
]
const FLOWERS := [
	"Flower_Round_Red_01", "Flower_Round_Yellow_01", "Flower_Round_White_01",
	"Flower_Stem_Red_01", "Flower_Stem_White_01",
]
const GARDEN_FLOWERS := ["Flower_Stem_Red_01", "Flower_Stem_White_01", "Flower_Stem_Tan_01", "Plant_Sprout_Green_01", "Plant_Sprout_Lime_01"]
const MUSHROOMS := ["Mushroom_Red_WhiteSpots_01", "Mushroom_Red_01", "Mushroom_White_01", "Mushroom_Teal_01"]
const PEBBLES := ["Rock_Gray_01", "Rock_Gray_02", "Rock_Beige_01", "Rock_Beige_03", "Rock_WarmGray_02"]
const SAND_PEBBLES := ["Rock_Sand_01", "Rock_Sand_02", "Rock_PaleSand_03", "Rock_Beige_04"]
const REEDS := ["Plant_Reed_Green_01", "Plant_Reed_Yellow_01", "Plant_Reed_Tan_01"]
const CLOUDS := ["Cloud_Small_01", "Cloud_Medium_01", "Cloud_Large_01"]

var lib := NatureLibrary.new()
var batcher: InstanceBatcher
var rng := RandomNumberGenerator.new()
var tiles: Array = []
var colliders: StaticBody3D      # 나무·바위 (레이어 1: 카메라 가림 판정에도 씀)
var walls: StaticBody3D          # 물가 보이지 않는 벽 (레이어 2)
var spawn_pos := Vector3.ZERO
var player: Player
var camera_rig: CameraRig
var _clouds: Array[Node3D] = []


func _ready() -> void:
	_setup_input()
	_setup_environment()
	if not lib.load_library():
		return
	rng.seed = SEED
	batcher = InstanceBatcher.new(lib)
	colliders = StaticBody3D.new()
	colliders.name = "Colliders"
	add_child(colliders)
	walls = StaticBody3D.new()
	walls.name = "WaterWalls"
	walls.collision_layer = 2
	walls.collision_mask = 0
	add_child(walls)
	_add_floor()

	_generate_tiles()
	_build_ground()
	_build_garden()
	_scatter_decor()

	var world := Node3D.new()
	world.name = "World"
	add_child(world)
	batcher.build(world)

	_build_ocean()
	_build_water_walls()
	_spawn_clouds()
	_spawn_player()
	_build_hud()


func _exit_tree() -> void:
	lib.dispose()


func _process(delta: float) -> void:
	for cloud in _clouds:
		cloud.position.x += delta * 0.8
		if cloud.position.x > 40.0:
			cloud.position.x -= 80.0


# ---------------- 입력 ----------------

func _setup_input() -> void:
	_add_keys("move_forward", [KEY_W, KEY_UP])
	_add_keys("move_back", [KEY_S, KEY_DOWN])
	_add_keys("move_left", [KEY_A, KEY_LEFT])
	_add_keys("move_right", [KEY_D, KEY_RIGHT])
	_add_keys("sprint", [KEY_SHIFT])
	_add_keys("cam_left", [KEY_Q])
	_add_keys("cam_right", [KEY_E])
	_add_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_add_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_add_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_add_axis("move_back", JOY_AXIS_LEFT_Y, 1.0)


func _add_keys(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _add_axis(action: String, axis: JoyAxis, value: float) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)


# ---------------- 환경 ----------------

func _setup_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.42, 0.66, 0.92)
	sky_mat.sky_horizon_color = Color(0.8, 0.9, 0.97)
	sky_mat.ground_horizon_color = Color(0.8, 0.9, 0.97)
	sky_mat.ground_bottom_color = Color(0.32, 0.6, 0.7)
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# 하늘색 환경광은 풀을 청록색으로 물들여서, 중립에 가까운 따뜻한 색을 써요
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.86, 0.86, 0.9)
	env.ambient_light_energy = 0.22
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	# 에셋 아틀라스 원래 색에 가깝게 맞춘 값 (스크린샷으로 비교해서 정함)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.15
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 0.4
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	sun.shadow_opacity = 0.7
	add_child(sun)


# ---------------- 섬 만들기 ----------------

func tile_pos(x: int, z: int) -> Vector3:
	return Vector3((x - GRID * 0.5 + 0.5) * TILE, 0.0, (z - GRID * 0.5 + 0.5) * TILE)


func tile_at(x: int, z: int) -> int:
	if x < 0 or z < 0 or x >= GRID or z >= GRID:
		return T.WATER
	return tiles[x][z]


func _generate_tiles() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.08
	var half := GRID * 0.5
	tiles.resize(GRID)
	for x in GRID:
		var col: Array = []
		col.resize(GRID)
		for z in GRID:
			var dx := (x - half + 0.5) / half
			var dz := (z - half + 0.5) / half
			var d := sqrt(dx * dx + dz * dz)
			var v := 1.0 - d * 1.25 + noise.get_noise_2d(x, z) * 0.35
			var t: int = T.WATER
			if v > 0.27:
				t = T.GRASS
			elif v > 0.12:
				t = T.SAND
			col[z] = t
		tiles[x] = col
	# 시작 지점 주변은 항상 풀밭
	var c := int(GRID / 2.0)
	for x in range(c - 4, c + 5):
		for z in range(c - 4, c + 5):
			tiles[x][z] = T.GRASS
	# 화단(흙): 플로레처럼 꽃을 심을 자리
	for x in range(c + 2, c + 6):
		for z in range(c - 3, c):
			tiles[x][z] = T.DIRT
	spawn_pos = tile_pos(c - 1, c + 1) + Vector3(0, 0.2, 0)


func _xform(asset: String, pos: Vector3, yaw: float, s: float, align_top := false) -> Transform3D:
	var b := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s)
	var p := pos
	if align_top:
		var box := lib.get_aabb(asset)
		p.y -= box.end.y * s
	return Transform3D(b, p)


func _pick(list: Array) -> String:
	return list[rng.randi() % list.size()]


func _build_ground() -> void:
	var patch := FastNoiseLite.new()
	patch.seed = 11
	patch.frequency = 0.12
	for x in GRID:
		for z in GRID:
			var t := tile_at(x, z)
			var pos := tile_pos(x, z)
			var yaw := (rng.randi() % 4) * PI * 0.5
			var asset := ""
			match t:
				T.GRASS:
					asset = _pick(GRASS_ALT_BLOCKS) if patch.get_noise_2d(x, z) > 0.42 else _pick(GRASS_BLOCKS)
				T.SAND:
					asset = _pick(SAND_BLOCKS)
					pos.y = -0.06
				T.DIRT:
					asset = _pick(DIRT_BLOCKS)
					pos.y = -0.04
				_:
					# 땅에서 먼 물은 바다 평면이 대신 그려요 (폰 성능)
					if not _is_near_land(x, z, 3):
						continue
					asset = WATER_BLOCKS[0] if rng.randf() < 0.75 else WATER_BLOCKS[1]
					pos.y = WATER_TOP
			batcher.add(asset, _xform(asset, pos, yaw, WORLD_SCALE, true))


func _build_garden() -> void:
	for x in GRID:
		for z in GRID:
			if tile_at(x, z) != T.DIRT:
				continue
			var base := tile_pos(x, z) + Vector3(0, -0.04, 0)
			for i in 4:
				var off := Vector3((i % 2) * 0.5 - 0.25, 0, int(i / 2.0) * 0.5 - 0.25)
				off += Vector3(rng.randf_range(-0.06, 0.06), 0, rng.randf_range(-0.06, 0.06))
				var f := _pick(GARDEN_FLOWERS)
				batcher.add(f, _xform(f, base + off, rng.randf() * TAU, WORLD_SCALE * 1.6))


func _jitter(r: float) -> Vector3:
	return Vector3(rng.randf_range(-r, r), 0, rng.randf_range(-r, r))


func _place(asset: String, pos: Vector3, s: float) -> void:
	batcher.add(asset, _xform(asset, pos, rng.randf() * TAU, s))


func _footprint(asset: String, s: float) -> float:
	var box := lib.get_aabb(asset)
	return maxf(box.size.x, box.size.z) * s * 0.42


func _is_near_water(x: int, z: int) -> bool:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if tile_at(x + d.x, z + d.y) == T.WATER:
			return true
	return false


func _is_near_land(x: int, z: int, r: int) -> bool:
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			if tile_at(x + dx, z + dz) != T.WATER:
				return true
	return false


func _scatter_decor() -> void:
	var c := int(GRID / 2.0)
	for x in GRID:
		for z in GRID:
			var base := tile_pos(x, z)
			var near_spawn := Vector2(x - c, z - c).length() < 3.5
			match tile_at(x, z):
				T.GRASS:
					_decor_grass(base, near_spawn)
				T.SAND:
					_decor_sand(base, _is_near_water(x, z))


func _decor_grass(base: Vector3, near_spawn: bool) -> void:
	# 풀 다발은 어디든
	var tufts := rng.randi_range(0, 3)
	for i in tufts:
		_place(_pick(TUFTS), base + _jitter(0.45), WORLD_SCALE * rng.randf_range(0.9, 1.3))
	if near_spawn:
		return
	var r := rng.randf()
	if r < 0.07:
		var tree := _pick(TREES)
		var s := WORLD_SCALE * rng.randf_range(0.9, 1.2)
		_place(tree, base + _jitter(0.15), s)
		_add_cylinder(base, 0.32, 3.0)
	elif r < 0.085:
		var rock := _pick(BOULDERS)
		var s2 := WORLD_SCALE * rng.randf_range(0.45, 0.7)
		_place(rock, base + _jitter(0.1), s2)
		_add_cylinder(base, _footprint(rock, s2), 2.0)
	elif r < 0.15:
		_place(_pick(BUSHES), base + _jitter(0.25), WORLD_SCALE * rng.randf_range(1.0, 1.4))
	elif r < 0.25:
		for i in rng.randi_range(2, 4):
			_place(_pick(FLOWERS), base + _jitter(0.4), WORLD_SCALE * 1.5)
	elif r < 0.265:
		_place(_pick(MUSHROOMS), base + _jitter(0.3), WORLD_SCALE * rng.randf_range(0.6, 0.9))
	elif r < 0.3:
		_place(_pick(PEBBLES), base + _jitter(0.35), WORLD_SCALE * rng.randf_range(1.0, 1.6))


func _decor_sand(base: Vector3, near_water: bool) -> void:
	base.y = -0.06
	var r := rng.randf()
	if r < 0.035 and not near_water:
		var s := WORLD_SCALE * rng.randf_range(1.0, 1.25)
		_place(_pick(PALMS), base + _jitter(0.15), s)
		_add_cylinder(base, 0.28, 3.0)
	elif r < 0.09:
		_place(_pick(SAND_PEBBLES), base + _jitter(0.35), WORLD_SCALE * rng.randf_range(1.0, 1.6))
	elif near_water and r < 0.3:
		_place(_pick(REEDS), base + _jitter(0.3), WORLD_SCALE * rng.randf_range(1.2, 1.6))


# ---------------- 바다 · 충돌 ----------------

func _build_ocean() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.66, 0.76)
	mat.roughness = 0.25
	var mi := MeshInstance3D.new()
	mi.name = "Ocean"
	mi.mesh = plane
	mi.material_override = mat
	mi.position.y = WATER_TOP - 0.03
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _add_floor() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.name = "Floor"
	floor_body.collision_layer = 4
	floor_body.collision_mask = 0
	add_child(floor_body)
	var col := CollisionShape3D.new()
	col.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(col)


func _add_box(center: Vector3, size: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var col := CollisionShape3D.new()
	col.shape = box
	col.position = center
	walls.add_child(col)


func _add_cylinder(pos: Vector3, radius: float, height: float) -> void:
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	var col := CollisionShape3D.new()
	col.shape = cyl
	col.position = Vector3(pos.x, height * 0.5, pos.z)
	colliders.add_child(col)


## 물 타일은 보이지 않는 벽으로 막아요 (한 줄씩 이어 붙여서 개수를 줄임)
func _build_water_walls() -> void:
	for z in GRID:
		var start := -1
		for x in GRID + 1:
			var water := x == GRID or tile_at(x, z) == T.WATER
			if x < GRID and water and start == -1:
				start = x
			elif (not water or x == GRID) and start != -1:
				var a := tile_pos(start, z)
				var b := tile_pos(x - 1, z)
				var length := (x - start) * TILE
				_add_box(Vector3((a.x + b.x) * 0.5, 1.5, a.z), Vector3(length, 3.0, TILE))
				start = -1
	# 바깥 테두리
	var edge := GRID * TILE * 0.5 + 0.5
	_add_box(Vector3(0, 1.5, -edge), Vector3(GRID * TILE + 2, 3, 1))
	_add_box(Vector3(0, 1.5, edge), Vector3(GRID * TILE + 2, 3, 1))
	_add_box(Vector3(-edge, 1.5, 0), Vector3(1, 3, GRID * TILE + 2))
	_add_box(Vector3(edge, 1.5, 0), Vector3(1, 3, GRID * TILE + 2))


# ---------------- 구름 · 캐릭터 · 화면 ----------------

func _spawn_clouds() -> void:
	var holder := Node3D.new()
	holder.name = "Clouds"
	add_child(holder)
	for i in 7:
		var cloud := lib.instantiate_node(CLOUDS[i % CLOUDS.size()])
		if cloud == null:
			continue
		cloud.scale *= WORLD_SCALE * rng.randf_range(1.2, 1.8)
		cloud.position = Vector3(rng.randf_range(-40, 40), rng.randf_range(20, 24), rng.randf_range(-25, 25))
		_shadow_only(cloud)
		holder.add_child(cloud)
		_clouds.append(cloud)


func _shadow_only(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for child in n.get_children():
		_shadow_only(child)


func _spawn_player() -> void:
	player = Player.new()
	player.name = "Player"
	add_child(player)
	player.global_position = spawn_pos
	player.rotation = Vector3.ZERO

	camera_rig = CameraRig.new()
	camera_rig.name = "CameraRig"
	camera_rig.target = player
	add_child(camera_rig)
	player.camera_rig = camera_rig


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var joystick := TouchJoystick.new()
	joystick.player = player
	joystick.camera_rig = camera_rig
	layer.add_child(joystick)

	var label := Label.new()
	if DisplayServer.is_touchscreen_available():
		label.text = "Drag left side: move  ·  Pinch: zoom"
		label.add_theme_font_size_override("font_size", 22)
	else:
		label.text = "WASD / Arrows: move   Shift: run   Wheel: zoom   Q/E: rotate"
		label.add_theme_font_size_override("font_size", 16)
	label.position = Vector2(16, 12)
	label.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	layer.add_child(label)
