class_name GiftBox
extends Control
## 3D 선물 상자 (예전 웹 버전 openBox 를 옮긴 것): 손가락으로 옆으로 끌면 돌아가요.
## 살살 밀면 천천히 돌다 멈추고, 세게 휙 돌리면(초당 1,100도 넘게) 점점 빨라지다 0.9초 뒤 뚜껑이 팡!
## 3D 뷰포트 없이 2D 로 원근 투영해서 그려요 (웹에서 가벼움). 텍스처는 16×16 도트를 코드로 만듦.

signal whirl_started          # 세게 돌려서 「촤라라락」 시작
signal popped                 # 뚜껑이 열리는 순간
signal ticked(speed: float)   # 1/4 바퀴마다 (딸깍 소리용)

const OPEN_SPEED := 1100.0    # 이 속도(도/초)를 넘겨 놓으면 열리기 시작
const TOP_SPEED := 2600.0
const DRAG_K := 0.5           # 화면 단위(720 폭 기준) 1 → 0.5도 (웹: CSS 1px → 0.9도)
const TILT := deg_to_rad(-22.0)
const PERSP := 760.0

var yaw := 25.0
var vel := 0.0
var phase := "idle"           # idle · whirl · open
var t := 0.0
var clock := 0.0
var _tick := 0
var _drag := false
var _drag_x := 0.0
var _drag_ms := 0
var lid_fly := 0.0            # 0 → 1: 뚜껑이 날아가며 사라짐
var lid_rx := 0.0
var lid_rz := 0.0
var drop := 0.0               # 0 → 1: 열린 뒤 상자가 살짝 내려가며 작아짐
var _tex := {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	for k in ["side", "top", "skirt"]:
		_tex[k] = _face(k)


## 도트 면 (웹 giftFace): 지금 UI 색(분홍 상자 · 노란 리본)에 맞춤
func _face(kind: String) -> ImageTexture:
	var im := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var R := func(x: int, y: int, w: int, h: int, c: String): im.fill_rect(Rect2i(x, y, w, h), Color(c))
	match kind:
		"top":
			R.call(0, 0, 16, 16, "#ff8fb0"); R.call(7, 0, 2, 16, "#ffe27a"); R.call(0, 7, 16, 2, "#ffe27a")
			R.call(0, 0, 16, 1, "#ffb5cb"); R.call(0, 15, 16, 1, "#e0648c")
		"skirt":
			R.call(0, 0, 16, 16, "#ff8fb0"); R.call(7, 0, 2, 16, "#ffe27a")
			R.call(0, 0, 16, 2, "#ffb5cb"); R.call(0, 14, 16, 2, "#e0648c")
		_:
			R.call(0, 0, 16, 16, "#ff6f9c"); R.call(7, 0, 2, 16, "#ffe27a"); R.call(0, 0, 16, 2, "#e0648c")
			R.call(1, 3, 1, 1, "#ffb5cb"); R.call(12, 9, 1, 1, "#ffb5cb"); R.call(4, 12, 1, 1, "#ffb5cb")
			R.call(0, 15, 16, 1, "#c94b78")
	return ImageTexture.create_from_image(im)


func _gui_input(e: InputEvent) -> void:
	# 터치는 마우스로도 들어와서 마우스만 받아요 (두 번 세지 않게)
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed and phase == "idle":
			_drag = true
			_drag_x = e.position.x
			_drag_ms = Time.get_ticks_msec()
			vel = 0.0
		elif not e.pressed and _drag:
			_release()
		accept_event()
	elif e is InputEventMouseMotion and _drag:
		var now := Time.get_ticks_msec()
		var dx: float = (e.position.x - _drag_x) * DRAG_K
		var dtt := maxf(1.0, now - _drag_ms) / 1000.0
		yaw += dx
		vel = vel * 0.5 + (dx / dtt) * 0.5
		_drag_x = e.position.x
		_drag_ms = now
		accept_event()


func _release() -> void:
	var held := Time.get_ticks_msec() - _drag_ms
	_drag = false
	if held > 90:
		vel *= 0.2      # 손가락이 멈췄다가 뗀 것
	if absf(vel) > OPEN_SPEED and phase == "idle":
		start_whirl()


## 세게 돌린 것처럼 바로 열기 시작 (시험·접근성용으로도 씀)
func start_whirl(dir := 0.0) -> void:
	if phase != "idle":
		return
	if dir != 0.0:
		vel = dir * (OPEN_SPEED + 100.0)
	_drag = false
	phase = "whirl"
	t = 0.0
	whirl_started.emit()


func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	clock += dt
	if not _drag and phase != "open":
		if phase == "whirl":
			t += dt
			vel = signf(vel if vel != 0.0 else 1.0) * minf(TOP_SPEED, absf(vel) + 2600.0 * dt)
			if t > 0.9:
				_pop()
		else:
			vel *= pow(0.12, dt)      # 마찰: 살살 밀면 1~2초 안에 멈춰요
		yaw += vel * dt
	var q := floori(yaw / 90.0)
	if q != _tick:
		_tick = q
		if absf(vel) > 120.0 and phase != "open":
			ticked.emit(absf(vel))
	queue_redraw()


func _pop() -> void:
	phase = "open"
	lid_rx = deg_to_rad(randf_range(50.0, 90.0))
	lid_rz = deg_to_rad(randf_range(-30.0, 30.0))
	var settle := roundf(yaw / 360.0) * 360.0 + 20.0
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "lid_fly", 1.0, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "yaw", settle, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "drop", 1.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	popped.emit()


# ── 그리기: 상자 좌표(y 위가 −) → 화면 ──
func _proj(p: Vector3, k: float, c: Vector2) -> Vector3:
	var a := deg_to_rad(yaw)
	var x := p.x * cos(a) + p.z * sin(a)
	var z := -p.x * sin(a) + p.z * cos(a)
	var y := p.y * cos(TILT) - z * sin(TILT)
	z = p.y * sin(TILT) + z * cos(TILT)
	var f := PERSP / (PERSP - z)
	return Vector3(c.x + x * f * k, c.y + y * f * k, z)


func _quad(faces: Array, pts: Array, tex: Texture2D, k: float, c: Vector2, alpha := 1.0) -> void:
	var pp: Array = []
	var zs := 0.0
	for p in pts:
		var q := _proj(p, k, c)
		pp.append(q)
		zs += q.z
	# 뒤를 보는 면은 안 그림
	var a2 := Vector2(pp[1].x - pp[0].x, pp[1].y - pp[0].y)
	var b2 := Vector2(pp[2].x - pp[0].x, pp[2].y - pp[0].y)
	if a2.cross(b2) <= 0.0:
		return
	faces.append([zs / 4.0, PackedVector2Array([Vector2(pp[0].x, pp[0].y), Vector2(pp[1].x, pp[1].y), Vector2(pp[2].x, pp[2].y), Vector2(pp[3].x, pp[3].y)]), tex, alpha])


func _box_faces(faces: Array, h: float, y0: float, y1: float, tex: Texture2D, k: float, c: Vector2, off: Vector3, rx: float, rz: float, alpha: float, top_tex: Texture2D = null) -> void:
	var xf := Transform3D(Basis.from_euler(Vector3(rx, 0, rz)), off)
	var P := func(x: float, y: float, z: float) -> Vector3: return xf * Vector3(x, y, z)
	# 옆면 4개 (바깥에서 봤을 때 시계 방향)
	_quad(faces, [P.call(-h, y0, h), P.call(h, y0, h), P.call(h, y1, h), P.call(-h, y1, h)], tex, k, c, alpha)
	_quad(faces, [P.call(h, y0, h), P.call(h, y0, -h), P.call(h, y1, -h), P.call(h, y1, h)], tex, k, c, alpha)
	_quad(faces, [P.call(h, y0, -h), P.call(-h, y0, -h), P.call(-h, y1, -h), P.call(h, y1, -h)], tex, k, c, alpha)
	_quad(faces, [P.call(-h, y0, -h), P.call(-h, y0, h), P.call(-h, y1, h), P.call(-h, y1, -h)], tex, k, c, alpha)
	if top_tex:
		_quad(faces, [P.call(-h, y0, -h), P.call(h, y0, -h), P.call(h, y0, h), P.call(-h, y0, h)], top_tex, k, c, alpha)


func _draw() -> void:
	var k := minf(size.x, size.y) / 300.0 * lerpf(1.0, 0.8, drop)
	var wob := sin(clock * 25.0) * 4.0 if phase == "whirl" else 0.0
	var c := size / 2 + Vector2(0, (20.0 + wob + 40.0 * drop) * k / lerpf(1.0, 0.8, drop))
	var faces: Array = []
	# 몸통 (120) — 열리면 안쪽이 보이게 윗면은 어두운 색 한 장
	_box_faces(faces, 60.0, -60.0, 60.0, _tex["side"], k, c, Vector3.ZERO, 0, 0, 1.0)
	# 뚜껑 (136, 치마 26) + 리본
	var la := 1.0 - lid_fly
	if la > 0.01:
		var off := Vector3(0, -170.0 * lid_fly, 0)
		_box_faces(faces, 68.0, -68.0, -42.0, _tex["skirt"], k, c, off, lid_rx * lid_fly, lid_rz * lid_fly, la, _tex["top"])
	faces.sort_custom(func(a, b): return a[0] < b[0])
	if phase == "open":
		# 상자 안 (어두운 입구)
		var inner: Array = []
		for p in [Vector3(-56, -60, -56), Vector3(56, -60, -56), Vector3(56, -60, 56), Vector3(-56, -60, 56)]:
			var q := _proj(p, k, c)
			inner.append(Vector2(q.x, q.y))
		draw_colored_polygon(PackedVector2Array(inner), Color("#7a2a4a"))
	var uv := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	for f in faces:
		draw_polygon(f[1], PackedColorArray([Color(1, 1, 1, f[3])]), uv, f[2])
	# 리본 매듭 (뚜껑 위 두 덩이)
	if la > 0.01:
		var xf := Transform3D(Basis.from_euler(Vector3(lid_rx * lid_fly, 0, lid_rz * lid_fly)), Vector3(0, -170.0 * lid_fly, 0))
		for sx in [-1.0, 1.0]:
			var q := _proj(xf * Vector3(sx * 14.0, -80.0, 0), k, c)
			var f2 := PERSP / (PERSP - q.z) * k
			draw_circle(Vector2(q.x, q.y), 17.0 * f2, Color(0.165, 0.145, 0.2, la))
			draw_circle(Vector2(q.x, q.y), 14.0 * f2, Color(1.0, 0.886, 0.478, la))
			draw_circle(Vector2(q.x, q.y + 4.0 * f2), 7.0 * f2, Color(0.91, 0.725, 0.227, la))
