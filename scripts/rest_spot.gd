class_name RestSpot
extends Node3D
## 잠자리 (임시: 깔개와 작은 천막). 상호작용하면 하루를 마치고 잠들어요.
## 레벨 씬에 scenes/rest_spot.tscn 을 놓으면 되고, 새벽에 시간이 다 돼서 쓰러지면 여기서 깨어나요.

var _lamp_mat: StandardMaterial3D
var _light: OmniLight3D


## 0(낮) ~ 1(깊은 밤) — main.gd 가 시간에 맞춰 불러요
func set_night(n: float) -> void:
	if _light:
		_light.light_energy = n * 1.6
		_lamp_mat.emission_energy_multiplier = 0.3 + n * 2.5


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("rest_spot")
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.74, 0.6)
	mat.roughness = 0.95
	var mat2 := StandardMaterial3D.new()
	mat2.albedo_color = Color(0.62, 0.7, 0.66)
	mat2.roughness = 0.95
	# 깔개
	var mat_mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.8, 0.06, 1.3)
	mat_mesh.mesh = bm
	mat_mesh.material_override = mat
	mat_mesh.position.y = 0.03
	add_child(mat_mesh)
	# 베개
	var pillow := MeshInstance3D.new()
	var pm := CapsuleMesh.new()
	pm.radius = 0.1
	pm.height = 0.5
	pillow.mesh = pm
	pillow.material_override = mat2
	pillow.rotation.z = PI * 0.5
	pillow.position = Vector3(0, 0.12, -0.5)
	add_child(pillow)
	# 작은 천막 지붕 (막대 두 개 + 천)
	var cloth := MeshInstance3D.new()
	var pr := PrismMesh.new()
	pr.size = Vector3(1.1, 0.9, 1.5)
	cloth.mesh = pr
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.93, 0.9, 0.82, 0.9)
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.material_override = cm
	cloth.position.y = 0.48
	add_child(cloth)
	# 등불 (밤에 켜져요)
	var pole := MeshInstance3D.new()
	var pc := CylinderMesh.new()
	pc.top_radius = 0.025
	pc.bottom_radius = 0.035
	pc.height = 1.1
	pole.mesh = pc
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.33, 0.24)
	pole.material_override = wood
	pole.position = Vector3(0.62, 0.55, 0.55)
	add_child(pole)
	var lamp := MeshInstance3D.new()
	var lm := SphereMesh.new()
	lm.radius = 0.11
	lm.height = 0.2
	lamp.mesh = lm
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.albedo_color = Color(1.0, 0.85, 0.55)
	_lamp_mat.emission_enabled = true
	_lamp_mat.emission = Color(1.0, 0.72, 0.35)
	_lamp_mat.emission_energy_multiplier = 0.0
	lamp.material_override = _lamp_mat
	lamp.position = Vector3(0.62, 1.15, 0.55)
	add_child(lamp)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.75, 0.45)
	_light.omni_range = 5.5
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	_light.position = Vector3(0.62, 1.2, 0.55)
	add_child(_light)
	add_to_group("night_light")


func interact_label(state: GameState) -> String:
	return "잠자기 — 오늘 하루 마치기"


func can_interact(_state: GameState) -> bool:
	return true


func interact(_state: GameState) -> String:
	var clock := get_tree().get_first_node_in_group("game_clock")
	if clock:
		clock.call("request_sleep")
	return ""


func action_minutes(_state: GameState, _cal: CalendarRules) -> int:
	return 0
