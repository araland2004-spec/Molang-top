extends RefCounted
## 스테이지 입장 창 — 피그마 09 「13 · 스테이지 시작」(145:211) 모양 부품 [자동 결정 2026-12-12 03시, 로드맵 F9]
## 스위치 data/features.json `stage_card13` 이 켜져 있을 때 main.gd open_stage_popup 이 써요(끄면 예전 창).
## 민트 깃발 제목 · 유리 「목표」 카드(몰랑이 그림 + 큰 숫자) · 「아이템 선택」 가는 줄 · 동그란 네모 아이템 칸(이름은 칸 아래) · 「시작하기 ▶」

const MOL := preload("res://scripts/ui/mol.gd")
const MolIcon := preload("res://scripts/ui/mol_icon.gd")


## 민트 알약 제목 + 왼쪽 분홍 깃발 (코드로 그림)
static func title(cur: int) -> Label:
	var t := MOL.lbl("     스테이지 %d" % (cur + 1), 53, Color.WHITE, "b")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var backing:=Control.new()
	backing.mouse_filter=Control.MOUSE_FILTER_IGNORE
	backing.show_behind_parent=true
	t.add_child(backing)
	backing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preload("res://scripts/ui/store_art.gd").plate(backing,true,56)
	t.add_theme_font_override("font", preload("res://assets/fonts/Jua-Regular.ttf"))
	t.add_theme_color_override("font_outline_color", Color("#f7fbff"))
	t.add_theme_constant_override("outline_size", 3)
	t.custom_minimum_size=Vector2(490,113)
	t.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	var flag := Control.new()
	flag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flag.custom_minimum_size = Vector2(56, 56)
	flag.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	flag.offset_left = 44
	flag.offset_right = 100
	flag.offset_top = -46
	flag.offset_bottom = 10
	flag.scale=Vector2.ONE*1.55
	flag.rotation=.16
	flag.draw.connect(func():
		flag.draw_line(Vector2(14, 6), Vector2(14, 52), Color("#FFF1D6"), 6.0, true)
		flag.draw_circle(Vector2(14, 6), 5.0, Color("#FFD36B"))
		var pts := PackedVector2Array([Vector2(17, 9), Vector2(50, 15), Vector2(40, 23), Vector2(50, 32), Vector2(17, 30)])
		flag.draw_colored_polygon(pts, Color("#FF7FA8"))
		flag.draw_polyline(pts + PackedVector2Array([pts[0]]), Color("#FFC2D6"), 2.0, true))
	t.add_child(flag)
	return t


## 유리 목표 카드: parts = [앞 글, 숫자, 뒤 글], tier > 0 이면 그 숫자 몰랑이 그림(아니면 rewards.png 칸 icon — 8 젤리 · 12 메달 · 3 두 젤리)
static func goal_card(parts: Array, tier: int, icon := 8) -> PanelContainer:
	var pc := PanelContainer.new()
	preload("res://scripts/ui/social_art.gd").frame(pc,Vector2(22,22),41)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	pc.add_child(h)
	if tier > 0:
		var ic:=MOL.hero(8,142)
		h.add_child(ic)
	else:
		h.add_child(MOL.hero(icon, 96))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(col)
	col.add_child(MOL.lbl("목표", 35, MOL.CREAM, "b"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(row)
	var sizes := [35, 60, 35]
	var cols := [Color.WHITE, MOL.MINT, Color.WHITE]
	for i in 3:
		var s := str(parts[i]) if i < parts.size() else ""
		if s == "":
			continue
		var l := MOL.lbl(s, sizes[i], cols[i], "b")
		l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		l.size_flags_vertical = Control.SIZE_SHRINK_END
		row.add_child(l)
	return pc


## ── 아이템 선택 ── 가는 줄
static func divider(text: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 3:
		if i == 1:
			h.add_child(MOL.lbl(text, 22, MOL.CREAM, "b"))
			continue
		var line := ColorRect.new()
		line.color = Color(1, 1, 1, 0.35)
		line.custom_minimum_size = Vector2(0, 2)
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(line)
	return h


## 아이템 칸 하나: 칸(누르기) + 개수 알약 + 아래 이름. on_toggle(on) 은 main 이 고른 것 기록·소리.
static func item_tile(key: String, name: String, n: int, on_toggle: Callable) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.toggle_mode = true
	b.disabled = n <= 0
	b.custom_minimum_size = Vector2(88, 88)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.set_meta("snd", "none")      # 고를 때 ui_toggle 을 따로 울려요
	b.set_meta("item", key)
	var off_sb := MOL.glass("violet", Vector2(4, 4))
	var on_sb := MOL.glass("mint", Vector2(4, 4))
	for st in ["normal", "hover", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, off_sb)
	for st in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, on_sb)
	var icon := MOL.hero(0, 62)
	icon.texture = load("res://assets/ui/jelly26/%s.png" % key)
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 13
	icon.offset_right = -13
	icon.offset_top = 13
	icon.offset_bottom = -13
	b.add_child(icon)
	# 개수 알약 (오른쪽 위)
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", MOL.sb(Color("#acf0de") if n > 0 else Color("#dce5ee"), Color("#C9B8FF"), 999, Vector2(8, 0), 2))
	pill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pill.offset_left = -34
	pill.offset_right = 8
	pill.offset_top = -8
	pill.offset_bottom = 22
	var cl := MOL.lbl(str(n), 19, Color.WHITE, "b")
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pill.add_child(cl)
	b.add_child(pill)
	box.add_child(b)
	var nl := MOL.lbl(name, 20, Color.WHITE, "b")
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(nl)
	if n <= 0:
		icon.modulate.a = 0.4
		nl.modulate.a = 0.5
	b.toggled.connect(func(on: bool):
		nl.add_theme_color_override("font_color", MOL.Cool.TEAL if on else MOL.Cool.INK)
		on_toggle.call(on))
	return box


## 「시작하기 ▶」 (삼각형은 코드로 그림 — 글꼴에 ▶ 가 없을 수 있어요)
static func start_btn(width: float) -> Button:
	var go := MOL.btn("시작하기     ", "glow", 36)
	preload("res://scripts/ui/store_art.gd").skin(go,true)
	go.custom_minimum_size = Vector2(minf(width,508), 120)
	go.add_theme_font_size_override("font_size",47)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var tri := Control.new()
	tri.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tri.set_anchors_preset(Control.PRESET_CENTER)
	tri.offset_left = 104
	tri.offset_right = 128
	tri.offset_top = -14
	tri.offset_bottom = 14
	tri.draw.connect(func():
		var c := MOL.MINT_TEXT if not go.disabled else Color(MOL.MINT_TEXT, 0.35)
		tri.draw_colored_polygon(PackedVector2Array([Vector2(2, 0), Vector2(24, 14), Vector2(2, 28)]), c))
	go.add_child(tri)
	return go
