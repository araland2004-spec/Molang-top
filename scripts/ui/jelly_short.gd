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


static func on() -> bool:
	return Save.feat("jelly_where", true)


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
	var v: VBoxContainer = menus._sheet("젤리가 모자라요", 636)
	if back.is_valid():      # 제목 줄 X 도 「돌아가기」처럼 원래 창(상점·도감)으로 — 예전엔 창을 다 닫고 홈으로 빠졌어요
		for x in v.get_child(0).get_children():
			if x is BaseButton and x.pressed.is_connected(menus.close_sheet):
				x.pressed.disconnect(menus.close_sheet)
				x.pressed.connect(back)
	v.add_child(menus._wrap("%s · 젤리 %s\n젤리 %s 더 모으면 돼요" % [what, GC.big_text(need), GC.big_text(need - have)], 24, MOL.TEXT))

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
		var b := _row(v, "섬에 쌓인 젤리 받기", "+" + GC.big_text(pend), true)
		b.pressed.connect(func():
			var n := Save.farm_collect()
			if n > 0:
				main._toast("몰랑이들이 젤리 %s개를 벌어 왔어요!" % GC.big_text(n))
			again.call())
	if Save.feat("shop_free", true) and Save.free_gift_ready():
		var b := _row(v, "오늘의 무료 선물", "+" + GC.big_text(Save.free_gift_jelly()), true)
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
	var en := _row(v, "무한 모드 한 판", en_val, false)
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
		var st := _row(v, "스테이지 %d단계" % (cur + 1), st_val, false)
		st.pressed.connect(func():
			menus.close_sheet()
			main.open_stage_popup(cur, ""))
	var qr := Save.quest_ready()
	var qb := _row(v, ("퀘스트 젤리 받기" if Save.gem_off() else "퀘스트 보석 받기") if qr else "퀘스트 하기", "받을 것 있음" if qr else ("젤리 보상" if Save.gem_off() else "보석 → 젤리"), qr)
	qb.pressed.connect(func(): menus.open_quests())

	if Save.farm_rate() > 0:
		v.add_child(menus._wrap("섬은 %s 씩 모아요 (최대 %d시간)" % [Save.farm_rate_label(GC.big_text(Save.farm_rate()), "젤리 "), int(Save.farm_cap_h())], 20, MOL.TEXT_SUB))
	else:
		v.add_child(menus._wrap("몰랑이를 데려오면 섬이 젤리를 모아요", 20, MOL.TEXT_SUB))

	var bk: Button = menus._jbtn("돌아가기", "cream", 24)
	bk.pressed.connect(func():
		if back.is_valid():
			back.call()
		else:
			menus.close_sheet())
	v.add_child(bk)


static func _row(v: VBoxContainer, text: String, value: String, on: bool) -> Button:
	var b := MOL.row_btn(text, value, on, 76)
	v.add_child(b)
	return b
