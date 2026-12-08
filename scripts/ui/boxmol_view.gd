extends RefCounted
## 상자 몰랑이 감상 창 (피그마 「01 · Mobile Screens」 15 / 오팔몰랑 감상, 스위치 data/features.json `boxmol_view`).
## 도감 「상자 몰랑이」 탭에서 모은 몰랑이 칸을 누르면: 반짝이 속 큰 몰랑이 · 이름 · 재질·희귀도 · 모은 수 · 「도감으로 돌아가기」.
## [자동 결정 2026-12-08 05시] 재질 이름: 보통 = 말랑 젤리 · 희귀 = 오팔 · 전설 = 빛나는 오팔 (상자 몰랑이 오팔 재질과 같은 단계)

const MOL := preload("res://scripts/ui/mol.gd")
const MOL_ICON := preload("res://scripts/ui/mol_icon.gd")
const MATERIAL := ["말랑 젤리", "오팔", "빛나는 오팔", "반짝 리본"]      # 등급 순 (이벤트 = 반짝 리본 [자동 결정 2026-12-08])


static func open(menus: Node, m: Dictionary, n: int) -> void:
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


## 몰랑이 뒤 반짝이: 천천히 도는 빛살 + 반짝이는 네 갈래 별 (희귀할수록 많고 진하게)
class Sparkle extends Control:
	var col := Color.WHITE
	var rare := 0
	var _t := 0.0

	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()

	func _draw() -> void:
		var c := size / 2.0
		var R := minf(size.x, size.y) * 0.5
		for j in 5:
			draw_circle(c, R * (0.95 - j * 0.12), Color(col, 0.05 + 0.02 * rare))
		var rays := 12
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
