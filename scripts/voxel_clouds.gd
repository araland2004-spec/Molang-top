extends Node3D
## 홈 섬 뒤 하늘에 떠다니는 블록 구름 [사용자 요청 2026-12-09] — 스위치 data/features.json `voxel_clouds`
## 디렉터가 준 블록 에셋(assets/blocks/*.glb)의 모양을 그대로 쓰고, 색은 한 가지 반투명으로 칠해요.
## 카메라 방향(main.yaw)을 따라 늘 섬 뒤쪽에 있어서, 섬을 돌려도 구름이 섬 앞을 가리지 않아요.
## 구름은 화면 가로로 천천히 흘러가고, 끝에 닿으면 반대편에서 다시 들어와요.

const BLOCK := "res://assets/blocks/Block_Stone_Light_01.glb"
const COUNT := 7            # 구름 개수
const CUBE := 0.62          # 블록 한 칸 크기 (섬 블록 = 1)
const SPAN_X := 15.0        # 이 폭 안에서 흘러가요 (섬 가운데 기준 ±)
const SPEED := 0.35         # 흐르는 빠르기 (칸/초)
const COLOR := Color(0.93, 0.95, 1.0, 0.34)   # 단색 반투명 (밤엔 살짝 푸르게)

var main
var clouds: Array = []      # [node, speed]
var _t := 0.0


func setup(m) -> void:
	main = m
	var mesh := _block_mesh()
	if mesh == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = COLOR if Mol.is_day() else Color(0.72, 0.78, 1.0, 0.3)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.roughness = 1.0
	mat.emission_enabled = true
	mat.emission = Color(0.55, 0.6, 0.85) * 0.25
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for i in COUNT:
		var c := _make_cloud(mesh, mat, rng)
		# 섬 뒤쪽(카메라 반대편)에, 높이·깊이를 섞어서
		c.position = Vector3(rng.randf_range(-SPAN_X, SPAN_X), rng.randf_range(-2.5, 6.0), rng.randf_range(-15.0, -7.0))
		add_child(c)
		clouds.append([c, SPEED * rng.randf_range(0.6, 1.4), c.position.y, rng.randf() * TAU])


## 블록 에셋에서 메시 하나를 꺼내요 (크기를 1칸으로 맞춤)
func _block_mesh() -> Mesh:
	var ps := load(BLOCK) as PackedScene
	if ps == null:
		return null
	var n := ps.instantiate()
	var found: Mesh = null
	var st: Array = [n]
	while not st.is_empty() and found == null:
		var x = st.pop_back()
		if x is MeshInstance3D and (x as MeshInstance3D).mesh:
			found = (x as MeshInstance3D).mesh
		for ch in x.get_children():
			st.append(ch)
	n.free()
	return found


## 블록을 쌓아 만든 구름 하나 (아래층 넓게 · 위층 좁게, 가장자리는 들쭉날쭉)
func _make_cloud(mesh: Mesh, mat: Material, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	var cells: Array = []
	var w := rng.randi_range(4, 7)
	var d := rng.randi_range(2, 3)
	for x in w:
		for z in d:
			if (x == 0 or x == w - 1) and rng.randf() < 0.45:
				continue
			cells.append(Vector3(x, 0, z))
	var w2 := maxi(2, w - rng.randi_range(2, 3))
	var x0 := rng.randi_range(1, maxi(1, w - w2 - 1))
	for x in w2:
		for z in maxi(1, d - 1):
			if rng.randf() < 0.85:
				cells.append(Vector3(x0 + x, 1, z))
	if rng.randf() < 0.5:
		cells.append(Vector3(x0 + rng.randi_range(0, w2 - 1), 2, 0))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = cells.size()
	var aabb := mesh.get_aabb()
	var k := CUBE / maxf(0.001, maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z)))
	var off := Vector3(w * 0.5, 0.0, d * 0.5) * CUBE
	for i in cells.size():
		var p: Vector3 = cells[i] * CUBE - off
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * k), p - aabb.get_center() * k))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return root


func _process(dt: float) -> void:
	if main == null or not is_visible_in_tree():
		return
	_t += dt
	# 카메라를 따라 돌아서 늘 섬 뒤쪽
	global_transform = Transform3D(Basis(Vector3.UP, main.yaw), main.pivot)
	for c in clouds:
		var n: Node3D = c[0]
		n.position.x += float(c[1]) * dt
		if n.position.x > SPAN_X:
			n.position.x = -SPAN_X
		n.position.y = float(c[2]) + sin(_t * 0.4 + float(c[3])) * 0.18
