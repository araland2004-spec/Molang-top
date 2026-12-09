class_name WaterSource
extends Node3D
## 물뿌리개를 채우는 물가 자리. 레벨 씬 WaterSources 아래에 scenes/water_source.tscn 을 물가 땅 위에 놓으세요.
## `composition` = 이 물가의 물 성분 (data/waters/*.tres 의 id) [제안 2026-12-09]. 뜬 물의 성분이 화단에 들어가
## 같은 종자라도 흙 × 물 조합에 따라 다른 꽃이 피어요.

## 물 성분 id (plain·ash·moss·mineral …)
@export var composition: StringName = &"plain"

var _t := 0.0
var _ring: MeshInstance3D


func _ready() -> void:
	add_to_group("interactable")
	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.28
	tm.outer_radius = 0.36
	_ring.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.7, 0.92, 1.0, 0.55)
	var wd := load("res://data/waters/%s.tres" % composition) as WaterData
	if wd:
		m.albedo_color = Color(wd.tint.r, wd.tint.g, wd.tint.b, 0.7)
	_ring.material_override = m
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.position.y = 0.04
	add_child(_ring)


func _process(delta: float) -> void:
	_t += delta
	var k := 1.0 + 0.12 * sin(_t * 2.5)
	_ring.scale = Vector3(k, 1, k)


func interact_label(state: GameState) -> String:
	var nm := state.water_name(composition)
	if state.water >= state.rules.watering_can_capacity and state.water_comp == composition:
		return "%s — 물뿌리개가 가득 찼어요" % nm
	if state.water > 0 and state.water_comp != composition:
		return "물 바꿔 뜨기: %s → %s" % [state.water_name(state.water_comp), nm]
	return "물 뜨기: %s (물뿌리개 %d/%d)" % [nm, state.water, state.rules.watering_can_capacity]


func can_interact(state: GameState) -> bool:
	return state.water < state.rules.watering_can_capacity or state.water_comp != composition


func interact(state: GameState) -> String:
	state.refill_water()
	state.water_comp = composition
	state.changed.emit()
	return "물뿌리개를 채웠어요 — %s (%d)" % [state.water_name(composition), state.water]


func action_minutes(_state: GameState, cal: CalendarRules) -> int:
	return cal.minutes_water
