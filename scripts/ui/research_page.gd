extends RefCounted
## 도감 페이지 「연구」 탭 — 젤리로 사는 영구 강화 (로드맵 F5, 스위치 data/features.json `research`) [사용자 결정 2026-12-16]
## 수치·살 수 있는지·사기는 모두 scripts/save.gd 「연구」 절, 여기는 그리기만. 줄은 data/economy.json research.list 순서대로.
## 각성한 몰랑이가 unlock_awake 마리가 되기 전엔 잠긴 화면(몇 마리 남았는지 + 도감으로).

const DArt := preload("res://scripts/ui/dex_art.gd")
const Store := preload("res://scripts/ui/store_art.gd")


const WAIT_MS := 900      # 한 단계를 산 뒤 다음 구매까지 쉬는 시간
static var _wait := 0


## 효과 글 (지금 단계)
static func effect(id: String, lv: int) -> String:
	match id:
		"cap": return "섬이 %d시간치까지 모아요" % int(Save.FARM_CAP_H + Save.research_val(id, lv))
		"item": return "아이템 +1 확률 %d%%" % int(Save.research_val(id, lv))
	return ""


static func about(id: String) -> String:
	match id:
		"cap": return "오래 비워도 섬 젤리가 덜 넘쳐요"
		"item": return "무한 모드 새 판을 아이템과 함께 시작해요"
	return ""


static func build(menus: Node, v: VBoxContainer) -> void:
	var head := DArt.button("영구 강화 · 섬과 무한 모드에만", false, 65, 29)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(head)
	if not Save.research_open():
		_locked(menus, v)
		return
	for r in Save.research_list():
		v.add_child(_card(menus, r))


static func _locked(menus: Node, v: VBoxContainer) -> void:
	var need := Save.research_need_awake()
	v.add_child(_gap(40))
	v.add_child(DArt.pic("t:3", 0, 220))
	v.add_child(DArt.caption(Save.research_block("cap"), 34))
	v.add_child(DArt.caption("지금 %d / %d" % [mini(Save.mol_awake_count(), need), need], 30, Mol.AMBER))
	v.add_child(_gap(20))
	var go := DArt.button("몰랑이 보러 가기", true, 88, 35)
	go.pressed.connect(func(): menus.open_dex("num"))
	v.add_child(go)


static func _gap(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	return c


static func _card(menus: Node, r: Dictionary) -> Control:
	var id := str(r["id"])
	var lv := Save.research_lv(id)
	var top := int(r["max"])
	var card := Store.panel(292)
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", 8)
	card.add_child(b)
	b.add_child(DArt.caption("%s   %d / %d" % [r["n"], lv, top], 34))
	b.add_child(DArt.caption(about(id), 22, Mol.TEXT_SUB))
	b.add_child(_steps(lv, top))
	b.add_child(DArt.caption(effect(id, lv) if lv >= top or lv > 0 or id == "cap" else "아직 안 올렸어요", 26, Mol.AMBER))
	if lv >= top:
		b.add_child(DArt.caption("다 올렸어요!", 28, Mol.MINT))
		return card
	b.add_child(DArt.caption("다음 · " + effect(id, lv + 1), 24, Mol.MINT))
	var cost := Save.research_cost(id)
	var main: Node = menus.main
	var only := Save.research_by_lv()
	var buy := DArt.button(("올리기" if Save.research_block(id) == "" else "몰랑이 레벨 합  %d / %d" % [Save.mol_lv_sum(), Save.research_need(id)]) if only else "올리기 · 젤리 " + main._comma(cost), true, 80, 30)
	buy.set_meta("research", id)
	if Save.research_block(id) != "":
		buy.modulate.a = 0.7      # 젤리가 모자라도 눌러서 「어디서 버나요」 창을 볼 수 있어요
	buy.pressed.connect(func():
		# 그 사이 값이 바뀌었으면(두 번 들어온 터치) 사지 않고 화면만 새로
		if Save.research_lv(id) != lv:
			return
		# 사면 화면이 새로 그려져 같은 자리에 다음 단계 「올리기」가 바로 놓여요 → 빠르게 여러 번 누르면 확인 없이 연달아 사졌어요 (12-20 야간 QA)
		if Time.get_ticks_msec() < _wait:
			return
		if Save.research_buy(id):
			_wait = Time.get_ticks_msec() + WAIT_MS
			Save.buzz(40)
			main.sfx_tone("ui_reward", 660, 1320, 0.12, 0.12)
			main.refresh_ui()
			main._toast("%s %d단계! %s" % [r["n"], lv + 1, effect(id, lv + 1)])
			menus.open_dex("res")
			return
		Snd.sfx("ui_error")
		if main.JellyShort.on() and not only:
			main.JellyShort.open(main, cost, "%s %d단계" % [r["n"], lv + 1], func(): menus.open_dex("res"))
		else:
			main._toast(Save.research_block(id)))
	b.add_child(buy)
	if Save.research_block(id) == "":
		preload("res://scripts/ui/act_mark.gd").dot(buy)      # 지금 올릴 수 있어요
	return card


## 단계 칸: 올린 만큼 민트
static func _steps(lv: int, top: int) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in top:
		var p := Panel.new()
		p.custom_minimum_size = Vector2(minf(60, 480.0 / top - 6), 16)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_theme_stylebox_override("panel", Mol.sb(Color("#10c9ac") if i < lv else Color("#c7d5e4"), Color("#ecf2fa"), 8, Vector2.ZERO, 2))
		row.add_child(p)
	return row
