extends SceneTree
## 시작 거주지 레벨(levels/start_settlement.tscn)을 구워 내는 도구 — v2 (넓은 섬 · 언덕 · 계단 · 무리 지은 돌)
##
## 실행: godot --headless -s res://tools/bake_start_settlement.gd
## 주의: 다시 실행하면 levels/start_settlement.tscn 을 덮어써요.
##       에디터에서 손으로 고친 뒤에는 다시 돌리지 말고 씬을 직접 편집하세요.
##       (씬 맨 위 노드에 baked_by_tool 메타가 있으면 아직 손대지 않은 상태)
##
## 블록 고르는 기준: docs/블록_카탈로그.md (모든 블록 미리보기를 확인하고 정한 분류)
##   바닥 주력 = 바랜 갈색 흙(Dirt_*), 바닷가 = 바랜 모래(Sand_*), 높은 곳 = 회색 돌땅(Stone_Light_*)
##   옛 구조물 = StoneBrick_*, 물 = Block_Ice_*(이름과 달리 반투명 물), 계단 = Stairs_Dirt(갈색)/Stone_Light(회색)/Sand
##   바닥에 풀·갈대는 두지 않아요. 광석·마그마 블록은 쓰지 않아요(캐기 전용).
##   돌은 GridMap 이 아니라 자유 배치: 1/3 박힘 · 랜덤 회전 · 큰 돌 옆에 작은 돌 무리.
##
## 섬 모양·언덕은 고정 시드 노이즈로 만든 초안이에요. 마을·옛 구조물·화단 자리는 손으로 정한 위치.

const OUT := "res://levels/start_settlement.tscn"
const PALETTE := preload("res://assets/meshlib/nature_meshlib.tres")
const PLOT := preload("res://scenes/flower_plot.tscn")
const SPOT := preload("res://scenes/seed_spot.tscn")
const WATER_SRC := preload("res://scenes/water_source.tscn")
const NPC_SCRIPT := preload("res://scripts/npc.gd")
const DOOR_SCRIPT := preload("res://scripts/door.gd")
const LEVEL_SCRIPT := preload("res://scripts/level.gd")

const W := 66
const H := 54
const SEED := 5052
## 마을 한가운데(시작 위치), 옛 구조물 가운데 — 지도 칸 좌표
const TOWN := Vector2i(33, 31)
const RUINS := Vector2i(30, 13)
const POND := Vector2i(21, 33)
## 마을 (기획 2026-12-06): 광장 둘레에 어르신 집·상점·이웃 집, 주인공 집은 동쪽 외곽
## 집: [이름, 가운데 칸, 크기(가로, 세로), 문 방향, 벽 블록, 지붕 블록]
const HOUSES := [
	["elder", Vector2i(33, 23), Vector2i(5, 3), "S", "Block_Stone_Light_01", "Block_Dirt_Layered_02"],
	["store", Vector2i(24, 31), Vector2i(3, 4), "E", "Block_Sand_Solid_01", "Block_Dirt_Solid_01"],
	["neighbor", Vector2i(33, 39), Vector2i(4, 3), "N", "Block_Sand_Solid_01", "Block_Dirt_Layered_02"],
	["home", Vector2i(47, 31), Vector2i(4, 4), "W", "Block_Sand_Solid_01", "Block_Dirt_Layered_01"],
]
## 마을 사람 [id, 이름, 칸, 몸 색, 모자 색]
const NPCS := [
	["elder", "어르신", Vector2i(33, 27), Color(0.55, 0.5, 0.62), Color(0.85, 0.82, 0.74)],
	["shop", "상점 주인", Vector2i(27, 31), Color(0.75, 0.52, 0.38), Color(0.95, 0.85, 0.5)],
	["neighbor", "이웃", Vector2i(36, 36), Color(0.45, 0.62, 0.66), Color(0.9, 0.6, 0.55)],
]
## 주인공 집 둘레의 초록 땅 (키울 수 있는 땅)
const HOME_GREEN := [
	Vector2i(43, 34), Vector2i(44, 34), Vector2i(43, 35), Vector2i(44, 35),
	Vector2i(47, 35), Vector2i(48, 35), Vector2i(49, 35), Vector2i(48, 36),
	Vector2i(44, 28), Vector2i(44, 27),
]
const TOWN_FLAT := 17.0   # 마을은 평평하게

const DIRT_TOP := ["Block_Dirt_Gravel_01", "Block_Dirt_Gravel_02", "Block_Dirt_Gravel_01", "Block_Dirt_Gravel_02", "Block_Dirt_Solid_01"]
const DIRT_SIDE := ["Block_Dirt_Layered_01", "Block_Dirt_Layered_02"]
const SAND_TOP := ["Block_Sand_Solid_01", "Block_Sand_Gravel_01", "Block_Sand_Gravel_02", "Block_Sand_Gravel_Wavy_01"]
const SAND_SIDE := ["Block_Sand_Layered_Wavy_01", "Block_Sand_Layered_Wavy_02"]
const STONE_TOP := ["Block_Stone_Light_01", "Block_Stone_Light_02", "Block_Stone_Light_03"]
const BRICK := ["Block_StoneBrick_01", "Block_StoneBrick_02", "Block_StoneBrick_03", "Block_StoneBrick_04"]
const WATER := "Block_Ice_Blue_Solid_01"   # 이름은 Ice 지만 반투명 물 블록
const SMALL_ROCKS := ["Rock_Brown_", "Rock_Tan_", "Rock_DarkTan_", "Rock_Gray_", "Rock_WarmGray_", "Rock_Beige_"]
const BOULDERS := ["Rock_Boulder_Gray_01", "Rock_Boulder_Gray_02", "Rock_Boulder_Gray_03", "Rock_Boulder_Gray_04"]

var rng := RandomNumberGenerator.new()
var land := {}       # Vector2i -> true
var hgt := {}        # Vector2i -> 0,1,2 (걷는 윗면 높이)
var kind := {}       # Vector2i -> "dirt" | "sand" | "stone" | "brick" | "plaza" | "path"
var coast := {}      # Vector2i -> 물까지 거리
var stairs := {}     # Vector2i -> 올라가는 방향 Vector2i
var reserved := {}   # 돌·장식을 두지 않을 칸
var stairless_region := []   # 계단 없는 높은 곳 (나중에 생명체 능력으로)


func _initialize() -> void:
	rng.seed = SEED
	_shape_island()
	_heights()
	_materials()
	_green_patches()
	_place_stairs()
	var root := _build_scene()
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err == OK:
		err = ResourceSaver.save(packed, OUT)
	print("bake v2: ", OUT, " err=", err, " land=", land.size(), " stairs=", stairs.size(),
		" h1=", hgt.values().count(1), " h2=", hgt.values().count(2), " stairless=", stairless_region.size())
	root.free()
	quit(0 if err == OK else 1)


# ---------------- 지형 ----------------

func _shape_island() -> void:
	var n := FastNoiseLite.new()
	n.seed = SEED
	n.frequency = 0.07
	var c := Vector2(W * 0.5, H * 0.52)
	for z in H:
		for x in W:
			var p := Vector2(x, z)
			var d := Vector2((x - c.x) / (W * 0.44), (z - c.y) / (H * 0.45)).length()
			d += n.get_noise_2d(x, z) * 0.28
			var k := Vector2i(x, z)
			if d < 1.0 or p.distance_to(Vector2(TOWN) + Vector2(4, 0)) < TOWN_FLAT + 2.0 or p.distance_to(Vector2(RUINS)) < 7.0:
				land[k] = true
	# 연못
	for z in H:
		for x in W:
			if Vector2(x, z).distance_to(Vector2(POND)) < 2.3:
				land.erase(Vector2i(x, z))
	# 물까지 거리 (BFS)
	var q: Array[Vector2i] = []
	for k in land:
		for d in _dirs():
			if not land.has(k + d):
				coast[k] = 1
				q.append(k)
				break
	var i := 0
	while i < q.size():
		var k: Vector2i = q[i]
		i += 1
		for d in _dirs():
			var nk: Vector2i = k + d
			if land.has(nk) and not coast.has(nk):
				coast[nk] = coast[k] + 1
				q.append(nk)


func _heights() -> void:
	var n := FastNoiseLite.new()
	n.seed = SEED + 7
	n.frequency = 0.055
	for k in land:
		var v := n.get_noise_2d(k.x, k.y)
		var h := 0
		if v > 0.12 and coast[k] > 3:
			h = 1
		if v > 0.38 and coast[k] > 5:
			h = 2
		var dt := Vector2(k).distance_to(Vector2(TOWN) + Vector2(4, 0))
		if dt < TOWN_FLAT:
			h = 0
		var dr := Vector2(k - RUINS)
		if absi(dr.x) <= 4 and absi(dr.y) <= 3:
			h = 1   # 옛 구조물은 낮은 언덕 위
		hgt[k] = h
	# 외톨이 솟은 칸·꺼진 칸 다듬기
	for _pass in 3:
		for k in land:
			var hi := 0
			var lo := 9
			for d in _dirs():
				var nh: int = hgt.get(k + d, 0)
				hi = maxi(hi, nh)
				lo = mini(lo, nh)
			if hgt[k] > hi:
				hgt[k] = hi
			elif hgt[k] < lo:
				hgt[k] = lo


func _materials() -> void:
	var n := FastNoiseLite.new()
	n.seed = SEED + 13
	n.frequency = 0.12
	for k in land:
		var h: int = hgt[k]
		var t := "dirt"
		if h == 0 and coast[k] <= 2:
			t = "sand"
		elif h == 2 or (h == 1 and n.get_noise_2d(k.x, k.y) > 0.25):
			t = "stone"
		kind[k] = t
	# 옛 구조물 바닥
	for dz in range(-2, 3):
		for dx in range(-3, 4):
			if absi(dz) == 2 and absi(dx) == 3:
				continue
			kind[RUINS + Vector2i(dx, dz)] = "brick"
			reserved[RUINS + Vector2i(dx, dz)] = true
	# 마을 마당 (다진 흙) · 마을 → 옛 구조물 길 (모래 자갈)
	for k in land:
		if Vector2(k).distance_to(Vector2(TOWN) + Vector2(0.8, -0.2)) < 5.2:
			kind[k] = "plaza"
			reserved[k] = true
	for hs in HOUSES:
		for k in _house_cells(hs):
			reserved[k] = true
			kind[k] = "plaza"
		reserved[_door_front(hs)] = true
	for k in HOME_GREEN:
		kind[k] = "green"
		reserved[k] = true
	# 광장 → 집 길
	for x in range(TOWN.x + 5, 45):
		var kk := Vector2i(x, TOWN.y)
		if land.has(kk) and not reserved.has(kk):
			kind[kk] = "path"
			reserved[kk] = true
	var a := Vector2(TOWN)
	var b := Vector2(RUINS) + Vector2(0, 3)
	for s in 60:
		var p := a.lerp(b, s / 59.0)
		var k := Vector2i(roundi(p.x + sin(s * 0.35) * 1.2), roundi(p.y))
		if land.has(k) and kind[k] != "plaza" and hgt[k] == 0:
			kind[k] = "path"
			reserved[k] = true


## 초록 블록 = 식물을 키울 수 있는 땅. 일반 땅 사이에 군데군데 작은 무리로 (기획 2026-12-06)
func _green_patches() -> void:
	var cells := land.keys()
	cells.sort()
	var made := 0
	var tries := 0
	while made < 9 and tries < 1500:
		tries += 1
		var k: Vector2i = cells[rng.randi() % cells.size()]
		if kind[k] != "dirt" or reserved.has(k) or coast[k] < 3:
			continue
		var n := rng.randi_range(2, 5)
		var c := k
		for i in n:
			if land.has(c) and kind[c] == "dirt" and not reserved.has(c) and hgt[c] == hgt[k]:
				kind[c] = "green"
			c += _dirs()[rng.randi() % 4]
		made += 1


## 높이마다 이어진 언덕 덩어리를 찾아 계단을 놓아요 (덩어리마다 1~2개, 하나는 일부러 계단 없음)
func _place_stairs() -> void:
	for level in [1, 2]:
		var regions := _regions(level)
		regions.sort_custom(func(r1, r2): return r1.size() < r2.size())
		for ri in regions.size():
			var reg: Array = regions[ri]
			if level == 2 and ri == 0 and reg.size() >= 4 and stairless_region.is_empty():
				stairless_region = reg   # 가장 작은 높은 곳은 계단 없이 — 나중에 생명체 능력으로
				continue
			var cands := _stair_candidates(reg, level)
			if cands.is_empty():
				continue
			var target := Vector2(TOWN)
			cands.sort_custom(func(c1, c2): return Vector2(c1[0]).distance_to(target) < Vector2(c2[0]).distance_to(target))
			_add_stair(cands[0])
			if reg.size() > 45:
				# 큰 언덕은 반대쪽에도 하나
				var first: Vector2i = cands[0][0]
				cands.sort_custom(func(c1, c2): return Vector2(c1[0]).distance_to(Vector2(first)) > Vector2(c2[0]).distance_to(Vector2(first)))
				_add_stair(cands[0])
	if stairless_region.is_empty():
		push_warning("계단 없는 높은 곳을 못 찾았어요")


func _regions(level: int) -> Array:
	var seen := {}
	var out := []
	for k in land:
		if hgt[k] < level or seen.has(k):
			continue
		var reg := []
		var q: Array[Vector2i] = [k]
		seen[k] = true
		while not q.is_empty():
			var c: Vector2i = q.pop_back()
			reg.append(c)
			for d in _dirs():
				var nk: Vector2i = c + d
				if land.has(nk) and hgt[nk] >= level and not seen.has(nk):
					seen[nk] = true
					q.append(nk)
		out.append(reg)
	return out


func _stair_candidates(reg: Array, level: int) -> Array:
	var out := []
	var in_reg := {}
	for k in reg:
		in_reg[k] = true
	for k in reg:
		if hgt[k] != level:
			continue
		for d in _dirs():
			var a: Vector2i = k - d          # 계단 칸 (낮은 쪽)
			var back: Vector2i = a - d       # 계단 앞에서 걸어 들어오는 칸
			if not land.has(a) or not land.has(back) or in_reg.has(a):
				continue
			if hgt[a] != level - 1 or hgt[back] != level - 1 or stairs.has(a) or stairs.has(back):
				continue
			if kind[a] in ["plaza", "brick", "green"] or kind[back] == "brick":
				continue
			# 계단 양옆은 같은 높이(벽에 끼지 않게)
			var side := Vector2i(d.y, d.x)
			if hgt.get(a + side, -1) < level - 1 or hgt.get(a - side, -1) < level - 1:
				continue
			out.append([a, d])
	return out


func _add_stair(c: Array) -> void:
	var a: Vector2i = c[0]
	stairs[a] = c[1]
	reserved[a] = true
	reserved[a - c[1]] = true
	reserved[a + c[1]] = true


# ---------------- 씬 만들기 ----------------

func _build_scene() -> Node3D:
	var root := Node3D.new()
	root.name = "StartSettlement"
	root.set_script(LEVEL_SCRIPT)
	root.set_meta("baked_by_tool", true)
	var ground := _grid("Ground")
	var decor := _grid("Decor")
	root.add_child(ground)
	root.add_child(decor)
	var holders := {}
	for nm in ["Plots", "SeedSpots", "WaterSources", "Rocks", "Npcs", "Doors"]:
		var h := Node3D.new()
		h.name = nm
		root.add_child(h)
		holders[nm] = h
	var spawn := Marker3D.new()
	spawn.name = "PlayerSpawn"
	root.add_child(spawn)

	# 땅 · 물
	for z in range(-3, H + 3):
		for x in range(-3, W + 3):
			var k := Vector2i(x, z)
			var g := _g(k)
			if land.has(k):
				var h: int = hgt[k]
				for y in range(-1, h):
					var top := y == h - 1
					_put(ground, Vector3i(g.x, y, g.y), _block_for(k, top), true)
				if stairs.has(k):
					_put_stair(ground, Vector3i(g.x, h, g.y), k)
			elif _near_land(k, 3):
				_put(ground, Vector3i(g.x, -1, g.y), WATER, false)

	# 옛 구조물: 무너진 벽 기둥 (블록, 막힘)
	for off in [Vector2i(-2, -1), Vector2i(2, -1), Vector2i(-2, 1), Vector2i(2, 1)]:
		var k: Vector2i = RUINS + off
		var g := _g(k)
		_put(decor, Vector3i(g.x, hgt[k], g.y), BRICK[rng.randi() % 3], true)

	# 집 (Decor 블록 — 막혀요) · 문 · 마을 사람
	for hs in HOUSES:
		_build_house(decor, hs, root)
	for info in NPCS:
		var npc := Node3D.new()
		npc.set_script(NPC_SCRIPT)
		npc.name = "Npc_%s" % info[0]
		npc.set("npc_id", info[0])
		npc.set("display_name", info[1])
		npc.set("body_color", info[3])
		npc.set("hat_color", info[4])
		npc.position = _pos(info[2])
		holders["Npcs"].add_child(npc)
		reserved[info[2]] = true
	var hf := _door_front(HOUSES[3])
	spawn.position = _pos(hf + Vector2i(-1, 0)) + Vector3(0, 0.2, 0)   # 집 문 앞에서 시작

	# 종자 (이름은 퀘스트·저장과 맞춰요)
	_spot(holders["SeedSpots"], "Seed_start_basic_c", "basic_c", 2, _free_near(Vector2i(41, 37)))
	_spot(holders["SeedSpots"], "Seed_1_special_a", "special_a", 1, RUINS)
	var nook: Vector2i = stairless_region[stairless_region.size() / 2] if not stairless_region.is_empty() else _free_near(Vector2i(55, 10))
	_spot(holders["SeedSpots"], "Seed_0_special_a", "special_a", 1, nook)
	_spot(holders["SeedSpots"], "Seed_2_basic_a", "basic_a", 3, _free_near(Vector2i(14, 24)))
	_spot(holders["SeedSpots"], "Seed_3_basic_b", "basic_b", 2, _free_near(Vector2i(50, 30), 1))

	# 물 뜨는 곳: 연못가 · 남쪽 바닷가
	var w0 := _free_shore(POND + Vector2i(3, 0))
	var w1 := _free_shore(Vector2i(33, 48))
	for i in 2:
		var ws := WATER_SRC.instantiate()
		ws.name = "Water_%d" % i
		ws.position = _pos([w0, w1][i])
		holders["WaterSources"].add_child(ws)
	# 종자는 돌무더기 사이에 숨어 있어요
	for sp in holders["SeedSpots"].get_children():
		if sp.name != "Seed_0_special_a" and sp.name != "Seed_1_special_a":
			_cluster(holders["Rocks"], sp.position, 5, 0.7, 1.3, int(sp.position.y))
	_scatter_rocks(holders["Rocks"])

	for n in root.get_children():
		n.owner = root
		for child in n.get_children():
			child.owner = root
	return root


func _house_cells(hs: Array) -> Array:
	var c: Vector2i = hs[1]
	var sz: Vector2i = hs[2]
	var out := []
	for dz in sz.y:
		for dx in sz.x:
			out.append(c + Vector2i(dx - sz.x / 2, dz - sz.y / 2))
	return out


func _door_dir(hs: Array) -> Vector2i:
	return {"S": Vector2i(0, 1), "N": Vector2i(0, -1), "E": Vector2i(1, 0), "W": Vector2i(-1, 0)}[hs[3]]


## 문 바로 앞 바깥 칸
func _door_front(hs: Array) -> Vector2i:
	var c: Vector2i = hs[1]
	var sz: Vector2i = hs[2]
	var d := _door_dir(hs)
	var lo := c - sz / 2
	var hi := lo + sz - Vector2i.ONE
	match hs[3]:
		"S":
			return Vector2i(c.x, hi.y + 1)
		"N":
			return Vector2i(c.x, lo.y - 1)
		"E":
			return Vector2i(hi.x + 1, c.y)
	return Vector2i(lo.x - 1, c.y)


func _build_house(decor: GridMap, hs: Array, root: Node3D) -> void:
	for k in _house_cells(hs):
		var g := _g(k)
		_put(decor, Vector3i(g.x, 0, g.y), hs[4], false)
		_put(decor, Vector3i(g.x, 1, g.y), hs[4], false)
		_put(decor, Vector3i(g.x, 2, g.y), hs[5], true)
	var front := _door_front(hs)
	var d := _door_dir(hs)
	var door := Node3D.new()
	door.set_script(DOOR_SCRIPT)
	door.name = "Door_%s" % hs[0]
	door.set("door_id", hs[0])
	var fp := _pos(front)
	door.position = fp - Vector3(d.x, 0, d.y) * 0.5
	door.rotation.y = atan2(-d.x, -d.y) + PI
	root.get_node("Doors").add_child(door)


func _block_for(k: Vector2i, top: bool) -> String:
	match kind[k]:
		"sand":
			return _pick(SAND_TOP) if top else _pick(SAND_SIDE)
		"stone":
			return _pick(STONE_TOP) if top else _pick(DIRT_SIDE)
		"brick":
			return _pick(BRICK) if top else _pick(DIRT_SIDE)
		"plaza":
			return _pick(["Block_Dirt_Gravel_01", "Block_Dirt_Gravel_02"]) if top else _pick(DIRT_SIDE)  # 화단(Dirt_Solid)과 구분
		"green":
			return _pick(["Block_Grass_Green_Layered_01", "Block_Grass_Lime_Layered_01"]) if top else _pick(DIRT_SIDE)
		"path":
			return _pick(["Block_Sand_Gravel_01", "Block_Sand_Gravel_02"]) if top else _pick(DIRT_SIDE)
	return _pick(DIRT_TOP) if top else _pick(DIRT_SIDE)


func _put_stair(g: GridMap, cell: Vector3i, k: Vector2i) -> void:
	var t := "Stairs_Dirt_Straight_01"
	if kind[k] == "stone" or kind.get(k + stairs[k], "") == "stone":  # 회색 돌땅 언덕은 회색 계단
		t = "Stairs_Stone_Light_Straight_01"
	elif kind[k] == "sand":
		t = "Stairs_Sand_Straight_01"
	var id := PALETTE.find_item_by_name(t)
	var up_local := Level.stair_up_local(PALETTE, id)
	var want := Vector3(stairs[k].x, 0, stairs[k].y)
	var best := 0
	var best_dot := -2.0
	for r in 4:
		var b := Basis(Vector3.UP, r * PI * 0.5)
		var dot := (b * up_local).dot(want)
		if dot > best_dot:
			best_dot = dot
			best = r
	g.set_cell_item(cell, id, g.get_orthogonal_index_from_basis(Basis(Vector3.UP, best * PI * 0.5)))


# ---------------- 돌: 1/3 박힘 · 랜덤 회전 · 무리 ----------------

func _scatter_rocks(parent: Node3D) -> void:
	var cells := land.keys()
	cells.sort()
	var big := 0
	var small := 0
	var tries := 0
	# 큰 돌 무리: 큰 돌 1개 + 둘레에 작은 돌 3~6개
	while big < 12 and tries < 2000:
		tries += 1
		var k: Vector2i = cells[rng.randi() % cells.size()]
		if not _rock_ok(k, 2) or kind[k] == "sand":
			continue
		var c := _pos(k) + Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))
		_rock(parent, BOULDERS[rng.randi() % BOULDERS.size()], c, rng.randf_range(0.9, 1.35), true)
		_cluster(parent, c, rng.randi_range(3, 6), 0.7, 1.7, hgt[k])
		big += 1
	# 작은 돌 무리 2~5개, 아주 가끔 하나만
	tries = 0
	while small < 30 and tries < 3000:
		tries += 1
		var k: Vector2i = cells[rng.randi() % cells.size()]
		if not _rock_ok(k, 1):
			continue
		var c := _pos(k)
		var cnt := 1 if rng.randf() < 0.12 else rng.randi_range(2, 5)
		_cluster(parent, c, cnt, 0.0, 0.9, hgt[k])
		small += 1


func _cluster(parent: Node3D, center: Vector3, count: int, rmin: float, rmax: float, h: int) -> void:
	var family: String = SMALL_ROCKS[rng.randi() % SMALL_ROCKS.size()]
	for i in count:
		var ang := rng.randf() * TAU
		var r := rng.randf_range(rmin, rmax)
		var p := center + Vector3(cos(ang) * r, 0, sin(ang) * r)
		var cell := _cell_of(p)
		if not land.has(cell) or hgt[cell] != h or stairs.has(cell) or reserved.has(cell):
			continue
		# 한 무리 안에서는 비슷한 색, 가끔 다른 색 섞기
		var fam := family if rng.randf() < 0.75 else String(SMALL_ROCKS[rng.randi() % SMALL_ROCKS.size()])
		var nm := "%s%02d" % [fam, rng.randi_range(1, 5)]
		var s := rng.randf_range(0.4, 0.75) if nm.ends_with("4") or nm.ends_with("5") else rng.randf_range(0.32, 0.6)
		_rock(parent, nm, p, s, false)


func _rock(parent: Node3D, item: String, pos: Vector3, s: float, blocking: bool) -> void:
	var id := PALETTE.find_item_by_name(item)
	if id < 0:
		push_warning("팔레트에 없는 돌: " + item)
		return
	var mesh := PALETTE.get_item_mesh(id)
	var ixf := PALETTE.get_item_mesh_transform(id)
	var aabb := ixf * mesh.get_aabb()
	var hh := aabb.size.y
	var mi := MeshInstance3D.new()
	mi.name = "%s_%d" % [item, parent.get_child_count()]
	mi.mesh = mesh
	# 랜덤 회전(빙글 + 살짝 기울기) · 높이의 1/3 박힘
	var basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.2)) * Basis(Vector3.FORWARD, rng.randf_range(-0.2, 0.2))
	var sink := Transform3D(Basis(), Vector3(0, -aabb.position.y - hh / 3.0, 0))
	mi.transform = Transform3D(basis.scaled(Vector3.ONE * s), pos) * sink * ixf
	mi.set_meta("item", item)
	if blocking:
		mi.set_meta("block_radius", maxf(aabb.size.x, aabb.size.z) * s * 0.42)
	parent.add_child(mi)


func _rock_ok(k: Vector2i, margin: int) -> bool:
	if not land.has(k) or coast[k] < 2:
		return false
	for dz in range(-margin, margin + 1):
		for dx in range(-margin, margin + 1):
			var n := k + Vector2i(dx, dz)
			if reserved.has(n) or stairs.has(n) or hgt.get(n, -1) != hgt[k]:
				return false
	return true


# ---------------- 도움 함수 ----------------

func _dirs() -> Array[Vector2i]:
	return [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


func _origin() -> Vector2i:
	return Vector2i(-int(W / 2.0), -int(H / 2.0))


func _g(k: Vector2i) -> Vector2i:
	return k + _origin()


func _pos(k: Vector2i) -> Vector3:
	var g := _g(k)
	return Vector3(g.x + 0.5, hgt.get(k, 0), g.y + 0.5)


func _cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x), floori(p.z)) - _origin()


## k 근처의 빈 땅 칸 (높이 want_h, -1 이면 아무 높이)
func _free_near(k: Vector2i, want_h := -1) -> Vector2i:
	for r in range(0, 14):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var c := k + Vector2i(dx, dz)
				if not land.has(c) or reserved.has(c) or stairs.has(c):
					continue
				if want_h >= 0 and hgt[c] != want_h:
					continue
				if not stairless_region.is_empty() and stairless_region.has(c):
					continue
				reserved[c] = true
				return c
	return k


func _free_shore(k: Vector2i) -> Vector2i:
	for r in range(0, 16):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c := k + Vector2i(dx, dz)
				if land.has(c) and coast[c] == 1 and hgt[c] == 0 and not reserved.has(c) and not stairs.has(c):
					reserved[c] = true
					return c
	return k


func _spot(parent: Node3D, nm: String, id: String, n: int, k: Vector2i) -> void:
	var spot := SPOT.instantiate()
	spot.name = nm
	spot.set("seed_id", StringName(id))
	spot.set("count", n)
	spot.position = _pos(k)
	parent.add_child(spot)
	reserved[k] = true


func _grid(nm: String) -> GridMap:
	var g := GridMap.new()
	g.name = nm
	g.mesh_library = PALETTE
	g.cell_size = Vector3.ONE
	g.cell_center_x = true
	g.cell_center_y = true
	g.cell_center_z = true
	return g


func _put(g: GridMap, cell: Vector3i, item: String, random_rot: bool) -> void:
	var id := PALETTE.find_item_by_name(item)
	if id < 0:
		push_warning("팔레트에 없는 아이템: " + item)
		return
	var orient := 0
	if random_rot:
		orient = g.get_orthogonal_index_from_basis(Basis(Vector3.UP, (rng.randi() % 4) * PI * 0.5))
	g.set_cell_item(cell, id, orient)


func _pick(list: Array) -> String:
	return list[rng.randi() % list.size()]


func _near_land(k: Vector2i, r: int) -> bool:
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if land.has(k + Vector2i(dx, dz)):
				return true
	return false
