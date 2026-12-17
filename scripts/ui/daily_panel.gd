extends RefCounted
## 퀘스트 창 맨 위 「출석 7일」 + 「오늘의 미션 3개」 (로드맵 F6, 스위치 data/features.json daily_mission) [자동 결정 2026-12-10 03시]
## 계산·저장은 save.gd 「오늘의 미션 · 출석」 절(dm_* · att_*), 수치는 data/economy.json mission.
## 연결: home_menus.gd open_quests() 맨 위에서 build(menus, v) 한 줄.

const MOL := preload("res://scripts/ui/mol.gd")


static func build(menus, v: VBoxContainer) -> void:
	if not Save.dm_on():
		return
	var main = menus.main
	_attend(menus, main, v)
	_missions(menus, main, v)


# ───── 출석 7일 ─────
static func _attend(menus, main, v: VBoxContainer) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", MOL.glass("toolbar", Vector2(20, 22)))
	v.add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	p.add_child(col)
	var rows: Array = Save.dm_cfg("attend")
	var ready := Save.att_ready()
	var slot := Save.att_slot()
	var tl := MOL.lbl("출석 체크 · %d일째" % (Save.att_n() + (1 if ready else 0)), 26, Color.WHITE, "b")
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(tl)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(hb)
	for i in rows.size():
		var r: Dictionary = rows[i]
		var got := i < slot or (i == slot and not ready)
		var now := i == slot and ready
		var c := PanelContainer.new()
		c.add_theme_stylebox_override("panel", MOL.glass("mint" if now else "toolbar", Vector2(4, 8)))
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.custom_minimum_size = Vector2(0, 96)
		c.modulate.a = 0.5 if got else 1.0
		hb.add_child(c)
		var cv := VBoxContainer.new()
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 0)
		c.add_child(cv)
		var ink := MOL.MINT_TEXT if now else Color.WHITE
		var gem := r.has("gem")
		for t in ["%d일" % (i + 1), Save.rw_name() if gem else "젤리", "받음" if got else str(Save.rw_n(int(r["gem"])) if gem else int(r.get("jelly", 0)))]:
			var l := MOL.lbl(t, 18 if t.ends_with("일") else 20, ink if t != "보석" or now else MOL.VIOLET, "b")
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cv.add_child(l)
	if ready:
		var b: Button = preload("res://scripts/ui/dex_art.gd").button("출석 보상 받기",true,78,27)
		b.custom_minimum_size.x = 400
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(func():
			var got := Save.att_claim()
			if got.is_empty():
				return
			main.sfx_tone("ui_reward", 660, 1320, 0.12, 0.12)
			Save.buzz(30)
			main.toast_top(("%s %d개를 받았어요!" % [Save.rw_name(), int(got["got"])]) if got.has("gem") else ("젤리 %d개를 받았어요!" % int(got.get("jelly", 0))))
			menus._daily_tasks())
		col.add_child(b)
	else:
		var l := MOL.lbl("내일 또 와서 받아요 · 7일째엔 %s %d개" % [Save.rw_name(), Save.rw_n(int((rows[rows.size() - 1] as Dictionary).get("gem", 0)))], 20, MOL.TEXT_SUB, "m")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(l)


# ───── 오늘의 미션 ─────
static func _missions(menus, main, v: VBoxContainer) -> void:
	var hd := MOL.lbl("오늘의 미션", 26, MOL.CREAM, "b")
	hd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hd)
	var list := Save.dm_list()
	var got_n := 0
	for m in list:
		if m["got"]:
			got_n += 1
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", MOL.glass("mint" if m["ready"] else "toolbar", Vector2(24, 16)))
		p.modulate.a = 0.6 if m["got"] else 1.0
		v.add_child(p)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		p.add_child(hb)
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 2)
		hb.add_child(tv)
		var ink := MOL.MINT_TEXT if m["ready"] else Color.WHITE
		var a := MOL.lbl(str(m["t"]), 22, ink, "b")
		a.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tv.add_child(a)
		tv.add_child(MOL.lbl("%d / %d  ·  젤리 %s" % [int(m["val"]), int(m["need"]), str(int(m["jelly"]))], 20, MOL.MINT_TEXT if m["ready"] else MOL.TEXT_SUB, "m"))
		if m["got"]:
			var dn := MOL.lbl("완료", 22, Color.WHITE, "b")
			dn.custom_minimum_size.x = 150
			dn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			dn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			hb.add_child(dn)
			continue
		var b: Button = preload("res://scripts/ui/dex_art.gd").button("받기" if m["ready"] else "하러 가기",m["ready"],70,23)
		b.custom_minimum_size = Vector2(150, 88)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(b)
		var id := str(m["id"])
		var kind := str(m["kind"])
		b.pressed.connect(func():
			var j := Save.dm_claim(id)
			if j > 0:
				main.sfx_tone("ui_reward", 660, 1320, 0.12, 0.12)
				Save.buzz(30)
				main.toast_top("젤리 %d개를 받았어요!" % j)
				menus._daily_tasks()
				return
			if Save.dm_list().filter(func(x): return x["id"] == id and (x["got"] or x["ready"])).size() > 0:
				return      # 두 번 터치 — 이미 받음
			_go(menus, main, kind))
	var all_gem := Save.rw_n(int(Save.dm_cfg("all_gem")))
	var box_txt := " + 상자" if Save.box_gift_left("mission") and Save.box_on() else ""
	if Save.dm_all_ready():
		var b: Button = menus._jbtn("미션 3개 다 했어요! %s %d개%s 받기" % [Save.rw_name(), all_gem, box_txt], "gold", 22)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(func():
			var g := Save.dm_claim_all()
			if g <= 0:
				return
			main.sfx_tone("ui_reward", 660, 1320, 0.12, 0.12)
			Save.buzz(30)
			main.toast_top("%s %d개%s를 받았어요!" % [Save.rw_name(), g, box_txt] if box_txt != "" else "%s %d개를 받았어요!" % [Save.rw_name(), g])
			menus._daily_tasks())
		v.add_child(b)
	else:
		var done_all := bool(Save.dm_state().get("all", false))
		var l := MOL.lbl("오늘 미션 끝! 내일 새 미션이 나와요" if done_all else "%d개 다 하면 %s %d개%s (%d/%d)" % [list.size(), Save.rw_name(), all_gem, box_txt, got_n, list.size()], 20, MOL.TEXT_SUB, "m")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)


## 「하러 가기」: 그 미션을 할 수 있는 곳으로
static func _go(menus, main, kind: String) -> void:
	match kind:
		"endless":
			menus.close_sheet()
			main._go_game("endless")
		"daily":
			menus.close_sheet()
			main.open_daily_or_rank()
		"stage_win":
			menus.close_sheet()
			var stages: Array = Save.data.get("stages", [])
			main.open_stage_popup(mini(int(Save.d.get("prog", 0)), maxi(0, stages.size() - 1)), "")
		"farm":
			menus.close_sheet()
			main.toast("섬이 모은 젤리를 홈의 「받기」 버튼으로 받아요")
		_:
			menus.close_sheet()
