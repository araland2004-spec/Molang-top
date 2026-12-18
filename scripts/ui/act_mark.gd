extends RefCounted
## 「여기를 누르면 돼요」 표시 — 페이지 안에서 할 일이 있는 탭·칸·버튼에 빨간 점이나 작은 딱지 (스위치 data/features.json `act_mark`) [사용자 요청 2026-12-16]
## 아래 탭 빨간 점을 따라 들어왔을 때 무엇을 눌러야 하는지 보이게. 페이지는 무언가 할 때마다 다시 그려져서 표시도 같이 바뀌어요.

const RED := Color("#ff506c")


static func on() -> bool:
	return Save.feat("act_mark", true)


## 상점에서 받을 것: 오늘의 무료 선물
static func shop_gift() -> bool:
	return (Save.feat("shop_free", true) and Save.free_gift_ready()) or (Save.box_on() and Save.box_stock() > 0)


## 숫자 몰랑이 중 각성하거나 레벨 업할 수 있는 게 있나
static func dex_up() -> bool:
	for t in range(Save.DEX_FROM, Save.DEX_TO + 1):
		if Save.mol_block(t) == "" and (not Save.econ2() or Save.mol_lv(t) == 0):      # 레벨 업은 젤리만 있으면 늘 되니 점은 「데려오기」에만
			return true
	return false


static func research_up() -> bool:
	if not Save.research_on():
		return false
	for r in Save.research_list():
		if Save.research_block(str(r["id"])) == "":
			return true
	return false


## 오른쪽 위 빨간 점 (살짝 커졌다 작아졌다)
static func dot(c: Control, size := 26.0, dx := 2.0, dy := -4.0) -> void:
	if not on():
		return
	var d := Panel.new()
	d.name = "ActDot"
	d.add_theme_stylebox_override("panel", Mol.sb(RED, Color.WHITE, 99, Vector2.ZERO, 3))
	_pin(c, d, size, size, dx, dy)
	_pulse(d, 1.18)


## 칸 위 작은 딱지: 「각성 가능!」(빨강) · 「레벨 업 가능!」(민트)
static func tag(c: Control, txt: String, hot: bool) -> void:
	if not on():
		return
	var p := Panel.new()
	p.name = "ActTag"
	p.add_theme_stylebox_override("panel", Mol.sb(RED if hot else Color("#19dcb6"), Color.WHITE, 99, Vector2.ZERO, 2))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.z_index = 1
	c.add_child(p)
	p.set_anchors_preset(Control.PRESET_TOP_WIDE)
	p.offset_left = 3; p.offset_right = -3; p.offset_top = -5; p.offset_bottom = 27
	var l := Mol.lbl(txt, 20, Color.WHITE if hot else Color("#062934"), "b")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pulse(p, 1.05)


## 도감 칸 아래 레벨 줄: 「Lv.3 ▲」(민트 = 지금 올릴 수 있음) · 「Lv.3」(어두운 줄) · 「Lv.12 최고」(노랑 글) — 「데려오기」 바와 같은 자리라 얼굴·귀를 안 가려요 (스위치 dex_foot) [자동 결정 2026-12-18 05시]
static func foot(c: Control, lv: int, top: bool, up: bool) -> void:
	for ch in c.get_children():      # 그림은 줄 위로
		if ch is TextureRect:
			ch.offset_top = 6
			ch.offset_bottom = -36
	var p := Panel.new()
	p.name = "LvFoot"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", Mol.sb(Color("#19dcb6") if up else Color("#c7d5e4"), Color("#baffef") if up else Color("#ecf2fa"), 14, Vector2.ZERO, 2))
	c.add_child(p)
	p.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	p.offset_left = 12; p.offset_right = -12; p.offset_top = -36; p.offset_bottom = -9
	var l := Mol.lbl("Lv.%d%s" % [lv, " 최고" if top else (" ▲" if up else "")], 20, Color("#062934") if up else (Color("#ffe592") if top else Color.WHITE), "b")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func _pin(c: Control, d: Control, w: float, h: float, dx: float, dy: float) -> void:
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.z_index = 1
	c.add_child(d)
	d.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	d.offset_left = dx - w; d.offset_right = dx; d.offset_top = dy; d.offset_bottom = dy + h


static func _pulse(d: Control, k: float) -> void:
	d.resized.connect(func(): d.pivot_offset = d.size / 2)
	d.pivot_offset = d.size / 2
	var tw := d.create_tween().set_loops()
	tw.tween_property(d, "scale", Vector2.ONE * k, 0.55).set_trans(Tween.TRANS_SINE)
	tw.tween_property(d, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_SINE)
