extends CanvasLayer
## 맨 처음 한 번 나오는 짧은 영상 (스위치 intro_cine, 글 data/story.json cine) [사용자 결정 2026-12-17]
## 하얀 숲 아래 잠든 연구소 → 산호가 자라고 자라서 → 돔에 금이 가고 빛이 새다가 → 깨지며 몰랑이가 팡! → 하얗게 홈으로.
## 영상 파일이 아니라 홈 맵(home_d1)의 모델로 그때그때 그려요: 어느 화면 비율에서도 선명하고 받을 파일이 안 늘어요.
## 깨진 자리는 홈 맵의 깨진 돔과 같은 모델이라, 영상이 끝나면 홈의 그 자리로 이어져요.
## 쓰는 법: var c = Cine.open(main); await c.done      건너뛰기 버튼이 늘 있어요.

signal done

const Mol := preload("res://scripts/ui/mol.gd")
const M3D := preload("res://scripts/mollang3d.gd")
const GLB := "res://assets/home_d1/home_d1.glb"
const T_GROW := 4.6      # 산호가 자라기 시작
const T_CRACK := 8.5     # 금이 가기 시작
const T_POP := 11.0      # 팡!
const T_LAND := 12.0     # 몰랑이가 내려앉음
const T_END := 15.6      # 하얗게
## 카메라: [시각, 자리, 보는 곳]
const CAM := [[0.0, Vector3(0.9, 1.5, 8.6), Vector3(0, 1.1, 0)], [4.6, Vector3(0.4, 1.2, 6.6), Vector3(0, 0.9, 0)], [8.5, Vector3(-0.8, 1.7, 6.0), Vector3(0, 0.95, 0)],
	[10.9, Vector3(0.15, 1.0, 4.3), Vector3(0, 0.75, 0)], [11.35, Vector3(0.3, 1.15, 6.0), Vector3(0, 1.0, 0.8)], [12.4, Vector3(0.35, 0.75, 4.9), Vector3(0, 0.42, 2.1)], [15.6, Vector3(0.15, 0.55, 3.95), Vector3(0, 0.36, 2.1)], [17.0, Vector3(0.1, 0.5, 3.8), Vector3(0, 0.36, 2.1)]]
const LAND_AT := Vector3(0, 0, 2.1)

var main
var t := 0.0
var _over := false
var _vp: SubViewport
var _cam: Camera3D
var _sun: DirectionalLight3D
var _env: Environment
var _core_mat: StandardMaterial3D
var _core: Node3D
var _lamp: OmniLight3D
var _shell: Node3D
var _panels: Array = []      # [노드, 처음 자리, 바깥 방향, 속도, 회전축, 회전 속도]
var _coral: Array = []       # [노드, 시작, 걸리는 시간, 크기]
var _mol: Node3D
var _mol_body: Node3D
var _dust: CPUParticles3D
var _cap: Label
var _cap_i := -1
var _white: ColorRect
var _crack_n := 0
var _popped := false
var _landed := false
var _smiled := false
var _rng := RandomNumberGenerator.new()


static func open(m) -> CanvasLayer:
	var c := new()
	c.main = m
	m.add_child(c)
	return c


func _ready() -> void:
	layer = 30
	_rng.seed = 12
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var sc := SubViewportContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.stretch = true
	sc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sc)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sc.add_child(_vp)
	main.get_viewport().disable_3d = true      # 영상 동안 뒤의 홈 섬은 안 그려요 (가볍게)
	_build_world()
	# 위아래 검은 띠 + 글
	for i in 2:
		var bar := ColorRect.new()
		bar.color = Color("#0d0a1c")
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_right = 1.0
		bar.anchor_top = 0.0 if i == 0 else 0.86
		bar.anchor_bottom = 0.07 if i == 0 else 1.0
		root.add_child(bar)
	_cap = Mol.lbl("", 30, Color("#f4efff"), "b")
	_cap.add_theme_color_override("font_color", Color("#f4efff"))      # 검은 띠 위 글이라 밝게 (Mol.lbl 은 밝은 카드에 맞춰 짙게 바꿔요, 12-19 QA)
	_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cap.anchor_right = 1.0
	_cap.anchor_top = 0.865
	_cap.anchor_bottom = 0.99
	_cap.modulate.a = 0.0
	root.add_child(_cap)
	_white = ColorRect.new()
	_white.color = Color.WHITE
	_white.set_anchors_preset(Control.PRESET_FULL_RECT)
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_white.modulate.a = 0.0
	root.add_child(_white)
	var sk: Button = Button.new()
	sk.text = "건너뛰기"
	sk.focus_mode = Control.FOCUS_NONE
	sk.add_theme_font_override("font", Mol.font("b"))
	sk.add_theme_font_size_override("font_size", 24)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		sk.add_theme_color_override(c, Color("#f4efff"))
	for s in ["normal", "hover", "pressed", "focus"]:
		sk.add_theme_stylebox_override(s, Mol.sb(Color(0.08, 0.06, 0.18, 0.6), Color(1, 1, 1, 0.35), 44, Vector2(22, 10)))
	sk.custom_minimum_size = Vector2(160, 88)
	sk.anchor_left = 1.0
	sk.anchor_right = 1.0
	sk.anchor_top = 0.07
	sk.anchor_bottom = 0.07
	sk.offset_left = -176
	sk.offset_right = -16
	sk.offset_top = 14
	sk.offset_bottom = 102
	root.add_child(sk)
	sk.pressed.connect(_finish)
	_step(0.0)


static func _m(col: Color, rough := 0.9, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic_specular = 0.2
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit
	return m


func _put(mesh: Mesh, mat: Material, at: Vector3, sc := Vector3.ONE) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.position = at
	n.scale = sc
	_vp.add_child(n)
	return n


func _build_world() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color("#a9c3cb")
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("#b9c6ee")
	_env.ambient_light_energy = 0.42
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.fog_enabled = true
	_env.fog_light_color = Color("#a9c3cb")
	_env.fog_density = 0.045
	_env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = _env
	_vp.add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 16.0
	_vp.add_child(_sun)
	_cam = Camera3D.new()
	_cam.far = 60.0
	_vp.add_child(_cam)
	_cam.make_current()
	# 땅: 옅은 이끼 들판
	var disc := CylinderMesh.new()
	disc.top_radius = 26.0
	disc.bottom_radius = 26.0
	disc.height = 0.2
	disc.radial_segments = 40
	_put(disc, _m(Color("#a9b394"), 1.0), Vector3(0, -0.1, 0))
	var blob := SphereMesh.new()
	blob.radial_segments = 18
	blob.rings = 8
	var moss := _m(Color("#7f9a4c"), 1.0)
	for i in 26:
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(1.7, 7.5)
		var s := _rng.randf_range(0.5, 1.9)
		var at := Vector3(sin(a) * d, 0, cos(a) * d)
		if at.distance_to(LAND_AT) < 0.9:
			continue
		_put(blob, moss, at, Vector3(s, 0.10, s * _rng.randf_range(0.6, 1.0)))
	var g := (load(GLB) as PackedScene).instantiate() as Node3D
	# 먼 숲: 큰 산호 나무 그림자들
	for e in [[Vector3(-5.2, -0.1, -5.5), 2.6, 0.4], [Vector3(4.8, -0.1, -6.5), 3.0, 2.0], [Vector3(-1.6, -0.1, -10.5), 3.8, 4.0], [Vector3(9.5, -0.1, -9.0), 3.4, 1.0], [Vector3(-10.0, -0.1, -9.0), 3.6, 5.2]]:
		var tr := _part(g, "Reef_D1_Trunk")
		tr.position = e[0]
		tr.scale = Vector3.ONE * float(e[1])
		tr.rotation.y = e[2]
	for e in [[Vector3(-2.5, 0, 0.9), 1.3, 0.3], [Vector3(2.6, 0, 0.2), 1.0, 2.2], [Vector3(2.0, 0, 2.4), 0.55, 4.0]]:
		var rk := _part(g, "SC_sponge_rock_002")
		rk.position = e[0]
		rk.scale = Vector3.ONE * float(e[1])
		rk.rotation.y = e[2]
	for e in [[Vector3(-1.7, 0, 1.7), 0.8], [Vector3(-1.95, 0, 1.5), 0.5], [Vector3(1.75, 0, 1.45), 0.65], [Vector3(2.9, 0, 1.1), 0.9]]:
		var mu := _part(g, "SC_mushroom_008")
		mu.position = e[0]
		mu.scale = Vector3.ONE * float(e[1])
	# 깨진 돔 (팡 한 뒤에 보여요)
	_shell = _part(g, "SC_broken_shell_001")
	_shell.visible = false
	_build_dome()
	# 자라는 산호: 돔 둘레 + 뒤의 큰 나무 + 돔을 뚫고 나오는 가지
	for i in 13:
		var a := lerpf(0.5, TAU - 0.5, i / 12.0) + _rng.randf_range(-0.12, 0.12)      # 앞(카메라 쪽)은 비워 둬요
		var d := _rng.randf_range(1.12, 1.55)
		var c := _part(g, "SC_coral_shrub_004")
		c.position = Vector3(sin(a) * d, -0.04, cos(a) * d)
		c.rotation = Vector3(-cos(a) * 0.3, _rng.randf() * TAU, sin(a) * 0.3)
		_coral.append([c, T_GROW + _rng.randf_range(0.0, 1.9), _rng.randf_range(1.4, 2.2), _rng.randf_range(1.7, 3.2)])
	var big := _part(g, "Reef_D1_Trunk")
	big.position = Vector3(1.35, -0.05, -1.5)
	_coral.append([big, T_GROW + 0.2, 4.2, 1.75])
	for e in [[Vector3(0.55, 0.75, 0.45), 8.6], [Vector3(-0.6, 0.7, 0.35), 9.1], [Vector3(0.1, 0.98, -0.2), 9.5], [Vector3(-0.25, 0.8, 0.62), 10.0], [Vector3(0.75, 0.45, 0.5), 10.3]]:
		var c := _part(g, "SC_coral_shrub_004")
		var n: Vector3 = (e[0] as Vector3).normalized()
		c.position = e[0] * 0.9
		c.quaternion = Quaternion(Vector3.UP, n)
		c.set_meta("pierce", true)
		_coral.append([c, e[1], 0.5, _rng.randf_range(1.0, 1.5)])
	g.free()
	for c in _coral:
		(c[0] as Node3D).visible = false
	# 몰랑이 한 마리 (홈에서 처음 만나는 햄스터 털뭉치)
	_mol = Node3D.new()
	_vp.add_child(_mol)
	_mol_body = Node3D.new()
	_mol.add_child(_mol_body)
	var S = main.get_node("/root/Save")
	var sp: Dictionary = S.species(1)
	var m3 := M3D.new()
	_mol_body.add_child(m3)
	m3.setup(str(sp.get("fur", "#E2A450")), str(sp.get("eye", "#4A3426")), 4, str(sp.get("belly", "")))
	m3.scale = Vector3.ONE * 0.72
	_mol.visible = false
	# 떠다니는 홀씨
	var fl := CPUParticles3D.new()
	fl.amount = 46
	fl.lifetime = 7.0
	fl.preprocess = 7.0
	fl.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fl.emission_box_extents = Vector3(5, 2.2, 4)
	fl.position = Vector3(0, 1.8, 0.5)
	fl.gravity = Vector3(0.02, 0.03, 0)
	fl.initial_velocity_max = 0.08
	fl.mesh = _spark(0.045, Color(1, 1, 0.92, 0.8))
	_vp.add_child(fl)
	_dust = CPUParticles3D.new()
	_dust.amount = 60
	_dust.lifetime = 1.3
	_dust.one_shot = true
	_dust.explosiveness = 1.0
	_dust.emitting = false
	_dust.position = Vector3(0, 0.7, 0)
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_dust.emission_sphere_radius = 0.6
	_dust.direction = Vector3(0, 1, 0.4)
	_dust.spread = 85.0
	_dust.initial_velocity_min = 2.0
	_dust.initial_velocity_max = 5.0
	_dust.gravity = Vector3(0, -3.0, 0)
	_dust.mesh = _spark(0.13, Color(0.86, 1.0, 0.9, 0.95))
	_vp.add_child(_dust)


func _spark(s: float, col: Color) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(s, s)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.disable_fog = true
	m.albedo_color = col
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 32
	gt.height = 32
	gt.gradient = Gradient.new()
	gt.gradient.set_color(0, Color.WHITE)
	gt.gradient.set_color(1, Color(1, 1, 1, 0))
	m.albedo_texture = gt
	q.material = m
	return q


## 홈 맵 모델에서 한 조각만 꺼내 원점에 놓아요
func _part(g: Node3D, nm: String) -> Node3D:
	var src := g.find_child(nm, true, false) as Node3D
	var n: Node3D = src.duplicate() if src else Node3D.new()
	n.transform = Transform3D.IDENTITY
	_vp.add_child(n)
	return n


## 아직 멀쩡한 돔: 도자기 조각을 붙여 만들고, 그 속에 빛나는 알맹이 — 금이 가면 틈으로 빛이 새요
const R := Vector3(1.0, 1.08, 1.06)
func _build_dome() -> void:
	_core = Node3D.new()
	_vp.add_child(_core)
	_core_mat = _m(Color("#22343c"), 1.0)
	_core_mat.emission_enabled = true
	_core_mat.emission = Color("#8dffd2")
	_core_mat.emission_energy_multiplier = 0.0
	var s := SphereMesh.new()
	s.radius = 0.955
	s.height = 1.91
	s.radial_segments = 28
	s.rings = 14
	var ci := MeshInstance3D.new()
	ci.mesh = s
	ci.material_override = _core_mat
	ci.scale = R
	_core.add_child(ci)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color("#a8ffdc")
	_lamp.omni_range = 5.0
	_lamp.light_energy = 0.0
	_lamp.position = Vector3(0, 0.9, 0.9)
	_vp.add_child(_lamp)
	var mats := [_m(Color("#e6e1da"), 0.55), _m(Color("#dcd9d8"), 0.55), _m(Color("#ebe5da"), 0.55)]
	var rings := [0.0, 0.52, 0.98, 1.30]
	for i in rings.size():
		var e0: float = rings[i]
		var e1: float = rings[i + 1] if i + 1 < rings.size() else PI * 0.5
		var n: int = [9, 9, 6, 1][i]
		for k in n:
			var a0 := (k + (0.5 if i == 2 else 0.0)) * TAU / n + TAU / 18.0
			var a1 := a0 + TAU / n
			_panel(a0, a1, e0, e1, mats[_rng.randi() % 3], n == 1)
	# 앞쪽의 둥근 창 (잠든 불빛)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.17
	rim.outer_radius = 0.25
	var at := _sph(0.0, 0.42) * 1.0
	var holder := Node3D.new()
	_vp.add_child(holder)
	holder.position = at
	holder.quaternion = Quaternion(Vector3.UP, at.normalized())
	var rr := MeshInstance3D.new()
	rr.mesh = rim
	rr.material_override = mats[1]
	holder.add_child(rr)
	var lens := MeshInstance3D.new()
	var lm := SphereMesh.new()
	lm.radius = 0.18
	lm.height = 0.1
	lens.mesh = lm
	lens.material_override = _m(Color("#63d9ae"), 0.3, 0.9)
	holder.add_child(lens)
	_panels.append([holder, at, at.normalized(), Vector3(-2.6, 3.4, 1.6), Vector3(1, 0, 0), 6.0])


func _sph(a: float, e: float) -> Vector3:
	return Vector3(sin(a) * cos(e) * R.x, sin(e) * R.y, cos(a) * cos(e) * R.z)


func _panel(a0: float, a1: float, e0: float, e1: float, mat: Material, cap: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu := 4 if not cap else 16
	var nv := 3
	var gap := 0.007
	var ga := gap / maxf(0.2, cos((e0 + e1) * 0.5))
	var mid := _sph((a0 + a1) * 0.5, (e0 + e1) * 0.5) if not cap else _sph(0, PI * 0.5)
	var grid := func(u: int, v: int, k: float) -> Vector3:
		var a := lerpf(a0 + (0.0 if cap else ga), a1 - (0.0 if cap else ga), float(u) / nu)
		var e := lerpf(e0 + gap, e1 - (0.0 if cap else gap), float(v) / nv)
		return _sph(a, e) * k - mid
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3):
		for p in [a, b, c, a, c, d]:
			st.add_vertex(p)
	for u in nu:
		for v in nv:
			quad.call(grid.call(u, v, 1.0), grid.call(u, v + 1, 1.0), grid.call(u + 1, v + 1, 1.0), grid.call(u + 1, v, 1.0))
			quad.call(grid.call(u, v, 0.94), grid.call(u + 1, v, 0.94), grid.call(u + 1, v + 1, 0.94), grid.call(u, v + 1, 0.94))
	for u in nu:      # 두께
		quad.call(grid.call(u, 0, 0.94), grid.call(u, 0, 1.0), grid.call(u + 1, 0, 1.0), grid.call(u + 1, 0, 0.94))
		quad.call(grid.call(u, nv, 1.0), grid.call(u, nv, 0.94), grid.call(u + 1, nv, 0.94), grid.call(u + 1, nv, 1.0))
	if not cap:
		for v in nv:
			quad.call(grid.call(0, v, 1.0), grid.call(0, v, 0.94), grid.call(0, v + 1, 0.94), grid.call(0, v + 1, 1.0))
			quad.call(grid.call(nu, v, 0.94), grid.call(nu, v, 1.0), grid.call(nu, v + 1, 1.0), grid.call(nu, v + 1, 0.94))
	st.generate_normals()
	var n := _put(st.commit(), mat, mid)
	(mat as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	var out := mid.normalized()
	var v0 := out * _rng.randf_range(2.2, 4.4) + Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(1.0, 3.2), _rng.randf_range(-0.4, 0.9))
	if out.z > 0.1:      # 앞으로 튀는 조각은 양옆으로 — 내려앉는 몰랑이와 카메라 앞을 가리지 않게
		v0.x += (3.4 if out.x >= 0.0 else -3.4) * out.z
		v0.z *= 0.35
	_panels.append([n, mid, out, v0, Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized(), _rng.randf_range(3.0, 9.0)])


func _process(dt: float) -> void:
	if _over:
		return
	_step(minf(dt, 0.1))


func _ease(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


func _tone(f0: float, f1: float, d: float, v: float, id := "cine") -> void:
	if is_instance_valid(main) and main.synth:
		main.sfx_tone(id, f0, f1, d, v)


func _step(dt: float) -> void:
	t += dt
	# 카메라
	var i := 0
	while i < CAM.size() - 2 and t > CAM[i + 1][0]:
		i += 1
	var k := _ease((t - CAM[i][0]) / (CAM[i + 1][0] - CAM[i][0]))
	var pos: Vector3 = (CAM[i][1] as Vector3).lerp(CAM[i + 1][1], k)
	var look: Vector3 = (CAM[i][2] as Vector3).lerp(CAM[i + 1][2], k)
	var sh := 0.0
	if t > T_CRACK and t < T_POP:
		sh = 0.012 + 0.03 * (t - T_CRACK) / (T_POP - T_CRACK)
	elif t >= T_POP:
		sh = 0.12 * exp(-(t - T_POP) * 4.0)
	pos += Vector3(sin(t * 47.0), sin(t * 39.0 + 1.0), 0) * sh
	_cam.look_at_from_position(pos, look)
	var asp := float(_vp.size.x) / maxf(1.0, _vp.size.y)
	_cam.fov = clampf(rad_to_deg(2.0 * atan(tan(deg_to_rad(17.0)) / maxf(0.2, asp))), 40.0, 70.0)      # 세로 폰에서도 돔이 다 들어오게
	# 해: 산호가 자라는 동안 낮과 밤이 빠르게 돌아요 (오랜 세월)
	var g := clampf((t - T_GROW) / (T_CRACK - T_GROW), 0.0, 1.0)
	var spin := _ease(g) * TAU * 4.0
	var day := 0.5 + 0.5 * cos(spin)
	if t < T_GROW:
		day = 0.55 + 0.45 * _ease(t / 3.0)
	if t > T_CRACK and t < T_POP:      # 금이 갈 땐 어스름 — 틈으로 새는 빛이 보이게
		day = lerpf(1.0, 0.16, _ease((t - T_CRACK) / 0.8))
	elif t >= T_POP:
		day = lerpf(0.16, 1.0, _ease((t - T_POP) / 0.8))
	_sun.rotation = Vector3(deg_to_rad(-48.0 + 14.0 * sin(spin)), deg_to_rad(28.0) + spin, 0)
	_sun.light_energy = lerpf(0.14, 0.62, day)
	_sun.light_color = Color("#9db4ff").lerp(Color("#fff0da"), day)
	_env.ambient_light_energy = lerpf(0.22, 0.30, day)
	var sky := Color("#3c4a74").lerp(Color("#9dbcc4"), day)
	if t > T_POP:
		sky = sky.lerp(Color("#ecd9bd"), _ease((t - T_POP) / 2.0))
	_env.background_color = sky
	_env.fog_light_color = sky
	# 산호
	for c in _coral:
		var q: float = (t - float(c[1])) / float(c[2])
		var n: Node3D = c[0]
		if n.has_meta("pierce") and t >= T_POP:
			n.visible = false
			continue
		n.visible = q > 0.0
		if q > 0.0:
			var e := 1.0 - pow(1.0 - minf(q, 1.0), 2.2)
			n.scale = Vector3(e * 0.75 + 0.25 * e * e, e, e * 0.75 + 0.25 * e * e) * float(c[3]) + Vector3.ONE * 0.001
	# 금
	if t < T_POP:
		var c := clampf((t - T_CRACK) / (T_POP - T_CRACK), 0.0, 1.0)
		var pulse := 0.75 + 0.25 * sin(t * 18.0)
		_core_mat.emission_energy_multiplier = 2.2 * c * c * pulse
		_lamp.light_energy = 0.9 * c * c * pulse
		for p in _panels:
			(p[0] as Node3D).position = p[1] + p[2] * (0.09 * c * c + 0.012 * c * sin(t * 43.0 + p[1].x * 9.0 + p[1].y * 5.0))
		var want := int(c * 6.0)
		if want > _crack_n:
			_crack_n = want
			_tone(170.0 + want * 22.0, 60.0, 0.1, 0.09, "cine_crack")
	elif not _popped:
		_pop()
	if t >= T_POP:
		_core_mat.emission_energy_multiplier = 0.0
		_lamp.light_energy = maxf(0.0, 1.6 * (1.0 - (t - T_POP) / 0.9))
		for p in _panels:
			var n: Node3D = p[0]
			if n.position.y <= 0.04 and (p[3] as Vector3).y <= 0.0:
				continue
			p[3] += Vector3(0, -9.0, 0) * dt
			n.position += p[3] * dt
			n.rotate(p[4], p[5] * dt)
			if n.position.y < 0.04:
				n.position.y = 0.04
				p[3] = Vector3(p[3].x * 0.3, 0, p[3].z * 0.3)
		_mol_step()
	# 글
	var caps: Array = main.get_node("/root/Save").Story.data().get("cine", [])
	var a := 0.0
	for j in caps.size():
		if t >= float(caps[j][0]) and t < float(caps[j][1]):
			if _cap_i != j:
				_cap_i = j
				_cap.text = str(caps[j][2])
			a = minf(1.0, minf((t - float(caps[j][0])) / 0.5, (float(caps[j][1]) - t) / 0.4))
	_cap.modulate.a = a
	# 처음은 어둠에서, 팡 할 때 번쩍, 끝은 하얗게
	var w := 0.0
	_white.color = Color.WHITE
	if t < 0.9:
		w = 1.0 - t / 0.9
		_white.color = Color("#0d0a1c")
	elif t > T_POP and t < T_POP + 0.45:
		w = 0.9 * (1.0 - (t - T_POP) / 0.45)
	elif t > T_END - 0.7:
		w = clampf((t - T_END + 0.7) / 0.7, 0.0, 1.0)
	_white.modulate.a = w
	if t >= T_END:
		_finish()


func _pop() -> void:
	_popped = true
	_core.visible = false
	_shell.visible = true
	_mol.visible = true
	_dust.emitting = true
	_tone(240.0, 55.0, 0.35, 0.14, "cine_burst")
	_tone(520.0, 1560.0, 0.3, 0.1, "jg_awaken")
	main.get_node("/root/Save").buzz(60)


func _mol_step() -> void:
	var k := clampf((t - T_POP) / (T_LAND - T_POP), 0.0, 1.0)
	var from := Vector3(0, 0.75, 0.2)
	var s := 0.0
	if k < 1.0:
		_mol.position = from.lerp(LAND_AT, k) + Vector3(0, sin(k * PI) * 1.35, 0)
		_mol.rotation = Vector3(-TAU * _ease(k), 0.0, 0.0)      # 한 바퀴 구르며 튀어나와요
		_mol.scale = Vector3.ONE * lerpf(0.3, 1.0, minf(1.0, k * 2.5))
		s = -0.16 * sin(k * PI)
	else:
		if not _landed:
			_landed = true
			_tone(660.0, 990.0, 0.16, 0.07, "mol_land")
		var u := t - T_LAND
		s = 0.42 * exp(-u * 3.6) * cos(u * 15.0)
		_mol.position = LAND_AT
		_mol.scale = Vector3.ONE
		if u > 1.7:      # 폴짝
			var h := fmod(u - 1.7, 0.62) / 0.62
			if u < 1.7 + 1.24:
				_mol.position.y = sin(h * PI) * 0.22
				s = 0.12 * cos(h * TAU)
		_mol.rotation = Vector3(0, 0.12 + 0.35 * _ease((u - 0.7) / 0.4) * (1.0 - _ease((u - 1.3) / 0.4)) , 0.06 * sin(u * 3.0))      # 두리번
		if u > 1.5 and not _smiled:
			_smiled = true
			(_mol_body.get_child(0) as Node3D).call("react", 11, 3.0)
			_tone(900.0, 1350.0, 0.12, 0.06, "mol_talk")
	_mol_body.scale = Vector3(1.0 + s * 0.7, 1.0 - s, 1.0 + s * 0.7)


func _finish() -> void:
	if _over:
		return
	_over = true
	var S = main.get_node("/root/Save")
	S.d["cine"] = true
	S.save()
	main.get_viewport().disable_3d = false
	done.emit()
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	# 하얀 화면에서 홈이 떠올라요
	for c in get_child(0).get_children():
		c.visible = c == _white
	_white.color = Color.WHITE
	_white.modulate.a = 1.0
	(get_child(0) as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.tween_property(_white, "modulate:a", 0.0, 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(queue_free)


func _exit_tree() -> void:
	if is_instance_valid(main) and main.is_inside_tree():
		main.get_viewport().disable_3d = false
