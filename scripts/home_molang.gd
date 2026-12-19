extends Node3D
## 홈 바닥을 돌아다니는 몰랑이 하나 (도감에 모은 숫자마다 한 마리).
## 말랑한 젤리 공 + 눈·볼 + 머리 위 숫자. 통통 뛰어다니다가 가끔 멈춰 쉬어요. 누르면 폴짝 + 하트.

const GameCore := preload("res://scripts/game_core.gd")
const SaveS := preload("res://scripts/save.gd")

## 섬 소리 (파일이 있을 때만 · 사용자 결정 12-06): 깡총 소리는 이따금 한두 번, 몰릴 땐 두어 번 겹치는 정도로
static var _amb_next := 0       # 다음 깡총 소리를 낼 수 있는 시각(ms) — 모든 몰랑이가 같이 씀
static var _amb_burst := 0      # 이 시각(ms)까지는 다른 몰랑이 깡총도 한 번 더 겹쳐 울려요
static var _amb_left := 0
const AMB_GAP := Vector2(10.0, 25.0)     # [미정] 소리 사이 간격(초)
const AMB_BURST_P := 0.35               # [미정] 두어 번 겹칠 확률

var t := 1
var who := "t:1"          # "t:5" 숫자 몰랑이 · "b:cat" 상자 몰랑이
var look := {}            # 상자 몰랑이 모양 (Save.BOX_MOLS)
var shiny := false
var made := 0
var fluff := false        # 솜털이인가 (누르면 하트만, 자라지 않음)
var cells: Array = []     # 돌아다닐 수 있는 섬 칸 (Vector2i, 홈과 같은 배열을 같이 써서 땅이 늘면 바로 넓게 다녀요)
var floor_y := 1.0

var body: Node3D           # 찌그러짐·통통 (발밑 기준)
var mesh: MeshInstance3D
var label: Label3D
var r := 0.2
var target := Vector3.ZERO
var wait := 0.0
var hop_t := -1.0          # 뛰는 중 0→1
var hop_from := Vector3.ZERO
var hop_to := Vector3.ZERO
var hop_len := 0.42
var squash := 0.0          # 착지 찌그러짐
var clock := 0.0
var sparkle: CPUParticles3D
var shadow: MeshInstance3D
static var _sh_mat: StandardMaterial3D


var body_mat: StandardMaterial3D
## 하는 일 [사용자 요청 2026-12-09 밤]: walk 돌아다니기 · rest 앉아 쉬기 · watch 섬 끝에서 밖 구경 · sleep 자기 — 끝나면 다음 일을 랜덤으로
var mode := "walk"
var mode_t := 0.0          # 쉬기·구경·자기 남은 시간(초)
var zzz: Label3D
const MODE_P := {"walk": 0.34, "rest": 0.26, "watch": 0.20, "sleep": 0.20}      # [미정] 고를 확률
## 물 큐브 섬에서는 털 없는 몸으로 물속을 「또잉」 떠다녀요 (main.gd 가 setup 전에 켬 · scripts/water_cube.gd) [사용자 요청 2026-12-10]
var water := false
var w_vel := Vector3.ZERO
var w_to := Vector3.ZERO
var w_beat := 0.0
var w_pulse := 0.0
var w_yaw := 0.0
const WCUBE := preload("res://scripts/water_cube.gd")
var m3d: Node3D         # 털 몰랑이 3D 모델 (스위치 mollang3d_home · scripts/mollang3d.gd). 없으면 예전 젤리 공
const M3D := preload("res://scripts/mollang3d.gd")
const M3D_H := 0.95        # 모델 키(1배일 때)
var rare := -1          # 상자 몰랑이 희귀도 (0 보통 · 1 희귀 · 2 전설), 숫자 몰랑이는 -1


var ground := Callable()      # (x, z) → 땅 높이. 계단식 섬용 (없으면 floor_y 한 높이)


func _gy(p: Vector3) -> float:
	return float(ground.call(p.x, p.z)) if ground.is_valid() else floor_y


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func setup(w: String, is_shiny: bool, count: int, walk: Array, fy: float) -> void:
	who = w
	if w.begins_with("f:"):      # 솜털이 (상자 친구의 가족): 같은 색 작은 털뭉치, 귀·모자 없음
		fluff = true
		w = "b:" + w.substr(2)
	if w.begins_with("t:"):
		t = w.substr(2).to_int()
	else:
		look = SaveS.box_mol(w.substr(2))
		t = 7 + mini(int(look.get("r", 0)), 2) * 2      # 크기만 (상자 몰랑이는 보통 → 전설일수록 조금 크게)
	shiny = is_shiny
	made = count
	cells = walk
	floor_y = fy
	r = clampf(0.2 + 0.024 * t, 0.22, 0.55)
	var sv0 := get_node_or_null("/root/Save")
	if sv0 and sv0.feat("home_mol_big", true):
		r *= float(preload("res://scripts/isles.gd").conf().get("mol_scale", 1.2))      # [사용자 요청 2026-12-09] 폰에서 털·얼굴이 보이게 조금 크게 (뛰는 거리·부딪힘·그림자도 같이)
	if fluff:
		r = 0.17
	elif not look.is_empty() and _grows():
		r *= float(BOX_SIZE[Save.Grow.stage(gkey())])
	hop_len = 0.34 + r * 0.5
	clock = randf() * 10.0
	wait = randf_range(0.2, 2.5)
	_build()
	_build_growth()
	position = _pick_target()
	rotation.y = randf() * TAU
	_next_mode()
	if mode == "watch": mode = "rest"; mode_t = randf_range(3.0, 9.0)      # 처음엔 그 자리에서


func _build() -> void:
	body = Node3D.new()
	add_child(body)
	var col := GameCore.tier_color(t)
	if not look.is_empty():
		col = Color("#ffffff") if look["col"] == "rainbow" else Color(str(look["col"]))
	var sv := get_node_or_null("/root/Save")
	if sv and sv.feat("mollang3d_home", true):
		_build_3d(col)
		return
	mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 1.7
	sm.radial_segments = 20
	sm.rings = 10
	mesh.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	if look.is_empty():
		# 숫자 몰랑이: 평범한 단색 (광택·반사 없이) [사용자 결정 2026-12-06]
		m.roughness = 1.0
		m.metallic_specular = 0.0
	else:
		# 상자 몰랑이: 희귀도가 높을수록 화려한 오팔 재질 (빛 테두리 색이 천천히 돌아요 · _process)
		rare = mini(int(look.get("r", 0)), 2)      # 이벤트(3)는 에픽과 같은 재질
		m.roughness = [0.4, 0.25, 0.15][rare]
		m.rim_enabled = true
		m.rim = [0.5, 0.8, 1.0][rare]
		m.rim_tint = [0.5, 0.15, 0.0][rare]
		if rare >= 1:
			m.clearcoat_enabled = true
			m.clearcoat = 0.6 + 0.4 * (rare - 1)
			m.clearcoat_roughness = 0.2
			m.emission_enabled = true
			m.emission_energy_multiplier = 0.12 + 0.13 * (rare - 1)
	if shiny:
		m.emission_enabled = true
		m.emission = Color("#ffd84a")
		m.emission_energy_multiplier = 0.35
		m.metallic = 0.3
	if look.get("id", "") == "ghost":
		m.emission_enabled = true
		m.emission = Color(0.75, 0.88, 1.0)
		m.emission_energy_multiplier = 0.4
	elif look.get("id", "") == "gold":
		m.metallic = 0.6
		m.roughness = 0.25
	body_mat = m
	mesh.material_override = m
	mesh.position.y = r * 0.85
	body.add_child(mesh)
	if not look.is_empty() and not fluff:
		_add_parts(col)
	_build_shadow()
	# 눈 두 개 + 볼
	var em := StandardMaterial3D.new()
	em.albedo_color = Color("#2a2533")
	em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color("#f7a7b8")
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for sx in [-1, 1]:
		var e := MeshInstance3D.new()
		var es := SphereMesh.new()
		es.radius = r * 0.11
		es.height = r * 0.26
		# [최적화 12-08] 기본 SphereMesh 는 64×32 칸(삼각형 약 4천 개) — 눈·볼 4개가 몰랑이 한 마리 삼각형의 97% 였어요. 화면에서 몇 픽셀이라 10×5 로
		es.radial_segments = 10
		es.rings = 5
		e.mesh = es
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		e.material_override = em
		e.position = Vector3(sx * r * 0.36, r * 0.98, r * 0.86)
		body.add_child(e)
		var b := MeshInstance3D.new()
		var bs := SphereMesh.new()
		bs.radius = r * 0.12
		bs.height = r * 0.08
		bs.radial_segments = 10
		bs.rings = 5
		b.mesh = bs
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.material_override = bm
		b.position = Vector3(sx * r * 0.58, r * 0.78, r * 0.76)
		body.add_child(b)
	_build_extras()


## 털 몰랑이 3D 모델로 만들기: 털 색·눈 색은 data/species.json (숫자 = list, 상자 = box_furry, 없으면 예전 몸 색)
func _build_3d(col: Color) -> void:
	var fur := "#" + col.to_html(false)
	var eye := "#2a2533"
	var belly := ""
	if look.is_empty():
		var sp: Dictionary = SaveS.species(t)
		fur = str(sp.get("fur", fur))
		eye = str(sp.get("eye", eye))
		belly = str(sp.get("belly", ""))
	else:
		var bc: Dictionary = M3D.box_colors(str(look.get("id", "")))
		fur = str(bc.get("fur", "rainbow" if look["col"] == "rainbow" else fur))
		eye = str(bc.get("eye", eye))
		belly = str(bc.get("belly", ""))
	m3d = M3D.new()
	body.add_child(m3d)
	m3d.scale = Vector3.ONE * (r * 1.7 / M3D_H)
	m3d.setup(fur, eye, 6 if fluff else 4, belly, water)       # 4 = 디테일 모델(lite4) · 무거우면 6 [사용자 요청 2026-12-09 밤]
	if water:
		m3d.show_fur(false)
		w_to = WCUBE.float_spot()
		w_beat = randf_range(0.0, 2.0)
		w_yaw = randf() * TAU
	if not look.is_empty() and not fluff:
		var keep := look
		look = look.duplicate()
		look["pat"] = "none"          # 점·줄무늬 도형은 털 모델에 안 맞아 빼요 (귀·모자는 그대로)
		_add_parts(M3D.palette(Color(fur)).body if fur != "rainbow" else Color("#fff4e4"))
		look = keep
	_build_shadow()
	_build_extras()


func _build_shadow() -> void:
	var sv := get_node_or_null("/root/Save")
	if sv and sv.feat("m3d_soft_shadow", true) and not bool(sv.d.get("pixel_art", not sv.feat("coral_island", true))):
		_build_soft_shadow()
		return
	# 발밑 그림자: 도트 화면은 반투명이 안 보여서, 잔디보다 어두운 불투명 원으로 (뛰면 작아져요)
	if _sh_mat == null:
		_sh_mat = StandardMaterial3D.new()
		_sh_mat.albedo_color = Color(0.25, 0.42, 0.2)
		_sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow = MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = r * 0.95
	sc.bottom_radius = r * 0.95
	sc.height = 0.01
	sc.radial_segments = 16
	shadow.mesh = sc
	shadow.material_override = _sh_mat
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.position.y = 0.012
	add_child(shadow)


## [12-09 손봄] 도트 화면이 꺼져 있으면 발밑 그림자를 가장자리가 흐린 반투명 원으로 (스티커처럼 딱딱한 초록 원 대신). 재질은 모두 같이 써요
static var _soft_mat: StandardMaterial3D
func _build_soft_shadow() -> void:
	if _soft_mat == null:
		var g := Gradient.new()
		g.set_color(0, Color(0.05, 0.08, 0.04, 0.42))
		g.set_color(1, Color(0.05, 0.08, 0.04, 0.0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 64
		gt.height = 64
		_soft_mat = StandardMaterial3D.new()
		_soft_mat.albedo_texture = gt
		_soft_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_soft_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_soft_mat.no_depth_test = false
		_soft_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shadow = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(r * 2.3, r * 2.3)
	shadow.mesh = pm
	shadow.material_override = _soft_mat
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.position.y = 0.012
	add_child(shadow)

func _build_extras() -> void:
	# 머리 위 숫자
	label = Label3D.new()
	label.text = GameCore.num_text(t)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font = load("res://assets/fonts/Poppins-Light.ttf")
	label.font_size = 64
	label.outline_size = 14
	label.modulate = Color("#ffe27a") if shiny else Color.WHITE
	label.outline_modulate = Color(0.08, 0.1, 0.12, 0.85)
	label.pixel_size = 0.0032 + r * 0.004
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD     # 도트 화면(화면 텍스처)에도 보이게 불투명 단계에서 그려요
	label.position.y = r * 1.75 + 0.12
	label.visible = false        # 평소엔 숨기고 누르면 잠깐 (작은 글씨가 도트 화면에서 뭉개져 보였음)
	add_child(label)
	if shiny:
		sparkle = CPUParticles3D.new()
		sparkle.amount = 10
		sparkle.lifetime = 1.2
		sparkle.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		sparkle.emission_sphere_radius = r * 1.1
		sparkle.gravity = Vector3(0, 0.25, 0)
		sparkle.initial_velocity_max = 0.05
		var q := QuadMesh.new()
		q.size = Vector2.ONE * 0.05
		var qm := StandardMaterial3D.new()
		qm.albedo_color = Color(1, 0.93, 0.6)
		qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		q.material = qm
		sparkle.mesh = q
		sparkle.position.y = r * 0.9
		add_child(sparkle)


## 상자 몰랑이 귀·모자·무늬 (간단한 도형)
func _part(mesh_res: Mesh, col: Color, pos: Vector3, rot := Vector3.ZERO, emit := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh_res
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.5
	if emit:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 0.4
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	body.add_child(mi)
	acc.append(mi)
	return mi


func _sphere(rad: float, h := -1.0) -> SphereMesh:
	var sm := SphereMesh.new()
	sm.radius = rad
	sm.height = rad * 2.0 if h < 0 else h
	sm.radial_segments = 12
	sm.rings = 6
	return sm


func _cone(rad: float, h: float) -> CylinderMesh:
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = rad
	cm.height = h
	cm.radial_segments = 10
	return cm


func _add_parts(col: Color) -> void:
	var top := r * 1.62
	match str(look.get("ear", "none")):
		"cat":
			for sx in [-1, 1]:
				_part(_cone(r * 0.26, r * 0.5), col, Vector3(sx * r * 0.5, top - r * 0.05, 0), Vector3(0, 0, -sx * 0.35))
		"bunny":
			for sx in [-1, 1]:
				var cap := CapsuleMesh.new()
				cap.radius = r * 0.13
				cap.height = r * 1.0
				_part(cap, col, Vector3(sx * r * 0.3, top + r * 0.3, 0), Vector3(0, 0, -sx * 0.18))
		"bear":
			for sx in [-1, 1]:
				_part(_sphere(r * 0.22), col, Vector3(sx * r * 0.58, top - r * 0.12, 0))
	var pt: int = {"long": 10, "antler": 11, "fox": 13}.get(str(look.get("ear", "none")), 0)      # 숫자 몰랑이 귀 모양을 같이 써요 (mol_parts.gd)
	if pt > 0:
		acc.append(Parts.ears(body, pt, r, [col, Color("#f7b6bd"), col.darkened(0.3), Color.WHITE]))
	if look.has("tail"):
		acc.append(Parts.tail(body, 13, r, [col, Color("#f7b6bd"), col.darkened(0.3), Color.WHITE]))
	match str(look.get("hat", "none")):
		"scarf_pink":
			var tm := TorusMesh.new()
			tm.inner_radius = r * 0.74; tm.outer_radius = r * 1.06
			var sc := _part(tm, Color("#ff7f9c"), Vector3(0, r * 0.36, r * 0.02))
			sc.scale.y = 0.8
			_part(_sphere(r * 0.2, r * 0.62), Color("#ff7f9c"), Vector3(r * 0.42, r * 0.16, r * 0.92), Vector3(0.2, 0, 0.25))
		"berry":
			for sx in [-1, 1]:
				_part(_sphere(r * 0.2, r * 0.1), Color("#4fae6a"), Vector3(sx * r * 0.18, top + r * 0.04, r * 0.18), Vector3(0, 0, -sx * 0.3))
				_part(_sphere(r * 0.1), Color("#ff5d6c"), Vector3(sx * r * 0.08, top + r * 0.13, r * 0.24))
		"tophat":
			for q in [[0.62, 0.07, 0.04, "#57498a"], [0.40, 0.46, 0.28, "#4a3f74"], [0.42, 0.11, 0.13, "#ff7f9c"]]:
				var hm := CylinderMesh.new()
				hm.top_radius = r * q[0]; hm.bottom_radius = r * q[0] * (1.0 if q[1] < 0.2 else 0.9); hm.height = r * q[1]; hm.radial_segments = 22
				_part(hm, Color(str(q[3])), Vector3(-r * 0.05, top + r * q[2], 0), Vector3(0, 0, 0.12))
			_part(_cone(r * 0.09, r * 0.42), Color("#ff9a3d"), Vector3(0, r * 0.74, r * 1.08), Vector3(PI * 0.5, 0, 0))
		"crown":
			var cy := CylinderMesh.new()
			cy.top_radius = r * 0.36
			cy.bottom_radius = r * 0.3
			cy.height = r * 0.3
			cy.radial_segments = 8
			_part(cy, Color("#ffcf3a"), Vector3(0, top + r * 0.1, 0), Vector3.ZERO, true)
		"leaf":
			_part(_sphere(r * 0.22, r * 0.12), Color("#5fcf6a"), Vector3(r * 0.12, top + r * 0.1, 0), Vector3(0, 0, -0.5))
		"flower":
			_part(_sphere(r * 0.14), Color("#ff9dc0"), Vector3(r * 0.35, top - r * 0.05, r * 0.2))
			_part(_sphere(r * 0.08), Color("#ffe27a"), Vector3(r * 0.38, top - r * 0.02, r * 0.3))
		"ribbon":
			for sx in [-1, 1]:
				_part(_sphere(r * 0.16, r * 0.12), Color("#ff6f9c"), Vector3(r * 0.25 + sx * r * 0.14, top - r * 0.02, r * 0.1))
		"horn":
			for sx in [-1, 1]:
				_part(_cone(r * 0.13, r * 0.42), Color("#5a3a8a"), Vector3(sx * r * 0.42, top + r * 0.05, 0), Vector3(0, 0, -sx * 0.3))
		"santa":
			_part(_cone(r * 0.42, r * 0.7), Color("#e8404a"), Vector3(0, top + r * 0.25, 0), Vector3(0, 0, -0.25))
			_part(_sphere(r * 0.11), Color.WHITE, Vector3(r * 0.16, top + r * 0.6, 0))
		"star":
			_part(_sphere(r * 0.14), Color("#ffe27a"), Vector3(0, top + r * 0.2, 0), Vector3.ZERO, true)
	match str(look.get("pat", "none")):
		"spots", "stars":
			var pc := Color("#ffe27a") if look["pat"] == "stars" else col.darkened(0.3)
			for d in [Vector3(-0.5, 0.9, 0.7), Vector3(0.6, 0.7, 0.62), Vector3(0.1, 1.25, 0.75), Vector3(-0.7, 1.2, 0.3)]:
				_part(_sphere(r * 0.1), pc, Vector3(d.x * r, d.y * r, d.z * r), Vector3.ZERO, look["pat"] == "stars")
		"stripe":
			for k in [-0.35, 0.0, 0.35]:
				var bx := BoxMesh.new()
				bx.size = Vector3(r * 0.1, r * 0.08, r * 0.9)
				_part(bx, col.darkened(0.35), Vector3(k * r, top - r * 0.08, 0))


var held := false      # 연출 중 (main.gd 가 직접 옮겨요 — 혼자 돌아다니지 않음)


func _process(dt: float) -> void:
	if held:
		return
	clock += dt
	_rd_t -= dt
	if _rd_t <= 0.0:      # 켜 둔 채로 다 자라도 바로 반짝이게
		_rd_t = 1.0
		if _grows() or Save.Story.on(): _check_ready()
		_check_sky()
	if tip and tip.visible:
		tip.position.y = r * 2.0 + 0.28 + sin(clock * 4.0) * 0.05
	if halo and halo.visible:
		halo.scale = Vector3.ONE * (1.0 + 0.10 * sin(clock * 3.0))
		halo.transparency = 0.30 + 0.16 * sin(clock * 3.0)
	if beam and beam.visible:
		beam.transparency = 0.42 + 0.14 * sin(clock * 2.2)
	if rv_t >= 0.0:
		_reveal_step(dt)
		return
	if shadow:
		var hgt := position.y - floor_y
		shadow.position.y = -hgt + 0.012
		var k := clampf(1.0 - hgt * 1.5, 0.55, 1.0)
		shadow.scale = Vector3(k, 1, k * 0.9)
	if look.get("col", "") == "rainbow" and body_mat:
		body_mat.albedo_color = Color.from_hsv(fmod(clock * 0.2, 1.0), 0.45, 1.0)
	if rare >= 1 and body_mat and not shiny and look.get("id", "") != "ghost":
		# 오팔: 빛나는 색이 무지갯빛으로 천천히 돌아요 (전설은 더 빠르고 진하게) · 재질 값 하나만 바꿔서 가벼움
		var hue := fmod(clock * (0.08 if rare == 1 else 0.16) + position.x * 0.3, 1.0)
		body_mat.emission = Color.from_hsv(hue, 0.55 if rare == 1 else 0.8, 1.0)
	if water and m3d:
		_float_step(dt)
		return
	if hop_t >= 0.0:
		hop_t += dt / 0.38
		var k := minf(hop_t, 1.0)
		var p := hop_from.lerp(hop_to, k)
		var y0 := _gy(hop_from)
		var y1 := _gy(hop_to)
		floor_y = maxf(y0, y1) if k < 0.5 else y1      # 그림자는 딛는 쪽 땅에
		p.y = lerpf(y0, y1, k) + sin(k * PI) * (0.12 + r * 0.35 + absf(y1 - y0) * 0.45)
		position = p
		body.scale = Vector3(0.92, 1.12, 0.92) if k < 0.85 else Vector3.ONE
		if hop_t >= 1.0:
			hop_t = -1.0
			floor_y = _gy(position)
			position.y = floor_y
			squash = 1.0
			if _flat(position, target) < hop_len * 0.6:
				wait = randf_range(1.0, 4.0)
	else:
		floor_y = _gy(position)
		position.y = floor_y
		if squash > 0.0:
			squash = maxf(0.0, squash - dt * 5.0)
		# 숨쉬기: 가만히 있을 때도 말랑말랑 (잘 땐 느리고 크게, 납작하게)
		var asleep := mode == "sleep" and mode_t > 0.0
		var br := sin(clock * (1.3 if asleep else 2.4)) * (0.045 if asleep else 0.03)
		var sq := squash * 0.22
		if m3d: sq = squash * 0.26 * cos((1.0 - squash) * 7.0)      # 털 몰랑이는 착지하고 뽀잉뽀잉 한두 번 출렁
		if asleep: sq += 0.08
		body.scale = Vector3(1.0 + sq + br, 1.0 - sq - br, 1.0 + sq + br)
		if zzz and zzz.visible:
			zzz.position.y = r * 1.9 + 0.1 + fmod(clock * 0.12, 0.22)
		if mode_t > 0.0:                # 쉬는 중 · 구경 중 · 자는 중
			mode_t -= dt
			if mode_t <= 0.0:
				_next_mode()
			return
		wait -= dt
		if wait <= 0.0:
			if _flat(position, target) < hop_len * 0.6 or target == Vector3.ZERO:
				if mode == "watch":     # 섬 끝에 도착: 바깥을 보고 한참 구경
					var out := position - _center()
					rotation.y = atan2(out.x, out.z) + randf_range(-0.35, 0.35)
					mode_t = randf_range(5.0, 12.0)
					return
				_next_mode()
				if mode_t > 0.0:
					return
			var dir := target - position
			dir.y = 0
			var step := dir.normalized() * minf(hop_len, dir.length())
			hop_from = position
			hop_to = position + step
			hop_t = 0.0
			_amb_hop()
			rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 0.8)
			wait = randf_range(0.12, 0.45)       # 잠깐씩 끊어서 통통


## 물속을 떠다니기: 일정 박자로 「또잉」 몸을 오므렸다 펴면서 조금씩 나아가고, 그 사이엔 물에 밀려 느려져요
func _float_step(dt: float) -> void:
	if busy:      # 이야기하는 동안은 그 자리에서 살랑살랑, 얼굴은 카메라 쪽
		face_cam()
		w_yaw = rotation.y
		w_vel = Vector3.ZERO
		var bs := sin(clock * 2.2) * 0.04
		body.scale = Vector3(1.0 - bs, 1.0 + bs, 1.0 - bs)
		body.rotation.z = sin(clock * 1.1) * 0.06
		return
	if hop_t >= 0.0:          # 눌렸을 때: 위로 통 튀어 올라요
		hop_t = -1.0
		w_vel += Vector3(0, 1.4, 0)
		w_pulse = 1.0
	w_beat -= dt
	if position.distance_to(w_to) < 0.7:
		w_to = WCUBE.float_spot()
	if w_beat <= 0.0:
		w_beat = randf_range(1.8, 2.9)
		w_pulse = 1.0
		w_vel += (w_to - position).normalized() * randf_range(0.55, 0.8) + Vector3(0, 0.12, 0)
	w_vel = w_vel.lerp(Vector3(0, -0.05, 0), 1.0 - exp(-dt * 1.1))
	var p := position + w_vel * dt
	var lim := WCUBE.W * 0.5 - 0.75
	p.x = clampf(p.x, -lim, lim)
	p.z = clampf(p.z, -lim, lim)
	floor_y = WCUBE.sand_h(p.x, p.z)
	p.y = clampf(p.y, floor_y + 0.02, WCUBE.H - 1.2 - r)
	position = p
	if Vector2(w_vel.x, w_vel.z).length() > 0.08:
		w_yaw = lerp_angle(w_yaw, atan2(w_vel.x, w_vel.z), 1.0 - exp(-dt * 1.6))
	rotation.y = w_yaw + sin(clock * 0.5 + float(t)) * 0.15
	if w_pulse > 0.0:
		w_pulse = maxf(0.0, w_pulse - dt * 1.25)
	var s := w_pulse * 0.24 * cos((1.0 - w_pulse) * 9.0) + sin(clock * 1.6 + float(t)) * 0.03
	body.scale = Vector3(1.0 - s, 1.0 + s, 1.0 - s)
	body.rotation.z = sin(clock * 0.7 + float(t)) * 0.10 - clampf(w_vel.x, -1.0, 1.0) * 0.10


## 다음에 할 일을 랜덤으로
func _next_mode() -> void:
	if water:              # 물속에서는 쉬기·자기 없이 계속 떠다녀요
		mode = "walk"
		mode_t = 0.0
		return
	var x := randf()
	var pick := "walk"
	for k in MODE_P:
		x -= float(MODE_P[k])
		if x <= 0.0:
			pick = k
			break
	if pick == "sleep" and mode == "sleep": pick = "walk"      # 연달아 자지는 않게
	_set_sleep(pick == "sleep")
	mode = pick
	mode_t = 0.0
	match pick:
		"walk": target = _pick_target()
		"rest": mode_t = randf_range(4.0, 10.0)
		"sleep": mode_t = randf_range(12.0, 28.0)
		"watch": target = _edge_target()
	wait = randf_range(0.3, 1.2)


func _set_sleep(on: bool) -> void:
	if m3d: m3d.hold(9 if on else -1)
	if on and zzz == null:
		zzz = Label3D.new()
		zzz.text = "z Z"
		zzz.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		zzz.font_size = 44
		zzz.outline_size = 10
		zzz.modulate = Color("#dfe8ff")
		zzz.outline_modulate = Color(0.1, 0.12, 0.25, 0.85)
		zzz.pixel_size = 0.003 + r * 0.003
		zzz.alpha_cut = Label3D.ALPHA_CUT_DISCARD
		zzz.position = Vector3(r * 0.7, r * 1.9 + 0.1, 0)
		add_child(zzz)
	if zzz: zzz.visible = on


func _center() -> Vector3:
	if cells.is_empty(): return Vector3.ZERO
	var c := Vector2.ZERO
	for v in cells: c += Vector2(v.x, v.y)
	c /= cells.size()
	return Vector3(c.x, 0, c.y)


## 구경하러 갈 곳: 몇 칸 골라 본 것 중 섬 가운데에서 가장 먼 칸(가장자리)
func _edge_target() -> Vector3:
	if not _front().is_empty(): return _pick_target()
	if cells.is_empty(): return _pick_target()
	var ce := _center()
	var best: Vector2i = cells[randi() % cells.size()]
	for i in 6:
		var c: Vector2i = cells[randi() % cells.size()]
		if Vector2(c.x - ce.x, c.y - ce.z).length() > Vector2(best.x - ce.x, best.y - ce.z).length(): best = c
	var out := Vector2(best.x - ce.x, best.y - ce.z).normalized() * 0.25
	return Vector3(best.x + out.x, floor_y, best.y + out.y)


## 다음에 갈 곳: 섬 칸 하나를 골라 그 안 아무 데나
func _pick_target() -> Vector3:
	var fr := _front()
	if not fr.is_empty():
		var f: Vector2i = fr[randi() % fr.size()]
		return Vector3(f.x + randf_range(-0.3, 0.3), floor_y, f.y + randf_range(-0.3, 0.3))
	if cells.is_empty():
		return Vector3(0, floor_y, 0)
	var c: Vector2i = cells[randi() % cells.size()]
	return Vector3(c.x + randf_range(-0.3, 0.3), floor_y, c.y + randf_range(-0.3, 0.3))


## 누르면 폴짝 + 하트
## 걸어 다니며 깡총할 때: 대부분은 조용하고, 이따금 mol_hop 한 번 (가끔 다른 몰랑이가 곧바로 한 번 더 겹침)
func _amb_hop() -> void:
	var now := Time.get_ticks_msec()
	if now < _amb_burst and _amb_left > 0:
		_amb_left -= 1
		_play_snd("mol_hop")
		return
	if now < _amb_next:
		return
	_amb_next = now + int(randf_range(AMB_GAP.x, AMB_GAP.y) * 1000.0)
	_play_snd("mol_hop")
	if randf() < AMB_BURST_P:
		_amb_burst = now + 700
		_amb_left = 1 + (1 if randf() < 0.3 else 0)


func _play_snd(id: String) -> void:
	var snd := get_node_or_null("/root/Snd")
	if snd:
		snd.sfx(id)


func poke() -> void:
	get_tree().create_timer(0.12).timeout.connect(func(): _play_snd("mol_heart"))      # 하트가 뜰 때 (파일이 있을 때만)
	hop_from = position
	hop_to = position
	hop_t = 0.0
	wait = 1.5
	if mode_t > 0.0 or mode == "watch":       # 쉬거나 자다가 눌리면 깨서 다시 돌아다녀요
		_set_sleep(false)
		mode = "walk"
		mode_t = 0.0
		target = _pick_target()
	if m3d: m3d.react([11, 13, 10].pick_random(), 1.6)       # 누르면 웃어요
	var h := Label3D.new()
	var clan:=Save.family(str(gkey())) if not look.is_empty() and not fluff else 0
	var hi:=0 if fluff else Save.star_lv(gkey())      # 1 별빛 · 2 무지개 · 3 은하수 (scripts/ui/star_hi.gd)
	var stars:=hi>0
	h.text = ("✦ ✦ ♥ ✦ ✦" if hi>=3 else "✦ ♥ ✦") if stars else ("♥ ♥ ♥" if clan>=10 else ("♥ ♥" if clan>=6 else "♥"))
	if clan>=3 or stars:
		var many:int=StarHi.COUNT[hi]
		for i in (many if stars else (6 if clan>=6 else 3)):
			var dot:=MeshInstance3D.new()
			var sphere:=SphereMesh.new()
			sphere.radius=0.035 if stars else 0.025
			sphere.height=sphere.radius*2.0
			sphere.radial_segments=8
			sphere.rings=4
			var mat:=StandardMaterial3D.new()
			mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color=StarHi.color(hi,i,many) if stars else Color("#ffaace")
			sphere.material=mat
			dot.mesh=sphere
			if hi>1:      # 무지개·은하수는 구슬 대신 네 갈래 별
				dot.mesh=StarHi.star_mesh()
				dot.material_override=StarHi.mat(StarHi.color(hi,i,many))
				dot.scale=Vector3.ONE*r*0.24
			add_child(dot)
			dot.position=Vector3.UP*r
			var angle:=TAU*i/(8.0 if stars else (6.0 if clan>=6 else 3.0))
			var dest:=Vector3(cos(angle)*r*1.6,r*(2.1+0.45*sin(angle*3)),sin(angle)*r*1.6)
			if hi>1: dest=StarHi.spot(hi,i)*r
			var flight:=dot.create_tween().set_parallel()
			flight.tween_property(dot,"position",dest,0.72).set_trans(Tween.TRANS_SINE)
			flight.tween_property(dot,"scale",Vector3.ZERO,0.38).set_delay(0.34)
			flight.chain().tween_callback(dot.queue_free)
	h.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	h.font_size = 96
	h.modulate = Color("#ffe27c") if stars else Color("#ff8fb0")
	h.outline_size = 10
	h.outline_modulate = h.modulate.darkened(0.45)      # 글자가 먼저 사라지고 검은 테두리만 남던 것 (12-20 03시)
	h.pixel_size = 0.004
	h.position = Vector3(0, r * 2.2 + 0.2, 0)
	add_child(h)
	var tw := h.create_tween().set_parallel()
	tw.tween_property(h, "position:y", h.position.y + 0.45, 0.8).set_ease(Tween.EASE_OUT)
	tw.tween_property(h, "modulate:a", 0.0, 0.5).set_delay(0.3)
	tw.tween_property(h, "outline_modulate:a", 0.0, 0.5).set_delay(0.3)
	tw.chain().tween_callback(h.queue_free)


# ───────────────────────── 성장: 털뭉치 → 귀 → 꼬리 (scripts/grow.gd, 모양만 여기서) [사용자 결정 2026-12-16] ─────────────────────────
const Parts := preload("res://scripts/ui/mol_parts.gd")
const StarHi := preload("res://scripts/ui/star_hi.gd")
const BOX_SIZE := [0.62, 0.82, 1.0]      # 상자 몰랑이가 자라는 크기 (아기 → 제 모습 → 다 큼)
var acc: Array = []      # 귀·모자 조각 (아기 때는 숨겨요)
var _grow_k := 1.0       # 이번에 커지는 배수
var ears: Node3D
var tail: Node3D
var glow: CPUParticles3D
var tip: Label3D
var rv_t := -1.0           # 공개 연출 시간 (초), -1 = 안 하는 중
var rv_s := 0
var _rd := false
var _rd_t := 0.0


## 성장 기록의 이름: 숫자 몰랑이 = 단계(int), 상자 몰랑이 = id(String)
func gkey():
	return t if look.is_empty() else str(look.get("id", ""))


func _grows() -> bool:
	if fluff:
		return false
	if not look.is_empty():
		return made > 0 and Save.Grow.box_on()
	return not shiny and made > 0 and not water and Save.Grow.on()


func _build_growth() -> void:
	if not _grows():
		if Save.Story.on(): _check_ready()
		return
	var g: int = Save.Grow.stage(gkey())
	if not look.is_empty():
		for n in acc: n.visible = g >= 1
		_check_ready()
		return
	if g >= 1: ears = Parts.ears(body, t, r)
	if g >= 2: tail = Parts.tail(body, t, r)
	_check_ready()


## 카메라 쪽 보기
func face_cam() -> void:
	var c := get_viewport().get_camera_3d()
	if c:
		var dv := c.global_position - global_position
		rotation.y = atan2(dv.x, dv.z)


## 그 자리에 가만히 (공개 연출 동안)
func hold_still(sec: float) -> void:
	if mode == "sleep": _set_sleep(false)
	if hop_t >= 0.0:
		hop_t = -1.0
		position.y = _gy(position)
	mode = "rest"
	mode_t = sec


## 머리 위 표시: "up" 귀·꼬리가 나올 준비 · "awake" 각성 준비(둘 다 느낌표 + 빛) · "talk" 아직 첫 대화를 안 나눔(…) · "" 없음 (scripts/story.gd)
func mark() -> String:
	if rv_t >= 0.0 or held or busy or made <= 0:
		return ""
	if _grows() and Save.Grow.ready(gkey()):
		return "up"
	if not shiny and Save.Story.awake_ready(gkey()):
		return "awake"
	if not shiny and not mute_talk and not Save.Story.met(gkey()):
		return "talk"
	return ""


var front_cells: Array = []      # 지금 화면에 보이는 칸 (main.gd 가 알려 줘요)
## 느낌표가 떠 있는 동안은 화면에 보이는 칸에서만 놀아요 — 화면 밖에서 기다리면 모르니까
func _front() -> Array:
	return front_cells if _mk in ["up", "awake"] or (not fluff and not shiny and Save.pals().has(who)) else []


var busy := false           # 이야기 장면 중 (표시·빛을 잠깐 끔)
var mute_talk := false      # 「…」는 한 섬에 셋까지만 (main.gd 가 정해요)
var halo: MeshInstance3D
var beam: MeshInstance3D
static var _halo_tex: GradientTexture2D


## 느낌표일 때 몸 뒤로 퍼지는 빛 (각성은 위로 솟는 빛줄기까지)
func _show_halo(k: String) -> void:
	if halo == null and k in ["up", "awake"]:
		if _halo_tex == null:
			_halo_tex = GradientTexture2D.new()
			_halo_tex.fill = GradientTexture2D.FILL_RADIAL
			_halo_tex.fill_from = Vector2(0.5, 0.5)
			_halo_tex.fill_to = Vector2(0.5, 0.0)
			_halo_tex.width = 96
			_halo_tex.height = 96
			var g := Gradient.new()
			g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
			g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
			_halo_tex.gradient = g
		halo = _light_quad(Vector2(r * 5.2, r * 5.2))
		halo.position.y = r * 0.95
	if halo:
		halo.visible = k in ["up", "awake"]
		(halo.material_override as StandardMaterial3D).albedo_color = Color("#ffb31a") if k == "up" else Color("#8f5bff")
	if beam == null and k == "awake":
		beam = _light_quad(Vector2(r * 2.6, r * 11.0))
		beam.position.y = r * 4.4
		(beam.material_override as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	if beam:
		beam.visible = k == "awake"


func _light_quad(size: Vector2) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	n.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_texture = _halo_tex
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.render_priority = -1
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n


## 은하수 인사를 배운 아이가 단짝이면 곁에 늘 작은 별이 맴돌아요 (단짝 셋까지)
var sky: CPUParticles3D
func _check_sky() -> void:
	var want := not fluff and not shiny and made > 0 and Save.star_lv(gkey()) >= 3 and Save.pals().has(who)
	if want and sky == null:
		sky = StarHi.orbit(self, r)
	if sky and sky.emitting != want:
		sky.emitting = want


func can_reveal() -> bool:
	return rv_t < 0.0 and _grows() and Save.Grow.ready(gkey())


var _mk := ""
func _check_ready() -> void:
	var k := mark()
	var on: bool = k == "up"
	if not Save.Story.on():
		k = "up" if on else ""
	if k == _mk and on == _rd:
		return
	_mk = k
	_rd = on
	if k != "" and tip == null:
		glow = Parts.sparkles(self, r)
		tip = Label3D.new()
		tip.font = load("res://assets/fonts/Jua-Regular.ttf")
		tip.font_size = 80
		tip.outline_size = 16
		tip.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tip.no_depth_test = true
		tip.outline_render_priority = 9
		tip.render_priority = 10
		tip.pixel_size = 0.006
		add_child(tip)
	if tip:
		glow.emitting = k in ["up", "awake"]
		glow.visible = glow.emitting
		tip.visible = k != ""
		if Save.Story.on():      # 느낌표·「…」는 화면에 바로 그려요 (scripts/ui/mol_marks.gd)
			tip.visible = false
		else:
			var svt := get_node_or_null("/root/Save")
			tip.text = "톡!" if svt and svt.feat("grow_tip_text", false) else ""      # [사용자 요청 2026-12-16] 「톡!」 글자는 빼요 (반짝이 가루는 그대로)
			tip.modulate = Color("#fff3a8")
			tip.outline_modulate = Color("#5a2f8f")
	if Save.Story.on():
		_show_halo(k)
		if not busy and not _front().is_empty() and is_inside_tree():      # 보이는 곳으로 나와요 (이야기 장면 중엔 그 자리 — 단짝은 늘 앞자리라 첫인사 도중 걸어 나갔어요, 12-20)
			_set_sleep(false)
			mode = "walk"
			mode_t = 0.0
			target = _pick_target()


## 톡: 말랑하게 눌렸다가 → 귀(꼬리)가 뽁
func reveal(s: int) -> void:
	rv_t = 0.0
	rv_s = s
	var still := mode_t      # 이야기 장면이 잡아 둔 시간(hold_still)이 더 길면 그대로 (4초로 줄이면 대화 도중 걸어 나가요)
	_check_ready()
	if mode_t > 0.0: _set_sleep(false)
	mode = "rest"
	mode_t = maxf(still, 4.0) if busy else 4.0
	hop_t = -1.0
	var cam3 := get_viewport().get_camera_3d()
	if cam3:      # 귀는 앞모습, 꼬리는 비스듬한 뒷모습이 보이게
		var dv := cam3.global_position - global_position
		rotation.y = atan2(dv.x, dv.z) + (0.0 if s == 1 else 2.3)
	if not look.is_empty():
		_grow_k = float(BOX_SIZE[clampi(s, 0, 2)]) / float(BOX_SIZE[clampi(s - 1, 0, 2)])
	elif s == 1: ears = Parts.ears(body, t, r)
	else: tail = Parts.tail(body, t, r)
	if look.is_empty(): (ears if s == 1 else tail).scale = Vector3.ONE * 0.01
	if m3d: m3d.react(11, 2.6)


func _reveal_step(dt: float) -> void:
	var old := rv_t
	rv_t += dt
	var part := ears if rv_s == 1 else tail
	var s := 0.0
	if rv_t < 0.26: s = sin(rv_t / 0.26 * PI * 0.5) * 0.42
	else: s = 0.42 * exp(-(rv_t - 0.26) * 4.2) * cos((rv_t - 0.26) * 19.0)
	body.scale = Vector3(1.0 + s * 0.75, 1.0 - s, 1.0 + s * 0.75)
	if not look.is_empty():      # 상자 몰랑이: 눌렸다가 쑥 커지며 귀·모자가 나와요
		if rv_t >= 0.26:
			var k2 := rv_t - 0.26
			scale = Vector3.ONE * lerpf(1.0, _grow_k, 1.0 - exp(-k2 * 9.0) * cos(k2 * 13.0))
			if old < 0.26:
				for n in acc: n.visible = true
				Parts.burst(self, r)
	elif rv_t >= 0.26 and is_instance_valid(part):
		var k := rv_t - 0.26
		part.scale = Vector3.ONE * maxf(0.01, 1.0 - exp(-k * 13.0) * cos(k * 17.0))
		if old < 0.26: Parts.burst(self, r)
	if rv_t > 1.6:
		rv_t = -1.0
		if not look.is_empty(): scale = Vector3.ONE * _grow_k
		if is_instance_valid(part): part.scale = Vector3.ONE
		body.scale = Vector3.ONE


## 각성: 빛에 감싸였다가 팡 — 조금 더 커지고 별이 터져요 (완전한 동물 모습은 모델이 준비되면 여기서 바꿔 끼워요)
func awaken_fx() -> void:
	if m3d: m3d.react(11, 2.8)
	var tw := create_tween()
	tw.tween_property(body, "scale", Vector3(1.12, 0.74, 1.12), 0.45).set_trans(Tween.TRANS_SINE)
	tw.tween_property(body, "scale", Vector3(0.86, 1.3, 0.86), 0.3).set_trans(Tween.TRANS_BACK)
	tw.tween_callback(func():
		Parts.burst(self, r)
		Parts.burst(self, r * 1.3))
	tw.tween_property(body, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func head_pos() -> Vector3:
	return global_position + Vector3(0, r * 1.2, 0)
