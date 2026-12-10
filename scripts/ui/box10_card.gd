extends RefCounted
## 상자 10개 결과 카드 (피그마 09 「07 · 상자 10개 결과」 145:157, 스위치 data/features.json `box10_card`)
## 예전엔 상자가 열리면 상자 위에 크림 칸 5×2 + 「첫 발견/중복」 작은 글씨 + 「한 번 더」「좋아요」 였어요.
## 이제 상자가 터지고 잠깐 뒤 보라 창: 제목 「상자 10개 결과」 · 5×2 유리 칸(몰랑이) · 칸 아래 「새 발견」 금 알약 / 「중복」 보라 알약
##   · 중복 젤리 한 줄 · 큰 민트 「확인」 (+ 작은 「한 번 더」 — 예전 기능 그대로 남김).
## 그림은 새 에셋 없이 기존 MolIcon + StyleBoxFlat. 저장 키 없음(상자 결과는 Save.box_open 이 이미 넣었어요). [자동 결정 2026-12-11 05시]
## 쓰는 법(home_menus.open_box 의 popped): if Box10Card.on() and res.size() > 1: Box10Card.open(main, res, n, price)

const MOL := preload("res://scripts/ui/mol.gd")
const MolIcon := preload("res://scripts/ui/mol_icon.gd")


static func on() -> bool:
	return Save.feat("box10_card", true)


static func _pill(text: String, fresh: bool) -> PanelContainer:
	var pc := PanelContainer.new()
	var bg := Color("#FFD36B") if fresh else Color("#5B3FB8")
	var bd := Color("#FFF1B8") if fresh else Color("#9C86F0")
	pc.add_theme_stylebox_override("panel", MOL.sb(bg, bd, 999, Vector2(10, 2), 2))
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var l := MOL.lbl(text, MOL.T_CAPTION, Color("#4A2A00") if fresh else Color.WHITE, "b")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pc.add_child(l)
	return pc


## res: Save.box_open 결과 [{id, new}] · n: 상자 개수 · price: 한 번 더 값
static func open(main: Node, res: Array, n: int, price: int) -> void:
	var menus = main.get("menus")
	if menus == null:
		return
	var t_open := Time.get_ticks_msec()
	var v: VBoxContainer = menus._sheet("상자 %d개 결과" % res.size(), 660)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 16)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(grid)
	var news := 0
	var dups := 0
	for i in res.size():
		var r: Dictionary = res[i]
		var fresh := bool(r["new"])
		if fresh:
			news += 1
		else:
			dups += 1
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 6)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bub := PanelContainer.new()
		# 유리 칸: 새로 만난 몰랑이는 금빛 테두리
		var st := MOL.sb(Color(0.62, 0.52, 1.0, 0.22), Color("#FFE08A") if fresh else Color(1, 1, 1, 0.45), 30, Vector2(4, 4), 3 if fresh else 2)
		st.shadow_color = Color(1.0, 0.85, 0.4, 0.45) if fresh else Color(0, 0, 0, 0)
		st.shadow_size = 10 if fresh else 0
		bub.add_theme_stylebox_override("panel", st)
		bub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bub.custom_minimum_size = Vector2(104, 104)
		var ic := MolIcon.new()
		ic.custom_minimum_size = Vector2(96, 96)
		ic.set_who("b:" + str(r["id"]))
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bub.add_child(ic)
		cell.add_child(bub)
		cell.add_child(_pill("새 발견" if fresh else "중복", fresh))
		grid.add_child(cell)
		cell.modulate.a = 0.0
		cell.scale = Vector2.ONE * 0.3
		(func():
			if not is_instance_valid(cell):
				return
			cell.pivot_offset = cell.size / 2
			var tw := cell.create_tween().set_parallel()
			tw.tween_property(cell, "scale", Vector2.ONE, 0.42).set_delay(0.08 + i * 0.05).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(cell, "modulate:a", 1.0, 0.2).set_delay(0.08 + i * 0.05)).call_deferred()
	var parts: Array = []
	if news > 0:
		parts.append("새 몰랑이 %d마리는 섬에 놀러 와요" % news)
	if dups > 0:
		parts.append("중복 %d마리 젤리 +%d" % [dups, dups * Save.BOX_DUP_JELLY])
	var info := MOL.lbl(" · ".join(parts), 22, MOL.TEXT, "m")
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size.x = 540
	v.add_child(info)
	var ok: Button = menus._jbtn("확인", "mint", 32)
	ok.custom_minimum_size.y = 100
	ok.pressed.connect(func():
		if Time.get_ticks_msec() - t_open < 450:      # 상자를 돌리던 손가락이 바로 닫지 않게
			return
		menus.close_sheet())
	v.add_child(ok)
	var again: Button = menus._jbtn("한 번 더 · 젤리 %s" % main._comma(price), "cream", 22)
	again.custom_minimum_size.y = 72
	again.disabled = int(Save.d["jelly"]) < price
	if again.disabled:
		again.modulate.a = 0.55
	again.pressed.connect(func():
		if Time.get_ticks_msec() - t_open < 450:
			return
		menus.open_box(n))
	v.add_child(again)


# ───────── 상자 1개 결과 (피그마 09 「06 · 몰랑이 상자」 145:145, 스위치 `box1_card`) ─────────
## [자동 결정 2026-12-11 06시] 상자 하나를 열면 상자가 터진 뒤 보라 창: 제목 「몰랑이 상자」 · 금빛으로 빛나는 큰 몰랑이
##   · 「첫 발견!」 금 알약(중복이면 보라 「중복」) · 흰 큰 이름 · 등급/중복 젤리 한 줄 · 큰 민트 「좋아요」 (+ 작은 「한 번 더」 남김).
## 피그마의 선물 상자 그림은 새 에셋이 필요해 빼고, 빛나는 동그라미 + 빛 점으로 대신.
static func on1() -> bool:
	return Save.feat("box1_card", true)


static func open1(main: Node, r: Dictionary, n: int, price: int) -> void:
	var menus = main.get("menus")
	if menus == null:
		return
	var t_open := Time.get_ticks_msec()
	var fresh := bool(r["new"])
	var m: Dictionary = Save.box_mol(r["id"])
	var v: VBoxContainer = menus._sheet("몰랑이 상자", 620)
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.custom_minimum_size = Vector2(0, 290)
	v.add_child(cc)
	var glow := PanelContainer.new()
	var st := MOL.sb(Color(1.0, 0.86, 0.45, 0.20) if fresh else Color(0.62, 0.52, 1.0, 0.22), Color("#FFE08A") if fresh else Color(1, 1, 1, 0.45), 999, Vector2(18, 18), 3)
	st.shadow_color = Color(1.0, 0.85, 0.4, 0.55) if fresh else Color(0.6, 0.5, 1.0, 0.35)
	st.shadow_size = 28 if fresh else 14
	glow.add_theme_stylebox_override("panel", st)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(glow)
	var ic := MolIcon.new()
	ic.custom_minimum_size = Vector2(220, 220)
	ic.set_who("b:" + str(r["id"]))
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.add_child(ic)
	glow.modulate.a = 0.0
	glow.scale = Vector2.ONE * 0.3
	(func():
		if not is_instance_valid(glow):
			return
		glow.pivot_offset = glow.size / 2
		var tw := glow.create_tween().set_parallel()
		tw.tween_property(glow, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(glow, "modulate:a", 1.0, 0.2)
		# 빛 점이 천천히 반짝 (새로 만난 몰랑이만)
		if fresh:
			for i in 6:
				var sp := MOL.lbl("✦", 30 if i % 2 == 0 else 22, Color("#FFF1B8"), "b")
				sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var a := TAU * i / 6.0 + 0.4
				sp.position = cc.size / 2 + Vector2(cos(a), sin(a)) * 150 - Vector2(12, 18)
				cc.add_child(sp)
				var t2 := sp.create_tween().set_loops()
				t2.tween_property(sp, "modulate:a", 0.25, 0.6 + i * 0.07)
				t2.tween_property(sp, "modulate:a", 1.0, 0.6 + i * 0.07)).call_deferred()
	var pill := _pill("첫 발견!" if fresh else "중복", fresh)
	v.add_child(pill)
	var nm := MOL.lbl(str(m.get("n", "몰랑이")), 40, Color.WHITE, "b")
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.clip_text = true
	v.add_child(nm)
	var rar := str(Save.RARITY[int(m.get("r", 0))])
	var info := MOL.lbl(rar + (" · 섬에 놀러 와요" if fresh else " · 중복이라 젤리 +%d" % Save.BOX_DUP_JELLY), 22, MOL.TEXT, "m")
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(info)
	var ok: Button = menus._jbtn("좋아요", "mint", 32)
	ok.custom_minimum_size.y = 100
	ok.pressed.connect(func():
		if Time.get_ticks_msec() - t_open < 450:
			return
		menus.close_sheet())
	v.add_child(ok)
	var again: Button = menus._jbtn("한 번 더 · 젤리 %s" % main._comma(price), "cream", 22)
	again.custom_minimum_size.y = 72
	again.disabled = int(Save.d["jelly"]) < price
	if again.disabled:
		again.modulate.a = 0.55
	again.pressed.connect(func():
		if Time.get_ticks_msec() - t_open < 450:
			return
		menus.open_box(n))
	v.add_child(again)
