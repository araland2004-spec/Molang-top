extends RefCounted
## 오프라인 보상 창 (로드맵 F2-2, 스위치 data/features.json `offline_popup`)
## 앱을 다시 열어 홈에 오면 「자리 비운 N시간 동안 젤리 +M」을 한 번 보여 주고, 받기 / 보석으로 2배 받기.
## 젤리는 지금 섬 농장(Save.farm_pending)과 같은 돈이라, 받으면 「젤리 모으기」 막대도 비워져요.
## 수치: data/economy.json `offline` (min_away_min · x2_gem_base · x2_gem_per · x2_gem_max · x2_per_day)
## 저장: Save.d["off_x2"] (2배 받기 쓴 날·횟수, 없으면 안 쓴 것 — 예전 저장 그대로 돼요)
## [자동 결정 2026-12-07 05시] 앱을 켠 뒤 처음 홈에 왔을 때만(판 하고 돌아올 땐 안 뜸), 30분 넘게 비웠을 때만.
## 쓰는 법(main.gd _greet): if OfflinePopup.try_show(self, menus): return

const MOL := preload("res://scripts/ui/mol.gd")
const GC := preload("res://scripts/game_core.gd")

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
	var cap_h: float = Save.FARM_CAP_H
	var away := away_sec()
	var full := away >= cap_h * 3600.0
	var v: VBoxContainer = menus._sheet("다녀왔어요!", 636)

	if Save.feat("offline_v2", true):
		_body_v2(v, menus, n, away, full, cap_h)
	else:
		_body_v1(v, menus, n, away, full, cap_h)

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
	var v2 := Save.feat("offline_v2", true)
	if v2:
		MOL.skin(x2, "violet", Vector2(24, 12))      # 피그마 09 「05」: 받기(민트)와 구분되는 보라 버튼
		x2.add_theme_font_override("font", MOL.font("b"))
	var today := Time.get_date_string_from_system()
	if x2_used_today():
		x2.disabled = true
		x2.text = "2배 받기는 하루 %d번 · 내일 또 돼요" % maxi(Save.econ_i("offline", "x2_per_day", 1), 1)
		x2.modulate.a = 0.8
	elif Save.gem() < cost:
		x2.disabled = true
		x2.text = "2배 받기 · 보석 %d개 필요 (지금 %d)" % [cost, Save.gem()]
		x2.modulate.a = 0.8
	elif v2:
		_x2_label(x2, cost)
	x2.pressed.connect(func():
		if Save.gem() < cost or x2_used_today():
			return
		Save.d["gem"] = Save.gem() - cost
		var u: Dictionary = Save.d.get("off_x2", {})
		Save.d["off_x2"] = {"day": today, "n": (int(u.get("n", 0)) if str(u.get("day", "")) == today else 0) + 1}
		menus.close_sheet()
		_give(main, 2))
	v.add_child(x2)
	return true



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

	var cap_txt := ("가득 찼어요 · 섬은 %d시간까지만 모아요" % int(cap_h)) if full else ("시간당 %s · 섬은 %d시간까지 모아요" % [GC.big_text(Save.farm_rate()), int(cap_h)])
	v.add_child(menus._wrap(cap_txt, 20, MOL.TEXT_SUB))


## 피그마 09 「05 · 다녀왔어요!」(145:131) 본문 [자동 결정 2026-12-10 05시, 스위치 offline_v2]
## 모래시계 알약(비운 시간) → 어두운 유리 줄 「젤리 +M」 → 작은 안내 한 줄. 그림(잠자는 몰랑이)은 _sheet 의 hero 그대로.
static func _body_v2(v: VBoxContainer, menus: Node, n: int, away: float, full: bool, cap_h: float) -> void:
	# ① 비운 시간 알약 (피그마의 알람시계 대신 저장소 모래시계 그림)
	var tp := PanelContainer.new()
	tp.add_theme_stylebox_override("panel", MOL.glass("toolbar", Vector2(34, 6)))
	tp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tp.custom_minimum_size = Vector2(300, 0)
	tp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(tp)
	var th := HBoxContainer.new()
	th.alignment = BoxContainer.ALIGNMENT_CENTER
	th.add_theme_constant_override("separation", 12)
	th.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tp.add_child(th)
	var hg := TextureRect.new()
	hg.texture = load("res://assets/ui/jelly26/hourglass.png")
	hg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hg.custom_minimum_size = Vector2(40, 46)
	hg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	th.add_child(hg)
	th.add_child(MOL.lbl(_hm(minf(away, 99 * 3600.0)) + " 동안", 28, MOL.CREAM, "b"))

	# ② 젤리 줄: 젤리 그림 + 「젤리」 + 민트 큰 숫자
	var jp := PanelContainer.new()
	jp.add_theme_stylebox_override("panel", MOL.glass("toolbar", Vector2(36, 14)))
	jp.custom_minimum_size = Vector2(minf(516.0, v.get_viewport_rect().size.x - 120), 0)
	jp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	jp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(jp)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 16)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	jp.add_child(hb)
	var ic := TextureRect.new()
	ic.texture = MOL.art("cur_jelly", 72)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(68, 68)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(ic)
	hb.add_child(MOL.lbl("젤리", 36, MOL.CREAM, "b"))
	hb.add_child(MOL.lbl("+%s" % GC.big_text(n), 52, MOL.MINT, "num"))
	(func(): if is_instance_valid(ic): MOL.bob(ic, 4.0, 1.4)).call_deferred()

	# ③ 안내 한 줄 (몰랑이들이 모은 것 · 상한)
	var cap_txt := ("가득 찼어요 · 섬은 %d시간까지만 모아요" % int(cap_h)) if full else ("몰랑이들이 모았어요 · 시간당 %s · 최대 %d시간" % [GC.big_text(Save.farm_rate()), int(cap_h)])
	v.add_child(menus._wrap(cap_txt, 20, MOL.TEXT_SUB))


## 2배 버튼 글: 「보석 N개로 [2배] 받기」 — 「2배」만 노란색으로 (버튼 글 대신 가운데 줄)
static func _x2_label(x2: Button, cost: int) -> void:
	var ico: Texture2D = x2.icon
	x2.text = ""
	x2.icon = null
	x2.tooltip_text = "보석 %d개로 2배 받기" % cost
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 6)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	x2.add_child(hb)
	if ico:
		var gi := TextureRect.new()
		gi.texture = ico
		gi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		gi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		gi.custom_minimum_size = Vector2(44, 44)
		gi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(gi)
		hb.add_child(Control.new())      # 그림과 글 사이 틈
	for part in [["보석 %d개로" % cost, Color.WHITE, 26], ["2배", MOL.STAR, 32], ["받기", Color.WHITE, 26]]:
		var l := MOL.lbl(part[0], part[2], part[1], "b")
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(l)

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
