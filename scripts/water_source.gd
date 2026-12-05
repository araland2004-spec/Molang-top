class_name WaterSource
extends Node3D
## 물뿌리개를 채우는 물가 자리. 레벨 씬 WaterSources 아래에 scenes/water_source.tscn 을 물가 땅 위에 놓으세요.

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
	_ring.material_override = m
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.position.y = 0.04
	add_child(_ring)


func _process(delta: float) -> void:
	_t += delta
	var k := 1.0 + 0.12 * sin(_t * 2.5)
	_ring.scale = Vector3(k, 1, k)


func interact_label(state: GameState) -> String:
	if state.water >= state.rules.watering_can_capacity:
		return "물뿌리개가 가득 찼어요"
	return "물 뜨기 (물뿌리개 %d/%d)" % [state.water, state.rules.watering_can_capacity]


func can_interact(state: GameState) -> bool:
	return state.water < state.rules.watering_can_capacity


func interact(state: GameState) -> String:
	state.refill_water()
	return "물뿌리개를 채웠어요 (%d)" % state.water


func action_minutes(_state: GameState, cal: CalendarRules) -> int:
	return cal.minutes_water
