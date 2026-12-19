class_name FlowerPlot
extends Node3D
## 화단 한 칸 (꽃밭의 플로레처럼 돌보기).
##   비어 있음 → 종자 → 새싹 → 봉오리 → 개화 → (수확) → 비어 있음
##   - 물: 심은 뒤 수분이 줄어요. 0 이면 성장이 멈추고, 오래 마르면 시들어요.
##   - 잡초: 가끔 나요. 성장이 느려지고, 빈 화단이면 뽑아야 심을 수 있어요.
##   - 벌레: 심은 화단에 가끔 꼬여요(잡초가 있으면 더 자주). 성장이 멈추고, 오래 두면 식물이 죽어요.
##   - 개화 뒤: 제때 수확하지 않으면 꽃이 시들어요.
##   - 잠든 동안(밤)에도 자라요. 단, 잠든 사이에는 시들거나 죽지 않아요.
##   - 흙: 빈 화단에 다른 흙을 깔 수 있어요 (블록이 톡 올라왔다 또잉 하고 바뀜). 종자가 좋아하는 흙이면 빨리 자라요.
## 규칙 수치는 data/rules/care_rules.tres, 흙은 data/soils, 종자는 data/seeds ([미정] 임시값).
## 시간은 **게임 속 분**으로 흘러요: main.gd 가 시계(GameClock.time_advanced)를 받아 advance_time() 을 불러요
## → 수첩·메뉴로 시간이 멈추면 같이 멈추고, 행동(심기 10분 등)으로 시간이 흐르면 그만큼 자라요.
## 레벨 씬에서 Plots 아래, 흙 블록이 있는 칸 위(높이 0)에 놓으면 돼요.

signal stage_changed(plot: FlowerPlot, stage: int)

enum Stage { EMPTY, SEEDED, SPROUT, BUD, BLOOM }

const PALETTE := preload("res://assets/meshlib/nature_meshlib.tres")
## 화단에서는 팔레트 원래 크기보다 조금 키워서 보여줘요
const PLANT_MUL := 1.25
## 예전(실제 초) 저장을 읽을 때: 성장 타이머는 예전 10초쯤 = 지금 이틀쯤 → 1초 = 288분, 핀 뒤 나이는 150초 = 이틀 → 1초 = 19분
const LEGACY_SEC_TO_MIN := 288.0
const LEGACY_BLOOM_SEC_TO_MIN := 19.0
## 최고 등급 꽃을 거두면 가방에 들어가는 아이템 (data/items.json) [제안 2026-12-09]
const PRIME_ITEM := "prime_bloom"
const WEED_ITEMS := ["Grass_Tuft_Green_02", "Grass_Tuft_Lime_02", "Grass_Tuft_Green_03"]

## 레벨 디자이너가 지정한 서식지. 비어 있으면 기존 자유 경작 밭.
@export var habitat_soil: StringName = &""
var stage: int = Stage.EMPTY
var planted: SeedData
var soil: SoilData
var moisture := 0.0      # 0..1
var dry_time := 0.0      # 수분 0 으로 지낸 시간 (게임 속 분, 아래 시간도 모두 분)
var has_weed := false
var has_pest := false
var pest_time := 0.0
var bloom_age := 0.0
## 물 성분 기록 (물 성분 id → 준 횟수) — 피는 순간 가장 많이 준 물로 꽃이 정해져요 [제안 2026-12-09]
var water_log := {}
var _last_water: StringName = &""
## 핀 꽃의 물 성분·등급 (1 보통 · 2 좋음 · 3 최고) — 피는 순간 정해져요
var bloom_water: StringName = &""
var bloom_grade := 0

var _timer := 0.0
var _visual: MeshInstance3D
var _weed: MeshInstance3D
var _wet: MeshInstance3D
var _wet_mat: StandardMaterial3D
var _mound: MeshInstance3D
var _pop := 0.0
var _swapping := false
var _loading := false   # 저장에서 되돌리는 중 (핌 연출 없이)
var _state: GameState
var _bugs: Node3D
var _t := 0.0
var _icon: Node3D          # 목마름 물방울 (머리 위)
var _icon_mat: StandardMaterial3D
var _glimmer: CPUParticles3D   # 개화한 꽃 반짝임
var _last_status := ""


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
	# 벌레 (작고 검은 점 셋이 맴돌아요)
	_bugs = Node3D.new()
	_bugs.name = "Pests"
	_bugs.visible = false
	add_child(_bugs)
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.12, 0.1, 0.08)
	bm.roughness = 0.5
	for i in 3:
		var b := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.045
		sm.height = 0.07
		b.mesh = sm
		b.material_override = bm
		_bugs.add_child(b)
	# 머리 위 물방울 (목마를 때 · 곧 시들 때 주황)
	_icon = Node3D.new()
	_icon.name = "StatusIcon"
	_icon.visible = false
	add_child(_icon)
	_icon_mat = StandardMaterial3D.new()
	_icon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_icon_mat.albedo_color = Color(0.35, 0.65, 1.0)
	var drop := MeshInstance3D.new()
	var dm := SphereMesh.new()
	dm.radius = 0.09
	dm.height = 0.18
	drop.mesh = dm
	drop.material_override = _icon_mat
	drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_icon.add_child(drop)
	var tip := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.0
	tm.bottom_radius = 0.085
	tm.height = 0.13
	tip.mesh = tm
	tip.material_override = _icon_mat
	tip.position.y = 0.1
	tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_icon.add_child(tip)
	_glimmer = Fx.make_glimmer(Color(1.0, 0.92, 0.6), 5, 0.3)
	_glimmer.position.y = 0.5
	_glimmer.emitting = false
	add_child(_glimmer)


## main.gd 가 시작할 때 불러요 (규칙·흙 정보 연결)
func setup(state: GameState) -> void:
	_state = state
	_build_frame()
	var g := _ground()
	if g and habitat_soil != &"":
		var fixed_soil := state.get_soil(habitat_soil)
		if fixed_soil:
			var fixed_item := g.mesh_library.find_item_by_name(fixed_soil.ground_item)
			if fixed_item >= 0:
				var fixed_cell := _ground_cell()
				g.set_cell_item(fixed_cell, fixed_item, maxi(g.get_cell_item_orientation(fixed_cell), 0))
			soil = fixed_soil
	if g and soil == null:
		var item := g.get_cell_item(_ground_cell())
		soil = state.soil_for_item(g.mesh_library.get_item_name(item)) if item >= 0 else state.get_soil(&"barren")


func _rules() -> CareRules:
	return _state.rules if _state else null


func _process(delta: float) -> void:
	_t += delta
	if _rules() == null:
		return
	_wet_mat.albedo_color.a = moisture * 0.45
	# 마르면 처지는 모습
	var droop := 0.35 if (stage != Stage.EMPTY and stage != Stage.BLOOM and moisture <= 0.0) else 0.0
	if stage == Stage.BLOOM and bloom_age > _rules().minutes_bloom_to_wither - _rules().bloom_warning_minutes:
		droop = 0.25
	_visual.rotation.x = lerpf(_visual.rotation.x, droop, delta * 3.0)
	if _pop > 0.0:
		_pop = maxf(0.0, _pop - delta * 3.0)
		_visual.scale = Vector3.ONE * _plant_scale() * (1.0 + sin(_pop * PI) * 0.25)
	# 머리 위 상태 표시
	var stt := status()
	if stt != _last_status:
		_last_status = stt
		_icon.visible = stt in ["thirsty", "wilting"]
		_icon_mat.albedo_color = Color(0.35, 0.65, 1.0) if stt == "thirsty" else Color(1.0, 0.55, 0.15)
		_glimmer.emitting = stt in ["harvest", "wilting"]
	if _icon.visible:
		_icon.position.y = 1.15 + sin(_t * 3.0) * 0.06
		_icon.rotation.y += delta * 1.5
	if has_pest:
		for i in _bugs.get_child_count():
			var a := _t * 3.0 + i * TAU / 3.0
			(_bugs.get_child(i) as Node3D).position = Vector3(cos(a) * 0.22, 0.25 + sin(_t * 7.0 + i) * 0.05, sin(a) * 0.22)


## 깨어 있는 동안 흐른 게임 속 시간(분). 실시간 흐름·행동 시간 모두 (main.gd 가 불러요)
func advance_time(minutes: float) -> void:
	if _rules() == null or minutes <= 0.0:
		return
	_step_minutes(minutes, false)


## 잠든 동안 흐른 시간(게임 속 분)만큼 한꺼번에 진행 (main.gd 가 아침에 불러요). 시들거나 죽지 않아요
func skip_time(minutes: float) -> void:
	if _rules() == null:
		return
	_step_minutes(minutes, true)


func _step_minutes(minutes: float, sleeping: bool) -> void:
	var left := minutes * maxf(_rules().growth_speed, 0.0)
	while left > 0.0:
		var step := minf(30.0, left)
		_tick(step, sleeping)
		left -= step


## 시간 흐름 한 조각 (게임 속 분). sleeping 이면 시들거나 죽지 않아요.
func _tick(minutes: float, sleeping: bool) -> void:
	var r := _rules()
	var hours := minutes / 60.0
	fert_left = maxf(0.0, fert_left - minutes)
	herb_left = maxf(0.0, herb_left - minutes)
	guard_left = maxf(0.0, guard_left - minutes)
	# 잡초 (잡초 막이를 줬으면 안 나요)
	if herb_left <= 0.0 and not has_weed and not _swapping and stage != Stage.BLOOM and randf() < r.weed_chance_per_hour * hours:
		_set_weed(true)
	# 벌레 (심은 화단만, 벌레 쫓는 물을 줬으면 안 와요)
	if guard_left <= 0.0 and not has_pest and stage != Stage.EMPTY and stage != Stage.BLOOM:
		var chance := r.pest_chance_per_hour * (2.0 if has_weed else 1.0)
		if randf() < chance * hours:
			_set_pest(true)
	if has_pest:
		pest_time += minutes
		if r.minutes_pest_to_kill > 0.0 and pest_time >= r.minutes_pest_to_kill:
			if sleeping:
				pest_time = r.minutes_pest_to_kill - 1.0
			else:
				_set_pest(false)
				_wither("벌레가 먹어서 죽었어요…")
				return
	if stage == Stage.EMPTY:
		return
	# 수분
	var drain := minutes / maxf(r.minutes_to_dry, 0.1) * (soil.drain_multiplier if soil else 1.0)
	drain *= _creature_keep()   # 물을 머금는 생명체가 곁에 있으면 덜 말라요
	moisture = maxf(0.0, moisture - drain)
	if _raining():
		moisture = 1.0   # 비 오는 날엔 젖어 있어요 (날씨 [제안])
	if stage == Stage.BLOOM:
		bloom_age += minutes
		if r.minutes_bloom_to_wither > 0.0 and bloom_age >= r.minutes_bloom_to_wither:
			if sleeping:
				bloom_age = r.minutes_bloom_to_wither - 1.0
			else:
				_wither("꽃을 제때 따지 못해서 시들었어요…")
		return
	if moisture <= 0.0:
		dry_time += minutes
		if r.minutes_dry_to_wither > 0.0 and dry_time >= r.minutes_dry_to_wither:
			if sleeping:
				dry_time = r.minutes_dry_to_wither - 1.0
			else:
				_wither("말라서 시들었어요…")
			return
	else:
		dry_time = 0.0
	if planted and moisture > 0.0 and not has_pest:
		_timer += minutes * growth_multiplier()
		if _timer >= _stage_time():
			_timer = 0.0
			_set_stage(stage + 1)


## 오늘 비가 와서 이 화단이 젖는지 (집 안 화단은 없어요 — 모두 바깥)
func _raining() -> bool:
	if not is_inside_tree():
		return false
	var w := get_tree().get_first_node_in_group("weather")
	return w != null and bool(w.call("is_raining")) and bool(w.rules.rain_waters_plots)


## 곁에 있는 생명체의 '물 머금기'로 마르는 빠르기 배율 (1 = 보통). CreatureData 「능력」 값
func _creature_keep() -> float:
	if not is_inside_tree():
		return 1.0
	var best := 1.0
	for c in get_tree().get_nodes_in_group("creature_companion"):
		var cd = c.get("data")
		if cd == null or float(cd.moisture_keep_radius) <= 0.0:
			continue
		var off: Vector3 = (c as Node3D).global_position - global_position
		if Vector2(off.x, off.z).length() <= float(cd.moisture_keep_radius):
			best = minf(best, float(cd.moisture_keep_factor))
	return best


## 생명체가 곁에서 물기를 지켜 주는 중인지 (안내 글용)
func creature_keeping() -> bool:
	return stage != Stage.EMPTY and _creature_keep() < 1.0


## 성장 속도 배율 (흙 궁합 × 잡초)
## 흙이 이 꽃과 잘 맞나요 (푸르름 보너스와 별개)
func soil_matches() -> bool:
	if planted == null or soil == null:
		return false
	return planted.preferred_soil != &"none" and soil.element == planted.preferred_soil


## 화단 칸의 푸르름 0..1
func verdance() -> float:
	var v := get_tree().get_first_node_in_group("verdance") if is_inside_tree() else null
	return float(v.call("value_at", global_position)) if v else 0.0


## 화단에 쓰는 아이템 (이끼 비료 · 잡초 막이 · 벌레 쫓는 물) — data/items.json
const FERT_MULT := 1.5
## 같은 것을 준 지 하루가 안 지났으면 또 쓰지 않아요 — 예전엔 버튼을 연달아 누르면 한 칸에 여러 개를 버렸어요 (2026-12-17)
const ITEM_REUSE_MINUTES := 1440.0
const ITEM_MINUTES := {"fertilizer": 4320.0, "herbicide": 7200.0, "pest_spray": 7200.0}
var fert_left := 0.0
var herb_left := 0.0
var guard_left := 0.0


func can_use_item(id: String) -> bool:
	if not ITEM_MINUTES.has(id):
		return false
	var left: float = {"fertilizer": fert_left, "herbicide": herb_left, "pest_spray": guard_left}[id]
	if left > ITEM_MINUTES[id] - ITEM_REUSE_MINUTES:
		return false
	if id == "fertilizer":
		return planted != null and stage != Stage.BLOOM
	# 다 핀 꽃엔 벌레도 새 잡초도 안 와요 → 막이를 들고 있어도 거두기가 먼저 (이미 난 잡초는 막이로 없앨 수 있게).
	# 예전엔 막이를 든 채 핀 꽃 앞에서 누르면 거두는 대신 막이가 하나 쓰였고, 누른 채 걸으며 거두기도 거기서 끊겼어요 (2026-12-19)
	if stage == Stage.BLOOM:
		return id == "herbicide" and has_weed
	return true


## 쓰기 전에 알려 줄 글 ("" = 없음). 좋은 흙·제철·푸른 땅이 겹쳐 이미 가장 빠르면(CareRules.max_growth_multiplier)
## 비료를 줘도 더 빨라지지 않아요 — 예전엔 그래도 '사흘 동안 빨리 자라요' 라고만 했어요 (2026-12-19). 막지는 않아요
func item_note(id: String) -> String:
	return " · 지금은 이미 가장 빨라요" if id == "fertilizer" and _fert_wasted() else ""


func _fert_wasted() -> bool:
	if planted == null or _rules() == null or fert_left > 0.0:
		return false
	return growth_multiplier() >= _rules().max_growth_multiplier - 0.001


## 아이템 쓰기 → 안내 글 (못 쓰면 "")
func use_item(id: String) -> String:
	if not can_use_item(id):
		return ""
	var mins: float = ITEM_MINUTES[id]
	match id:
		"fertilizer":
			var wasted := _fert_wasted()
			fert_left = mins
			Fx.burst(self, global_position + Vector3(0, 0.3, 0), "leaf", 0.8)
			if wasted:
				return "이끼 비료를 줬어요 — 이미 가장 빨라서 지금은 그대로예요"
			return "이끼 비료를 줬어요 — 사흘 동안 빨리 자라요"
		"herbicide":
			herb_left = mins
			if has_weed:
				_set_weed(false)
			Fx.burst(self, global_position + Vector3(0, 0.2, 0), "dust", 0.8)
			return "잡초 막이를 뿌렸어요 — 닷새 동안 잡초가 안 나요"
		"pest_spray":
			guard_left = mins
			if has_pest:
				_set_pest(false)
			Fx.burst(self, global_position + Vector3(0, 0.4, 0), "water", 0.8)
			return "벌레 쫓는 물을 뿌렸어요 — 닷새 동안 벌레가 안 와요"
	return ""


func care_tags() -> String:
	var t := PackedStringArray()
	if fert_left > 0.0:
		t.append("비료")
	if herb_left > 0.0:
		t.append("잡초 막이")
	if guard_left > 0.0:
		t.append("벌레 막이")
	return " · ".join(t)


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
	if fert_left > 0.0:
		m *= FERT_MULT
	# 푸르러진 땅일수록 더 잘 자라요
	var v := get_tree().get_first_node_in_group("verdance") if is_inside_tree() else null
	if v:
		m *= float(v.call("growth_bonus", global_position))
	# 계절 (꽃마다 제철이 달라요, [미정] 임시값)
	m *= season_factor()
	return minf(m, r.max_growth_multiplier)


## 지금 계절 번호 (0 봄 ~ 3 겨울, 시계가 없으면 -1)
func _season() -> int:
	if not is_inside_tree():
		return -1
	var clock := get_tree().get_first_node_in_group("game_clock")
	return int(clock.call("season")) if clock else -1


## 지금 계절의 성장 배율 (시계가 없으면 1)
func season_factor() -> float:
	var s := _season()
	if planted == null or s < 0:
		return 1.0
	return planted.season_multiplier(s)


## 이 종자를 지금 계절에 심을 수 있나요 (계절 한정 꽃)
func in_plant_season(d: SeedData) -> bool:
	var s := _season()
	return d == null or s < 0 or d.can_plant_in(s)


static func season_names_text(seasons: PackedInt32Array) -> String:
	var names := ["봄", "여름", "가을", "겨울"]
	var out: Array = []
	for s in seasons:
		if s >= 0 and s < names.size():
			out.append(names[s])
	return "·".join(out)


func _stage_time() -> float:
	match stage:
		Stage.SEEDED:
			return planted.minutes_to_sprout
		Stage.SPROUT:
			return planted.minutes_to_bud
		Stage.BUD:
			return planted.minutes_to_bloom
	return INF


## 지금 단계 진행률 0..1 (HUD 표시용)
func progress() -> float:
	if stage == Stage.EMPTY or stage == Stage.BLOOM or planted == null:
		return 1.0
	return clampf(_timer / _stage_time(), 0.0, 1.0)


func is_thirsty() -> bool:
	var r := _rules()
	return stage != Stage.EMPTY and stage != Stage.BLOOM and r != null and moisture < r.thirsty_threshold


## 비에 젖어 목마르진 않지만 아직 손으로 물을 준 적이 없는 꽃 — 한 번은 고른 물을 줄 수 있어요 [제안 2026-12-20].
## 예전엔 비가 사흘쯤 이어지면 목말라질 틈이 없어서, 좋아하는 물을 한 번도 못 주고 피어 최고 등급(생명체)이 될 수 없었고
## 할 일 '첫 밭' 의 '물 주기' 도 비가 그칠 때까지 막혔어요 (1년차 봄 3~5일이 내리 비)
func wants_first_water() -> bool:
	return stage != Stage.EMPTY and stage != Stage.BLOOM and water_log.is_empty() and not is_thirsty()


func plant(data: SeedData) -> bool:
	if stage != Stage.EMPTY or data == null or has_weed or _swapping:
		return false
	planted = data
	_timer = 0.0
	water_log = {}
	_last_water = &""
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
	bloom_age = 0.0
	_set_stage(Stage.EMPTY)
	return s


func _wither(reason := "시들었어요…", quiet := false) -> void:
	if is_inside_tree():
		Fx.burst(get_parent(), global_position + Vector3(0, 0.3, 0), "dirt", 0.6)
		if not quiet:
			Sfx.play("deny")
	var nm := _short(planted.display_name) if planted else ""
	planted = null
	moisture = 0.0
	dry_time = 0.0
	bloom_age = 0.0
	_set_pest(false)
	_set_stage(Stage.EMPTY)
	var hud := get_tree().get_first_node_in_group("hud") if is_inside_tree() else null
	if hud and not quiet:
		hud.call("toast_news", "%s — %s" % [nm, reason])


## 잠든 동안 한계까지 간 화단(마른 채·벌레·핀 꽃을 안 땀)을 아침에 정리해요 → 시든 이유 ("" 면 그대로).
## 잠든 동안엔 죽지 않고 한계 1분 전에 멈춰 있다가, 예전엔 깬 뒤 1분 만에 시들면서 그 알림이
## 아침 알림(날짜·비·짓기 완성)을 덮었어요 → main.gd 가 아침 알림 하나로 묶어 알려요 (2026-12-12)
func settle_after_sleep() -> String:
	var r := _rules()
	if r == null or planted == null:
		return ""
	var reason := ""
	if has_pest and r.minutes_pest_to_kill > 0.0 and pest_time >= r.minutes_pest_to_kill - 1.0:
		reason = "벌레 먹어"
	elif stage == Stage.BLOOM and r.minutes_bloom_to_wither > 0.0 and bloom_age >= r.minutes_bloom_to_wither - 1.0:
		reason = "제때 따지 못해서"
	elif stage != Stage.BLOOM and moisture <= 0.0 and r.minutes_dry_to_wither > 0.0 and dry_time >= r.minutes_dry_to_wither - 1.0:
		reason = "말라서"
	if reason == "":
		return ""
	var nm := _short(planted.display_name)
	_wither("", true)
	return "%s|%s" % [nm, reason]


func _set_pest(on: bool) -> void:
	has_pest = on
	pest_time = 0.0
	if _bugs:
		_bugs.visible = on


func _set_weed(on: bool) -> void:
	has_weed = on
	_weed.visible = on
	if on:
		_apply_item(_weed, PALETTE.find_item_by_name(WEED_ITEMS[randi() % WEED_ITEMS.size()]), 1.6)
		_weed.position.x = randf_range(-0.22, 0.22)
		_weed.position.z = randf_range(-0.22, 0.22)
		_weed.rotation.y = randf() * TAU


## 가장 많이 준 물 성분 (같으면 마지막에 준 물). 물뿌리개로 준 적이 없으면(비만 맞음) 맑은 물
func dominant_water() -> StringName:
	var best: StringName = &"plain"
	var n := 0
	for k in water_log:
		var c := int(water_log[k])
		if c > n or (c == n and StringName(k) == _last_water):
			n = c
			best = StringName(k)
	return best


func soil_id() -> StringName:
	return soil.id if soil else &"barren"


## 이 꽃 이름 (흙 × 물 조합)
func variant_label() -> String:
	if planted == null or _state == null:
		return ""
	var w := bloom_water if stage == Stage.BLOOM else dominant_water()
	return _state.variant_name(planted.id, soil_id(), w)


func _set_stage(s: int) -> void:
	stage = s
	bloom_grade = 0
	bloom_water = &""
	if stage == Stage.BLOOM and planted:
		bloom_water = dominant_water()
		bloom_grade = _state.grade_for(planted, soil_id(), bloom_water) if _state else 1
	if stage == Stage.BLOOM:
		bloom_age = 0.0
		_set_pest(false)
		if is_inside_tree() and _state and not _loading:
			Fx.burst(get_parent(), global_position + Vector3(0, 0.5, 0), "sparkle", 0.7)
			Sfx.play("bloom")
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
			return PLANT_MUL * planted.bloom_scale * 0.75 * (1.25 if bloom_grade >= 3 else 1.0)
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


## 화단 테두리: 바닥과 구분되게 낮은 돌 테두리 (바닥 블록 색이 비슷해도 화단이 보여요)
func _build_frame() -> void:
	if has_node("Frame"):
		return
	var frame := MeshInstance3D.new()
	frame.name = "Frame"
	frame.mesh = _frame_mesh()
	add_child(frame)


static var _frame_cache: ArrayMesh

## 네 변을 한 덩이로 (밭이 35칸까지 늘어나도 그리기 횟수가 안 불어나게, 모든 밭이 같이 써요)
static func _frame_mesh() -> ArrayMesh:
	if _frame_cache:
		return _frame_cache
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.69, 0.64)
	mat.roughness = 0.95
	var t := 0.08
	var hgt := 0.09
	var off := 0.5 - t * 0.5
	var st := SurfaceTool.new()
	for i in 4:
		var box := BoxMesh.new()
		var horiz := i < 2
		box.size = Vector3(1.0 if horiz else t, hgt, t if horiz else 1.0 - 2 * t)
		var at := Vector3(0, hgt * 0.5, -off if i == 0 else off) if horiz else Vector3(-off if i == 2 else off, hgt * 0.5, 0)
		st.append_from(box, 0, Transform3D(Basis.IDENTITY, at))
	_frame_cache = st.commit()
	_frame_cache.surface_set_material(0, mat)
	return _frame_cache


# ---- 흙 바꾸기 (블록이 톡 올라왔다가 또잉) ----

func _ground() -> GridMap:
	# 레벨의 Plots 아래뿐 아니라 짓기 터의 Built 아래처럼 더 깊이 놓여도 찾도록 위로 올라가며 찾아요
	var n := get_parent()
	while n:
		var g := n.get_node_or_null("Ground") as GridMap
		if g:
			return g
		n = n.get_parent()
	return null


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
		holder.scale = Vector3(0.88, 1.18, 0.88)
		Sfx.play("soil_up"))
	# 3) 또잉 — 탄성 있게 내려앉기
	tw.tween_property(holder, "position:y", rest.y, 0.55).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(holder, "scale", Vector3.ONE, 0.65).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_callback(func():
		Fx.burst(g, global_position + Vector3(0, 0.05, 0), "dirt")
		Sfx.play("soil_land")).set_delay(0.06)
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
	if has_pest:
		return "pest"
	if has_weed:
		return "weed"
	if stage == Stage.BLOOM:
		return "harvest"
	if stage != Stage.EMPTY:
		return "water" if is_thirsty() or (state.water > 0 and wants_first_water()) else "growing"
	if state.selected_is_soil():
		return "fixed_soil" if habitat_soil != &"" else "soil"
	return "plant"


func _short(nm: String) -> String:
	return nm.split(" (")[0]


func interact_label(state: GameState) -> String:
	var soil_nm := _short(soil.display_name) if soil else "흙"
	match _action(state):
		"busy":
			return "흙을 바꾸는 중…"
		"pest":
			return "벌레 쫓기 · 그냥 두면 %s 죽어요" % Josa.i(_short(planted.display_name))
		"weed":
			return "잡초 뽑기"
		"harvest":
			var left := _rules().minutes_bloom_to_wither - bloom_age
			var gname: String = GameState.GRADE_NAMES[clampi(bloom_grade, 0, 3)]
			if _rules().minutes_bloom_to_wither > 0.0 and left < _rules().bloom_warning_minutes:
				return "수확: %s (%s) — 곧 시들어요!" % [variant_label(), gname]
			return "수확: %s (%s)" % [variant_label(), gname]
		"water":
			if state.water <= 0:
				return "목말라요! 물뿌리개가 비었어요 — 물가에서 물 뜨기"
			if not is_thirsty():
				var soak := "맑은 물이라 성분은 없어요" if state.water_comp == &"plain" else "젖어 있어도 %s 성분은 스며들어요" % state.water_name(state.water_comp)
				return "물 주기 · %s — %s (물뿌리개 %d)" % [_short(planted.display_name), soak, state.water]
			return "물 주기 · %s (물뿌리개 %d)" % [_short(planted.display_name), state.water]
		"growing":
			var sf0 := season_factor()
			var mult := growth_multiplier() / sf0 if sf0 > 0.0 else 1.0   # 계절은 따로 알려요
			var tag := ""
			if soil_matches():
				tag = " · 흙이 잘 맞아요"
			elif mult < 0.95:
				tag = " · 느리게 자라요"
			var sf := sf0
			if sf >= 1.1:
				tag += " · 제철"
			elif sf <= 0.0:
				tag += " · 이 계절엔 자라지 않아요"
			elif sf < 0.9:
				tag += " · 철이 아니에요"
			if verdance() >= 0.3:
				tag += " · 푸른 땅"
			if not water_log.is_empty() and _state:
				tag += " · 물: %s" % _state.water_name(dominant_water())
			if _raining():
				tag += " · 비에 젖었어요"
			elif creature_keeping():
				tag += " · 생명체가 물기를 지켜 줘요"
			return "%s 자라는 중 %d%%%s" % [_short(planted.display_name), int(progress() * 100), tag]
		"fixed_soil":
			return "지정 화단 · %s (환경 고정)" % soil_nm
		"soil":
			var ns := state.get_soil(state.selected_soil_id())
			if ns == soil:
				return "이미 %s" % Josa.ieyo(soil_nm)
			return "흙 바꾸기: %s → %s" % [soil_nm, _short(ns.display_name) if ns else "?"]
		_:
			var sid := state.selected_seed_id()
			if sid == &"":
				return "빈 밭 (%s) — 종자가 필요해요" % soil_nm
			var d := state.get_def(sid)
			if d and not in_plant_season(d):
				return "%s — 지금 계절엔 심을 수 없어요 (%s에 심어요)" % [_short(d.display_name), season_names_text(d.plant_seasons)]
			return "심기: %s · %s" % [_short(d.display_name) if d else String(sid), soil_nm]


func can_interact(state: GameState) -> bool:
	match _action(state):
		"pest", "weed", "harvest":
			return true
		"water":
			return state.water > 0
		"soil":
			return can_change_soil(state.get_soil(state.selected_soil_id()))
		"plant":
			return state.selected_seed_id() != &"" and in_plant_season(state.get_def(state.selected_seed_id()))
	return false


## 이 행동에 드는 게임 속 시간(분) — main.gd 가 시계를 앞으로 돌려요
func action_minutes(state: GameState, cal: CalendarRules) -> int:
	match _action(state):
		"pest":
			return cal.minutes_pest
		"weed":
			return cal.minutes_weed
		"water":
			return cal.minutes_water
		"harvest":
			return cal.minutes_harvest
		"soil":
			return cal.minutes_soil_change
		"plant":
			return cal.minutes_plant
	return 0


## 마을 지도 아이콘용 상태: pest / weed / harvest / wilting / thirsty / growing / empty
func status() -> String:
	if has_pest:
		return "pest"
	if has_weed:
		return "weed"
	if stage == Stage.BLOOM:
		var r := _rules()
		if r and r.minutes_bloom_to_wither > 0.0 and r.minutes_bloom_to_wither - bloom_age < r.bloom_warning_minutes:
			return "wilting"
		return "harvest"
	if stage == Stage.EMPTY:
		return "empty"
	return "thirsty" if is_thirsty() else "growing"


func interact(state: GameState) -> String:
	match _action(state):
		"pest":
			_set_pest(false)
			_pop = 0.5
			return "벌레를 쫓았어요"
		"weed":
			_set_weed(false)
			_pop = 0.5
			return "잡초를 뽑았어요"
		"water":
			var comp := state.water_comp
			if state.use_water():
				water_it()
				water_log[comp] = int(water_log.get(comp, 0)) + 1
				_last_water = comp
				return "물을 줬어요 — %s" % state.water_name(comp)
		"harvest":
			var nm := variant_label()
			var top := bloom_grade >= 3
			var d2 := harvest()
			if d2:
				state.add_seeds(d2.id, d2.seeds_on_harvest)
				if top:
					# 최고 등급 꽃은 따로 (최고 등급 꽃으로만 만드는 것에 써요) [제안 2026-12-09]
					state.add_item(PRIME_ITEM, d2.flowers_on_harvest)
					return "%s (최고 등급) 수확! 최고 등급 꽃 +%d · 종자 +%d" % [nm, d2.flowers_on_harvest, d2.seeds_on_harvest]
				state.add_flowers(d2.id, d2.flowers_on_harvest)
				return "%s 수확! 꽃 +%d · 종자 +%d" % [nm, d2.flowers_on_harvest, d2.seeds_on_harvest]
		"soil":
			var ns := state.get_soil(state.selected_soil_id())
			var old := soil
			if can_change_soil(ns) and state.take_soil(ns.id) and change_soil(ns):
				var msg := "%s 깔았어요" % Josa.eul(_short(ns.display_name))
				if old and old.element != &"none":   # 맨흙 말고는 가방으로 돌아와요 (2026-12-16 사용자 요청)
					state.add_soil(old.id, 1)
					msg += " · %s 가방으로" % Josa.eun(_short(old.display_name))
				return msg
		"plant":
			var id := state.selected_seed_id()
			var d := state.get_def(id)
			if d and not has_weed and in_plant_season(d) and state.take_seed(id) and plant(d):
				# 비 오는 날엔 심자마자 젖어요 — 예전엔 비가 와도 '물을 주세요' 라고 했어요 (2026-12-18)
				var tip := "비가 와서 마르지 않아요. 물 성분을 고르려면 한 번 주세요" if _raining() else "물을 주세요"
				return "%s 심었어요 — %s" % [Josa.eul(_short(d.display_name)), tip]
	return ""


## 밑에 깔린 땅 블록 이름 (흙을 바꾸는 연출 중이면 "" → 흙 기본 블록)
func _block_name() -> String:
	var g := _ground()
	var it := g.get_cell_item(_ground_cell()) if g and not _swapping else -1
	return g.mesh_library.get_item_name(it) if it >= 0 else ""


func to_dict() -> Dictionary:
	return {
		"stage": stage,
		"seed": String(planted.id) if planted else "",
		"timer_min": _timer,   # 게임 속 분 (2026-12-06 전 저장은 "timer" 실제 초)
		"soil": String(soil.id) if soil else "barren",
		"block": _block_name(),
		"moisture": moisture,
		"weed": has_weed,
		"pest": has_pest,
		"bloom_age_min": bloom_age,
		# 마른 채 지낸 시간·벌레가 붙어 있던 시간 (2026-12-12 — 예전엔 저장 안 해서 이어하기하면 0 으로 돌아가
		# 곧 시들 화단이 이틀을 더 버텼어요). 예전 저장엔 없음 → 0
		"dry_min": dry_time,
		"pest_min": pest_time,
		"fert": fert_left,
		"herb": herb_left,
		"guard": guard_left,
		"water_log": water_log,
		"last_water": String(_last_water),
	}


## 저장한 상태로 되돌리기 (흙 블록도 바로 바꿔요, 애니메이션 없이)
func from_dict(d: Dictionary) -> void:
	if _state == null:
		return
	var sid := habitat_soil if habitat_soil != &"" else StringName(d.get("soil", "barren"))
	var sd := _state.get_soil(sid)
	if sd:
		# 푸르러진 땅(풀 무늬)을 간 밭은 흙 기본 블록과 모습이 달라요 → 저장한 블록 그대로.
		# 예전 저장엔 없음 → 흙이 바뀐 밭만 기본 블록으로 (2026-12-17 — 예전엔 이어하면 밭 땅 모습이 바뀌었어요)
		var item := String(d.get("block", ""))
		if item == "" or _state.soil_for_item(item) != sd:
			item = sd.ground_item if sd != soil else ""
		var g := _ground()
		var id := PALETTE.find_item_by_name(item) if item != "" else -1
		if g and id >= 0:
			var cell := _ground_cell()
			g.set_cell_item(cell, id, maxi(g.get_cell_item_orientation(cell), 0))
		soil = sd
	_set_weed(bool(d.get("weed", false)))
	_set_pest(bool(d.get("pest", false)))
	fert_left = float(d.get("fert", 0.0))
	herb_left = float(d.get("herb", 0.0))
	guard_left = float(d.get("guard", 0.0))
	var seed_id := StringName(d.get("seed", ""))
	planted = _state.get_def(seed_id) if seed_id != &"" else null
	water_log = {}
	var wl: Dictionary = d.get("water_log", {})   # 예전 저장엔 없음 → 맑은 물
	for wk in wl:
		water_log[StringName(String(wk))] = int(wl[wk])
	_last_water = StringName(String(d.get("last_water", "")))
	var st := int(d.get("stage", Stage.EMPTY))
	if planted == null:
		st = Stage.EMPTY
	_loading = true   # 예전엔 이어할 때마다 피어 있던 꽃 수만큼 '꽃 핌' 소리·반짝이가 한꺼번에 났어요 (2026-12-18)
	_set_stage(st)
	_loading = false
	# 예전 저장(실제 초)은 게임 속 분으로 바꿔요 (1초 = 2.5분, 기본 하루 길이 기준)
	_timer = float(d["timer_min"]) if d.has("timer_min") else float(d.get("timer", 0.0)) * LEGACY_SEC_TO_MIN
	moisture = float(d.get("moisture", 0.0))
	bloom_age = float(d["bloom_age_min"]) if d.has("bloom_age_min") else float(d.get("bloom_age", 0.0)) * LEGACY_BLOOM_SEC_TO_MIN
	dry_time = float(d.get("dry_min", 0.0)) if planted and moisture <= 0.0 else 0.0
	pest_time = float(d.get("pest_min", 0.0)) if has_pest else 0.0
