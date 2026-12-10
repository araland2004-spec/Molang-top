extends Node3D
## 물 큐브 확인 화면 [사용자 요청 2026-12-10] — 큐브 모양 물 안에서 물속 몰랑이들이 뛰어다니는 모습.
## 웹: 주소 뒤에 ?water=1 (스위치 data/features.json water_cube_test) · 에디터: scenes/water_cube_test.tscn 을 F6
## 아직 게임의 「물속」 섬에는 안 붙였어요. 설명: docs/물-큐브.md
const M3D := preload("res://scripts/mollang3d.gd")
const W := 8.0          # 큐브 가로·세로
const H := 6.0          # 물 높이
const SEA := [["#B8F0C8", "#F2FBEA", "#24503A"], ["#FFC9DD", "#FFF1F4", "#6A2A44"], ["#CDBBFF", "#F3EEFF", "#3A2A6A"], ["#FFFFFF", "#EAF6FF", "#2A3A5A"],
	["#FFD98A", "#FFF6DC", "#4A3426"], ["#9ADFF2", "#EEFBFF", "#1F4A66"], ["#FFB199", "#FFEDE4", "#5A2A22"]]      # 털 색 · 배 색 · 눈 색

var mols: Array = []
var cam: Camera3D
var clock := 0.0
var _blob: ShaderMaterial


static func sand_h(x: float, z: float) -> float:
	return 1.35 + sin(x * 0.75 + 0.6) * 0.38 + cos(z * 0.62 - 0.4) * 0.34 + sin((x + z) * 1.35) * 0.10 + cos((x - z) * 0.9 + 1.0) * 0.12


func _ready() -> void:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#a9c6d6")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#bfeef0")
	e.ambient_light_energy = 0.45
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 0.9
	e.tonemap_white = 6.0
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, 35, 0)
	sun.light_color = Color("#fff6da")
	sun.light_energy = 0.85
	add_child(sun)
	_build_table()
	_build_sand()
	_build_water()
	_build_weeds()
	_build_rays()
	_build_bubbles()
	_blob = _sm("res://shaders/blob_shadow.gdshader")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in SEA.size():
		var m := M3D.new()
		add_child(m)
		m.scale = Vector3.ONE * rng.randf_range(0.8, 1.05)
		m.setup(SEA[i][0], SEA[i][2], 4, SEA[i][1], true)
		m.show_fur(false)        # 임시: 털 없는 매끈한 몰랑이 (물속 몰랑이 모델이 오면 바꿔요) [사용자 요청 2026-12-10]
		var p := _float_spot(rng)
		m.position = p
		m.rotation.y = rng.randf() * TAU
		var bs := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1.0, 1.0)
		qm.orientation = PlaneMesh.FACE_Y
		bs.mesh = qm
		bs.material_override = _blob
		add_child(bs)
		mols.append({"sh": bs, "n": m, "vel": Vector3.ZERO, "to": _float_spot(rng), "beat": rng.randf_range(0.0, 2.0), "every": rng.randf_range(1.9, 2.7), "pulse": 0.0, "ph": rng.randf() * 6.0, "yaw": m.rotation.y})
	cam = Camera3D.new()
	cam.fov = 34.0
	add_child(cam)
	cam.current = true
	_cam(0.0)


func _rand_spot(rng: RandomNumberGenerator) -> Vector3:
	var x := rng.randf_range(-W * 0.5 + 0.9, W * 0.5 - 0.9)
	var z := rng.randf_range(-W * 0.5 + 0.9, W * 0.5 - 0.9)
	return Vector3(x, sand_h(x, z), z)


## 물속 아무 곳 (모래 위 ~ 수면 아래)
func _float_spot(rng: RandomNumberGenerator = null) -> Vector3:
	var x := (rng.randf_range(-1.0, 1.0) if rng else randf_range(-1.0, 1.0)) * (W * 0.5 - 1.0)
	var z := (rng.randf_range(-1.0, 1.0) if rng else randf_range(-1.0, 1.0)) * (W * 0.5 - 1.0)
	var lo := sand_h(x, z) + 0.35
	var t := rng.randf() if rng else randf()
	return Vector3(x, lerpf(lo, H - 1.25, t * t * 0.9 + 0.05), z)


func _cam(t: float) -> void:
	var a := deg_to_rad(38.0) + sin(t * 0.18) * 0.22          # 천천히 좌우로 둘러봐요
	var asp := get_viewport().get_visible_rect().size
	var d := 23.0 * maxf(1.0, (asp.y / maxf(asp.x, 1.0)) * 0.9)      # 세로 화면이면 물러나요
	cam.position = Vector3(sin(a) * d, 8.5, cos(a) * d)
	cam.look_at(Vector3(0, 2.7, 0))


func _process(dt: float) -> void:
	clock += dt
	_cam(clock)
	for m in mols:
		var n: Node3D = m["n"]
		# 물속을 떠다니기: 일정 박자로 「또잉」 몸을 오므렸다 펴면서 조금씩 나아가고, 그 사이엔 물에 밀려 느려져요
		m["beat"] -= dt
		var vel: Vector3 = m["vel"]
		var to: Vector3 = m["to"]
		if n.position.distance_to(to) < 0.7:
			m["to"] = _float_spot()
			to = m["to"]
		if m["beat"] <= 0.0:
			m["beat"] = m["every"] * randf_range(0.85, 1.15)
			m["pulse"] = 1.0
			vel += (to - n.position).normalized() * randf_range(0.55, 0.8) + Vector3(0, 0.12, 0)
		vel = vel.lerp(Vector3(0, -0.05, 0), 1.0 - exp(-dt * 1.1))        # 물의 저항 + 아주 천천히 가라앉음
		m["vel"] = vel
		var p: Vector3 = n.position + vel * dt
		var lim := W * 0.5 - 0.75
		p.x = clampf(p.x, -lim, lim)
		p.z = clampf(p.z, -lim, lim)
		var gy := sand_h(p.x, p.z)
		p.y = clampf(p.y, gy + 0.02, H - 1.2)
		n.position = p
		var flat := Vector2(vel.x, vel.z)
		if flat.length() > 0.08:
			m["yaw"] = lerp_angle(m["yaw"], atan2(vel.x, vel.z), 1.0 - exp(-dt * 1.6))
		n.rotation.y = m["yaw"] + sin(clock * 0.5 + m["ph"]) * 0.15
		n.rotation.z = sin(clock * 0.7 + m["ph"]) * 0.10 - clampf(vel.x, -1.0, 1.0) * 0.12       # 살짝 기우뚱
		n.rotation.x = clampf(-vel.y, -1.0, 1.0) * 0.25
		if m["pulse"] > 0.0:
			m["pulse"] = maxf(0.0, m["pulse"] - dt * 1.25)
		var k: float = m["pulse"]
		var s: float = k * 0.24 * cos((1.0 - k) * 9.0) + sin(clock * 1.6 + m["ph"]) * 0.03       # 또잉: 길쭉 → 납작 → 잔떨림
		if n.get_child_count() > 0:
			n.get_child(0).scale = Vector3(1.0 - s, 1.0 + s, 1.0 - s)
		var up := clampf((p.y - gy) / 3.0, 0.0, 1.0)
		var sh: MeshInstance3D = m["sh"]
		sh.position = Vector3(p.x - up * 0.5, gy + 0.03, p.z - up * 0.6)
		sh.scale = Vector3.ONE * n.scale.x * (1.15 + up * 0.5)
		sh.transparency = up * 0.75


func _sm(path: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


func _build_table() -> void:
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(90, 90)
	g.mesh = pm
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color("#d9d2c6")
	sm.roughness = 1.0
	g.material_override = sm
	g.position.y = -0.02
	add_child(g)
	# 큐브가 드리우는 푸른 그림자 (물을 지나온 빛이라 파랗게) — 해 방향으로 민 상자 바닥 모양을 그냥 칠해요
	var off := Vector3(-3.4, 0, 2.4)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := W * 0.5
	var c := [Vector3(-hw, 0, -hw), Vector3(hw, 0, -hw), Vector3(hw, 0, hw), Vector3(-hw, 0, hw)]
	var quads := [[c[0], c[1], c[2], c[3]], [c[0] + off, c[1] + off, c[2] + off, c[3] + off]]
	for i in 4:
		quads.append([c[i], c[(i + 1) % 4], c[(i + 1) % 4] + off, c[i] + off])
	for q in quads:
		for v in [q[0], q[1], q[2], q[0], q[2], q[3]]:
			st.add_vertex(v)
	var sh := MeshInstance3D.new()
	sh.mesh = st.commit()
	var shm := StandardMaterial3D.new()
	shm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shm.cull_mode = BaseMaterial3D.CULL_DISABLED
	shm.albedo_color = Color("#6fa8cf")
	sh.material_override = shm
	sh.position.y = 0.0
	add_child(sh)


func _build_sand() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 36
	var hw := W * 0.5 - 0.01
	var f := func(i: int, j: int) -> Vector3:
		var x := lerpf(-hw, hw, float(i) / n)
		var z := lerpf(-hw, hw, float(j) / n)
		return Vector3(x, sand_h(x, z), z)
	for i in n:
		for j in n:
			var a: Vector3 = f.call(i, j)
			var b: Vector3 = f.call(i + 1, j)
			var c: Vector3 = f.call(i + 1, j + 1)
			var d: Vector3 = f.call(i, j + 1)
			for v in [a, b, c, a, c, d]:
				st.add_vertex(v)
	# 잘린 옆면 (바닥까지)
	for i in n:
		for side in 4:
			var p: Vector3
			var q: Vector3
			match side:
				0: p = f.call(i, n); q = f.call(i + 1, n)
				1: p = f.call(i + 1, 0); q = f.call(i, 0)
				2: p = f.call(n, i + 1); q = f.call(n, i)
				_: p = f.call(0, i); q = f.call(0, i + 1)
			var p0 := Vector3(p.x, 0, p.z)
			var q0 := Vector3(q.x, 0, q.z)
			for v in [p, q0, p0, p, q, q0]:
				st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _sm("res://shaders/water_sand.gdshader")
	mi.layers = 1
	add_child(mi)


func _build_water() -> void:
	var bm := BoxMesh.new()
	bm.size = Vector3(W, H, W)
	var back := MeshInstance3D.new()
	back.mesh = bm
	back.position.y = H * 0.5
	back.material_override = _sm("res://shaders/water_volume.gdshader", {"height": H})
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(back)
	var front := MeshInstance3D.new()
	front.mesh = bm
	front.position.y = H * 0.5
	var gm := _sm("res://shaders/water_glass.gdshader", {"size": Vector3(W, H, W)})
	gm.render_priority = 2
	front.material_override = gm
	front.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(front)
	var pm := PlaneMesh.new()
	pm.size = Vector2(W, W)
	pm.subdivide_width = 40
	pm.subdivide_depth = 40
	var top := MeshInstance3D.new()
	top.mesh = pm
	top.position.y = H
	# 물결용 노이즈 두 장 (큰 것 = 높이, 작은 것 = 노멀맵) — 이어 붙여도 티가 안 나게 seamless
	var n1 := FastNoiseLite.new()
	n1.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n1.frequency = 0.012
	n1.seed = 4
	var wt := NoiseTexture2D.new()
	wt.width = 256
	wt.height = 256
	wt.seamless = true
	wt.noise = n1
	var n2 := FastNoiseLite.new()
	n2.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n2.frequency = 0.03
	n2.fractal_octaves = 3
	n2.seed = 9
	var rt := NoiseTexture2D.new()
	rt.width = 256
	rt.height = 256
	rt.seamless = true
	rt.as_normal_map = true
	rt.bump_strength = 3.0
	rt.generate_mipmaps = true
	rt.noise = n2
	var tm := _sm("res://shaders/water_surface.gdshader", {"wave_tex": wt, "ripple_tex": rt, "half_size": W * 0.5})
	tm.render_priority = 3
	top.material_override = tm
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(top)


func _build_weeds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var mat := _sm("res://shaders/water_weed.gdshader")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 11:
		var base := _rand_spot(rng)
		base.y -= 0.05
		for b in rng.randi_range(3, 6):      # 가지 몇 개가 부채꼴로
			var ang := rng.randf() * TAU
			var lean := Vector3(sin(ang), 0, cos(ang)) * rng.randf_range(0.15, 0.5)
			var hgt := rng.randf_range(0.5, 1.25)
			var wd := rng.randf_range(0.05, 0.09)
			var side := Vector3(cos(ang), 0, -sin(ang))
			var seg := 5
			for s in seg:
				var t0 := float(s) / seg
				var t1 := float(s + 1) / seg
				var c0 := base + lean * t0 * t0 + Vector3(0, hgt * t0, 0)
				var c1 := base + lean * t1 * t1 + Vector3(0, hgt * t1, 0)
				var w0 := wd * (1.0 - t0 * 0.8)
				var w1 := wd * (1.0 - t1 * 0.8)
				var quad := [[c0 - side * w0, t0], [c0 + side * w0, t0], [c1 + side * w1, t1], [c0 - side * w0, t0], [c1 + side * w1, t1], [c1 - side * w1, t1]]
				for q in quad:
					st.set_uv(Vector2(0.5, q[1]))
					st.add_vertex(q[0])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)


## 수면에서 비스듬히 내려오는 빛줄기 — 큐브 전체에 넓게, 판이 카메라 쪽으로 돌아서 어느 각도에서나 보여요 (shaders/water_rays.gdshader)
func _build_rays() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var axis := Vector3(0.23, -0.96, 0.14).normalized()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var k := 0
	for gx in 4:           # 4 × 3 칸에 하나씩 흩어 놓아 고르게 퍼지게
		for gz in 3:
			var top := Vector3(lerpf(-3.6, 2.6, (gx + rng.randf()) / 4.0), H + 0.1, lerpf(-3.6, 3.0, (gz + rng.randf()) / 3.0))
			var ln := rng.randf_range(4.6, 6.2)
			var bot := top + axis * ln
			var col := Color(rng.randf_range(1.3, 2.6) / 6.0, rng.randf(), 0.0)
			var vs := [[top, Vector2(0, 0)], [top, Vector2(1, 0)], [bot, Vector2(1, 1)], [top, Vector2(0, 0)], [bot, Vector2(1, 1)], [bot, Vector2(0, 1)]]
			for v in vs:
				st.set_color(col)
				st.set_uv(v[1])
				st.add_vertex(v[0])
			k += 1
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := _sm("res://shaders/water_rays.gdshader", {"axis": axis, "box_half": Vector3(W * 0.5, H * 0.5, W * 0.5), "box_center": Vector3(0, H * 0.5, 0)})
	mat.render_priority = 1
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-W, -1, -W), Vector3(W * 2, H + 3, W * 2))      # 셰이더가 옆으로 펼치니 넉넉히
	add_child(mi)


func _build_bubbles() -> void:
	var sm := SphereMesh.new()
	sm.radius = 0.045
	sm.height = 0.09
	sm.radial_segments = 8
	sm.rings = 4
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(0.92, 1.0, 1.0, 0.75)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.render_priority = 1
	sm.material = bm
	for i in 3:
		var p := CPUParticles3D.new()
		p.mesh = sm
		p.amount = 9
		p.lifetime = 3.4
		p.preprocess = 3.4
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.25
		p.direction = Vector3.UP
		p.spread = 6.0
		p.gravity = Vector3(0, 0.25, 0)
		p.initial_velocity_min = 0.5
		p.initial_velocity_max = 0.8
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.5
		var x := [-2.2, 1.6, 2.8][i] as float
		var z := [1.5, -2.0, 2.2][i] as float
		p.position = Vector3(x, sand_h(x, z) + 0.1, z)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
