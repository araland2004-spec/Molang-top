class_name Door
extends Node3D
## 집 문. door_id == "home" 이면 집 안으로 들어가요 (main 이 처리). 다른 집은 아직 닫혀 있어요.
## 문판은 로컬 +Z 쪽(바깥)을 봐요.

@export var door_id := "home"


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("door")
	var panel := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.62, 1.15, 0.06)
	panel.mesh = box
	panel.position = Vector3(0, 0.58, 0.02)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.45, 0.32, 0.24) if door_id == "home" else Color(0.38, 0.33, 0.3)
	m.roughness = 0.9
	panel.material_override = m
	add_child(panel)
	var knob := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.04
	s.height = 0.08
	knob.mesh = s
	knob.position = Vector3(0.2, 0.58, 0.07)
	var km := StandardMaterial3D.new()
	km.albedo_color = Color(0.9, 0.78, 0.45)
	knob.material_override = km
	add_child(knob)


func interact_label(_state) -> String:
	match door_id:
		"home":
			return "집에 들어가기"
		"home_exit":
			return "밖으로 나가기"
		"store":
			return "상점 (주인에게 말 걸기)"
	return "닫혀 있어요"


func can_interact(_state) -> bool:
	return door_id in ["home", "home_exit"]


func action_minutes(_state) -> int:
	return 0


func interact(_state) -> String:
	return ""
