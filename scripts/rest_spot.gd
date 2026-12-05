class_name RestSpot
extends Node3D
## 잠자리 (임시: 깔개와 작은 천막). 상호작용하면 하루를 마치고 잠들어요.
## 레벨 씬에 scenes/rest_spot.tscn 을 놓으면 되고, 새벽에 시간이 다 돼서 쓰러지면 여기서 깨어나요.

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
