class_name Pollution
extends Node3D
## 오염된 공기·물과 정화 [제안 2026-12-09 — 사용자 요청].
## - 칸(1m)마다 오염 정도 0~1. 마을 한가운데·집 둘레는 처음부터 맑고, 그 바깥 땅과 물은 처음에 오염돼 있어요.
## - 마을 사람(그룹 npc)·동물(그룹 wild_animal)은 둘레를 저절로 맑게 하고, 주인공은 '맑게 하기' 상호작용으로 맑게 해요.
## - 마른 포자뭉치(그룹 wild_critter, CritterData 「오염」)는 둘레를 다시 탁하게 해요.
## - 싸움은 없어요. 오염된 공기 속에서는 걸음이 느려지고(달리기 안 됨) 화면이 뿌예져요.
## - 짙은 탁기(레벨 HazeZones, 탁함 1 넘음)는 벽처럼 길을 막아요. 주인공 혼자선 못 맑히고, 핀 꽃·푸른 땅·맑음의 향만 맑혀요.
## - 꽃이 피고 거둘 때마다 '푸른 땅 점수'가 쌓이고, 아침마다 집 앞부터 맑은 땅으로 푸른 땅이 넓어져요(푸른 땅 둘레도 맑아짐).
## 규칙·수치는 data/rules/pollution_rules.tres. 저장은 처음과 달라진 칸만 (`to_dict`).

signal changed

const RULES_PATH := "res://data/rules/pollution_rules.tres"
const TICK := 0.25   # 마을 사람·동물·포자뭉치 효과를 모아서 계산하는 간격 (실제 초)

var rules: PollutionRules
var level: Level
var main: Node
var cells := {}      # Vector2i → 지금 오염 (0~1)
var start := {}      # Vector2i → 처음 오염
var water := {}      # Vector2i → true (물 칸)
var heights := {}    # Vector2i → 안개 조각 높이

var _order: Array = []
var _inst: Array = []   # [칸, 층] — 짙은 탁기 칸은 층을 쌓아 벽처럼 보여요
const DEEP_LAYERS := [0.0, 0.7, 1.4, 2.1]
var _mm: MultiMesh
var _dirty := true
var _vis_t := 0.0
var _tick_t := 0.0
var _pending := 0.0     # 아직 반영 안 한 게임 속 분
var _pl := 0.0          # 주인공 자리 오염 (부드럽게)
var _hint_day := -1
var _total_air := 0.0
var _total_water := 0.0
var green_points := 0       # 푸른 땅 점수 (저장)
var _blocked := {}          # 지금 벽인 칸
var _wall_body: StaticBody3D
var _wall_hint_t := 0.0
var _home := Vector3.ZERO


func _ready() -> void:
	add_to_group("pollution")


func setup(m: Node, lvl: Level, town: Vector3, home: Vector3) -> void:
	main = m
	level = lvl
	rules = load(RULES_PATH) as PollutionRules
	if rules == null:
		rules = PollutionRules.new()
	if not rules.enabled:
		return
	_home = home
	_collect(town, home)
	_build_visual()
	_wall_body = StaticBody3D.new()
	_wall_body.name = "HazeWalls"
	add_child(_wall_body)
	_rebuild_walls()
	_spawn_animals()
	var clock: GameClock = main.get("clock")
	if clock:
		clock.time_advanced.connect(func(mins: float):
			if not bool(main.get("_sleeping")):
				_pending += mins)


func is_on() -> bool:
	return rules != null and rules.enabled and not cells.is_empty()


# ---------------- 칸 모으기 ----------------

func _start_value(p: Vector3, town: Vector3, home: Vector3) -> float:
	var dt := Vector2(p.x - town.x, p.z - town.z).length() - rules.clean_town_radius
	var dh := Vector2(p.x - home.x, p.z - home.z).length() - rules.clean_home_radius
	var d := minf(dt, dh)
	var v := 0.0 if d <= 0.0 else clampf(d / maxf(rules.ramp_width, 0.01), 0.0, 1.0) * rules.start_level
	for z in get_tree().get_nodes_in_group("haze_zone"):
		v = maxf(v, float(z.call("value_at", p)))
	return v


func _collect(town: Vector3, home: Vector3) -> void:
	for k: Vector2i in level.walkable_heights:
		var v := _start_value(Vector3(k.x + 0.5, 0, k.y + 0.5), town, home)
		if v > 0.0:
			start[k] = v
			heights[k] = float(level.walkable_heights[k]) + 0.45
			_total_air += v
	if rules.pollute_water:
		var lib := level.ground.mesh_library
		for c: Vector3i in level.ground.get_used_cells():
			var k := Vector2i(c.x, c.z)
			if level.walkable_heights.has(k) or start.has(k) or c.y != level.top_y(c.x, c.z):
				continue
			var it := level.ground.get_cell_item(c)
			if it < 0 or not lib.get_item_name(it).begins_with("Block_Ice_"):
				continue
			var v2 := _start_value(Vector3(k.x + 0.5, 0, k.y + 0.5), town, home)
			if v2 > 0.0:
				start[k] = v2
				water[k] = true
				heights[k] = float(c.y) + 1.0 - 0.33 + 0.03   # 물 블록은 1/3 내려가 있어요
				_total_water += v2
	cells = start.duplicate()
	_order = start.keys()
	_order.sort()


## 새로 하기 — 처음 오염으로
func reset() -> void:
	cells = start.duplicate()
	green_points = 0
	_rebuild_walls()
	_pending = 0.0
	_dirty = true
	changed.emit()


# ---------------- 모습: 오염된 공기는 옅은 안개 조각, 오염된 물은 탁한 빛 ----------------

func _build_visual() -> void:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = tex
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.9, 1.9)
	pm.material = mat
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = pm
	_inst = []
	for k in _order:
		var layers := DEEP_LAYERS.size() if float(start[k]) > 1.0 else 1
		for li in layers:
			_inst.append([k, li])
	_mm.instance_count = _inst.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	for i in _inst.size():
		var k: Vector2i = _inst[i][0]
		var li: int = _inst[i][1]
		var b := Basis(Vector3.UP, rng.randf() * TAU)
		var y: float = heights[k] + (0.0 if water.has(k) and li == 0 else rng.randf_range(-0.08, 0.12)) + DEEP_LAYERS[li]
		var sc := 1.0 + 0.25 * li
		_mm.set_instance_transform(i, Transform3D(b.scaled(Vector3(sc, 1, sc)), Vector3(k.x + 0.5, y, k.y + 0.5)))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Haze"
	mi.multimesh = _mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_refresh_visual()


## 물이던 칸에 땅길이 드러났어요(생명체 물길) → 탁한 물빛 대신 땅 위 안개로.
## 예전엔 안개가 물 높이에 남아 땅 밑에 가려져서, 땅길만 맑아 보이는데 걸음은 무거웠어요 (2026-12-18)
func water_became_land(list: Array) -> void:
	if not is_on():
		return
	var moved := {}
	for k: Vector2i in list:
		if not water.has(k) or not level.walkable_heights.has(k):
			continue
		water.erase(k)
		_total_water -= float(start[k])
		_total_air += float(start[k])
		var h := float(level.walkable_heights[k]) + 0.45
		moved[k] = h - float(heights[k])
		heights[k] = h
	for i in _inst.size():
		if moved.has(_inst[i][0]):
			_mm.set_instance_transform(i, _mm.get_instance_transform(i).translated(Vector3(0, moved[_inst[i][0]], 0)))
	_dirty = true


func _refresh_visual() -> void:
	_dirty = false
	_rebuild_walls()
	if _mm == null:
		return
	for i in _inst.size():
		var k: Vector2i = _inst[i][0]
		var li: int = _inst[i][1]
		var v: float = cells[k]
		var base := rules.water_color if water.has(k) and li == 0 else rules.air_color
		if li > 0:
			# 위층 안개: 짙은 탁기일 때만 보여요
			var dl := clampf((v - 1.0) / 0.6, 0.0, 1.0)
			var dc := rules.air_color.darkened(0.2)
			_mm.set_instance_color(i, Color(dc.r, dc.g, dc.b, 0.75 * dl))
		elif v > 1.0:
			# 짙은 탁기: 더 짙고 어두운 보랏빛
			var deep := clampf((v - 1.0) / 1.0, 0.0, 1.0)
			base = base.darkened(0.25 * deep)
			_mm.set_instance_color(i, Color(base.r, base.g, base.b, lerpf(base.a, 0.9, deep)))
		else:
			_mm.set_instance_color(i, Color(base.r, base.g, base.b, base.a * v))


# ---------------- 맑게 하기 · 다시 탁해지기 ----------------

## center 둘레 radius(m) 안의 칸 오염을 amount 만큼 줄여요(음수면 늘어요). 가장자리는 덜 바뀌어요. 바뀐 양의 합을 돌려줘요
## strong = 짙은 탁기(1 넘음)도 맑힘 (핀 꽃·푸른 땅·맑음의 향). 주인공 혼자 맑게 하기는 strong 이 아니라 짙은 칸은 그대로
func apply(center: Vector3, radius: float, amount: float, strong := false) -> float:
	if radius <= 0.0 or amount == 0.0 or cells.is_empty():
		return 0.0
	var r := ceili(radius)
	var cx := floori(center.x)
	var cz := floori(center.z)
	var total := 0.0
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var k := Vector2i(cx + dx, cz + dz)
			if not cells.has(k):
				continue
			var d := Vector2(k.x + 0.5 - center.x, k.y + 0.5 - center.z).length()
			if d > radius:
				continue
			var f := 1.0 - 0.7 * (d / radius) * (d / radius)
			var old: float = cells[k]
			if amount > 0.0 and old > 1.0 and not strong:
				continue
			var nv := clampf(old - amount * f, 0.0, maxf(1.0, old))
			if nv != old:
				cells[k] = nv
				total += absf(old - nv)
	if total > 0.0:
		_dirty = true
	return total


func value_at(p: Vector3) -> float:
	return float(cells.get(Vector2i(floori(p.x), floori(p.z)), 0.0))


## 둘레(1.5m 안, 물 포함)에서 가장 짙은 오염
func nearby_max(p: Vector3, radius := 1.5) -> float:
	var best := 0.0
	var r := ceili(radius)
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var k := Vector2i(floori(p.x) + dx, floori(p.z) + dz)
			if cells.has(k) and Vector2(k.x + 0.5 - p.x, k.y + 0.5 - p.z).length() <= radius:
				best = maxf(best, cells[k])
	return best


## 주인공 '맑게 하기' 안내 (오염이 충분할 때만). 맑음의 향을 들고 있으면 넓게 맑게 하기
func prompt_at(p: Vector3, incense := false) -> Dictionary:
	if not is_on():
		return {}
	if incense:
		var vi := nearby_max(p, rules.incense_radius)
		if vi < 0.05:
			return {}
		return {"text": "맑음의 향 피우기 — 둘레 %dm 를 맑게 해요" % int(rules.incense_radius), "value": vi, "incense": true}
	var v := nearby_max(p)
	if v < rules.player_prompt_threshold:
		return {}
	if _light_max(p) < rules.player_prompt_threshold:
		# 둘레가 짙은 탁기뿐이면 혼자서는 못 맑혀요
		return {"text": "짙은 탁기 — 혼자서는 맑힐 수 없어요 (핀 꽃·푸른 땅·맑음의 향)", "value": v, "deep": true}
	var lv := _light_max(p)
	var deep_note := " · 짙은 탁기는 그대로" if v > 1.0 else ""
	return {"text": "맑게 하기 — 둘레의 탁한 공기·물 (%d%%)%s" % [int(round(lv * 100.0)), deep_note], "value": lv}


## 둘레(1.5m 안)에서 짙은 탁기를 뺀 가장 짙은 탁함
func _light_max(p: Vector3) -> float:
	var best := 0.0
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var k := Vector2i(floori(p.x) + dx, floori(p.z) + dz)
			if cells.has(k) and float(cells[k]) <= 1.0 and Vector2(k.x + 0.5 - p.x, k.y + 0.5 - p.z).length() <= 1.5:
				best = maxf(best, cells[k])
	return best


func purify_player(p: Vector3, incense := false) -> String:
	var got := apply(p, rules.incense_radius if incense else rules.player_purify_radius, rules.player_purify_amount * (2.0 if incense else 1.0), incense)
	if incense:
		changed.emit()
		return "맑음의 향이 퍼지자 넓은 둘레가 맑아졌어요"   # [제안 임시 문장]
	changed.emit()
	if got <= 0.0:
		return "둘레는 이미 맑아요"
	return "숨을 고르자 둘레의 공기와 물이 맑아졌어요"   # [제안 임시 문장]


func _process(delta: float) -> void:
	if not is_on():
		return
	_tick_t -= delta
	if _tick_t <= 0.0:
		_tick_t = TICK
		if _pending > 0.0:
			_tick(_pending)
			_pending = 0.0
	_vis_t -= delta
	if _dirty and _vis_t <= 0.0:
		_vis_t = 0.4
		_refresh_visual()
	_update_player(delta)


## 모아 둔 게임 속 시간만큼: 마을 사람·동물은 맑게, 포자뭉치는 탁하게
func _tick(mins: float) -> void:
	var hours := mins / 60.0
	var any := false
	for n in get_tree().get_nodes_in_group("npc"):
		if (n as Node3D).is_inside_tree() and apply((n as Node3D).global_position, rules.resident_radius, rules.resident_rate_per_hour * hours) > 0.0:
			any = true
	for a in get_tree().get_nodes_in_group("wild_animal"):
		var ad: AnimalData = a.get("data")
		if ad and apply((a as Node3D).global_position, ad.purify_radius, ad.purify_rate_per_hour * hours) > 0.0:
			any = true
	# 핀 꽃은 둘레를 강하게 맑게 해요 (등급이 높을수록 넓고 세게) [2026-12-09 사용자 요청]
	for p in get_tree().get_nodes_in_group("flower_plot"):
		if int(p.get("stage")) != FlowerPlot.Stage.BLOOM:
			continue
		var g := clampi(int(p.get("bloom_grade")), 1, 3) - 1
		var rad := rules.bloom_purify_radius[g] if g < rules.bloom_purify_radius.size() else 3.0
		var rate := rules.bloom_purify_rate_per_hour[g] if g < rules.bloom_purify_rate_per_hour.size() else 0.8
		if apply((p as Node3D).global_position, rad, rate * hours, true) > 0.0:
			any = true
	for c in get_tree().get_nodes_in_group("wild_critter"):
		var cd: CritterData = c.get("data")
		if cd and cd.pollute_radius > 0.0 and cd.pollute_rate_per_hour > 0.0 and not bool(c.get("_gone")):
			if apply((c as Node3D).global_position, cd.pollute_radius, -cd.pollute_rate_per_hour * hours) > 0.0:
				any = true
	if any:
		changed.emit()


## 주인공 자리의 불편함: 걸음이 느려지고, 짙으면 달릴 수 없고, 화면이 뿌예져요
func _update_player(delta: float) -> void:
	var pl: Player = main.get("player")
	var hud = main.get("hud")
	if pl == null:
		return
	var target := 0.0
	if main.get("mode") == "play" and not bool(main.get("indoors")) and not bool(main.get("_sleeping")):
		target = minf(value_at(pl.global_position), 1.0)
	_pl = lerpf(_pl, target, 1.0 - exp(-3.0 * delta))
	var thr := rules.discomfort_threshold
	var t := clampf((_pl - thr) / maxf(1.0 - thr, 0.01), 0.0, 1.0)
	pl.move_multiplier = lerpf(1.0, rules.slow_at_full, t)
	pl.can_run = _pl <= rules.no_run_above
	if hud:
		hud.call("set_haze", t * rules.haze_at_full, rules.haze_color)
	_wall_hint_t = maxf(0.0, _wall_hint_t - delta)
	if hud and _wall_hint_t <= 0.0 and main.get("mode") == "play" and pl.get_move_input().length() > 0.3:
		var f := pl.facing()
		if is_blocked(pl.global_position + Vector3(f.x, 0, f.y) * 0.8):
			_wall_hint_t = 8.0
			hud.call("toast", "짙은 탁기가 길을 막고 있어요 — 핀 꽃과 푸른 땅이 맑혀 주면 지나갈 수 있어요", 4.5)
	# 하루에 한 번, 처음 탁한 공기에 들어서면 알려 줘요 [제안 임시 문장]
	var clock: GameClock = main.get("clock")
	if t > 0.35 and clock and _hint_day != clock.day_index and hud:
		_hint_day = clock.day_index
		# 지금 알림 뒤에 — 예전엔 아침에 집을 나서자마자 떠서 아침 소식(비·밤사이 핀 꽃)이나 '새 종자 발견!' 을 덮었어요 (2026-12-18)
		hud.call("toast_news", "공기가 탁해서 걸음이 무거워요 — 둘레를 맑게 하려면 %s" % InputHints.key("interact"), 4.5,
			"haze", func(): return _pl > rules.discomfort_threshold)   # 밀렸다가 맑은 곳·집에서 뜨지 않게 (2026-12-20)


## 마을 둘레가 얼마나 맑아졌는지 (%) — 수첩 마을 탭
func clean_percent(of_water: bool) -> int:
	var total := _total_water if of_water else _total_air
	if total <= 0.0:
		return 100
	var now := 0.0
	for k in cells:
		if water.has(k) == of_water:
			now += float(cells[k])
	return clampi(int(round(100.0 * (1.0 - now / total))), 0, 100)


# ---------------- 동물 ----------------

func _spawn_animals() -> void:
	for a in get_tree().get_nodes_in_group("wild_animal"):
		a.queue_free()
	var land: Array = []
	for k in _order:
		if not water.has(k) and float(start[k]) >= rules.start_level * 0.9 and float(start[k]) <= 1.0:
			var top := level.ground.get_cell_item(Vector3i(k.x, level.top_y(k.x, k.y), k.y))
			var nm := level.ground.mesh_library.get_item_name(top) if top >= 0 else ""
			if not nm.begins_with("Stairs_"):
				land.append(k)
	if land.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 7171
	var used := {}
	for res in rules.animals:
		var ad := res as AnimalData
		if ad == null:
			continue
		var n := 0
		var tries := 0
		while n < ad.count and tries < 400:
			tries += 1
			var k: Vector2i = land[rng.randi() % land.size()]
			if used.has(k):
				continue
			var far := true
			for u in used:
				if Vector2(u - k).length() < 6.0:
					far = false
					break
			if not far:
				continue
			used[k] = true
			var w := WildAnimal.new()
			w.data = ad
			w.level = level
			w.pollution = self
			w.name = "Animal_%s_%d" % [ad.id, n]
			w.seed_value = rng.randi()
			add_child(w)
			w.global_position = Vector3(k.x + 0.5, float(level.walkable_heights[k]), k.y + 0.5)
			w.home = w.global_position
			n += 1


# ---------------- 저장 ----------------

func to_dict() -> Dictionary:
	var out := {}
	for k: Vector2i in cells:
		if absf(float(cells[k]) - float(start[k])) > 0.005:
			out["%d,%d" % [k.x, k.y]] = snappedf(float(cells[k]), 0.01)
	return {"cells": out, "green_points": green_points}


func from_dict(d: Dictionary) -> void:
	cells = start.duplicate()
	var src: Dictionary = d.get("cells", {})
	for key in src:
		var parts := String(key).split(",")
		if parts.size() != 2:
			continue
		var k := Vector2i(int(parts[0]), int(parts[1]))
		if cells.has(k):
			cells[k] = clampf(float(src[key]), 0.0, maxf(1.0, float(start[k])))
	green_points = int(d.get("green_points", 0))
	_dirty = true
	_rebuild_walls()
	changed.emit()


# ---------------- 짙은 탁기 벽 ----------------

func is_blocked(p: Vector3) -> bool:
	return _blocked.has(Vector2i(floori(p.x), floori(p.z)))


## 벽 칸이 바뀌었을 때만 충돌 상자를 다시 만들어요
func _rebuild_walls() -> void:
	if _wall_body == null:
		return
	var now := {}
	for k: Vector2i in cells:
		if not water.has(k) and float(cells[k]) > rules.wall_above:
			now[k] = true
	if now.size() == _blocked.size() and now.keys().all(func(k): return _blocked.has(k)):
		return
	_blocked = now
	for c in _wall_body.get_children():
		c.queue_free()
	var box := BoxShape3D.new()
	box.size = Vector3(1, 3, 1)
	for k: Vector2i in _blocked:
		var cs := CollisionShape3D.new()
		cs.shape = box
		cs.position = Vector3(k.x + 0.5, float(level.walkable_heights.get(k, 0)) + 1.5, k.y + 0.5)
		_wall_body.add_child(cs)
	# 예전엔 벽이 걷혀도 길 찾기는 처음 벽을 그대로 기억해서, 생명체가 그 너머로는 걸어오지 못하고
	# 9m 넘게 벌어질 때마다 순간 이동만 했어요 (2026-12-18)
	level.forget_nav.call_deferred()


# ---------------- 푸른 땅 넓히기 ----------------

## 꽃이 피었을 때·거뒀을 때 (main.gd 가 불러요)
func add_green_points(harvest: bool, grade: int) -> void:
	if not is_on():
		return
	var n := rules.green_points_per_harvest if harvest else rules.green_points_per_bloom
	green_points += n * (2 if grade >= 3 else 1)


## 아침마다: 점수만큼 집 앞부터 맑은 땅으로 푸른 땅이 넓어지고, 푸른 땅 둘레가 맑아져요. 넓어진 칸 수를 돌려줘요
func on_new_day(verdance: Verdance) -> int:
	if not is_on() or verdance == null:
		return 0
	var grown := 0
	var want := mini(green_points, rules.green_max_per_day)
	if want > 0:
		grown = verdance.spread(_home, want, func(c: Vector2i) -> bool:
			return float(cells.get(c, 0.0)) <= rules.green_needs_clean)
		green_points -= grown
	for c: Vector2i in verdance.green_list():
		apply(Vector3(c.x + 0.5, 0, c.y + 0.5), rules.green_purify_radius, rules.green_purify_per_day, true)
	_dirty = true
	changed.emit()
	return grown
