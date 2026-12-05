extends SceneTree
## 시작 거주지 레벨(levels/start_settlement.tscn)을 글자 지도로 한 번 구워 내는 도구.
##
## 실행: godot --headless -s res://tools/bake_start_settlement.gd
## 주의: 다시 실행하면 levels/start_settlement.tscn 을 덮어써요.
##       에디터에서 손으로 고친 뒤에는 이 도구를 다시 돌리지 말고 씬을 직접 편집하세요.
##       (씬 맨 위 노드에 baked_by_tool 메타가 있으면 아직 손대지 않은 상태)
##
## 지도 글자 (북쪽이 위):
##   ~ 바다      w 얕은 물길(지나갈 수 없음 — 나중에 생명체 능력으로)
##   . 흰 모래    , 자갈 모래   s 밝은 돌바닥(거주지)   g 자갈 길   b 옛 돌바닥(오래된 구조물)
##   d 흙 화단(화단 씬 자동 배치)   S 시작 위치(돌바닥)
##   r 작은 돌   R 큰 바위(막힘)   P 무너진 돌벽 한 칸(막힘)   e 마른 갈대   k 종자
## 세계관 v0.2: 처음부터 척박한 터전 → 유백색·회색, 식생 거의 없음.

const OUT := "res://levels/start_settlement.tscn"
const PALETTE := preload("res://assets/meshlib/nature_meshlib.tres")
const PLOT := preload("res://scenes/flower_plot.tscn")
const SPOT := preload("res://scenes/seed_spot.tscn")
const SOIL_SRC := preload("res://scenes/soil_source.tscn")
const WATER_SRC := preload("res://scenes/water_source.tscn")
const REST := preload("res://scenes/rest_spot.tscn")
const LEVEL_SCRIPT := preload("res://scripts/level.gd")

const MAP := [
	"~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~",
	"~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~",
	"~~~~~~~~~~~~~~~...,,..~~~~~~~~~~~~~~~~~~~~",
	"~~~~~~~~~~~...,,,r,,,....~~~~~www~~~~~~~~~",
	"~~~~~~~~~...,,R,,,,,,,r...~~~w...~~~~~~~~~",
	"~~~~~~~~..,,,,,,bbbbb,,,,...~w..r..~~~~~~~",
	"~~~~~~~..,,r,,bPbbbPb,,,,,..w..k...~~~~~~~",
	"~~~~~~~.,,,,,,bbbkbbb,,,R,,.w,,..e.~~~~~~~",
	"~~~~~~..,,R,,,bPbbbPb,,,,,,.w.r,,..~~~~~~~",
	"~~~~~~..,,,,,,,bbgbb,,,,,r,,w...,.~~~~~~~~",
	"~~~~~~~.,,r,k,,,,g,,,,,,,,,,w....~~~~~~~~~",
	"~~~~~~~..,,,,,,,,g,,,R,,,,..ww..~~~~~~~~~~",
	"~~~~~~~~..,,e,,,,g,,,,,,k,....~www~~~~~~~~",
	"~~~~~~~~~..,,,,,,g,,,,,,,...~~~~~~~~~~~~~~",
	"~~~~~~~~~~~..,,,,g,,r,,...~~~~~~~~~~~~~~~~",
	"~~~~~~~~~~~~..,,,g,,,,..~~~~~~~~~~~~~~~~~~",
	"~~~~~~~~~~~~~..,,g,,,..~~~~~~~~~~~~~~~~~~~",
	"~~~~~~~~~~~~..,,,g,,,,..~~~~~~~~~~~~~~~~~~",
	"~~~~~~~~~~...,,,sgs,,,,,...~~~~~~~~~~~~~~~",
	"~~~~~~~~..,,,,sssssss,,,,,...~~~~~~~~~~~~~",
	"~~~~~~~..,,r,ssssssssss,,,,,..~~~~~~~~~~~~",
	"~~~~~~..,,,,sssddsddsss,,R,,,..~~~~~~~~~~~",
	"~~~~~~..,e,,sssddsddsssss,,,,..~~~~~~~~~~~",
	"~~~~~~..,,,,ssssSssssssss,,,r,,..~~~~~~~~~",
	"~~~~~~~.,,,,sssddssssss,,,,,..~~~~~~~~~~~~",
	"~~~~~~~..,R,,sssddsssss,,,,,,..~~~~~~~~~~~",
	"~~~~~~~~..,,,,sssssss,,,,e,...~~~~~~~~~~~~",
	"~~~~~~~~~..,,,,,,,,,,,,,,,...~~~~~~~~~~~~~",
	"~~~~~~~~~~...,,,r,,,,,,,....~~~~~~~~~~~~~~",
	"~~~~~~~~~~~~.....,,,,......~~~~~~~~~~~~~~~",
	"~~~~~~~~~~~~~~~..........~~~~~~~~~~~~~~~~~",
	"~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~",
	"~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~",
]

## 종자 위치마다 줄 종자 (지도에서 k 가 나오는 순서: 위→아래, 왼→오른)
## [미정] 어떤 종자를 어디서 찾을지는 기획 논의 대상
const SEED_ORDER := [
	["special_a", 1],  # 북동쪽 물길 너머 (아직 못 감 — 나중에 생명체 능력으로)
	["special_a", 1],  # 옛 구조물 한가운데
	["basic_a", 3],    # 서쪽 자갈밭
	["basic_b", 2],    # 동쪽 길가
]
## 거주지 바로 옆 (지도 칸 x, z) — 처음 몇 걸음 만에 찾는 종자
const EXTRA_SEEDS := [["basic_c", 2, Vector2i(23, 25)]]

## 흙 더미 (지도 칸 x, z) — [미정] 어떤 흙을 어디서 얻을지는 기획 논의 대상
const SOIL_SOURCES := [
	["earth", Vector2i(11, 9)],   # 옛 구조물 서쪽: 뿌리 흙
	["water", Vector2i(9, 13)],   # 서쪽 물가: 젖은 이끼 흙
	["light", Vector2i(24, 10)],  # 동쪽 자갈밭: 반짝이 모래
	["fire", Vector2i(27, 23)],   # 거주지 동쪽 바위 옆: 따뜻한 재 흙
]
## 물 뜨는 곳 (물가 땅 칸)
const WATER_SOURCES := [Vector2i(19, 30), Vector2i(6, 22)]
## 잠자리 (거주지 서쪽 돌바닥)
const REST_CELL := Vector2i(13, 23)

var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	rng.seed = 5052
	var root := Node3D.new()
	root.name = "StartSettlement"
	root.set_script(LEVEL_SCRIPT)
	root.set_meta("baked_by_tool", true)

	var ground := _grid("Ground")
	var decor := _grid("Decor")
	root.add_child(ground)
	root.add_child(decor)
	var plots := Node3D.new()
	plots.name = "Plots"
	root.add_child(plots)
	var spots := Node3D.new()
	spots.name = "SeedSpots"
	root.add_child(spots)
	var soil_holder := Node3D.new()
	soil_holder.name = "SoilSources"
	root.add_child(soil_holder)
	var water_holder := Node3D.new()
	water_holder.name = "WaterSources"
	root.add_child(water_holder)
	var spawn := Marker3D.new()
	spawn.name = "PlayerSpawn"
	root.add_child(spawn)

	var h := MAP.size()
	var w: int = (MAP[0] as String).length()
	var ox := -int(w / 2.0)
	var oz := -int(h / 2.0)
	var k_index := 0
	for z in h:
		for x in w:
			var ch := _char(x, z)
			var gx := x + ox
			var gz := z + oz
			var top := Vector3i(gx, -1, gz)
			var above := Vector3i(gx, 0, gz)
			match ch:
				"~":
					if _near_land(x, z, 3):
						_put(ground, Vector3i(gx, -1, gz), "Block_Ice_Blue_Solid_01")  # 이름은 Ice 지만 실제로는 반투명 물 블록
				"w":
					_put(ground, Vector3i(gx, -1, gz), "Block_Ice_Cyan_Solid_01")  # 얕은 물
				".", "r", "R", "e":
					_put(ground, top, _pick(["Block_Sand_Solid_01", "Block_Sand_Solid_01", "Block_Sand_Layered_Wavy_01", "Block_Sand_Layered_Wavy_02"]))
				",", "k":
					_put(ground, top, _pick(["Block_Sand_Gravel_01", "Block_Sand_Gravel_02", "Block_Sand_Gravel_Wavy_01"]))
				"s", "S":
					_put(ground, top, _pick(["Block_Stone_Light_01", "Block_Stone_Light_02", "Block_Stone_Light_03"]))
				"g":
					_put(ground, top, "Block_Dirt_Gravel_02")
				"b", "P":
					_put(ground, top, _pick(["Block_StoneBrick_01", "Block_StoneBrick_02", "Block_StoneBrick_03", "Block_StoneBrick_04"]))
				"d":
					_put(ground, top, "Block_Dirt_Solid_01")
			# 물가 아래 절벽 채우기 (물 블록 사이로 빈 곳이 안 보이게)
			if not (ch in ["~", "w"]) and _near_water(x, z):
				_put(ground, Vector3i(gx, -2, gz), "Block_Stone_Light_02")
			match ch:
				"r":
					_put(decor, above, _pick(["Rock_PaleSand_01", "Rock_PaleSand_03", "Rock_WarmGray_02", "Rock_Gray_04", "Rock_Beige_03"]))
				"R":
					_put(decor, above, _pick(["Rock_Boulder_Gray_01", "Rock_Boulder_Gray_02", "Rock_Boulder_Gray_03", "Rock_Boulder_Gray_04"]))
				"P":
					_put(decor, above, _pick(["Block_StoneBrick_01", "Block_StoneBrick_02", "Block_StoneBrick_03"]))
				"e":
					_put(decor, above, _pick(["Plant_Reed_Gray_01", "Plant_Reed_Tan_01"]))
				".", ",":
					# 아주 드문 마른 풀·돌 — 척박하지만 완전히 죽은 땅은 아니에요
					if rng.randf() < 0.025:
						_put(decor, above, _pick(["Plant_Reed_Gray_01", "Rock_PaleSand_02", "Rock_WarmGray_04"]))
			var center := ground.map_to_local(above)
			center.y = 0.0
			if ch == "d":
				var plot := PLOT.instantiate()
				plot.name = "Plot_%d_%d" % [gx, gz]
				plot.position = center
				plots.add_child(plot)
			elif ch == "k":
				var info: Array = SEED_ORDER[k_index] if k_index < SEED_ORDER.size() else ["basic_a", 1]
				_add_spot(spots, info[0], info[1], center, "Seed_%d_%s" % [k_index, info[0]])
				k_index += 1
			elif ch == "S":
				spawn.position = center + Vector3(0, 0.2, 0)
	for extra in EXTRA_SEEDS:
		var cell: Vector2i = extra[2]
		var c3 := ground.map_to_local(Vector3i(cell.x + ox, 0, cell.y + oz))
		_add_spot(spots, extra[0], extra[1], Vector3(c3.x, 0, c3.z), "Seed_start_%s" % extra[0])

	for info in SOIL_SOURCES:
		var c: Vector2i = info[1]
		var src := SOIL_SRC.instantiate()
		src.name = "Soil_%s" % info[0]
		src.set("soil_id", StringName(info[0]))
		var p3 := ground.map_to_local(Vector3i(c.x + ox, 0, c.y + oz))
		src.position = Vector3(p3.x, 0, p3.z)
		soil_holder.add_child(src)
	for i in WATER_SOURCES.size():
		var c2: Vector2i = WATER_SOURCES[i]
		var ws := WATER_SRC.instantiate()
		ws.name = "Water_%d" % i
		var p4 := ground.map_to_local(Vector3i(c2.x + ox, 0, c2.y + oz))
		ws.position = Vector3(p4.x, 0, p4.z)
		water_holder.add_child(ws)

	var rest := REST.instantiate()
	rest.name = "RestSpot"
	var p5 := ground.map_to_local(Vector3i(REST_CELL.x + ox, 0, REST_CELL.y + oz))
	rest.position = Vector3(p5.x, 0, p5.z)
	root.add_child(rest)

	for n in [ground, decor, plots, spots, soil_holder, water_holder, spawn, rest]:
		n.owner = root
	for parent in [plots, spots, soil_holder, water_holder]:
		for child in parent.get_children():
			child.owner = root
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err == OK:
		err = ResourceSaver.save(packed, OUT)
	print("bake: ", OUT, " err=", err, " ground=", ground.get_used_cells().size(),
		" decor=", decor.get_used_cells().size(), " plots=", plots.get_child_count(), " seeds=", spots.get_child_count())
	root.free()
	quit(0 if err == OK else 1)


func _add_spot(parent: Node3D, id: String, n: int, pos: Vector3, nm: String) -> void:
	var spot := SPOT.instantiate()
	spot.name = nm
	spot.set("seed_id", StringName(id))
	spot.set("count", n)
	spot.position = pos
	parent.add_child(spot)


func _grid(nm: String) -> GridMap:
	var g := GridMap.new()
	g.name = nm
	g.mesh_library = PALETTE
	g.cell_size = Vector3.ONE
	g.cell_center_x = true
	g.cell_center_y = true
	g.cell_center_z = true
	return g


func _put(g: GridMap, cell: Vector3i, item: String) -> void:
	var id := PALETTE.find_item_by_name(item)
	if id < 0:
		push_warning("팔레트에 없는 아이템: " + item)
		return
	var orient := g.get_orthogonal_index_from_basis(Basis(Vector3.UP, (rng.randi() % 4) * PI * 0.5))
	g.set_cell_item(cell, id, orient)


func _pick(list: Array) -> String:
	return list[rng.randi() % list.size()]


func _char(x: int, z: int) -> String:
	if z < 0 or z >= MAP.size():
		return "~"
	var row: String = MAP[z]
	if x < 0 or x >= row.length():
		return "~"
	return row[x]


func _near_land(x: int, z: int, r: int) -> bool:
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if not (_char(x + dx, z + dz) in ["~", "w"]):
				return true
	return false


func _near_water(x: int, z: int) -> bool:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if _char(x + d.x, z + d.y) in ["~", "w"]:
			return true
	return false
