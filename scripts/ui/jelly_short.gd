extends RefCounted
## 젤리가 모자랄 때 「어디서 버나요」 창 (로드맵 F4, 스위치 data/features.json `jelly_where`)
## 상점 아이템·몰랑이 상자·도감 각성/레벨 업에서 젤리가 모자라면, 예전엔 버튼이 흐려져 눌러도 아무 일이 없거나
## 「젤리가 모자라요」 알림만 떴어요. 이제 얼마나 더 필요한지와 바로 벌 수 있는 곳을 보여 줘요.
##   · 바로 받기(민트 줄): 섬에 쌓인 젤리 · 오늘의 무료 선물 · 보석 → 젤리 교환(가진 보석으로 되는 것 중 가장 싼 칸)
##   · 하러 가기(흰 줄): 무한 모드 한 판 · 스테이지 · 퀘스트(보석 → 젤리 교환으로)
## 바로 받기로 젤리가 다 차면 「이제 충분해요!」 알림과 함께 원래 창(back)으로 돌아가요.
## 수치는 새로 만들지 않고 기존 것을 그대로 보여 줘요(economy.json endless.bonus_cap · stage(Save.stage_jelly) · shop_free · gem_exchange).
## 저장 키 없음. [자동 결정 2026-12-09 03시]
## 쓰는 법: if JellyShort.on(): JellyShort.open(main, 필요한_젤리, "상자 1개", func(): 돌아갈_창())

const MOL := preload("res://scripts/ui/mol.gd")
const GC := preload("res://scripts/game_core.gd")
const A := preload("res://scripts/ui/social_art.gd")
const Store := preload("res://scripts/ui/store_art.gd")
const ROW_H := 100


static func on() -> bool:
	return Save.feat("jelly_where", true)


## 다른 창(레벨 업·퀘스트)과 같은 젤리 창 + 줄마다 그림·두 줄 글 (피그마 11 「젤리 부족」 151:656, 스위치 jelly_short_v2) [자동 결정 2026-12-18 05시]
static func v2() -> bool:
	return Save.feat("jelly_short_v2", true)


## 보석으로 바꿀 수 있는 칸 중 가장 싼 것 (없으면 -1)
static func _gem_pick() -> int:
	var L: Array = Save.gem_exchange_list()
	var best := -1
	for i in L.size():
		var c := int(L[i].get("gem", 0))
		if c > 0 and Save.gem() >= c and (best < 0 or c < int(L[best].get("gem", 0))):
			best = i
	return best


## need: 필요한 젤리 · what: 무엇에 쓰는지(「상자 1개」) · back: 젤리가 다 찼거나 「돌아가기」를 누르면 부를 것
static func open(main: Node, need: int, what: String, back := Callable()) -> void:
	var menus = main.get("menus")
	if menus == null:
		return
	var have := int(Save.d["jelly"])
	if have >= need:      # 그 사이 젤리가 찼으면 바로 원래 창으로
		if back.is_valid():
			back.call()
		return
	var leave: Callable = back if back.is_valid() else menus.close_sheet
	var v: VBoxContainer
	var body: Control
	if v2():
		var n := 2 + int(Save.farm_pending() > 0) + int(Save.feat("shop_free", true) and Save.free_gift_ready()) \
			+ int(Save.feat("gem_exchange", true) and not Save.gem_off() and _gem_pick() >= 0) + int(not (Save.data.get("stages", []) as Array).is_empty())
		var rows := n * (ROW_H + 12) - 12
		body = A.popup(menus, leave, 200 + rows + 182)
		A.label(body, "젤리가 모자라요", 80, 30, 480, 58, 44)
		A.label(body, "%s · 젤리 %s" % [what, GC.big_text(need)], 35, 94, 570, 34, 24, Color("#d8ccff"))
		A.label(body, "%s개 더 모으면 돼요" % GC.big_text(need - have), 35, 130, 570, 48, 34, A.GOLD)
		v = VBoxContainer.new()
		v.add_theme_constant_override("separation", 12)
		A.place(body, v, 35, 196, 570, rows)
		A.label(body, _island_line(), 35, 196 + rows + 12, 570, 34, 22, Color("#d8ccff"))
		A.button(body, "돌아가기", 110, 196 + rows + 58, 420, 96, leave, false, 34)
	else:
		v = menus._sheet("젤리가 모자라요", 636)
	if body == null and back.is_valid():      # 제목 줄 X 도 「돌아가기」처럼 원래 창(상점·도감)으로 — 예전엔 창을 다 닫고 홈으로 빠졌어요
		for x in v.get_child(0).get_children():
			if x is BaseButton and x.pressed.is_connected(menus.close_sheet):
				x.pressed.disconnect(menus.close_sheet)
				x.pressed.connect(back)
	if body == null: v.add_child(menus._wrap("%s · 젤리 %s\n젤리 %s 더 모으면 돼요" % [what, GC.big_text(need), GC.big_text(need - have)], 24, MOL.TEXT))

	var again := func():      # 바로 받기 뒤: 다 찼으면 돌아가고, 아니면 이 창을 새로
		Snd.sfx("ui_reward")
		if main.has_method("refresh_ui"):
			main.refresh_ui()
		if int(Save.d["jelly"]) >= need:
			main._toast("이제 젤리가 충분해요!")
			if back.is_valid():
				back.call()
			else:
				menus.close_sheet()
		else:
			open(main, need, what, back)

	# 바로 받기 ─────────────────
	var pend := Save.farm_pending()
	if pend > 0:
		var b := _row(v, "섬에 쌓인 젤리 받기", "+" + GC.big_text(pend), true, 11)
		b.pressed.connect(func():
			var n := Save.farm_collect()
			if n > 0:
				main._toast("몰랑이들이 젤리 %s개를 벌어 왔어요!" % GC.big_text(n))
			again.call())
	if Save.feat("shop_free", true) and Save.free_gift_ready():
		var b := _row(v, "오늘의 무료 선물", "+" + GC.big_text(Save.free_gift_jelly()), true, 12)
		b.pressed.connect(func():
			var n := Save.take_free_gift()
			if n > 0:
				main._toast("오늘의 선물 · 젤리 %s 받았어요!" % GC.big_text(n))
			again.call())
	var gi := _gem_pick() if Save.feat("gem_exchange", true) and not Save.gem_off() else -1
	if gi >= 0:
		var cost := int(Save.gem_exchange_list()[gi].get("gem", 0))
		var b := _row(v, "보석 %d개 → 젤리" % cost, "+" + GC.big_text(Save.gem_exchange_jelly(gi)), true)
		b.pressed.connect(func():
			var n := Save.gem_exchange(gi)
			if n > 0:
				main._toast("보석 %d개 → 젤리 %s" % [cost, GC.big_text(n)])
			again.call())

	# 하러 가기 ─────────────────
	var bonus := Save.econ_i("endless", "bonus_cap", 150)
	# [04시 고침] 오늘 보상 판(5번)을 다 썼으면 「+150」을 약속하지 않아요 — 판은 해도 젤리가 안 들어와요
	if Save.econ_i("endless", "flat_div", 0) > 0: bonus += Save.econ_i("endless", "flat_cap", 260)
	var en_val := ("점수만큼 최대 +%d" % bonus) if Save.feat("endless_bonus", true) else "바로 가기"
	if Save.endless_paid_left() <= 0:
		en_val = "오늘 보상 판 다 씀"
	var en := _row(v, "무한 모드 한 판", en_val, false, 2)
	en.pressed.connect(func():
		menus.close_sheet()
		main._go_game("endless"))
	var stages: Array = Save.data.get("stages", [])
	if not stages.is_empty():
		var cur := mini(int(Save.d.get("prog", 0)), stages.size() - 1)
		var first := int(Save.d.get("prog", 0)) <= cur
		var st_val := ("처음 깨면 +%d" if first else "깨면 +%d") % Save.stage_jelly(cur, first)
		var sd: Dictionary = Save.d.get("sday", {})
		if not first and not Save.stage_cap_on() and sd.get("day", "") == Save.kst_day() and int(sd.get("n", 0)) >= Save.STAGE_DAILY:
			st_val = "오늘 다시 깨기 보상 다 씀"      # [04시 고침] 다시 깨기 젤리는 하루 5번까지
		var st := _row(v, "스테이지 %d단계" % (cur + 1), st_val, false, 4)
		st.pressed.connect(func():
			menus.close_sheet()
			main.open_stage_popup(cur, ""))
	var qr := Save.quest_ready()
	var qb := _row(v, ("퀘스트 젤리 받기" if Save.gem_off() else "퀘스트 보석 받기") if qr else "퀘스트 하기", "받을 것 있음" if qr else ("젤리 보상" if Save.gem_off() else "보석 → 젤리"), qr, 5)
	qb.pressed.connect(func(): menus.open_quests())

	if body:
		return
	v.add_child(menus._wrap(_island_line(), 20, MOL.TEXT_SUB))
	var bk: Button = menus._jbtn("돌아가기", "cream", 24)
	bk.pressed.connect(func():
		if back.is_valid():
			back.call()
		else:
			menus.close_sheet())
	v.add_child(bk)


static func _island_line() -> String:
	if Save.farm_rate() > 0:
		return "섬은 %s씩 모아요 (최대 %d시간)" % [Save.farm_rate_label(GC.big_text(Save.farm_rate()), "젤리 "), int(Save.farm_cap_h())]
	return "몰랑이를 데려오면 섬이 젤리를 모아요"


## icon: store_art.gd BOXES 번호 (새 창에서만 씀)
static func _row(v: VBoxContainer, text: String, value: String, on: bool, icon := 11) -> Button:
	var b: Button
	if not v2():
		b = MOL.row_btn(text, value, on, 76)
		v.add_child(b)
		return b
	b = Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.accessibility_name = "%s %s" % [text, value]
	Store.skin(b, on)
	b.get_child(0).material.set_shader_parameter("radius", 30.0)
	b.custom_minimum_size.y = ROW_H
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_child(b)
	var pic := Store.picture(icon, 0, 0)
	b.add_child(pic)
	pic.position = Vector2(20, 14)
	pic.size = Vector2(84, 72)
	for p in [[text, 12, 44, 30, A.INK if on else Color.WHITE], [value, 52, 34, 23, Color("#0b4a4c") if on else Color("#d8ccff")]]:
		var l := A.label(b, p[0], 124, p[1], 430, p[2], p[3], p[4])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return b
