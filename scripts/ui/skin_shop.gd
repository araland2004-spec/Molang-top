extends RefCounted
## 상점 「몰랑이」·「화면」 탭 — 능력 있는 스킨과 플레이 화면 [사용자 요청 2026-12-16] (스위치 skin_shop, 목록 data/skins.json, 규칙 scripts/skins.gd)
## 칸 네 개(그림 · 이름 · 능력 · 아래 알약). 산 것은 알약으로 바로 쓰고/벗고, 안 산 것은 누르면 큰 그림 창에서 「한 판 입어 보기」·구매.
## 결제는 scripts/monet.gd (Google Play 앱에서만). 웹에선 가격과 입어 보기만 — 산 것처럼 지급하지 않아요.

const Skins := preload("res://scripts/skins.gd")
const Art := preload("res://scripts/ui/skin_art.gd")
const Store := preload("res://scripts/ui/store_art.gd")
const Pop := preload("res://scripts/ui/social_art.gd")
const Core := preload("res://scripts/game_core.gd")
const DArt := preload("res://scripts/ui/dex_art.gd")
const JellyShort := preload("res://scripts/ui/jelly_short.gd")


## 미리보기 그림: 몰랑이 셋, 또는 줄인 판
class Pic:
	extends Control
	var slot := "mol"
	var id := ""
	var mols := [[0.18, 0.60, 0.27, 2], [0.80, 0.64, 0.24, 5], [0.49, 0.52, 0.40, 7]]
	func _draw() -> void:
		var h := size.y
		if slot == "mol":
			var x0 := size.x * 0.5 - h * 0.9
			for m in mols:
				Art.mol(self, Vector2(x0 + m[0] * h * 1.8, m[1] * h), m[2] * h, m[3], id, Core)
			return
		# 판 미리보기: 바깥 하늘 + 판 안쪽 윗부분
		var look := Art.board(id)
		var r := Rect2(Vector2.ZERO, size)
		draw_polygon(PackedVector2Array([r.position, Vector2(size.x, 0), size, Vector2(0, h)]), PackedColorArray([Color(look["sky"][0]), Color(look["sky"][0]), Color(look["sky"][2]), Color(look["sky"][2])]))
		var bw := 360.0
		var k := (size.x - 24.0) / bw
		var bh := (h - 24.0) / k
		draw_set_transform(Vector2(12, 12), 0, Vector2.ONE * k)
		var cut := minf(70.0, bh * 0.3)
		var pts := PackedVector2Array([Vector2(10, 0), Vector2(bw - 10, 0), Vector2(bw, 10), Vector2(bw, bh - cut), Vector2(bw - cut, bh), Vector2(cut, bh), Vector2(0, bh - cut), Vector2(0, 10)])
		var cols := PackedColorArray()
		for p in pts:
			cols.append(Color(look["top"]).lerp(Color(look["bot"]), p.y / bh))
		draw_polygon(pts, cols)
		if id != "":
			Art.decor(self, id, bw, bh, cut)
		pts.append(pts[0])
		draw_polyline(pts, Color(look["line"]), 2.4, true)
		var wear := Skins.worn("mol")
		for m in [[0.30, 1.0, 34, 5], [0.53, 1.0, 44, 7], [0.73, 1.0, 26, 3]]:
			Art.mol(self, Vector2(bw * m[0], bh - m[2] - 3), m[2], m[3], wear, Core)


static func pic(slot: String, id: String, w: float, h: float) -> Pic:
	var p := Pic.new()
	p.slot = slot
	p.id = id
	p.custom_minimum_size = Vector2(w, h)
	p.clip_contents = slot == "board"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.resized.connect(p.queue_redraw)
	return p


static func _link(main) -> void:
	var mo = Save.monet
	if not mo.changed.is_connected(main._shop_refresh): mo.changed.connect(main._shop_refresh)
	if mo.notice.is_connected(main._toast): mo.notice.disconnect(main._toast)
	if not mo.notice.is_connected(main.toast_top): mo.notice.connect(main.toast_top)


static func page(main, v: VBoxContainer, slot: String) -> void:
	_link(main)
	var g := GridContainer.new()
	g.name = "SkinGrid"
	g.columns = 2
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 16)
	v.add_child(g)
	for r in Skins.list(slot):
		g.add_child(_tile(main, slot, r))
	var l := Mol.lbl("능력은 쓰는 동안만 · 점수와 랭킹에는 영향이 없어요", 23, Color("#efe8ff"), "b")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_color_override("font_outline_color", Color("#ffffff"))
	DArt.map_note(v, [l])


static func _tile(main, slot: String, r: Dictionary) -> Control:
	var id := str(r["id"])
	var own := Skins.owned(slot, r)
	var on := own and Skins.worn(slot) == id
	var p := Store.panel(366)
	p.name = "Skin_" + (id if id != "" else "base")
	var c := VBoxContainer.new()
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_theme_constant_override("separation", 7)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(c)
	c.add_child(pic(slot, id, 0, 152))
	var n := Pop.D.caption(str(r["n"]), 31)
	c.add_child(n)
	c.add_child(Pop.D.caption(Skins.ab_text(r), 23, Pop.MINT if not (r.get("ab", {}) as Dictionary).is_empty() else Color("#cfc6f5")))
	var b := Button.new()
	b.name = "Act"
	b.focus_mode = Control.FOCUS_NONE
	if on:
		b.text = "사용 중"
	elif own:
		b.text = "사용하기"
	elif r.has("jelly") and Save.jelly_box_only():
		b.text = "받기" if Skins.can_get(r) else "레벨 합 %d/%d" % [Save.mol_lv_sum(), int(r.get("lvsum", 30))]
	elif r.has("jelly"):
		b.text = main._comma(int(r["jelly"]))
		b.icon = Store.icon(11)
	else:
		b.text = Save.monet.price(str(r["pid"]))
	Store.skin(b, not on)
	b.custom_minimum_size.y = 76
	b.accessibility_name = "%s %s" % [str(r["n"]), b.text]
	if b.icon:
		Store.price(b, 32, 54)
	b.pressed.connect(func():
		if own:
			_wear(main, slot, "" if on else id, r)
		else:
			open(main, slot, r))
	c.add_child(b)
	# 그림·이름을 눌러도 큰 그림 창
	var hit := Button.new()
	hit.flat = true
	hit.name = "Look"
	hit.focus_mode = Control.FOCUS_NONE
	hit.accessibility_name = str(r["n"]) + " 자세히"
	for k in ["normal", "hover", "pressed", "focus"]:
		hit.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	var top := Control.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(top)
	top.add_child(hit)
	hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hit.offset_bottom = -88
	hit.pressed.connect(open.bind(main, slot, r))
	return p


static func _wear(main, slot: String, id: String, r: Dictionary) -> void:
	if slot == "board" and str(r["id"]) == "" and Skins.worn(slot) == "":
		main._toast("지금 쓰고 있어요")
		return
	if Skins.wear(slot, id):
		main._toast(("기본 %s로 바꿨어요" % ("몰랑이" if slot == "mol" else "화면")) if id == "" else "%s · 다음 판부터 보여요" % str(r["n"]))
		main._open_shop()


## 오늘 이 상품을 입어 볼 수 있나 (하루 한 판씩)
static func can_try(r: Dictionary) -> bool:
	var t = Save.d.get("skin_try", {})
	return not (t is Dictionary and str(t.get("day", "")) == Save.kst_day() and (t.get("ids", []) as Array).has(str(r["id"])))


static func _try(main, slot: String, r: Dictionary) -> void:
	if not can_try(r):
		main.toast_top("오늘은 입어 봤어요 · 내일 다시 돼요")
		return
	var t = Save.d.get("skin_try", {})
	if not (t is Dictionary) or str(t.get("day", "")) != Save.kst_day():
		t = {"day": Save.kst_day(), "ids": []}
	(t["ids"] as Array).append(str(r["id"]))
	Save.d["skin_try"] = t
	Save.save()
	Skins.trying = {"slot": slot, "id": str(r["id"])}
	main.menus.close_sheet()
	main._go_game("endless")


## 큰 그림 창
static func open(main, slot: String, r: Dictionary) -> void:
	_link(main)
	var id := str(r["id"])
	var own := Skins.owned(slot, r)
	var c: Control = Pop.popup(main.menus, main._open_shop, 800)
	c.name = "SkinCard"
	Pop.label(c, str(r["n"]), 60, 26, 500, 76, 48)
	var pc := pic(slot, id, 0, 0)
	Pop.place(c, pc, 50, 118, 540, 300)
	Pop.label(c, str(r["d"]), 30, 430, 580, 46, 27)
	var box := Pop.panel(c, 50, 486, 540, 92, 36)
	Pop.label(box, "능력", 22, 0, 96, 92, 29, Pop.GOLD)
	Pop.label(box, Skins.ab_text(r), 118, 0, 402, 92, 32, Pop.MINT)
	var note := "쓰는 동안만 능력이 생겨요"
	var act := Callable()
	var txt := ""
	if own:
		var on := Skins.worn(slot) == id
		txt = "사용 중" if on else "사용하기"
		act = func(): _wear(main, slot, "" if on else id, r)
	elif r.has("jelly"):
		var cost := int(r["jelly"])
		txt = "젤리 %s" % main._comma(cost)
		var only := Save.jelly_box_only()
		if only: txt = "받기" if Skins.can_get(r) else "%d / %d" % [Save.mol_lv_sum(), int(r.get("lvsum", 30))]
		note = "몰랑이 레벨을 모두 더해 %d이 되면 받아요" % int(r.get("lvsum", 30)) if only else "가진 젤리 %s개" % main._comma(int(Save.d["jelly"]))
		act = func():
			if only and not Skins.can_get(r):
				main.toast_top("몰랑이 레벨을 더 올리면 받을 수 있어요")
			elif not only and int(Save.d["jelly"]) < cost:
				Snd.sfx("ui_error")
				JellyShort.open(main, cost, str(r["n"]), open.bind(main, slot, r))
			elif Skins.buy_jelly(id):
				Snd.sfx("ui_buy")
				main._toast("%s · 다음 판부터 보여요" % str(r["n"]))
				main._open_shop()
	else:
		txt = Save.monet.price(str(r["pid"]))
		note = "한 번 사면 계속 쓸 수 있어요" if Save.monet.real() else "구매는 Google Play 앱에서만 돼요"
		act = func(): Save.monet.buy(str(r["pid"]))
	Pop.label(c, note, 30, 584, 580, 44, 24, Color("#d9d0ff"))
	if own:
		Pop.button(c, txt, 120, 650, 400, 106, act, true, 42).name = "Buy"
	else:
		var ready := can_try(r)
		var tb := Pop.button(c, "한 판 입어 보기" if ready else "내일 또 입어 보기", 34, 650, 290, 106, _try.bind(main, slot, r), false, 33)
		tb.name = "Try"
		if not ready: tb.modulate.a = 0.65
		Pop.button(c, txt, 340, 650, 266, 106, act, true, 42).name = "Buy"


## 추천 탭 상자 아래: 광고 제거 · 구매 복원 한 줄
static func paid_row(main, v: VBoxContainer) -> void:
	_link(main)
	var mo = Save.monet
	var p := Store.panel(124)
	p.name = "PaidRow"
	v.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	h.add_child(Store.shop_pic(1, 112, 88))
	var l := Pop.D.caption("광고 제거", 31)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	for k in 2:
		var b := Button.new()
		b.name = "NoAds" if k == 0 else "Restore"
		b.text = ("구매함" if mo.owns(mo.NO_ADS) else mo.price(mo.NO_ADS)) if k == 0 else "구매 복원"
		b.disabled = k == 0 and mo.owns(mo.NO_ADS)
		b.focus_mode = Control.FOCUS_NONE
		Store.skin(b, k == 0)
		b.add_theme_font_size_override("font_size", 29 if k == 0 else 25)
		b.custom_minimum_size = Vector2(172, 80)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(mo.buy.bind(mo.NO_ADS) if k == 0 else mo.restore.bind(true))
		h.add_child(b)
