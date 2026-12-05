class_name FlowerPlot
extends Node3D
## 화단 한 칸 (꽃밭의 플로레처럼 돌보기).
##   비어 있음 → 종자 → 새싹 → 봉오리 → 개화 → (수확) → 비어 있음
##   - 물: 심은 뒤 수분이 줄어요. 0 이면 성장이 멈추고, 오래 마르면 시들어요.
##   - 잡초: 가끔 나요. 성장이 느려지고, 빈 화단이면 뽑아야 심을 수 있어요.
##   - 흙: 빈 화단에 다른 흙을 깔 수 있어요 (블록이 톡 올라왔다 또잉 하고 바뀜). 종자가 좋아하는 흙이면 빨리 자라요.
## 규칙 수치는 data/rules/care_rules.tres, 흙은 data/soils, 종자는 data/seeds ([미정] 임시값).
## 레벨 씬에서 Plots 아래, 흙 블록이 있는 칸 위(높이 0)에 놓으면 돼요.

signal stage_changed(plot: FlowerPlot, stage: int)

enum Stage { EMPTY, SEEDED, SPROUT, BUD, BLOOM }

const PALETTE := preload("res://assets/meshlib/nature_meshlib.tres")
## 화단에서는 팔레트 원래 크기보다 조금 키워서 보여줘요
const PLANT_MUL := 1.25
const WEED_ITEMS := ["Grass_Tuft_Green_02", "Grass_Tuft_Lime_02", "Grass_Tuft_Green_03"]

var stage: int = Stage.EMPTY
var planted: SeedData
var soil: SoilData
var moisture := 0.0      # 0..1
var dry_time := 0.0      # 수분 0 으로 지낸 시간
var has_weed := false

var _timer := 0.0
var _visual: MeshInstance3D
var _weed: MeshInstance3D
var _wet: MeshInstance3D
var _wet_mat: StandardMaterial3D
var _mound: MeshInstance3D
var _pop := 0.0
var _swapping := false
var _state: GameState


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("flower_plot")
	_visual = MeshInstance3D.new()
	_visual.name = "Plant"
	add_child(_visual)
	_weed = MeshInstance3D.new()
	_weed.name = "Weed"
	_weed.visible = false
	add_child(_weed)
	# 젖은 흙 표시 (수분만큼 어두워져요)
	_wet = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.92, 0.92)
	_wet.mesh = pm
	_wet_mat = StandardMaterial3D.new()
	_wet_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wet_mat.albedo_color = Color(0.16, 0.11, 0.08, 0.0)
	_wet_mat.roughness = 0.4
	_wet.material_override = _wet_mat
	_wet.position.y = 0.012
	_wet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_wet)
	# 종자를 심은 흙 둔덕
	_mound = MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = 0.28
	m.height = 0.14
	_mound.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.4, 0.29, 0.21)
	mat.roughness = 1.0
	_mound.material_override = mat
	_mound.visible = false
	add_child(_mound)


## main.gd 가 시작할 때 불러요 (규칙·흙 정보 연결)
func setup(state: GameState) -> void:
	_state = state
	var g := _ground()
	if g and soil == null:
		var item := g.get_cell_item(_ground_cell())
		soil = state.soil_for_item(g.mesh_library.get_item_name(item)) if item >= 0 else state.get_soil(&"barren")


func _rules() -> CareRules:
	return _state.rules if _state else null


func _process(delta: float) -> void:
	var r := _rules()
	if r == null:
		return
	# 잡초
	if not has_weed and not _swapping and stage != Stage.BLOOM and randf() < r.weed_chance_per_second * delta:
		_set_weed(true)
	# 수분·성장
	if stage != Stage.EMPTY:
		var drain := delta / maxf(r.seconds_to_dry, 0.1) * (soil.drain_multiplier if soil else 1.0)
		moisture = maxf(0.0, moisture - drain)
		if moisture <= 0.0 and stage != Stage.BLOOM:
			dry_time += delta
			if r.seconds_dry_to_wither > 0.0 and dry_time >= r.seconds_dry_to_wither:
				_wither()
				return
		else:
			dry_time = 0.0
		if stage != Stage.BLOOM and planted and moisture > 0.0:
			_timer += delta * growth_multiplier()
			if _timer >= _stage_time():
				_timer = 0.0
				_set_stage(stage + 1)
	_wet_mat.albedo_color.a = moisture * 0.45
	# 마르면 처지는 모습
	var droop := 0.35 if (stage != Stage.EMPTY and stage != Stage.BLOOM and moisture <= 0.0) else 0.0
	_visual.rotation.x = lerpf(_visual.rotation.x, droop, delta * 3.0)
	if _pop > 0.0:
		_pop = maxf(0.0, _pop - delta * 3.0)
		_visual.scale = Vector3.ONE * _plant_scale() * (1.0 + sin(_pop * PI) * 0.25)


## 성장 속도 배율 (흙 궁합 × 잡초)
func growth_multiplier() -> float:
	var r := _rules()
	if r == null or planted == null:
		return 1.0
	var m := r.barren_soil_multiplier
	var el: StringName = soil.element if soil else &"none"
	if planted.preferred_soil != &"none" and el == planted.preferred_soil:
		m = r.preferred_soil_multiplier
	elif el != &"none" and planted.preferred_soil != &"none":
		m = r.mismatched_soil_multiplier
	if has_weed:
		m *= r.weed_growth_multiplier
	return m


func _stage_time() -> float:
	match stage:
		Stage.SEEDED:
			return planted.seconds_to_sprout
		Stage.SPROUT:
			return planted.seconds_to_bud
		Stage.BUD:
			return planted.seconds_to_bloom
	return INF


## 지금 단계 진행률 0..1 (HUD 표시용)
func progress() -> float:
	if stage == Stage.EMPTY or stage == Stage.BLOOM or planted == null:
		return 1.0
	return clampf(_timer / _stage_time(), 0.0, 1.0)


func is_thirsty() -> bool:
	var r := _rules()
	return stage != Stage.EMPTY and stage != Stage.BLOOM and r != null and moisture < r.thirsty_threshold


func plant(data: SeedData) -> bool:
	if stage != Stage.EMPTY or data == null or has_weed or _swapping:
		return false
	planted = data
	_timer = 0.0
	moisture = 0.0
	dry_time = 0.0
	_set_stage(Stage.SEEDED)
	return true


func water_it() -> void:
	moisture = 1.0
	dry_time = 0.0
	_pop = 0.6


## 수확: 개화한 상태일 때만. 수확한 SeedData 를 반환, 아니면 null.
func harvest() -> SeedData:
	if stage != Stage.BLOOM:
		return null
	var s := planted
	planted = null
	moisture = 0.0
	_set_stage(Stage.EMPTY)
	return s


func _wither() -> void:
	var nm := planted.display_name if planted else ""
	planted = null
	moisture = 0.0
	dry_time = 0.0
	_set_stage(Stage.EMPTY)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud:
		hud.call("toast", "%s 이(가) 말라서 시들었어요…" % nm)


func _set_weed(on: bool) -> void:
	has_weed = on
	_weed.visible = on
	if on:
		_apply_item(_weed, PALETTE.find_item_by_name(WEED_ITEMS[randi() % WEED_ITEMS.size()]), 1.6)
		_weed.position.x = randf_range(-0.22, 0.22)
		_weed.position.z = randf_range(-0.22, 0.22)
		_weed.rotation.y = randf() * TAU


func _set_stage(s: int) -> void:
	stage = s
	_mound.visible = stage == Stage.SEEDED
	var item := ""
	match stage:
		Stage.SPROUT:
			item = planted.sprout_item
		Stage.BUD:
			item = planted.bud_item
		Stage.BLOOM:
			item = planted.bloom_item
	if item == "":
		_visual.mesh = null
	else:
		_apply_item(_visual, PALETTE.find_item_by_name(item), _stage_mul())
		_visual.rotation.y = randf() * TAU
		_pop = 1.0
	stage_changed.emit(self, stage)


func _stage_mul() -> float:
	if planted == null:
		return PLANT_MUL
	match stage:
		Stage.SPROUT:
			return PLANT_MUL * 1.1
		Stage.BUD:
			return PLANT_MUL * 1.15
		Stage.BLOOM:
			return PLANT_MUL * planted.bloom_scale * 0.75
	return PLANT_MUL


func _plant_scale() -> float:
	return 2.1645 * _stage_mul()


## 팔레트 메시를 그대로 쓰되, 팔레트의 배율만 가져와요.
## 메시 바닥이 이미 0 이라 위로 띄우지 않아요 (전에는 0.5 칸만큼 떠 있었어요).
func _apply_item(mi: MeshInstance3D, id: int, mul: float) -> void:
	if id < 0:
		mi.mesh = null
		return
	mi.mesh = PALETTE.get_item_mesh(id)
	var s := PALETTE.get_item_mesh_transform(id).basis.x.length()
	mi.scale = Vector3.ONE * s * mul
	mi.position.y = 0.0


# ---- 흙 바꾸기 (블록이 톡 올라왔다가 또잉) ----

func _ground() -> GridMap:
	var level := get_parent().get_parent() if get_parent() else null
	return level.get_node_or_null("Ground") as GridMap if level else null


func _ground_cell() -> Vector3i:
	var g := _ground()
	if g == null:
		return Vector3i.ZERO
	return g.local_to_map(g.to_local(global_position + Vector3(0, -0.5, 0)))


func can_change_soil(new_soil: SoilData) -> bool:
	return stage == Stage.EMPTY and not has_weed and not _swapping and new_soil != null and new_soil != soil


func change_soil(new_soil: SoilData) -> bool:
	var g := _ground()
	if g == null or not can_change_soil(new_soil):
		return false
	var cell := _ground_cell()
	var old_id := g.get_cell_item(cell)
	var orient := maxi(g.get_cell_item_orientation(cell), 0)
	var new_id := PALETTE.find_item_by_name(new_soil.ground_item)
	if new_id < 0:
		return false
	_swapping = true
	# 칸을 잠깐 비우고, 같은 자리에 움직이는 블록을 띄워요
	var rest := g.map_to_local(cell)
	var holder := Node3D.new()
	holder.name = "SoilSwap"
	g.add_child(holder)
	holder.position = rest
	var spin := Node3D.new()
	spin.basis = g.get_basis_with_orthogonal_index(orient)
	holder.add_child(spin)
	var block := MeshInstance3D.new()
	spin.add_child(block)
	_set_block_mesh(block, old_id)
	g.set_cell_item(cell, GridMap.INVALID_CELL_ITEM)
	_wet.visible = false

	var tw := create_tween()
	# 1) 톡 올라오기 (살짝 납작하게)
	tw.tween_property(holder, "position:y", rest.y + 0.45, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(holder, "scale", Vector3(1.08, 0.9, 1.08), 0.14)
	# 2) 꼭대기에서 새 흙으로 바뀌고 길쭉해졌다가
	tw.tween_callback(func():
		_set_block_mesh(block, new_id)
		holder.scale = Vector3(0.88, 1.18, 0.88))
	# 3) 또잉 — 탄성 있게 내려앉기
	tw.tween_property(holder, "position:y", rest.y, 0.55).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(holder, "scale", Vector3.ONE, 0.65).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		g.set_cell_item(cell, new_id, orient)
		holder.queue_free()
		_wet.visible = true
		_swapping = false)
	soil = new_soil
	return true


func _set_block_mesh(mi: MeshInstance3D, id: int) -> void:
	if id < 0:
		mi.mesh = null
		return
	mi.mesh = PALETTE.get_item_mesh(id)
	mi.transform = PALETTE.get_item_mesh_transform(id)


# ---- 상호작용 (main.gd 가 가장 가까운 것을 골라서 불러요) ----
## 우선순위: 잡초 뽑기 → 수확 → (목마르면) 물 주기 → 흙 바꾸기 / 심기

func _action(state: GameState) -> String:
	if _swapping:
		return "busy"
	if has_weed:
		return "weed"
	if stage == Stage.BLOOM:
		return "harvest"
	if stage != Stage.EMPTY:
		return "water" if is_thirsty() else "growing"
	if state.selected_is_soil():
		return "soil"
	return "plant"


func _short(nm: String) -> String:
	return nm.split(" (")[0]


func interact_label(state: GameState) -> String:
	var soil_nm := _short(soil.display_name) if soil else "흙"
	match _action(state):
		"busy":
			return "흙을 바꾸는 중…"
		"weed":
			return "잡초 뽑기"
		"harvest":
			return "수확: %s" % planted.display_name
		"water":
			if state.water <= 0:
				return "목말라요! 물뿌리개가 비었어요 — 물가에서 물 뜨기"
			return "물 주기 · %s (물뿌리개 %d)" % [_short(planted.display_name), state.water]
		"growing":
			var mult := growth_multiplier()
			var tag := ""
			if mult > 1.05:
				tag = " · 흙이 잘 맞아요"
			elif mult < 0.95:
				tag = " · 느리게 자라요"
			return "%s 자라는 중 %d%%%s" % [_short(planted.display_name), int(progress() * 100), tag]
		"soil":
			var ns := state.get_soil(state.selected_soil_id())
			if ns == soil:
				return "이미 %s 이에요" % soil_nm
			return "흙 바꾸기: %s → %s" % [soil_nm, _short(ns.display_name) if ns else "?"]
		_:
			var sid := state.selected_seed_id()
			if sid == &"":
				return "빈 화단 (%s) — 종자가 필요해요" % soil_nm
			var d := state.get_def(sid)
			return "심기: %s · %s" % [_short(d.display_name) if d else String(sid), soil_nm]


func can_interact(state: GameState) -> bool:
	match _action(state):
		"weed", "harvest":
			return true
		"water":
			return state.water > 0
		"soil":
			return can_change_soil(state.get_soil(state.selected_soil_id()))
		"plant":
			return state.selected_seed_id() != &""
	return false


func interact(state: GameState) -> String:
	match _action(state):
		"weed":
			_set_weed(false)
			_pop = 0.5
			return "잡초를 뽑았어요"
		"water":
			if state.use_water():
				water_it()
				return "물을 줬어요"
		"harvest":
			var d2 := harvest()
			if d2:
				state.add_flowers(d2.id, d2.flowers_on_harvest)
				state.add_seeds(d2.id, d2.seeds_on_harvest)
				return "%s 수확! 꽃 +%d · 종자 +%d" % [_short(d2.display_name), d2.flowers_on_harvest, d2.seeds_on_harvest]
		"soil":
			var ns := state.get_soil(state.selected_soil_id())
			if can_change_soil(ns) and state.take_soil(ns.id) and change_soil(ns):
				return "%s 을(를) 깔았어요" % _short(ns.display_name)
		"plant":
			var id := state.selected_seed_id()
			var d := state.get_def(id)
			if d and not has_weed and state.take_seed(id) and plant(d):
				return "%s 을(를) 심었어요 — 물을 주세요" % _short(d.display_name)
	return ""


func to_dict() -> Dictionary:
	return {
		"stage": stage,
		"seed": String(planted.id) if planted else "",
		"timer": _timer,
		"soil": String(soil.id) if soil else "barren",
		"moisture": moisture,
		"weed": has_weed,
	}
