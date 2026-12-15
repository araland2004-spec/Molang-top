extends Control
## 홈 섬 넘기기: 양옆 화살표 + 아래 점 + 섬 이름 (분화 섬, 스위치 `isles`). 섬이 하나뿐이면 안 보여요.
## 좌우로 끄는 건 섬 돌리기라서, 넘기기는 화살표·점을 눌러서만 해요.
const ISLES := preload("res://scripts/isles.gd")
const UI := preload("res://scripts/ui/jelly.gd")
const GameCore := preload("res://scripts/game_core.gd")
var main
var left: Button
var right: Button
var name_l: Label
var dots := Control.new()
var _ids: Array = []


class Arrow extends Control:
	var dir := 1
	var simple := true      # [사용자 요청 2026-12-09] 단순한 V 화살표 (스위치 isle_arrow_simple)
	func _draw():
		var c := size * 0.5
		var r := minf(c.x, c.y) - 3
		var w := r * 0.32
		var pts := PackedVector2Array([c + Vector2(-w * dir, -w * 1.7), c + Vector2(w * dir, 0), c + Vector2(-w * dir, w * 1.7)])
		if simple:
			var sh := PackedVector2Array()
			for p in pts: sh.append(p + Vector2(0, 3))
			draw_polyline(sh, Color("#0b042e", 0.45), 11.0, true)
			draw_polyline(pts, Color.WHITE, 8.0, true)
			return
		draw_circle(c + Vector2(0, 3), r + 1, Color("#0b042e", 0.5), true, -1, true)
		draw_circle(c, r, Color("#2f2670"), true, -1, true)
		draw_arc(c, r, 0, TAU, 40, Color("#b6aaff"), 3.0, true)
		draw_polyline(pts, Color.WHITE, 6.0, true)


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
	var b := UI.hit(self, "이전 섬" if dir < 0 else "다음 섬", x, size.y * 0.5 - 44, 88, 88, func(): _step(dir))
	var a := Arrow.new()
	a.dir = dir
	a.simple = Save.feat("isle_arrow_simple", true)
	UI.place(b, a, 0, 0, 88, 88)
	main.hud_blocks.append(b)
	return b


## 화살표: 열린 섬끼리 넘겨요. 더 갈 섬이 없고 잠긴 섬이 남았으면 어떻게 여는지 알려 줘요 [사용자 요청 2026-12-09]
func _step(dir: int) -> void:
	_ids = ISLES.unlocked(Save)
	var i := maxi(0, _ids.find(main.isle)) + dir
	if i >= 0 and i < _ids.size():
		main.isle_step(dir)
		return
	if dir > 0:
		var nxt := _next_locked()
		if not nxt.is_empty():
			Snd.sfx("ui_tab")
			var nn := str(nxt.get("name", "새 섬"))
			main.toast("「%s」%s 아직 잠겨 있어요\n%s" % [nn, Mol.josa(nn, "은", "는").substr(nn.length()), _how(nxt)])


func _next_locked() -> Dictionary:
	for e in ISLES.conf()["list"]:
		if not _ids.has(str(e.get("id", ""))):
			return e
	return {}


func _how(e: Dictionary) -> String:
	if bool(e.get("box", false)):
		return "상자 몰랑이를 %d마리 모으면 열려요" % maxi(1, int(e.get("need", 3)))
	var ts: Array = e.get("tiers", [])
	var names := []
	for t in ts:
		names.append(Save.mol_label(int(t)))      # 각성한 몰랑이는 동물 이름까지
	# 여럿이면 그중 한 마리만 키워도 열려요 (isles.gd unlocked)
	var who := "몰랑이를" if names.is_empty() else (str(names[0]) + " 몰랑이를" if names.size() == 1 else ", ".join(names) + "\n중 한 마리를")
	return "%s Lv.%d 로 키우면 열려요" % [who, ISLES.evolve_lv()]


func refresh() -> void:
	main.isle_peek_refresh()      # 옆 섬 끝 엿보기 (스위치 isle_peek) — 이웃이 그대로면 아무것도 안 해요
	_ids = ISLES.unlocked(Save)
	var many := _ids.size() > 1
	var always: bool = ISLES.on(Save) and Save.feat("isle_arrow_simple", true)      # 섬이 하나여도 화살표는 보여요 (잠긴 섬 안내)
	visible = many or always
	if not visible:
		return
	var i := maxi(0, _ids.find(main.isle))
	left.visible = i > 0
	right.visible = i < _ids.size() - 1 or (always and not _next_locked().is_empty())
	name_l.visible = many
	dots.visible = many
	if not many:
		return
	var n := ISLES.count(Save, main.isle)
	UI.set_label(name_l, ISLES.name_of(main.isle) + ("" if main.isle == "" or ISLES.is_show(main.isle) else " · %d마리" % n), 34)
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
