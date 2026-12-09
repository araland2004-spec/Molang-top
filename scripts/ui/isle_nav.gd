extends Control
## 홈 섬 넘기기: 양옆 화살표 + 아래 점 + 섬 이름 (분화 섬, 스위치 `isles`). 섬이 하나뿐이면 안 보여요.
## 좌우로 끄는 건 섬 돌리기라서, 넘기기는 화살표·점을 눌러서만 해요.
const ISLES := preload("res://scripts/isles.gd")
const UI := preload("res://scripts/ui/jelly.gd")
var main
var left: Button
var right: Button
var name_l: Label
var dots := Control.new()
var _ids: Array = []


class Arrow extends Control:
	var dir := 1
	func _draw():
		var c := size * 0.5
		var r := minf(c.x, c.y) - 3
		draw_circle(c + Vector2(0, 3), r + 1, Color("#0b042e", 0.5), true, -1, true)
		draw_circle(c, r, Color("#2f2670"), true, -1, true)
		draw_arc(c, r, 0, TAU, 40, Color("#b6aaff"), 3.0, true)
		var w := r * 0.3
		draw_polyline(PackedVector2Array([c + Vector2(-w * dir, -w * 1.5), c + Vector2(w * dir, 0), c + Vector2(-w * dir, w * 1.5)]), Color.WHITE, 6.0, true)


## rect = 섬이 보이는 영역 (부모 좌표)
func setup(m, rect: Rect2) -> void:
	main = m
	mouse_filter = MOUSE_FILTER_IGNORE
	position = rect.position
	size = rect.size
	left = _arrow(-1, 8)
	right = _arrow(1, rect.size.x - 96)
	name_l = UI.label(self, "", rect.size.x * 0.5 - 220, 14, 440, 52, 34)
	name_l.add_theme_color_override("font_outline_color", Color("#15123f"))
	name_l.add_theme_constant_override("outline_size", 10)
	UI.place(self, dots, 0, rect.size.y - 62, rect.size.x, 44)
	dots.draw.connect(_draw_dots)
	refresh()


## 영역 크기가 바뀌면 화살표·이름·점 자리를 다시 (홈 v2)
func _layout_to(sz: Vector2) -> void:
	size = sz
	left.position = Vector2(8, sz.y * 0.5 - 44)
	right.position = Vector2(sz.x - 96, sz.y * 0.5 - 44)
	name_l.position = Vector2(sz.x * 0.5 - 220, sz.y - 112)
	dots.position = Vector2(0, sz.y - 58)
	dots.size = Vector2(sz.x, 44)
	dots.queue_redraw()


func _arrow(dir: int, x: float) -> Button:
	var b := UI.hit(self, "이전 섬" if dir < 0 else "다음 섬", x, size.y * 0.5 - 44, 88, 88, func(): main.isle_step(dir))
	var a := Arrow.new()
	a.dir = dir
	UI.place(b, a, 0, 0, 88, 88)
	main.hud_blocks.append(b)
	return b


func refresh() -> void:
	main.isle_peek_refresh()      # 옆 섬 끝 엿보기 (스위치 isle_peek) — 이웃이 그대로면 아무것도 안 해요
	_ids = ISLES.unlocked(Save)
	var many := _ids.size() > 1
	visible = many
	if not many:
		return
	var i := maxi(0, _ids.find(main.isle))
	left.visible = i > 0
	right.visible = i < _ids.size() - 1
	var n := ISLES.residents(Save, main.isle).size()
	UI.set_label(name_l, ISLES.name_of(main.isle) + ("" if main.isle == "" else " · %d마리" % n), 34)
	dots.queue_redraw()


func _draw_dots() -> void:
	var n := _ids.size()
	var gap := 34.0
	var x0 := dots.size.x * 0.5 - gap * (n - 1) * 0.5
	var cur := maxi(0, _ids.find(main.isle))
	for i in n:
		var c := Vector2(x0 + gap * i, 22)
		dots.draw_circle(c, 10 if i == cur else 7, Color("#15123f", 0.7), true, -1, true)
		dots.draw_circle(c, 8 if i == cur else 5, Color("#7ef0c8") if i == cur else Color(1, 1, 1, 0.55), true, -1, true)
