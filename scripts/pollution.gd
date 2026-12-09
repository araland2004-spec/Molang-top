class_name Pollution
extends Node3D
## 오염된 공기·물과 정화 [제안 2026-12-09 — 사용자 요청].
## - 칸(1m)마다 오염 정도 0~1. 마을 한가운데·집 둘레는 처음부터 맑고, 그 바깥 땅과 물은 처음에 오염돼 있어요.
## - 마을 사람(그룹 npc)·동물(그룹 wild_animal)은 둘레를 저절로 맑게 하고, 주인공은 '맑게 하기' 상호작용으로 맑게 해요.
## - 마른 포자뭉치(그룹 wild_critter, CritterData 「오염」)는 둘레를 다시 탁하게 해요.
## - 싸움은 없어요. 오염된 공기 속에서는 걸음이 느려지고(달리기 안 됨) 화면이 뿌예져요.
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
var _mm: MultiMesh
var _dirty := true
var _vis_t := 0.0
var _tick_t := 0.0
var _pending := 0.0     # 아직 반영 안 한 게임 속 분
var _pl := 0.0          # 주인공 자리 오염 (부드럽게)
var _hint_day := -1
var _total_air := 0.0
var _total_water := 0.0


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
	_collect(town, home)
	_build_visual()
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
	if d <= 0.0:
		return 0.0
	return clampf(d / maxf(rules.ramp_width, 0.01), 0.0, 1.0) * rules.start_level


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
	_mm.instance_count = _order.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	for i in _order.size():
		var k: Vector2i = _order[i]
		var b := Basis(Vector3.UP, rng.randf() * TAU)
		var y: float = heights[k] + (0.0 if water.has(k) else rng.randf_range(-0.08, 0.12))
		_mm.set_instance_transform(i, Transform3D(b, Vector3(k.x + 0.5, y, k.y + 0.5)))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Haze"
	mi.multimesh = _mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_refresh_visual()


func _refresh_visual() -> void:
	_dirty = false
	if _mm == null:
		return
	for i in _order.size():
		var k: Vector2i = _order[i]
		var v: float = cells[k]
		var base := rules.water_color if water.has(k) else rules.air_color
		_mm.set_instance_color(i, Color(base.r, base.g, base.b, base.a * v))


# ---------------- 맑게 하기 · 다시 탁해지기 ----------------

## center 둘레 radius(m) 안의 칸 오염을 amount 만큼 줄여요(음수면 늘어요). 가장자리는 덜 바뀌어요. 바뀐 양의 합을 돌려줘요
func apply(center: Vector3, radius: float, amount: float) -> float:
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
			var nv := clampf(old - amount * f, 0.0, 1.0)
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
	return {"text": "맑게 하기 — 둘레의 탁한 공기·물 (%d%%)" % int(round(v * 100.0)), "value": v}


func purify_player(p: Vector3, incense := false) -> String:
	var got := apply(p, rules.incense_radius if incense else rules.player_purify_radius, rules.player_purify_amount)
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
		if apply((p as Node3D).global_position, rad, rate * hours) > 0.0:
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
		target = value_at(pl.global_position)
	_pl = lerpf(_pl, target, 1.0 - exp(-3.0 * delta))
	var thr := rules.discomfort_threshold
	var t := clampf((_pl - thr) / maxf(1.0 - thr, 0.01), 0.0, 1.0)
	pl.move_multiplier = lerpf(1.0, rules.slow_at_full, t)
	pl.can_run = _pl <= rules.no_run_above
	if hud:
		hud.call("set_haze", t * rules.haze_at_full, rules.haze_color)
	# 하루에 한 번, 처음 탁한 공기에 들어서면 알려 줘요 [제안 임시 문장]
	var clock: GameClock = main.get("clock")
	if t > 0.35 and clock and _hint_day != clock.day_index and hud:
		_hint_day = clock.day_index
		hud.call("toast", "공기가 탁해서 걸음이 무거워요 — %s 로 둘레를 맑게 할 수 있어요" % InputHints.key("interact"), 4.5)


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
		if not water.has(k) and float(start[k]) >= rules.start_level * 0.9:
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
	return {"cells": out}


func from_dict(d: Dictionary) -> void:
	cells = start.duplicate()
	var src: Dictionary = d.get("cells", {})
	for key in src:
		var parts := String(key).split(",")
		if parts.size() != 2:
			continue
		var k := Vector2i(int(parts[0]), int(parts[1]))
		if cells.has(k):
			cells[k] = clampf(float(src[key]), 0.0, 1.0)
	_dirty = true
	changed.emit()
