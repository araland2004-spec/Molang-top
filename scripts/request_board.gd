class_name RequestBoard
extends Node3D
## 광장의 의뢰 게시판 (Activities 가 만들고, main 이 목록 창을 열어요). 임시 모습: 기둥 둘 + 판자.

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("request_board")
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.55, 0.42, 0.32)
	wood.roughness = 0.95
	for sx in [-0.42, 0.42]:
		var post := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.08, 1.3, 0.08)
		post.mesh = b
		post.position = Vector3(sx, 0.65, 0)
		post.material_override = wood
		add_child(post)
	var board := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(1.0, 0.62, 0.06)
	board.mesh = bb
	board.position = Vector3(0, 1.0, 0)
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.72, 0.6, 0.45)
	board.material_override = bm
	add_child(board)
	for i in 3:
		var paper := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(0.22, 0.28, 0.01)
		paper.mesh = pb
		paper.position = Vector3(-0.3 + i * 0.3, 1.0 + (0.04 if i == 1 else -0.02), 0.04)
		paper.rotation.z = [-0.08, 0.05, 0.1][i]
		var pm := StandardMaterial3D.new()
		pm.albedo_color = Color(0.97, 0.94, 0.86)
		paper.material_override = pm
		add_child(paper)
	var col := StaticBody3D.new()
	col.collision_layer = 2
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.0, 1.4, 0.3)
	cs.shape = sh
	cs.position.y = 0.7
	col.add_child(cs)
	add_child(col)


func interact_label(_state) -> String:
	return "의뢰 게시판 보기"


func can_interact(_state) -> bool:
	return true


func action_minutes(_state, _rules = null) -> int:
	return 0


func interact(_state) -> String:
	return ""
