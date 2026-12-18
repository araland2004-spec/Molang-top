class_name SeedSpot
extends Node3D
## 탐험하다 찾는 종자. 가까이 가서 상호작용하면 종자를 얻고 사라져요.
## 레벨 씬에 scenes/seed_spot.tscn 을 놓고 인스펙터에서 seed_id·count 를 정하세요.

@export var seed_id: StringName = &"basic_a"
@export var count := 2

var _t := 0.0
var _pod: Node3D
var taken := false
var _beam: MeshInstance3D


func _ready() -> void:
	add_to_group("interactable")
	_t = randf() * TAU
	_pod = Node3D.new()
	add_child(_pod)
	# 땅에서 반쯤 드러난 씨앗 꼬투리 + 은은한 빛
	var shell := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.14
	s.height = 0.34
	shell.mesh = s
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.86, 0.8, 0.62)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.92, 0.6)
	mat.emission_energy_multiplier = 0.6
	mat.roughness = 0.6
	shell.material_override = mat
	shell.rotation.z = 0.5
	_pod.add_child(shell)
	var glow := MeshInstance3D.new()
	var g := SphereMesh.new()
	g.radius = 0.32
	g.height = 0.64
	glow.mesh = g
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color = Color(1.0, 0.95, 0.7, 0.18)
	glow.material_override = gm
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pod.add_child(glow)
	_pod.position.y = 0.2
	# 멀리서도 보이는 옅은 빛기둥 + 반짝이
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.02
	cyl.bottom_radius = 0.16
	cyl.height = 2.2
	beam.mesh = cyl
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.albedo_color = Color(1.0, 0.94, 0.62, 0.16)
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = bm
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position.y = 1.1
	add_child(beam)
	_beam = beam
	var gl := Fx.make_glimmer(Color(1.0, 0.92, 0.55), 8, 0.3)
	gl.position.y = 0.25
	add_child(gl)


func _process(delta: float) -> void:
	_t += delta
	_pod.position.y = 0.2 + sin(_t * 2.0) * 0.05
	_pod.rotation.y += delta * 0.8
	if _beam:
		_beam.scale = Vector3(1.0 + 0.15 * sin(_t * 1.7), 1, 1.0 + 0.15 * sin(_t * 1.7))


func interact_label(state: GameState) -> String:
	var d := state.get_def(seed_id)
	if d and state.discovered.has(seed_id):
		return "줍기: %s 종자" % d.display_name.split(" (")[0]
	return "낯선 종자 줍기"


func can_interact(_state: GameState) -> bool:
	return not taken


func interact(state: GameState) -> String:
	if taken:
		return ""
	taken = true
	var first := not state.discovered.has(seed_id)
	state.add_seeds(seed_id, count)
	var d := state.get_def(seed_id)
	var nm := d.display_name.split(" (")[0] if d else String(seed_id)   # 다른 글처럼 '(이름 미정)' 은 빼요
	remove_from_group("interactable")
	Fx.burst(get_parent(), global_position + Vector3(0, 0.3, 0), "sparkle")
	Fx.float_text(get_parent(), global_position + Vector3(0, 0.9, 0), "+%d 종자" % count, Color(1.0, 0.95, 0.7))
	var tw := create_tween()
	tw.tween_property(_pod, "scale", Vector3.ONE * 1.6, 0.1)
	tw.tween_property(self, "scale", Vector3(0.01, 0.01, 0.01), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)
	if first:
		return "새 종자 발견! %s 종자 ×%d" % [nm, count]
	return "%s 종자 ×%d" % [nm, count]


func action_minutes(_state: GameState, cal: CalendarRules) -> int:
	return cal.minutes_pickup
