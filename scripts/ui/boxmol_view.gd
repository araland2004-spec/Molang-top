extends RefCounted
## 상자 몰랑이 감상 창 (피그마 「01 · Mobile Screens」 15 / 오팔몰랑 감상, 스위치 data/features.json `boxmol_view`).
## 도감 「상자 몰랑이」 탭에서 모은 몰랑이 칸을 누르면: 반짝이 속 큰 몰랑이 · 이름 · 재질·희귀도 · 모은 수 · 「도감으로 돌아가기」.
## [자동 결정 2026-12-08 05시] 재질 이름: 보통 = 말랑 젤리 · 희귀 = 오팔 · 전설 = 빛나는 오팔 (상자 몰랑이 오팔 재질과 같은 단계)

const MOL := preload("res://scripts/ui/mol.gd")
const MOL_ICON := preload("res://scripts/ui/mol_icon.gd")
const MATERIAL := ["말랑 젤리", "오팔", "빛나는 오팔", "반짝 리본"]      # 등급 순 (이벤트 = 반짝 리본 [자동 결정 2026-12-08])


static func open(menus: Node, m: Dictionary, n: int) -> void:
	if Save.feat("boxmol_view15", true):
		_open15(menus, m, n)
		return
	var v: VBoxContainer = menus._sheet("", 600)
	var r := int(m.get("r", 0))
	var rc := Color(Save.RARITY_COL[clampi(r, 0, 3)])
	var stage := Sparkle.new()
	stage.col = rc
	stage.rare = r
	stage.custom_minimum_size = Vector2(0, 300)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(stage)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(cc)
	var big := MOL_ICON.new()
	big.set_who("b:" + str(m["id"]), false)
	big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	big.custom_minimum_size = Vector2(300, 260)
	cc.add_child(big)
	var owned:=PackedStringArray()
	for entry in Save.BOX_MOLS:
		if int(Save.boxmol().get(entry["id"],0))>0: owned.append(str(entry["id"]))
	var current:=owned.find(str(m["id"]))
	if current>=0 and owned.size()>1:
		for direction in [-1,1]:
			var arrow:=MOL.btn("‹" if direction<0 else "›","sec",38)
			arrow.custom_minimum_size=Vector2(80,80)
			arrow.set_anchors_preset(Control.PRESET_CENTER_LEFT if direction<0 else Control.PRESET_CENTER_RIGHT)
			stage.add_child(arrow)
			arrow.offset_left=0 if direction<0 else -80
			arrow.offset_right=80 if direction<0 else 0
			arrow.offset_top=-40
			arrow.offset_bottom=40
			var target:=owned[posmod(current+direction,owned.size())]
			arrow.pressed.connect(func(): open(menus,Save.box_mol(target),int(Save.boxmol()[target])))
	var nl := MOL.lbl(str(m["n"]), 40, MOL.CREAM, "b")
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nl)
	var sl := MOL.lbl("%s · %s" % [MATERIAL[clampi(r, 0, 3)], Save.RARITY[r]], 24, rc.lightened(0.15), "b")
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sl)
	var cl := MOL.lbl("모은 수 %d · 섬에 놀러 와요" % n, 20, MOL.TEXT_SUB, "m")
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(cl)
	var back: Button = menus._jbtn("도감으로 돌아가기", "mint", 26)
	back.custom_minimum_size.y = 84
	back.pressed.connect(func(): menus.open_dex("box"))
	v.add_child(back)


## [자동 결정 2026-12-15 05시] 피그마 「01 · Mobile Screens」 15 / 오팔몰랑 감상(21:26) 모양 — 화면 전체 짙은 청록 그라데이션 ·
## 오른쪽 위 둥근 X · 가운데 큰 몰랑이 · 흰 이름 · 민트 「재질 · 희귀도」 · 아래 민트 「도감으로 돌아가기」 (스위치 boxmol_view15, 끄면 예전 보라 창)
const BG_TOP := Color("#f5f9fc")
const BG_BOT := Color("#c5d5e4")
const SUB_MINT := Color("#35645f")

static func _open15(menus: Node, m: Dictionary, n: int) -> void:
	if menus.sheet == null:
		Snd.sfx("ui_open")
	menus.close_sheet()
	var ui: Control = menus.ui
	var bg := Grad.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.offset_left = -2000      # 폴더블·가로: 가운데 기둥 밖까지 덮어요
	bg.offset_right = 2000
	bg.offset_top = -200
	bg.offset_bottom = 200
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(bg)
	menus.main.hud_blocks.append(bg)
	menus.sheet = bg
	if menus.main.empty_hint:
		menus.main.empty_hint.visible = false
	var col := Control.new()      # 가운데 기둥 (ui 크기 그대로)
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 2000
	col.offset_right = -2000
	col.offset_top = 200
	col.offset_bottom = -200
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(col)
	var r := int(m.get("r", 0))
	var rc := Color(Save.RARITY_COL[clampi(r, 0, 3)])
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_top = 150
	v.offset_bottom = -40
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 10)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(v)
	var stage := Sparkle.new()
	stage.col = rc
	stage.rare = r
	stage.soft = true
	stage.custom_minimum_size = Vector2(0, 440)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(stage)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(cc)
	var big := MOL_ICON.new()
	big.set_who("b:" + str(m["id"]), false)
	big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	big.custom_minimum_size = Vector2(440, 380)
	cc.add_child(big)
	var owned := PackedStringArray()
	for entry in Save.BOX_MOLS:
		if int(Save.boxmol().get(entry["id"], 0)) > 0:
			owned.append(str(entry["id"]))
	var current := owned.find(str(m["id"]))
	if current >= 0 and owned.size() > 1:
		for direction in [-1, 1]:
			var arrow := _round_btn("‹" if direction < 0 else "›", 72)
			arrow.set_anchors_preset(Control.PRESET_CENTER_LEFT if direction < 0 else Control.PRESET_CENTER_RIGHT)
			stage.add_child(arrow)
			arrow.offset_left = 24 if direction < 0 else -96
			arrow.offset_right = 96 if direction < 0 else -24
			arrow.offset_top = -36
			arrow.offset_bottom = 36
			var target := owned[posmod(current + direction, owned.size())]
			arrow.pressed.connect(func(): open(menus, Save.box_mol(target), int(Save.boxmol()[target])))
	var nl := MOL.lbl(str(m["n"]), 46, Color("#192942"), "b")
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nl)
	var sl := MOL.lbl("%s · %s" % [MATERIAL[clampi(r, 0, 3)], Save.RARITY[r]], 26, SUB_MINT, "b")
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sl)
	var cl := MOL.lbl("모은 수 %d · 섬에 놀러 와요" % n, 20, Color(SUB_MINT, 0.6), "m")
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(cl)
	var gap := Control.new()
	gap.custom_minimum_size.y = 56
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(gap)
	var back: Button = menus._jbtn("도감으로 돌아가기", "mint", 28)
	back.custom_minimum_size = Vector2(500, 92)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func(): menus.open_dex("box"))
	v.add_child(back)
	var x := _round_btn("", 72)
	var xm := XMark.new()      # 아이콘 그림이 어두워 짙은 바탕에서 안 보여서 흰 X 를 직접 그려요
	xm.set_anchors_preset(Control.PRESET_FULL_RECT)
	xm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	x.add_child(xm)
	x.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	x.offset_left = -104
	x.offset_right = -32
	x.offset_top = 40
	x.offset_bottom = 112
	x.set_meta("snd", "ui_close")
	x.pressed.connect(func(): menus.open_dex("box"))
	col.add_child(x)
	bg.modulate.a = 0.0
	bg.create_tween().tween_property(bg, "modulate:a", 1.0, 0.18)


## 짙은 청록 둥근 버튼 (밝은 테두리) — 피그마 15 의 X
static func _round_btn(text: String, sz: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(sz, sz)
	var st := StyleBoxFlat.new()
	st.bg_color = Color("#dde3e8")
	st.border_color = Color(SUB_MINT, 0.55)
	st.set_border_width_all(3)
	st.set_corner_radius_all(999)
	var stp := st.duplicate() as StyleBoxFlat
	stp.bg_color = Color("#a7e6dc")
	for k in ["normal", "hover", "focus"]:
		b.add_theme_stylebox_override(k, st)
	for k in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(k, stp)
	b.add_theme_font_override("font", MOL.font("b"))
	b.add_theme_font_size_override("font_size", 40)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, Color("#192942"))
	return b


class XMark extends Control:
	func _draw() -> void:
		var c := size / 2.0
		var d := minf(size.x, size.y) * 0.17
		draw_line(c - Vector2(d, d), c + Vector2(d, d), Color("#192942"), 5.0, true)
		draw_line(c + Vector2(-d, d), c + Vector2(d, -d), Color("#192942"), 5.0, true)


## 위 → 아래 짙은 청록 그라데이션 바탕
class Grad extends Control:
	func _draw() -> void:
		var s := size
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]),
			PackedColorArray([BG_TOP, BG_TOP, BG_BOT, BG_BOT]))
	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()


## 몰랑이 뒤 반짝이: 천천히 도는 빛살 + 반짝이는 네 갈래 별 (희귀할수록 많고 진하게)
class Sparkle extends Control:
	var col := Color.WHITE
	var rare := 0
	var soft := false      # 피그마 15: 빛살 없이 은은한 빛 + 반짝이만
	var _t := 0.0

	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()

	func _draw() -> void:
		var c := size / 2.0
		var R := minf(size.x, size.y) * 0.5
		for j in (12 if soft else 5):      # soft: 고리가 덜 보이게 얇게 여러 겹
			if soft:
				draw_circle(c, R * (0.80 - j * 0.05), Color(col, 0.012 + 0.006 * rare))
			else:
				draw_circle(c, R * (0.95 - j * 0.12), Color(col, 0.05 + 0.02 * rare))
		var rays := 0 if soft else 12
		for i in rays:
			var a := _t * 0.35 + TAU * i / rays
			var w := deg_to_rad(4.0)
			draw_colored_polygon(PackedVector2Array([c, c + Vector2(cos(a - w), sin(a - w)) * R * 1.1, c + Vector2(cos(a + w), sin(a + w)) * R * 1.1]),
				Color(col, 0.10 + 0.05 * rare))
		var spots := [Vector2(0.62, -0.62), Vector2(0.80, -0.45), Vector2(-0.70, 0.40), Vector2(0.72, 0.52), Vector2(-0.55, -0.70), Vector2(-0.85, -0.15)]
		for i in mini(spots.size(), 3 + rare * 2 - (1 if rare == 0 else 0)):
			var p: Vector2 = c + Vector2(spots[i].x * R, spots[i].y * R * 0.95)
			var k := 0.6 + 0.4 * sin(_t * 3.0 + i * 1.7)
			_spark(p, R * (0.10 if i == 0 else 0.06) * k, Color(1, 0.86, 0.45) if i % 2 == 0 else Color.WHITE)

	func _spark(p: Vector2, r: float, cc: Color) -> void:
		var pts := PackedVector2Array()
		for j in 8:
			var a := -PI / 2.0 + TAU * j / 8.0
			pts.append(p + Vector2(cos(a), sin(a)) * (r if j % 2 == 0 else r * 0.28))
		draw_colored_polygon(pts, cc)
