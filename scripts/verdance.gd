class_name Verdance
extends Node
## 푸르름 — 꽃을 거둘수록 화단 주변 땅이 조금씩 살아나요.
##  · 칸마다 0..1 값. 수확할 때 화단 칸과 그 주변(반경 2칸)에 조금씩 쌓여요.
##  · 값이 단계를 넘으면 그 칸의 땅 블록이 바뀌어요: 모래 → 촉촉한 흙 → 연두 풀 → 짙은 풀
##  · 푸르러진 칸의 화단은 더 잘 자라요 (FlowerPlot.growth_multiplier 가 물어봐요).
## [임시 수치] 나중에 CareRules 로 옮겨도 돼요.

signal greened(cell: Vector2i, level: int)

const GAIN_CENTER := 0.24      # 수확 1번: 화단 칸 (멀어질수록 줄어요)
const RADIUS := 3.8            # 푸르름이 번지는 반경(칸)
const LEVELS := [0.25, 0.55, 0.9]   # 단계 문턱
## 0 원래 땅 → 1 연두 싹 → 2 초록 풀 → 3 초록 풀 + 들꽃
const LEVEL_ITEMS := ["", "Block_Grass_Lime_Wavy_01", "Block_Grass_Green_Wavy_01", "Block_Grass_Green_Wavy_01"]
const MAX_BONUS := 0.3         # 가장 푸른 칸: 성장 +30%
## 이 이름으로 시작하는 땅만 바뀌어요 (옛 벽돌 구조물은 그대로)
const CONVERTIBLE := ["Block_Sand", "Block_Dirt", "Block_Grass", "Block_Stone_Light"]
## 푸르러진 칸에 가끔 돋아나는 풀·꽃 (단계별)
## 사용자 결정(2026-12-06): 바닥에는 풀을 두지 않아요 → 꺼둠. 땅 블록 색만 바뀌어요.
const SPROUTS_ENABLED := false
const SPROUTS := {
	1: ["Grass_Blade_Lime_01", "Plant_Sprout_Lime_01"],
	2: ["Grass_Blade_Green_02", "Grass_Tuft_Lime_02", "Plant_Sprout_Green_01"],
	3: ["Grass_Tuft_Green_01", "Grass_Tuft_Green_03", "Flower_Round_White_01", "Flower_Round_Yellow_01", "Plant_Sprout_Green_02"],
}

var ground: GridMap
var values := {}       # Vector2i -> float
var _original := {}    # Vector2i -> 원래 아이템 id
var _blocked := {}     # 화단·흙 더미 등이 올라간 칸 (블록은 안 바꿔요)
var decor: GridMap
var skip_cells := {}   # 삽·흙으로 바꾼 칸 (GroundTools.edits) — 덮어쓰지 않아요
var _sprouted := {}    # Vector2i -> true (우리가 심은 풀)
var _changing := {}    # Vector2i -> [땅 블록 칸, 돌고 있는 연출 수] (색이 바뀌는 중인 칸)


func _ready() -> void:
	add_to_group("verdance")


func setup(g: GridMap, d: GridMap = null) -> void:
	ground = g
	decor = d
	for grp in ["flower_plot", "soil_source", "water_source", "rest_spot"]:
		for n in get_tree().get_nodes_in_group(grp):
			_blocked[cell_of((n as Node3D).global_position)] = true


## 그 칸의 맨 위 땅 블록
func _top(c: Vector2i) -> Vector3i:
	for y in range(6, -3, -1):
		if ground.get_cell_item(Vector3i(c.x, y, c.y)) >= 0:
			return Vector3i(c.x, y, c.y)
	return Vector3i(c.x, -1, c.y)


## 나중에 생긴 화단(마을 짓기로 완성된 화단 등)의 칸도 블록을 안 바꾸게 막아요
func block_cell(pos: Vector3) -> void:
	_blocked[cell_of(pos)] = true


func cell_of(pos: Vector3) -> Vector2i:
	if ground == null:
		return Vector2i.ZERO
	var c := ground.local_to_map(ground.to_local(pos + Vector3(0, -0.5, 0)))
	return Vector2i(c.x, c.z)


## 푸르러진 땅 칸 수 (푸르름 1단계 이상) — 월드 성장 단계(EcoRules)에 써요
func green_cells() -> int:
	var n := 0
	for c in values:
		if float(values[c]) >= LEVELS[0]:
			n += 1
	return n


func value_at(pos: Vector3) -> float:
	return float(values.get(cell_of(pos), 0.0))


func level_of(v: float) -> int:
	var lv := 0
	for i in LEVELS.size():
		if v >= LEVELS[i]:
			lv = i + 1
	return lv


## 성장 배수 (1.0 ~ 1.0+MAX_BONUS)
func growth_bonus(pos: Vector3) -> float:
	return 1.0 + MAX_BONUS * clampf(value_at(pos), 0.0, 1.0)


## 꽃을 거뒀어요 → 주변이 조금 푸르러져요. 단계가 오른 칸 수를 돌려줘요.
func add_harvest(pos: Vector3, amount := 1.0) -> int:
	var c0 := cell_of(pos)
	var ups := 0
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			var c := c0 + Vector2i(dx, dz)
			# 동그랗게 퍼지고 칸마다 조금씩 달라서 네모나지 않게 (자연스러운 얼룩)
			var dist := Vector2(dx, dz).length()
			var fall := clampf(1.0 - dist / RADIUS, 0.0, 1.0)
			if fall <= 0.0:
				continue
			var n := float(absi((c.x * 92837111) ^ (c.y * 689287499)) % 1000) / 1000.0
			var gain := GAIN_CENTER * pow(fall, 1.3) * (0.65 + 0.7 * n) * amount
			var ring := int(round(dist))
			if not _is_land(c):
				continue
			var before := float(values.get(c, 0.0))
			var after := minf(1.0, before + gain)
			values[c] = after
			var lb := level_of(before)
			var la := level_of(after)
			if la > lb:
				ups += 1
				_apply_cell(c, la, true, ring * 0.08)
				greened.emit(c, la)
	return ups


func _is_land(c: Vector2i) -> bool:
	if ground == null:
		return false
	if _changing.has(c):
		return true   # 색이 바뀌는 중이라 잠깐 빈 칸 — 예전엔 꽃을 잇달아 거두면 겹치는 칸의 푸르름이 안 쌓였어요 (2026-12-18)
	var it := ground.get_cell_item(_top(c))
	if it < 0:
		return false
	if _original.has(c):
		return true
	var nm := ground.mesh_library.get_item_name(it)
	for p in CONVERTIBLE:
		if nm.begins_with(p):
			return true
	return false


## 땅 색이 바뀌는 중인 칸인가 — 그동안(1초 안쪽)은 갈거나 파거나 깔지 않아요 (ground_tools.gd).
## 예전엔 꽃을 거둔 직후 옆 칸에 흙을 깔면 뒤늦게 끝난 연출이 그 흙을 풀로 덮어 흙이 사라졌어요 (2026-12-17)
func is_changing(c: Vector2i) -> bool:
	return _changing.has(c)


## 지금 푸르름 값에 맞는 블록 번호
func _item_for(c: Vector2i) -> int:
	return _item_at(c, level_of(float(values.get(c, 0.0))))


## 그 칸이 단계 lv 일 때의 블록 번호. 처음부터 짙은 초록 땅(뿌리 흙)은 1단계(연두)로 되돌리지 않아요 —
## 예전엔 푸른 땅이 번지면 뿌리 흙 땅이 연두 땅으로 바뀌어, 삽으로 퍼면 반짝이 모래가 나왔어요 (2026-12-17)
func _item_at(c: Vector2i, lv: int) -> int:
	var orig := int(_original[c])
	if lv <= 0 or (lv == 1 and ground.mesh_library.get_item_name(orig).begins_with("Block_Grass_Green")):
		return orig
	var nid := ground.mesh_library.find_item_by_name(LEVEL_ITEMS[lv])
	return nid if nid >= 0 else orig


func _apply_cell(c: Vector2i, lv: int, animate: bool, delay := 0.0) -> void:
	if _blocked.has(c) or skip_cells.has(c) or _has_plot(c):
		return
	# 연출 중엔 그 칸이 잠깐 비어 있어서, 맨 위 칸을 다시 찾으면 아래층이 잡혀요 → 처음 찾은 칸을 그대로
	var cell: Vector3i = _changing[c][0] if _changing.has(c) else _top(c)
	if not _original.has(c):
		_original[c] = ground.get_cell_item(cell)
	var id: int = _original[c]
	if ground.mesh_library.get_item_name(id).begins_with("Block_Grass_Teal"):
		return   # 젖은 이끼 흙은 몇 칸 없어서 연두 풀로 덮지 않아요 (퍼 갈 수 있게)
	id = _item_at(c, lv)
	if not animate:
		ground.set_cell_item(cell, id, ground.get_cell_item_orientation(cell))
		_sprout(c, lv)
		return
	_changing[c] = [cell, int(_changing[c][1]) + 1 if _changing.has(c) else 1]
	# 블록이 살짝 올라왔다가 바뀌며 내려앉아요 (흙 바꾸기와 같은 느낌, 더 부드럽게)
	var world := ground.to_global(ground.map_to_local(cell))
	var mi := MeshInstance3D.new()
	mi.mesh = ground.mesh_library.get_item_mesh(id)
	var base_t := ground.mesh_library.get_item_mesh_transform(id)
	mi.transform = base_t
	var holder := Node3D.new()
	add_child(holder)
	holder.global_position = world
	holder.add_child(mi)
	holder.visible = false
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func():
		holder.visible = true
		ground.set_cell_item(cell, -1)
		Fx.burst(self, world + Vector3(0, 0.55, 0), "leaf", 0.6))
	tw.tween_property(holder, "position:y", world.y + 0.25, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(holder, "position:y", world.y, 0.28).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		# 꽃 여러 송이가 같은 칸을 잇달아 물들이면 먼저 시작한 연출이 나중에 끝나기도 해요 → 늘 지금 값의 색으로 (2026-12-17)
		ground.set_cell_item(cell, _item_for(c))
		_changing[c][1] -= 1
		if _changing[c][1] <= 0:
			_changing.erase(c)
		holder.queue_free()
		_sprout(c, lv))


## 칸마다 정해진 확률로 풀·꽃이 돋아요 (칸 좌표로 정해서 불러와도 같은 자리)
func _sprout(c: Vector2i, lv: int) -> void:
	if not SPROUTS_ENABLED:
		return
	if decor == null or not SPROUTS.has(lv):
		return
	var dcell := _top(c) + Vector3i(0, 1, 0)
	if decor.get_cell_item(dcell) >= 0 and not _sprouted.has(c):
		return  # 원래 장식이 있던 칸은 그대로
	# 칸 좌표로 정한 값이라 다시 불러와도 같은 자리에 같은 풀이 나요.
	# 단계가 오를수록 확률이 커져서, 한번 돋은 칸은 계속 자라요(싹 → 풀 → 들꽃).
	var h := absi((c.x * 73856093) ^ (c.y * 19349663))
	if h % 100 >= [0, 20, 35, 60][lv]:
		return
	var list: Array = SPROUTS[lv]
	var id := decor.mesh_library.find_item_by_name(list[h % list.size()])
	if id < 0:
		return
	decor.set_cell_item(dcell, id, [0, 10, 16, 22][(h / 7) % 4])
	_sprouted[c] = true


func _has_plot(c: Vector2i) -> bool:
	for p in get_tree().get_nodes_in_group("flower_plot"):
		if cell_of((p as Node3D).global_position) == c:
			return true
	return false


## 푸른 땅 넓히기 [제안 2026-12-09 — 사용자 요청 "꽃을 많이 키울수록 집을 중심으로 땅이 푸르게 넓어짐"]:
## origin(집 앞) 둘레의 푸른 땅에 붙은 칸부터, 집에서 가까운 순으로 count 칸까지 1단계(연두)로. can_green(칸) 이 false 면 건너뜀.
## 넓힌 칸 수를 돌려줘요
func spread(origin: Vector3, count: int, can_green: Callable) -> int:
	if count <= 0 or ground == null:
		return 0
	var o := cell_of(origin)
	var frontier := {}
	var seeds: Array = []
	for c in values:
		if float(values[c]) >= LEVELS[0]:
			seeds.append(c)
	if seeds.is_empty() or not values.has(o) or float(values.get(o, 0.0)) < LEVELS[0]:
		seeds.append(o)   # 집 앞 칸에서 시작
	for c in seeds:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if float(values.get(n, 0.0)) < LEVELS[0] and _is_land(n):
				frontier[n] = true
	if float(values.get(o, 0.0)) < LEVELS[0] and _is_land(o):
		frontier[o] = true
	var done := 0
	var guard := 0
	while done < count and not frontier.is_empty() and guard < 4000:
		guard += 1
		var best: Vector2i = frontier.keys()[0]
		var bd := INF
		for c in frontier:
			var dd := Vector2(c - o).length()
			if dd < bd:
				bd = dd
				best = c
		frontier.erase(best)
		if not can_green.call(best):
			continue
		values[best] = maxf(float(values.get(best, 0.0)), LEVELS[0] + 0.05)
		_apply_cell(best, level_of(values[best]), true, done * 0.03)
		greened.emit(best, 1)
		done += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = best + d
			if float(values.get(n, 0.0)) < LEVELS[0] and _is_land(n):
				frontier[n] = true
	return done


## 푸른 땅 칸들 (1단계 이상)
func green_list() -> Array:
	var out: Array = []
	for c in values:
		if float(values[c]) >= LEVELS[0]:
			out.append(c)
	return out


func to_dict() -> Dictionary:
	var out := {}
	for c in values:
		out["%d,%d" % [c.x, c.y]] = snappedf(values[c], 0.001)
	return out


func from_dict(d: Dictionary) -> void:
	for k in d:
		var parts := String(k).split(",")
		if parts.size() != 2:
			continue
		var c := Vector2i(int(parts[0]), int(parts[1]))
		if not _is_land(c):
			continue
		values[c] = float(d[k])
		var lv := level_of(values[c])
		if lv > 0:
			_apply_cell(c, lv, false)
