extends Node3D
## 물 큐브 확인 화면 [사용자 요청 2026-12-10] — 큐브 모양 물 안에서 물속 몰랑이들이 뛰어다니는 모습.
## 웹: 주소 뒤에 ?water=1 (스위치 data/features.json water_cube_test) · 에디터: scenes/water_cube_test.tscn 을 F6
## 아직 게임의 「물속」 섬에는 안 붙였어요. 설명: docs/물-큐브.md
const M3D := preload("res://scripts/mollang3d.gd")
const WC := preload("res://scripts/water_cube.gd")
const W := WC.W
const H := WC.H
const SEA := [["#B8F0C8", "#F2FBEA", "#24503A"], ["#FFC9DD", "#FFF1F4", "#6A2A44"], ["#CDBBFF", "#F3EEFF", "#3A2A6A"], ["#FFFFFF", "#EAF6FF", "#2A3A5A"],
	["#FFD98A", "#FFF6DC", "#4A3426"], ["#9ADFF2", "#EEFBFF", "#1F4A66"], ["#FFB199", "#FFEDE4", "#5A2A22"]]      # 털 색 · 배 색 · 눈 색

var mols: Array = []
var cam: Camera3D
var cube: Node3D
var clock := 0.0
var _blob: ShaderMaterial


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
	cube = WC.new()
	add_child(cube)
	_blob = _sm("res://shaders/blob_shadow.gdshader")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in SEA.size():
		var m := M3D.new()
		add_child(m)
		m.scale = Vector3.ONE * rng.randf_range(0.8, 1.05)
		m.setup(SEA[i][0], SEA[i][2], 4, SEA[i][1], true)
		m.show_fur(false)        # 임시: 털 없는 매끈한 몰랑이 (물속 몰랑이 모델이 오면 바꿔요) [사용자 요청 2026-12-10]
		var p := WC.float_spot()
		m.position = p
		m.rotation.y = rng.randf() * TAU
		var bs := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1.0, 1.0)
		qm.orientation = PlaneMesh.FACE_Y
		bs.mesh = qm
		bs.material_override = _blob
		add_child(bs)
		mols.append({"sh": bs, "n": m, "vel": Vector3.ZERO, "to": WC.float_spot(), "beat": rng.randf_range(0.0, 2.0), "every": rng.randf_range(1.9, 2.7), "pulse": 0.0, "ph": rng.randf() * 6.0, "yaw": m.rotation.y})
	cam = Camera3D.new()
	cam.fov = 34.0
	add_child(cam)
	cam.current = true
	_cam(0.0)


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
			m["to"] = WC.float_spot()
			to = m["to"]
		if m["beat"] <= 0.0:
			m["beat"] = m["every"] * randf_range(0.85, 1.15)
			m["pulse"] = 1.0
			if randf() < 0.6:
				cube.burst(n.position + Vector3(0, 0.55 * n.scale.y, 0), randi_range(2, 4))       # 또잉 할 때 뽀글
			vel += (to - n.position).normalized() * randf_range(0.55, 0.8) + Vector3(0, 0.12, 0)
		vel = vel.lerp(Vector3(0, -0.05, 0), 1.0 - exp(-dt * 1.1))        # 물의 저항 + 아주 천천히 가라앉음
		m["vel"] = vel
		var p: Vector3 = n.position + vel * dt
		var lim := W * 0.5 - 0.75
		p.x = clampf(p.x, -lim, lim)
		p.z = clampf(p.z, -lim, lim)
		var gy := WC.sand_h(p.x, p.z)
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
