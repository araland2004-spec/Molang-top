extends RefCounted
## 오프라인 보상 창 (로드맵 F2-2, 스위치 data/features.json `offline_popup`)
## 앱을 다시 열어 홈에 오면 「자리 비운 N시간 동안 젤리 +M」을 한 번 보여 주고, 받기 / 보석으로 2배 받기.
## 젤리는 지금 섬 농장(Save.farm_pending)과 같은 돈이라, 받으면 「젤리 모으기」 막대도 비워져요.
## 수치: data/economy.json `offline` (min_away_min · x2_gem_base · x2_gem_per · x2_gem_max · x2_per_day)
## 저장: Save.d["off_x2"] (2배 받기 쓴 날·횟수, 없으면 안 쓴 것 — 예전 저장 그대로 돼요)
## [자동 결정 2026-12-07 05시] 앱을 켠 뒤 처음 홈에 왔을 때만(판 하고 돌아올 땐 안 뜸), 30분 넘게 비웠을 때만.
## 쓰는 법(main.gd _greet): if OfflinePopup.try_show(self, menus): return

const A=preload("res://scripts/ui/social_art.gd")
const MOL := preload("res://scripts/ui/mol.gd")
const GC := preload("res://scripts/game_core.gd")
const GrowChip := preload("res://scripts/ui/grow_chip.gd")

static var shown := false      # 앱을 켠 동안 한 번만 (main 씬은 판에서 돌아올 때마다 새로 만들어져요)


## 비운 시간(초) — 섬 농장 시계(farm_t) 기준
static func away_sec() -> float:
	var now := Time.get_unix_time_from_system()
	return maxf(now - float(Save.d.get("farm_t", now)), 0.0)


## 2배 받기 보석 값 = base + 젤리/per (최대 max)
static func x2_cost(n: int) -> int:
	var per := maxi(Save.econ_i("offline", "x2_gem_per", 100), 1)
	return mini(Save.econ_i("offline", "x2_gem_base", 10) + n / per, Save.econ_i("offline", "x2_gem_max", 40))


## 오늘 2배 받기를 다 썼나 (Save.d["off_x2"] = {"day": "YYYY-MM-DD", "n": 횟수}, 없으면 안 씀)
static func x2_used_today() -> bool:
	var u = Save.d.get("off_x2", {})
	if not (u is Dictionary) or str(u.get("day", "")) != Time.get_date_string_from_system():
		return false
	return int(u.get("n", 0)) >= maxi(Save.econ_i("offline", "x2_per_day", 1), 1)


static func should_show() -> bool:
	if shown or not Save.feat("offline_popup", true):
		return false
	if str(Save.d.get("onb", "")) != "done" or not Save.d.has("farm_t"):
		return false
	if Save.farm_rate() <= 0 or Save.farm_pending() <= 0:
		return false
	return away_sec() >= Save.econ_i("offline", "min_away_min", 30) * 60.0


static func _hm(sec: float) -> String:
	var m := int(sec / 60.0)
	if m < 60:
		return "%d분" % maxi(m, 1)
	var h := m / 60
	m = m % 60
	return ("%d시간" % h) if m == 0 else ("%d시간 %d분" % [h, m])


static func try_show(main: Node, menus: Node) -> bool:
	if not should_show():
		shown = true
		return false
	shown = true
	var n: int = Save.farm_pending()
	var cap_h: float = Save.farm_cap_h()
	var away := away_sec()
	var full := away >= cap_h * 3600.0
	if Save.feat("offline_v2",true):
		var c:=A.popup(menus)
		A.label(c,"다녀왔어요!",46,39,548,94,56)
		A.spark(c,126,86,17)
		A.spark(c,514,86,17)
		var pals := Save.pal_keys()
		if pals.is_empty():
			A.pic(c,A.tex(0),109,143,422,224)
			A.label(c,"z Z",418,133,98,55,37).rotation=-.25
		else:
			for i in pals.size():
				var px := 320 - pals.size()*92 + i*184
				A.pic(c,GrowChip.DArt.texture(Save.Story.key_of(pals[i])),px,136,184,172)
				A.label(c,GrowChip.who(pals[i]),px,308,184,51,24)
		var clock:=A.panel(c,113,380,414,70,35)
		A.pic(clock,A.tex(5),78,-4,78,78)
		A.label(clock,_hm(minf(away,99*3600.0)),156,0,221,70,34)
		var row:=A.panel(c,42,470,556,107,40)
		A.pic(row,A.S.icon(11),76,8,115,91)
		A.label(row,"젤리",199,0,128,107,47)
		A.label(row,"+"+GC.big_text(n),323,0,186,107,59,A.MINT)
		var note:="최대 %d시간까지 모았어요"%int(cap_h) if full else ""
		if GrowChip.on():      # 비운 동안 다 자란 아이도 같이 알려요 (받기를 누르면 홈에 「쑥 자란 친구」 줄)
			var grown:int=GrowChip.ready_list().size()
			if grown>0: note="비운 동안 친구 %d마리가 쑥 자랐어요!"%grown
		if note!="": A.label(c,note,20,576,600,39,23,A.GOLD)
		A.button(c,"받기",52,618,536,98,func():
			if menus.sheet and menus.sheet.is_ancestor_of(c):
				menus.close_sheet()
				_give(main,1),true,47)
		var fee:=x2_cost(n)
		var message:="보석 %d개로 2배 받기"%fee
		if x2_used_today(): message="오늘 2배 받기 완료"
		elif Save.gem()<fee: message="2배 받기 · 보석 %d개 필요"%fee
		if Save.gem_off() and not x2_used_today(): message="2배 받기 · 광고 제거 혜택" if Save.monet.has_no_ads() else "광고 보고 2배 받기"
		var twice:=A.button(c,message,52,733,536,91,func():
			if not menus.sheet or not menus.sheet.is_ancestor_of(c) or Save.farm_pending()<=0: return
			_double(main,menus,fee),false,34,null if Save.gem_off() else main.gem_icon())
		twice.disabled=x2_used_today() or (Save.gem()<fee and not Save.gem_off())
		if twice.disabled: twice.modulate.a=.68
		return true
	var v: VBoxContainer = menus._sheet("다녀왔어요!", 636)
	_body_v1(v,menus,n,away,full,cap_h)
	var get_b: Button = menus._jbtn("받기", "gold", 30)
	get_b.custom_minimum_size.y = 96
	get_b.pressed.connect(func():
		menus.close_sheet()
		_give(main, 1))
	v.add_child(get_b)

	var cost := x2_cost(n)
	var x2: Button = menus._jbtn("보석 %d개로 2배 받기" % cost, "mint", 24)
	x2.custom_minimum_size.y = 84
	x2.icon = main.gem_icon() if main.has_method("gem_icon") else null
	x2.expand_icon = false
	x2.add_theme_color_override("font_disabled_color", MOL.MINT_TEXT)     # 흐린 상태 글씨도 읽히게
	if x2_used_today():
		x2.disabled = true
		x2.text = "2배 받기는 하루 %d번 · 내일 또 돼요" % maxi(Save.econ_i("offline", "x2_per_day", 1), 1)
		x2.modulate.a = 0.8
	elif Save.gem_off():
		x2.icon = null
		x2.text = "2배 받기 · 광고 제거 혜택" if Save.monet.has_no_ads() else "광고 보고 2배 받기"
	elif Save.gem() < cost:
		x2.disabled = true
		x2.text = "2배 받기 · 보석 %d개 필요 (지금 %d)" % [cost, Save.gem()]
		x2.modulate.a = 0.8
	x2.pressed.connect(_double.bind(main,menus,cost))
	v.add_child(x2)
	return true


static func _double(main:Node,menus:Node,cost:int):
	if Save.gem_off():      # 보석 대신 보상형 광고 (광고 제거를 샀으면 바로)
		if x2_used_today() or Save.farm_pending()<=0: return
		Save.monet.rewarded(func(ok:bool):
			if not ok: main.toast_top("광고를 불러오지 못했어요")
			elif not x2_used_today() and Save.farm_pending()>0: _pay_double(main,menus,0))
		return
	if Save.gem()<cost or x2_used_today() or Save.farm_pending()<=0: return
	_pay_double(main,menus,cost)


static func _pay_double(main:Node,menus:Node,cost:int):
	var today:=Time.get_date_string_from_system()
	Save.d["gem"]=Save.gem()-cost
	var u:Dictionary=Save.d.get("off_x2",{})
	Save.d["off_x2"]={"day":today,"n":(int(u.get("n",0)) if str(u.get("day",""))==today else 0)+1}
	menus.close_sheet()
	_give(main,2)


## 예전 본문 (스위치 offline_v2 끔): 글 두 줄 + 큰 숫자 + 안내 한 줄
static func _body_v1(v: VBoxContainer, menus: Node, n: int, away: float, full: bool, cap_h: float) -> void:
	var tx: Label = menus._wrap("자리 비운 %s 동안\n몰랑이들이 섬에서 젤리를 모았어요" % _hm(minf(away, 99 * 3600.0)), 24, MOL.TEXT)
	v.add_child(tx)

	# 큰 숫자: 젤리 아이콘 + +M
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 12)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(hb)
	var ic := TextureRect.new()
	ic.texture = MOL.art("cur_jelly", 72)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(72, 72)
	hb.add_child(ic)
	var big := MOL.lbl("+%s" % GC.big_text(n), 54, MOL.JELLY, "num")
	hb.add_child(big)
	(func(): if is_instance_valid(ic): MOL.bob(ic, 4.0, 1.4)).call_deferred()

	var cap_txt := ("가득 찼어요 · 섬은 %d시간까지만 모아요" % int(cap_h)) if full else ("%s · 섬은 %d시간까지 모아요" % [Save.farm_rate_label(GC.big_text(Save.farm_rate())), int(cap_h)])
	v.add_child(menus._wrap(cap_txt, 20, MOL.TEXT_SUB))


## 섬 젤리를 받아요(mul = 1 또는 2). 막대가 있으면 막대의 날아가는 연출을 같이 써요
static func _give(main: Node, mul: int) -> void:
	var n: int = Save.farm_collect()
	if n <= 0:
		return
	if mul > 1:
		Save.add_jelly(n * (mul - 1))
	var total := n * mul
	var fb = main.get("farm_bar")
	if is_instance_valid(fb) and fb.has_method("give_fx"):
		fb.give_fx(total)
	else:
		if main.has_method("sfx_tone"):
			main.sfx_tone("ui_reward", 660, 1320, 0.12, 0.12)
		if main.has_method("_toast"):
			main._toast("몰랑이들이 젤리 %s개를 벌어 왔어요!" % GC.big_text(total))
	if main.has_method("refresh_ui"):
		main.refresh_ui()
