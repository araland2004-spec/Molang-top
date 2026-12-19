extends Control
## 홈 섬 넘기기: 양옆 화살표 + 아래 점 + 섬 이름 (분화 섬, 스위치 `isles`). 섬이 하나뿐이면 안 보여요.
## [사용자 요청 2026-12-16] 스위치 isle_vertical: 섬이 위아래로 놓여서 화살표는 오른쪽에 ∧ ∨, 점은 그 사이에 세로로(잠긴 층은 빈 동그라미).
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
	var vert := false
	var simple := true      # [사용자 요청 2026-12-09] 단순한 V 화살표 (스위치 isle_arrow_simple)
	func _draw():
		var c := size * 0.5
		var r := minf(c.x, c.y) - 3
		var w := r * 0.32
		var pts := PackedVector2Array([c + Vector2(-w * dir, -w * 1.7), c + Vector2(w * dir, 0), c + Vector2(-w * dir, w * 1.7)])
		if vert:
			pts = PackedVector2Array([c + Vector2(-w * 1.7, -w * dir), c + Vector2(0, w * dir), c + Vector2(w * 1.7, -w * dir)])
		if simple:
			var sh := PackedVector2Array()
			for p in pts: sh.append(p + Vector2(0, 3))
			draw_polyline(sh, Color("#0b042e", 0.45), 11.0, true)
			draw_polyline(pts, Color.WHITE, 8.0, true)
			return
		draw_circle(c + Vector2(0, 3), r + 1, Color("#0b042e", 0.5), true, -1, true)
		draw_circle(c, r, Mol.Cool.ICE, true, -1, true)
		draw_arc(c, r, 0, TAU, 40, Color("#b6aaff"), 3.0, true)
		draw_polyline(pts, Mol.Cool.INK, 6.0, true)


## rect = 섬이 보이는 영역 (부모 좌표)
func setup(m, rect: Rect2) -> void:
	main = m
	mouse_filter = MOUSE_FILTER_IGNORE
	position = rect.position
	size = rect.size
	left = _arrow(-1, 8)
	right = _arrow(1, rect.size.x - 96)
	name_l = UI.label(self, "", rect.size.x * 0.5 - 220, 14, 440, 52, 34)
	name_l.add_theme_color_override("font_outline_color", Color.WHITE)
	name_l.add_theme_constant_override("outline_size", 6)
	UI.place(self, dots, 0, rect.size.y - 62, rect.size.x, 44)
	dots.draw.connect(_draw_dots)
	refresh()


## 영역 크기가 바뀌면 화살표·이름·점 자리를 다시 (홈 v2)
func _layout_to(sz: Vector2) -> void:
	size = sz
	if _vert():
		var top := sz.y * 0.5 - 180.0
		left.position = Vector2(sz.x - 96, top)
		right.position = Vector2(sz.x - 96, top + 88.0 + DOTS_H)
		name_l.position = Vector2(sz.x * 0.5 - 220, sz.y - 84)
		dots.position = Vector2(sz.x - 96, top + 88.0)
		dots.size = Vector2(88, DOTS_H)
		dots.queue_redraw()
		return
	left.position = Vector2(8, sz.y * 0.5 - 44)
	right.position = Vector2(sz.x - 96, sz.y * 0.5 - 44)
	name_l.position = Vector2(sz.x * 0.5 - 220, sz.y - 112)
	dots.position = Vector2(0, sz.y - 58)
	dots.size = Vector2(sz.x, 44)
	dots.queue_redraw()


const DOTS_H := 184.0


func _vert() -> bool:
	return ISLES.vertical(Save)


func _arrow(dir: int, x: float) -> Button:
	var b := UI.hit(self, ("위층" if dir < 0 else "아래층") if _vert() else ("이전 섬" if dir < 0 else "다음 섬"), x, size.y * 0.5 - 44, 88, 88, func(): _step(dir))
	var a := Arrow.new()
	a.dir = dir
	a.vert = _vert()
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
	if dir > 0 or _vert():
		var nxt := _next_locked(dir)
		if not nxt.is_empty():
			Snd.sfx("ui_tab")
			var nn := str(nxt.get("name", "새 섬"))
			if Save.econ2() and not bool(nxt.get("box", false)) and ISLES.friend_ready(Save, str(nxt.get("id", ""))):      # 갈 친구가 자랐으면 젤리로 열기
				ask_open(main, nxt)
				return
			main.toast("「%s」%s 아직 잠겨 있어요\n%s" % [nn, Mol.josa(nn, "은", "는").substr(nn.length()), _how(nxt)])


## 젤리로 새 섬 열기 (스위치 growth_econ)
static func ask_open(main, e: Dictionary) -> void:
	var id := str(e["id"])
	var cost: int = Save.isle_cost()
	const A := preload("res://scripts/ui/social_art.gd")
	var c: Control = A.popup(main.menus, Callable(), 650)
	var chosen: bool = Save.d.get("isle_goal","") == id
	A.button(c,"저축 목표 해제" if chosen else "이 섬을 저축 목표로",55,514,530,88,func():
		if not is_instance_valid(main.menus.sheet) or not main.menus.sheet.is_ancestor_of(c): return
		Save.d["isle_goal"] = "" if chosen else id
		Save.save()
		main.menus.close_sheet()
		main.refresh_ui()
		main._toast("저축 목표를 해제했어요" if chosen else "판이 끝나면 남은 젤리를 알려 드려요"),false,31)
	A.label(c, "「%s」 열기" % str(e.get("name", "새 섬")), 60, 36, 520, 90, 50)
	A.label(c, "갈 준비가 된 친구가 있어요!", 30, 150, 580, 48, 31, A.MINT)
	A.label(c, "새 섬을 열면 섬 전체 젤리가 %d%% 늘어요" % int(Save._gv("isle_pct")), 30, 206, 580, 44, 27)
	A.label(c, "가진 젤리  %s" % main._comma(int(Save.d["jelly"])), 30, 270, 580, 48, 30, A.GOLD)
	var b: Button = A.button(c, "젤리 %s개로 열기" % main._comma(cost), 55, 380, 530, 112, func():
		if Save.isle_buy(id):
			Snd.sfx("ui_buy")
			main.menus.close_sheet()
			main.refresh_ui()
			main.check_isle_news.call_deferred()
			return
		Snd.sfx("ui_error")
		if main.JellyShort.on():
			main.JellyShort.open(main, cost, "「%s」 열기" % str(e.get("name", "새 섬")), ask_open.bind(main, e)), true, 42)
	b.name = "IsleOpen"
	if int(Save.d["jelly"]) < cost: b.modulate.a = 0.7


func _next_locked(dir := 1) -> Dictionary:
	if _vert():      # 지금 층에서 그 방향으로 가장 가까운 잠긴 섬
		var all: Array = ISLES.all_ids(Save)
		var k := all.find(main.isle) + dir
		while k >= 0 and k < all.size():
			if not _ids.has(all[k]):
				return ISLES.info(all[k])
			k += dir
		return {}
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
	return (("%s Lv.%d 로 키워 각성시키면\n젤리로 열 수 있어요" if Save.Story.awake_on() else "%s Lv.%d 로 키우면 젤리로 열 수 있어요") if Save.econ2() else "%s Lv.%d 로 키우면 열려요") % [who, ISLES.evolve_lv()]


## 말풍선(기록 기계)이 떠 있는 동안 섬 이름은 숨겨요 — 말풍선 위로 글자 윗부분만 삐져나왔어요. 아래 탭과 같은 때(스위치 say_clean)
func _process(_dt: float) -> void:
	if name_l and main and main.menus:
		var sh = main.menus.sheet
		if is_instance_valid(sh) and sh.has_meta("say"):
			name_l.modulate.a = 0.0
		elif name_l.has_meta("coached"):      # 처음 안내 화살표가 이름 위에 내려와 있는 동안 (first_coach.gd)
			name_l.modulate.a = 0.0
		elif not name_l.has_meta("tucked"):      # 창과 겹쳐 쉬는 동안(back_tidy.gd)은 그쪽이 정해요
			name_l.modulate.a = 1.0


func refresh() -> void:
	main.isle_peek_refresh()      # 옆 섬 끝 엿보기 (스위치 isle_peek) — 이웃이 그대로면 아무것도 안 해요
	_ids = ISLES.unlocked(Save)
	var many := _ids.size() > 1
	var always: bool = ISLES.on(Save) and Save.feat("isle_arrow_simple", true)      # 섬이 하나여도 화살표는 보여요 (잠긴 섬 안내)
	visible = many or always
	if not visible:
		return
	var i := maxi(0, _ids.find(main.isle))
	left.visible = i > 0 or (_vert() and always and not _next_locked(-1).is_empty())
	right.visible = i < _ids.size() - 1 or (always and not _next_locked().is_empty())
	name_l.visible = many
	dots.visible = many
	if not many:
		return
	var n := ISLES.count(Save, main.isle)
	var fl: String = ISLES.floor_of(main.isle) if _vert() else ""
	UI.set_label(name_l, (fl + " · " if fl != "" else "") + ISLES.name_of(main.isle) + ("" if main.isle == "" or ISLES.is_show(main.isle) else " · %d마리" % n), 34)
	_name_plate()
	dots.queue_redraw()


## 섬 이름 뒤 밝은 판 — 앞자리에 모이는 단짝이 이름 위를 지나가도 읽히게 (스위치 map_note) [자동 결정 2026-12-20 02시]
func _name_plate() -> void:
	if not Save.feat("map_note", true):
		return
	var p: Panel = name_l.get_node_or_null("Plate")
	if p == null:
		p = Panel.new()
		p.name = "Plate"
		p.show_behind_parent = true
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#f1f5fc", 0.86)
		sb.set_corner_radius_all(26)
		p.add_theme_stylebox_override("panel", sb)
		name_l.add_child(p)
	var w := name_l.get_theme_font("font").get_string_size(name_l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, name_l.get_theme_font_size("font_size")).x + 48.0
	p.position = Vector2((440.0 - w) * 0.5, 1)
	p.size = Vector2(w, 50)


func _draw_dots() -> void:
	if _vert():
		var all: Array = ISLES.all_ids(Save)
		var gp := DOTS_H / all.size()
		for i in all.size():
			var c := Vector2(44, gp * (i + 0.5))
			var on: bool = all[i] == main.isle
			dots.draw_circle(c, 11 if on else 8, Mol.Cool.EDGE, true, -1, true)
			if on:
				dots.draw_circle(c, 9, Color("#7ef0c8"), true, -1, true)
			elif _ids.has(all[i]):
				dots.draw_circle(c, 6, Color(1, 1, 1, 0.8), true, -1, true)
			else:      # 잠긴 층
				dots.draw_arc(c, 5.5, 0, TAU, 20, Color(1, 1, 1, 0.5), 2.0, true)
		return
	var n := _ids.size()
	var gap := 34.0
	var x0 := dots.size.x * 0.5 - gap * (n - 1) * 0.5
	var cur := maxi(0, _ids.find(main.isle))
	for i in n:
		var c := Vector2(x0 + gap * i, 22)
		dots.draw_circle(c, 10 if i == cur else 7, Mol.Cool.EDGE, true, -1, true)
		dots.draw_circle(c, 8 if i == cur else 5, Color("#7ef0c8") if i == cur else Color(1, 1, 1, 0.55), true, -1, true)
