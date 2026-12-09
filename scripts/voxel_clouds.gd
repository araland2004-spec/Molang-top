extends Node3D
## 홈 섬 뒤 하늘에 떠다니는 블록 구름 [사용자 요청 2026-12-09, 다시 만듦] — 스위치 data/features.json `voxel_clouds`
## 디렉터가 준 블록 에셋(assets/blocks/*.glb)의 모양을 쓰고 색은 한 가지로 칠해요.
## 예전 판: 반투명 블록끼리 안쪽 면이 비쳐서 격자처럼 지저분했어요 → 깊이를 먼저 그려(depth pre-pass) 구름 하나가 한 덩어리 반투명으로 보이게.
## 모양: 납작한 바닥 + 위로 볼록한 둥근 혹 2~3개 (흔한 블록 구름 모양). 아래는 살짝 푸른빛, 위는 하얗게.
## 카메라 방향(main.yaw)을 따라 늘 섬 뒤쪽 높은 하늘에 있어서 섬을 가리지 않아요.

const BLOCK := "res://assets/blocks/Block_Stone_Light_01.glb"
const COUNT := 5
const CUBE := 0.5           # 블록 한 칸 크기 (섬 블록 = 1)
const SPAN_X := 16.0
const SPEED := 0.22

var main
var clouds: Array = []
var _t := 0.0


func setup(m) -> void:
	main = m
	var mesh := _block_mesh()
	if mesh == null:
		return
	var day := Mol.is_day()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1, 1, 1, 0.62 if day else 0.5)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS      # 한 덩어리 반투명 (안쪽 면 안 비침)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.roughness = 1.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.emission_enabled = true
	mat.emission = Color(0.85, 0.87, 1.0) * (0.55 if day else 0.32)      # 그늘 쪽도 너무 어둡지 않게
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var slots := [-13.0, -6.5, 0.0, 6.5, 13.0]
	for i in COUNT:
		var c := _make_cloud(mesh, mat, rng, day)
		c.position = Vector3(slots[i] + rng.randf_range(-2.0, 2.0), rng.randf_range(-0.5, 2.2), rng.randf_range(-20.0, -13.0))
		var sc := rng.randf_range(0.8, 1.1)
		c.scale = Vector3.ONE * sc
		add_child(c)
		clouds.append([c, SPEED * rng.randf_range(0.7, 1.3), c.position.y, rng.randf() * TAU])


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


## 납작한 바닥 + 둥근 혹 (칸 좌표로 계산)
func _make_cloud(mesh: Mesh, mat: Material, rng: RandomNumberGenerator, day: bool) -> Node3D:
	var root := Node3D.new()
	var cells := {}
	var w := rng.randi_range(9, 13)
	var d := rng.randi_range(3, 4)
	# 바닥: 가로로 긴 둥근 판 (양 끝은 깎아서 둥글게)
	for x in w:
		for z in d:
			var ex := (x - (w - 1) * 0.5) / (w * 0.5)
			var ez := (z - (d - 1) * 0.5) / (d * 0.5 + 0.4)
			if ex * ex + ez * ez <= 1.05:
				cells[Vector3i(x, 0, z)] = true
	# 혹: 2~3개, 가운데 것이 가장 높게
	var bumps := rng.randi_range(2, 3)
	for b in bumps:
		var cx := (w - 1) * (b + 1.0) / (bumps + 1.0) + rng.randf_range(-0.8, 0.8)
		var r := rng.randf_range(1.6, 2.6) if b != bumps / 2 else rng.randf_range(2.4, 3.2)
		for y in range(1, int(r) + 1):
			var rr := sqrt(maxf(0.0, r * r - float(y * y))) + 0.3
			for x in w:
				for z in d:
					var dx := x - cx
					var dz := (z - (d - 1) * 0.5) * 1.4
					if dx * dx + dz * dz <= rr * rr:
						cells[Vector3i(x, y, z)] = true
	var keys := cells.keys()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = keys.size()
	var aabb := mesh.get_aabb()
	var k := CUBE / maxf(0.001, maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z)))
	var off := Vector3(w * 0.5, 0.0, d * 0.5) * CUBE
	var top := Color(1.0, 1.0, 1.0) if day else Color(0.86, 0.88, 1.0)
	var bot := Color(0.80, 0.84, 1.0) if day else Color(0.55, 0.6, 0.9)
	for i in keys.size():
		var v: Vector3i = keys[i]
		var p := Vector3(v) * CUBE - off
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * k), p - aabb.get_center() * k))
		mm.set_instance_color(i, bot.lerp(top, clampf(v.y / 2.5, 0.0, 1.0)))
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
	global_transform = Transform3D(Basis(Vector3.UP, main.yaw), main.pivot)
	for c in clouds:
		var n: Node3D = c[0]
		n.position.x += float(c[1]) * dt
		if n.position.x > SPAN_X + 4.0:
			n.position.x = -SPAN_X - 4.0
		n.position.y = float(c[2]) + sin(_t * 0.35 + float(c[3])) * 0.15
