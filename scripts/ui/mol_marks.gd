extends CanvasLayer
## 몰랑이 머리 위 표시와 이야기 장면의 큰 글 (스위치 story) [사용자 결정 2026-12-17]
##  느낌표(노랑) = 귀·꼬리가 나올 준비 · 느낌표(보라 별) = 각성 준비 · 「…」 = 아직 첫 대화 전
## 3D 글자는 하얀 섬 위에서 흐려서, 화면에 바로 그려요. 누르기는 main._on_tap 이 받아요(여기는 그리기만).

const Mol := preload("res://scripts/ui/mol.gd")
const LIFT := 74.0      # 머리에서 표시 가운데까지 (화면 720 폭 기준)

var main
var draw: Control
var _t := 0.0
var _title := ""
var _sub := ""
var _title_t := 99.0
var _burst_t := 99.0
var _burst_at := Vector2.ZERO
var _burst_col := Color.WHITE


func setup(m) -> void:
	main = m
	layer = 1
	draw = Control.new()
	draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	draw.draw.connect(_paint)
	add_child(draw)


## 이야기 장면의 큰 글 (「각성!」 같은 것) — 위쪽에 2.4초
func title(txt: String, sub := "") -> void:
	_title = txt
	_sub = sub
	_title_t = 0.0


## 몰랑이에게서 퍼지는 빛살
func burst(at: Vector2, col: Color) -> void:
	_burst_at = at
	_burst_col = col
	_burst_t = 0.0


func _process(dt: float) -> void:
	_t += dt
	_title_t += dt
	_burst_t += dt
	draw.queue_redraw()


func at_of(m: Node3D) -> Vector2:
	var p: Vector3 = m.global_position + Vector3(0, m.r * 1.9, 0)
	return main.cam.unproject_position(p) - Vector2(0, LIFT * 0.62)


func _paint() -> void:
	if not is_instance_valid(main) or not is_instance_valid(main.cam):
		return
	if main._home_clear():
		for m in main.molangs:
			if not is_instance_valid(m) or not m.visible or main.cam.is_position_behind(m.global_position):
				continue
			var k: String = m.mark()
			if k != "":
				_mark(at_of(m), k, float(m.get_instance_id() % 97))
	if _burst_t < 1.1:
		_paint_burst()
	if _title_t < 2.4:
		_paint_title()


func _mark(c: Vector2, k: String, ph: float) -> void:
	if k == "talk":
		var b := c + Vector2(0, sin(_t * 2.4 + ph) * 4.0)
		var r := Rect2(b - Vector2(34, 23), Vector2(68, 46))
		draw.draw_colored_polygon(PackedVector2Array([b + Vector2(-10, 20), b + Vector2(10, 20), b + Vector2(0, 36)]), Color("#4a3a78"))
		draw.draw_style_box(Mol.sb(Color("#fffaf0"), Color("#4a3a78"), 23, Vector2.ZERO, 4), r)
		draw.draw_colored_polygon(PackedVector2Array([b + Vector2(-7, 17), b + Vector2(7, 17), b + Vector2(0, 28)]), Color("#fffaf0"))
		for i in 3:
			var up := maxf(0.0, sin(_t * 5.0 - i * 0.9 + ph)) * 5.0
			draw.draw_circle(b + Vector2((i - 1) * 16.0, -up), 5.0, Color("#6a4fb0"), true, -1, true)
		return
	var aw := k == "awake"
	var b := c - Vector2(0, absf(sin(_t * 3.6 + ph)) * 16.0)
	var main_c := Color("#8f5bff") if aw else Color("#ffb31a")
	var lite := Color("#d9c2ff") if aw else Color("#ffe27a")
	# 퍼지는 빛 · 도는 빛살
	for i in 4:
		draw.draw_circle(b, 34.0 + i * 12.0 + sin(_t * 4.0) * 4.0, Color(main_c, 0.20 - i * 0.045), true, -1, true)
	var n := 12 if aw else 8
	for i in n:
		var a := TAU * i / n + _t * (0.9 if aw else 0.5)
		var d := Vector2(cos(a), sin(a))
		var s := Vector2(-d.y, d.x) * (6.0 if i % 2 else 9.0)
		var l := (66.0 if aw else 54.0) * (1.0 if i % 2 else 1.22) + sin(_t * 5.0 + i) * 4.0
		draw.draw_colored_polygon(PackedVector2Array([b + d * 30.0 + s, b + d * l, b + d * 30.0 - s]), Color(lite, 0.75))
	draw.draw_circle(b + Vector2(0, 3), 33.0, Color(0.15, 0.05, 0.3, 0.35), true, -1, true)
	draw.draw_circle(b, 32.0, Color.WHITE, true, -1, true)
	draw.draw_circle(b, 27.0, main_c, true, -1, true)
	var w := sin(_t * 9.0 + ph) * 0.10 * maxf(0.0, sin(_t * 1.7 + ph))      # 가끔 갸웃
	draw.draw_set_transform(b, w)
	draw.draw_colored_polygon(PackedVector2Array([Vector2(-6.5, -18), Vector2(6.5, -18), Vector2(4, 5), Vector2(-4, 5)]), Color.WHITE)
	draw.draw_circle(Vector2(0, -17), 6.5, Color.WHITE, true, -1, true)
	draw.draw_circle(Vector2(0, 14), 5.2, Color.WHITE, true, -1, true)
	draw.draw_set_transform(Vector2.ZERO)


func _paint_burst() -> void:
	var k := _burst_t / 1.1
	var e := 1.0 - pow(1.0 - k, 3.0)
	var rad := draw.size.y * 0.75 * e
	for i in 18:
		var a := TAU * i / 18.0 + k * 0.6
		var w := 0.085
		draw.draw_colored_polygon(PackedVector2Array([_burst_at, _burst_at + Vector2(cos(a - w), sin(a - w)) * rad, _burst_at + Vector2(cos(a + w), sin(a + w)) * rad]), Color(_burst_col, 0.5 * (1.0 - k)))
	draw.draw_circle(_burst_at, 60.0 + 260.0 * e, Color(1, 1, 1, 0.75 * (1.0 - k)), true, -1, true)
	draw.draw_arc(_burst_at, 80.0 + 420.0 * e, 0, TAU, 64, Color(_burst_col, 1.0 - k), 14.0 * (1.0 - k) + 1.0, true)


func _paint_title() -> void:
	var a := minf(1.0, minf(_title_t / 0.15, (2.4 - _title_t) / 0.35))
	var s := 1.0 + 0.35 * exp(-_title_t * 9.0) * cos(_title_t * 22.0)
	var f: Font = Mol.font("b")
	var y := draw.size.y * 0.17
	var fs := 66
	var tw := f.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw.draw_set_transform(Vector2(draw.size.x * 0.5, y), 0.0, Vector2(s, s))
	draw.draw_string_outline(f, Vector2(-tw * 0.5, 0), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 22, Color(Color("#4a2a8a"), a))
	draw.draw_string(f, Vector2(-tw * 0.5, 0), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(Color("#ffe27a"), a))
	draw.draw_set_transform(Vector2.ZERO)
	if _sub != "":
		var sw := f.get_string_size(_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		var p := Vector2((draw.size.x - sw) * 0.5, y + 54)
		draw.draw_string_outline(f, p, _sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 14, Color(Color("#4a2a8a"), a))
		draw.draw_string(f, p, _sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 1, 1, a))
