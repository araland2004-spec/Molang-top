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
	_build_bubbles()
	_blob = _sm("res://shaders/blob_shadow.gdshader")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in SEA.size():
		var m := M3D.new()
		add_child(m)
		m.scale = Vector3.ONE * rng.randf_range(0.85, 1.05)
		m.setup(SEA[i][0], SEA[i][2], 4, SEA[i][1], true)
		var p := _rand_spot(rng)
		m.position = p
		m.rotation.y = rng.randf() * TAU
		var bs := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1.0, 1.0)
		qm.orientation = PlaneMesh.FACE_Y
		bs.mesh = qm
		bs.material_override = _blob
		add_child(bs)
		mols.append({"sh": bs, "n": m, "from": p, "to": p, "t": 1.0, "wait": rng.randf_range(0.2, 2.5), "dur": 1.0, "hh": 0.8, "sq": 0.0, "rest": 0.0, "ph": rng.randf() * 6.0})
	cam = Camera3D.new()
	cam.fov = 34.0
	add_child(cam)
	cam.current = true
	_cam(0.0)


func _rand_spot(rng: RandomNumberGenerator) -> Vector3:
	var x := rng.randf_range(-W * 0.5 + 0.9, W * 0.5 - 0.9)
	var z := rng.randf_range(-W * 0.5 + 0.9, W * 0.5 - 0.9)
	return Vector3(x, sand_h(x, z), z)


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
		var gy := sand_h(n.position.x, n.position.z)
		var up := clampf((n.position.y - gy) / 1.4, 0.0, 1.0)
		(m["sh"] as Node3D).position = Vector3(n.position.x - up * 0.25, gy + 0.03, n.position.z - up * 0.3)
		(m["sh"] as Node3D).scale = Vector3.ONE * n.scale.x * (1.15 - up * 0.45)
		if m["t"] < 1.0:        # 물속이라 느리고 둥실둥실
			m["t"] = minf(1.0, m["t"] + dt / m["dur"])
			var k: float = m["t"]
			var p: Vector3 = (m["from"] as Vector3).lerp(m["to"], k)
			p.y += sin(k * PI) * m["hh"]
			n.position = p
			var st := 1.0 + sin(k * PI) * 0.10
			n.get_child(0).scale = Vector3(2.0 - st, st, 2.0 - st) if n.get_child_count() > 0 else Vector3.ONE
			if k >= 1.0:
				m["sq"] = 1.0
				m["wait"] = randf_range(0.15, 0.7) if m["rest"] <= 0.0 else m["rest"]
				m["rest"] = 0.0
		else:
			if m["sq"] > 0.0:
				m["sq"] = maxf(0.0, m["sq"] - dt * 2.6)
			var s: float = m["sq"] * 0.2 * cos((1.0 - m["sq"]) * 7.0) + sin(clock * 2.0 + m["ph"]) * 0.025
			if n.get_child_count() > 0:
				n.get_child(0).scale = Vector3(1.0 + s, 1.0 - s, 1.0 + s)
			m["wait"] -= dt
			if m["wait"] <= 0.0:
				var a := randf() * TAU
				var step := randf_range(0.9, 2.0)
				var to: Vector3 = n.position + Vector3(sin(a), 0, cos(a)) * step
				var lim := W * 0.5 - 0.85
				to.x = clampf(to.x, -lim, lim)
				to.z = clampf(to.z, -lim, lim)
				to.y = sand_h(to.x, to.z)
				m["from"] = n.position
				m["to"] = to
				m["t"] = 0.0
				m["dur"] = randf_range(0.95, 1.35)
				m["hh"] = randf_range(0.6, 1.3)
				m["rest"] = randf_range(2.0, 6.0) if randf() < 0.3 else 0.0       # 가끔 쉬어 가요
				var dir := to - n.position
				n.rotation.y = atan2(dir.x, dir.z)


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
	pm.subdivide_width = 28
	pm.subdivide_depth = 28
	var top := MeshInstance3D.new()
	top.mesh = pm
	top.position.y = H
	var tm := _sm("res://shaders/water_surface.gdshader")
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
