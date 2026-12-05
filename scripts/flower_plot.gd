class_name FlowerPlot
extends Node3D
## 화단 한 칸: 비어 있음 → 종자 → 새싹 → 봉오리 → 개화 → (수확) → 비어 있음.
## 레벨 씬(levels/*.tscn)에 scenes/flower_plot.tscn 을 놓으면 돼요. 흙 블록 위 칸에 두세요.

signal stage_changed(plot: FlowerPlot, stage: int)

enum Stage { EMPTY, SEEDED, SPROUT, BUD, BLOOM }

const PALETTE := preload("res://assets/meshlib/nature_meshlib.tres")
## 팔레트의 풀·꽃 메시는 블록에 비해 아주 작아서, 화단에서는 키워서 보여줘요
const VIS := 2.6

var stage: int = Stage.EMPTY
var planted: SeedData
var _timer := 0.0
var _visual: MeshInstance3D
var _pop := 0.0
var _mound: MeshInstance3D


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("flower_plot")
	_visual = MeshInstance3D.new()
	_visual.name = "Plant"
	add_child(_visual)
	# 종자를 심은 흙 표시
	_mound = MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = 0.3
	m.height = 0.16
	_mound.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.3, 0.22)
	mat.roughness = 1.0
	_mound.material_override = mat
	_mound.position.y = 0.02
	_mound.visible = false
	add_child(_mound)


func _process(delta: float) -> void:
	if stage != Stage.EMPTY and stage != Stage.BLOOM and planted:
		_timer += delta
		if _timer >= _stage_time():
			_timer = 0.0
			_set_stage(stage + 1)
	if _pop > 0.0:
		_pop = maxf(0.0, _pop - delta * 3.0)
		var k := 1.0 + sin(_pop * PI) * 0.25
		_visual.scale = Vector3.ONE * _base_scale() * k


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


func plant(data: SeedData) -> bool:
	if stage != Stage.EMPTY or data == null:
		return false
	planted = data
	_timer = 0.0
	_set_stage(Stage.SEEDED)
	return true


## 수확: 개화한 상태일 때만. 돌려받은 SeedData 를 반환, 아니면 null.
func harvest() -> SeedData:
	if stage != Stage.BLOOM:
		return null
	var s := planted
	planted = null
	_set_stage(Stage.EMPTY)
	return s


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
		var id := PALETTE.find_item_by_name(item)
		_visual.mesh = PALETTE.get_item_mesh(id) if id >= 0 else null
		# 팔레트 메시는 바닥이 칸 바닥(-0.5)에 맞춰져 있어서 0.5 올려요
		_visual.position.y = 0.5 * _base_scale()
		_visual.rotation.y = randf() * TAU
		_pop = 1.0
	_visual.scale = Vector3.ONE * _base_scale()
	stage_changed.emit(self, stage)


func _base_scale() -> float:
	if planted == null:
		return VIS
	match stage:
		Stage.SPROUT:
			return VIS * 1.1
		Stage.BUD:
			return VIS * 1.2
		Stage.BLOOM:
			return VIS * planted.bloom_scale
	return VIS


# ---- 상호작용 (main.gd 가 가장 가까운 것을 골라서 불러요) ----

func interact_label(state: GameState) -> String:
	match stage:
		Stage.EMPTY:
			if state.selected == &"":
				return "빈 화단 — 종자가 필요해요"
			var d := state.get_def(state.selected)
			return "심기: %s" % (d.display_name if d else String(state.selected))
		Stage.BLOOM:
			return "수확: %s" % planted.display_name
		_:
			return "%s 자라는 중 %d%%" % [planted.display_name, int(progress() * 100)]


func can_interact(state: GameState) -> bool:
	if stage == Stage.EMPTY:
		return state.selected != &""
	return stage == Stage.BLOOM


func interact(state: GameState) -> String:
	if stage == Stage.EMPTY:
		var id := state.selected
		var d := state.get_def(id)
		if d and state.take_seed(id) and plant(d):
			return "%s 을(를) 심었어요" % d.display_name
		return ""
	if stage == Stage.BLOOM:
		var d2 := harvest()
		if d2:
			state.add_flowers(d2.id, d2.flowers_on_harvest)
			state.add_seeds(d2.id, d2.seeds_on_harvest)
			return "%s 수확! 꽃 +%d · 종자 +%d" % [d2.display_name, d2.flowers_on_harvest, d2.seeds_on_harvest]
	return ""


func to_dict() -> Dictionary:
	return {"stage": stage, "planted": String(planted.id) if planted else "", "timer": _timer}
