extends Node3D
## 최초 공생체의 임시 시각 에셋. 마법 대신 식물과 동물의 특징을 표현.
var target: Node3D
var body: Node3D
var elapsed := 0.0

func setup(player: Node3D) -> void:
	target = player

func _ready() -> void:
	body = Node3D.new()
	add_child(body)
	_part(Vector3(0, 0.22, 0), Vector3(0.26, 0.22, 0.24), Color(0.45, 0.78, 0.70))
	_part(Vector3(0, 0.40, 0), Vector3(0.11, 0.16, 0.08), Color(0.79, 0.90, 0.68))
	for side in [-1, 1]:
		_part(Vector3(side * 0.09, 0.25, 0.19), Vector3(0.035, 0.045, 0.025), Color(0.12, 0.20, 0.20))
		_part(Vector3(side * 0.16, 0.07, 0), Vector3(0.09, 0.06, 0.10), Color(0.61, 0.85, 0.76))

func _part(at: Vector3, size: Vector3, tint: Color) -> void:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.6
	mi.material_override = mat
	mi.position = at
	mi.scale = size
	body.add_child(mi)

func _process(delta: float) -> void:
	if not is_instance_valid(target):
		return
	visible = target.visible
	elapsed += delta
	var goal := target.global_position + Vector3(0.65, 0.03, 0.65)
	var dist := global_position.distance_to(goal)
	if dist > 5.0:
		global_position = goal
	elif dist > 0.12:
		global_position = global_position.move_toward(goal, delta * 4.0)
	body.position.y = 0.045 + sin(elapsed * 5.0) * 0.04
