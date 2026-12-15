class_name Fx
extends RefCounted
## 작은 연출 모음: 파티클 한 번 터뜨리기, 떠오르는 글자.
## GL Compatibility(웹·폰)에서도 되도록 CPUParticles3D 를 써요.

const FONT := preload("res://assets/fonts/NotoSansKR-Medium-ui.otf")

static var _mats := {}


static func _mat(kind: String) -> StandardMaterial3D:
	if _mats.has(kind):
		return _mats[kind]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if kind == "soft":
		# 둥근 점 (원형 그라디언트 텍스처)
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
				var a := clampf(1.0 - d, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a * a))
		m.albedo_texture = ImageTexture.create_from_image(img)
	_mats[kind] = m
	return m


static func _gradient(c: Color) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, Color(c.r, c.g, c.b, c.a))
	g.set_color(1, Color(c.r, c.g, c.b, 0.0))
	return g


## kind: sparkle · water · dirt · leaf · dust · bugs · pop
static func burst(parent: Node, pos: Vector3, kind: String, amount_mul := 1.0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var p := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	p.mesh = quad
	p.material_override = _mat("soft")
	p.one_shot = true
	p.explosiveness = 0.85
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.15
	p.direction = Vector3.UP
	var life := 0.7
	var col := Color.WHITE
	match kind:
		"sparkle":
			p.amount = 16
			p.spread = 70.0
			p.initial_velocity_min = 1.2
			p.initial_velocity_max = 2.4
			p.gravity = Vector3(0, -1.0, 0)
			p.scale_amount_min = 0.08
			p.scale_amount_max = 0.16
			col = Color(1.0, 0.95, 0.65)
			life = 0.9
		"water":
			p.amount = 18
			p.spread = 35.0
			p.initial_velocity_min = 1.6
			p.initial_velocity_max = 2.8
			p.gravity = Vector3(0, -9.0, 0)
			p.scale_amount_min = 0.05
			p.scale_amount_max = 0.09
			col = Color(0.62, 0.86, 1.0)
			life = 0.6
		"dirt":
			p.amount = 12
			p.emission_sphere_radius = 0.3
			p.spread = 80.0
			p.initial_velocity_min = 0.5
			p.initial_velocity_max = 1.3
			p.gravity = Vector3(0, -3.0, 0)
			p.scale_amount_min = 0.12
			p.scale_amount_max = 0.22
			col = Color(0.62, 0.48, 0.36, 0.9)
			life = 0.6
		"leaf":
			p.amount = 10
			p.spread = 70.0
			p.initial_velocity_min = 0.8
			p.initial_velocity_max = 1.6
			p.gravity = Vector3(0, -2.5, 0)
			p.scale_amount_min = 0.06
			p.scale_amount_max = 0.12
			col = Color(0.45, 0.72, 0.35)
			life = 0.8
		"dust":
			p.amount = 4
			p.emission_sphere_radius = 0.08
			p.spread = 60.0
			p.initial_velocity_min = 0.2
			p.initial_velocity_max = 0.5
			p.gravity = Vector3(0, 0.3, 0)
			p.scale_amount_min = 0.1
			p.scale_amount_max = 0.18
			col = Color(0.95, 0.9, 0.8, 0.55)
			life = 0.5
		"bugs":
			p.amount = 8
			p.spread = 90.0
			p.initial_velocity_min = 0.8
			p.initial_velocity_max = 1.5
			p.gravity = Vector3(0, 0.5, 0)
			p.scale_amount_min = 0.04
			p.scale_amount_max = 0.07
			col = Color(0.15, 0.12, 0.1)
			life = 0.7
		"pop":
			p.amount = 10
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
			p.emission_ring_axis = Vector3.UP
			p.emission_ring_radius = 0.35
			p.emission_ring_inner_radius = 0.3
			p.emission_ring_height = 0.02
			p.spread = 10.0
			p.initial_velocity_min = 0.3
			p.initial_velocity_max = 0.6
			p.gravity = Vector3.ZERO
			p.scale_amount_min = 0.08
			p.scale_amount_max = 0.12
			col = Color(1, 1, 1, 0.8)
			life = 0.4
	p.amount = maxi(1, int(p.amount * amount_mul))
	p.lifetime = life
	p.color_ramp = _gradient(col)
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)


## 머리 위로 떠오르는 글자 (+2 종자 등)
static func float_text(parent: Node, pos: Vector3, text: String, color := Color(1, 1, 1)) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var l := Label3D.new()
	l.text = text
	l.font = FONT
	l.font_size = 44
	l.outline_size = 12
	l.outline_modulate = Color(0.15, 0.18, 0.17, 0.85)
	l.modulate = color
	l.pixel_size = 0.0055
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 2
	parent.add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	tw.tween_property(l, "global_position:y", pos.y + 0.9, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.1).set_delay(0.45)
	tw.tween_callback(l.queue_free)


## 계속 은은하게 반짝이는 파티클 (종자·개화한 꽃용). 노드를 돌려줘요.
static func make_glimmer(color: Color, amount := 6, radius := 0.25) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	p.mesh = quad
	p.material_override = _mat("soft")
	p.amount = amount
	p.lifetime = 1.6
	p.preprocess = p.lifetime   # 처음부터 고르게 떠 있게 (아직 안 나온 알갱이가 한곳에 겹쳐 보이지 않게)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = 0.25
	p.initial_velocity_max = 0.5
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.05
	p.scale_amount_max = 0.1
	var g := Gradient.new()
	g.set_color(0, Color(color.r, color.g, color.b, 0.0))
	g.add_point(0.3, Color(color.r, color.g, color.b, color.a))
	g.set_color(g.get_point_count() - 1, Color(color.r, color.g, color.b, 0.0))
	p.color_ramp = g
	p.emitting = true
	return p
