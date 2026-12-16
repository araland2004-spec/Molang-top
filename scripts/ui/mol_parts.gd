extends RefCounted
## 숫자 몰랑이가 자라며 돋는 귀·꼬리 (간단한 도형, 색은 data/species.json fur·belly) — scripts/home_molang.gd 가 붙여요 [사용자 결정 2026-12-16]
## 종마다 귀 모양 · 꼬리 모양: t = 1 햄스터 · 2 강아지 · 3 고양이 · 4 다람쥐 · 5 양 · 6 고슴도치 · 7 너구리 · 8 수달 · 9 곰 · 10 알파카 · 11 사슴 · 12 날다람쥐 · 13 여우 · 14 레서판다

const EAR := {1: "round", 2: "droop", 3: "tri", 4: "small", 5: "side", 6: "small", 7: "round", 8: "tiny", 9: "round", 10: "long", 11: "antler", 12: "small", 13: "fox", 14: "panda"}
const TAIL := {1: "nub", 2: "wag", 3: "thin", 4: "bushy", 5: "puff", 6: "nub", 7: "ring", 8: "flat", 9: "nub", 10: "puff", 11: "nub", 12: "flat", 13: "brush", 14: "ring"}


static func _ball(p: Node3D, size: Vector3, at: Vector3, col: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	m.radial_segments = 18
	m.rings = 9
	return _add(p, m, size, at, col, rot)


static func _cone(p: Node3D, size: Vector3, at: Vector3, col: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = 0.07
	m.bottom_radius = 0.5
	m.height = 1.0
	m.radial_segments = 16
	return _add(p, m, size, at, col, rot)


static func _add(p: Node3D, m: Mesh, size: Vector3, at: Vector3, col: Color, rot: Vector3) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = _mat(col)
	n.scale = size
	n.position = at
	n.rotation = rot
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(n)
	return n


static var _mats := {}
static func _mat(col: Color) -> StandardMaterial3D:
	var k := col.to_html()
	if not _mats.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 1.0
		m.metallic_specular = 0.1
		m.rim_enabled = true
		m.rim = 0.35
		m.rim_tint = 0.6
		_mats[k] = m
	return _mats[k]


static func _cols(t: int) -> Array:
	var sp: Dictionary = Save.species(t)
	var fur := Color(str(sp.get("fur", "#e0c090")))
	return [fur.darkened(0.04), Color("#f2a9a6").lerp(fur, 0.25), fur.darkened(0.42), Color(str(sp.get("belly", "#fff4e0")))]


## 귀 두 개. 뿌리(머리 위)를 중심으로 커지게 한 노드에 담아요
static func ears(body: Node3D, t: int, r: float, cols := []) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(0, r * 1.28, 0)
	body.add_child(root)
	var c: Array = cols if not cols.is_empty() else _cols(t)
	for s in [-1.0, 1.0]:
		var e := Node3D.new()
		root.add_child(e)
		match str(EAR.get(t, "round")):
			"round", "panda", "small", "tiny":
				var k: float = {"round": 0.50, "panda": 0.50, "small": 0.38, "tiny": 0.27}[EAR[t]]
				e.position = Vector3(s * r * 0.60, r * (0.30 if k > 0.4 else 0.33), 0)
				_ball(e, Vector3(k, k, k * 0.5) * r, Vector3.ZERO, c[0])
				_ball(e, Vector3(k * 0.62, k * 0.62, k * 0.3) * r, Vector3(0, -0.02 * r, k * 0.16 * r), Color("#fff4e4") if EAR[t] == "panda" else c[1])
			"tri", "fox":
				var h := 0.62 if EAR[t] == "tri" else 0.80
				e.position = Vector3(s * r * 0.50, r * 0.40, 0)
				e.rotation.z = -s * 0.32
				_cone(e, Vector3(0.46, h, 0.26) * r, Vector3.ZERO, c[0])
				_cone(e, Vector3(0.27, h * 0.68, 0.14) * r, Vector3(0, -0.04, 0.09) * r, c[1])
				if EAR[t] == "fox": _cone(e, Vector3(0.17, h * 0.30, 0.15) * r, Vector3(0, h * 0.37, 0.0) * r, c[2])
			"droop":
				e.position = Vector3(s * r * 0.80, r * 0.06, r * 0.10)
				e.rotation.z = s * 0.30
				_ball(e, Vector3(0.30, 0.82, 0.40) * r, Vector3(0, -0.14, 0) * r, c[0].darkened(0.18))
			"side":
				e.position = Vector3(s * r * 0.86, r * 0.12, 0)
				e.rotation.z = s * 1.15
				_ball(e, Vector3(0.26, 0.56, 0.20) * r, Vector3.ZERO, c[0])
				_ball(e, Vector3(0.14, 0.36, 0.12) * r, Vector3(0, 0, 0.06) * r, c[1])
			"long":
				e.position = Vector3(s * r * 0.36, r * 0.58, 0)
				e.rotation.z = -s * 0.16
				_ball(e, Vector3(0.25, 0.86, 0.20) * r, Vector3.ZERO, c[0])
				_ball(e, Vector3(0.13, 0.60, 0.12) * r, Vector3(0, -0.02, 0.06) * r, c[1])
			"antler":
				e.position = Vector3(s * r * 0.74, r * 0.20, 0)
				e.rotation.z = -s * 1.0
				_ball(e, Vector3(0.24, 0.54, 0.16) * r, Vector3.ZERO, c[0])
				_ball(e, Vector3(0.13, 0.35, 0.10) * r, Vector3(0, 0, 0.05) * r, c[1])
				var horn := Node3D.new()      # 뿔 싹
				horn.position = Vector3(s * r * 0.30, r * 0.50, 0)
				horn.rotation.z = -s * 0.22
				root.add_child(horn)
				_ball(horn, Vector3(0.12, 0.42, 0.12) * r, Vector3.ZERO, Color("#8a5a38"))
				_ball(horn, Vector3(0.09, 0.22, 0.09) * r, Vector3(s * 0.09, 0.09, 0) * r, Color("#8a5a38"), Vector3(0, 0, -s * 0.9))
	return root


## 꼬리: 몸 뒤(-z)
static func tail(body: Node3D, t: int, r: float, cols := []) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(0, r * 0.52, -r * 0.82)
	body.add_child(root)
	var c: Array = cols if not cols.is_empty() else _cols(t)
	match str(TAIL.get(t, "nub")):
		"nub": _ball(root, Vector3.ONE * 0.34 * r, Vector3(0, 0, -0.06) * r, c[0])
		"puff":
			for p in [Vector3(0, 0, -0.10), Vector3(0.12, 0.06, -0.06), Vector3(-0.12, 0.06, -0.06), Vector3(0, 0.14, -0.10)]:
				_ball(root, Vector3.ONE * 0.30 * r, p * r, c[0].lightened(0.06))
		"wag": _ball(root, Vector3(0.22, 0.66, 0.24) * r, Vector3(0, 0.24, -0.20) * r, c[0].darkened(0.12), Vector3(-0.55, 0, 0.25))
		"thin":
			for i in 6:
				var k := i / 5.0
				_ball(root, Vector3.ONE * (0.19 - 0.04 * k) * r, Vector3(sin(k * 2.6) * 0.16, 0.12 + k * 0.78, -0.16 - sin(k * PI) * 0.16) * r, c[0] if i < 5 else c[2])
		"bushy", "brush":
			var big := 1.0 if TAIL[t] == "bushy" else 0.82
			_ball(root, Vector3(0.50, 0.62, 0.46) * r * big, Vector3(0, 0.20, -0.22) * r, c[0])
			_ball(root, Vector3(0.58, 0.72, 0.50) * r * big, Vector3(0, 0.62 * big, -0.26) * r, c[0])
			_ball(root, Vector3(0.36, 0.40, 0.36) * r * big, Vector3(0, 1.0 * big, -0.16) * r, c[0].lightened(0.1) if TAIL[t] == "bushy" else Color("#fff6ea"))
		"flat": _ball(root, Vector3(0.50, 0.13, 0.86) * r, Vector3(0, -0.06, -0.30) * r, c[0].darkened(0.1), Vector3(0.28, 0, 0))
		"ring":
			for i in 5:
				_ball(root, Vector3(0.40, 0.30, 0.40) * r * (1.0 - i * 0.05), Vector3(0, 0.06 + i * 0.19, -0.16 - sin(i / 4.0 * PI) * 0.14) * r, c[0] if i % 2 == 0 else c[2])
	return root


static func _stars(p: Node3D, r: float, n: int, life: float) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.amount = n
	c.lifetime = life
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	c.position.y = r * 0.95
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.085
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#fff0a0")
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = m
	c.mesh = q
	c.scale_amount_min = 0.5
	c.scale_amount_max = 1.2
	c.angle_max = 45.0
	p.add_child(c)
	return c


## 다 자랐을 때 감도는 반짝임
static func sparkles(p: Node3D, r: float) -> CPUParticles3D:
	var c := _stars(p, r, 14, 1.3)
	c.emission_sphere_radius = r * 1.2
	c.gravity = Vector3(0, 0.35, 0)
	c.initial_velocity_max = 0.08
	return c


## 뽁! 터지는 별
static func burst(p: Node3D, r: float) -> void:
	var c := _stars(p, r, 22, 0.8)
	c.position.y = r * 1.5
	c.emission_sphere_radius = r * 0.3
	c.one_shot = true
	c.explosiveness = 1.0
	c.direction = Vector3.UP
	c.spread = 75.0
	c.initial_velocity_min = 1.2
	c.initial_velocity_max = 2.4
	c.gravity = Vector3(0, -3.2, 0)
	c.finished.connect(c.queue_free)
