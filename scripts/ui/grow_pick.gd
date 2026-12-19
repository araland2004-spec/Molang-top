extends RefCounted
## 「누구를 키울까」 — 지금 젤리로 올리기 가장 좋은 친구 하나를 골라 바로 그 카드로 (스위치 data/features.json `grow_pick`) [자동 결정 2026-12-19 03시]
## 판 → 젤리 → 키우기 고리가 화면에서 이어지게: ① 판 결과 카드 보상 아래 한 줄 ② 도감 「숫자」 탭 아래 버튼.
## 고르는 법: 살 수 있는 친구 중 (드는 젤리 ÷ 늘어나는 하루 젤리)가 가장 작은 아이 = 젤리를 가장 빨리 돌려주는 아이.
## 살 수 있는 친구가 없으면 값이 가장 싼 아이와 모자란 젤리를 보여 줘요. 값·능력·저장은 안 바뀌어요.
## 결과 카드 줄은 「섬 살리기」도 같이 봐요(스위치 `grow_pick_isle`): 다음 단계를 지금 채울 수 있고 그 값이 친구 값의 economy.json growth.pick_rv 배 안이면 섬부터. 도감 버튼은 친구만 [자동 결정 2026-12-19 04시]

const DArt := preload("res://scripts/ui/dex_art.gd")
const Core := preload("res://scripts/game_core.gd")
const UI := preload("res://scripts/ui/jelly.gd")
const ReviveCard := preload("res://scripts/ui/revive_card.gd")
const StarHi := preload("res://scripts/ui/star_hi.gd")
const ISLE := "@isle"      # pick_all 의 "k": 친구가 아니라 섬 살리기


static func on() -> bool:
	return Save.econ2() and Save.feat("grow_pick", false) and preload("res://scripts/ui/mol_card.gd").friend_on()


## {"k": 숫자 단계(int) | 상자 친구 id(String), "lv", "cost", "ok", "more": 모자란 젤리} · 키울 친구가 없으면 {}
static func pick() -> Dictionary:
	var have := int(Save.d["jelly"])
	var best := {}
	var best_v := INF
	var pals := Save.pal_keys()
	var near := {}
	for k in _friends():
		var lv: int = Save.friend_lv(k)
		if lv <= 0 or lv >= Save.MOL_LV_MAX:
			continue
		var cost: int = Save.friend_cost(k, lv)
		var r := {"k": k, "lv": lv, "cost": cost, "ok": have >= cost, "more": maxi(0, cost - have)}
		if have >= cost:
			var v := cost / maxf(0.01, Save.friend_day(k, lv + 1) - Save.friend_day(k, lv))
			# 비슷한 효율이면 단짝의 다음 성장에 우선순위를 준다.
			if pals.has(k): v /= 1.15
			if v < best_v:
				best_v = v
				best = r
		elif near.is_empty() or cost < int(near["cost"]):
			near = r
	return best if not best.is_empty() else near


## 결과 카드용: 친구 + 섬 살리기. 섬이면 {"k": ISLE, "step": 채울 단계, "item": 열리는 아이템("" = 없음), "ok", "more"}
static func savings() -> Dictionary:
	var id := str(Save.d.get("isle_goal",""))
	if id.is_empty() or Save.isle_bought(id) or not Save.Isles.friend_ready(Save,id): return {}
	var cost := Save.isle_cost()
	var left := maxi(0,cost-int(Save.d["jelly"]))
	return {"k":"@goal:"+id,"goal":Save.Isles.name_of(id),"cost":cost,"more":left,"ok":left==0}

static func pick_all() -> Dictionary:
	var goal := savings()
	if not goal.is_empty(): return goal
	var f := pick()
	var rv = Save.Revive
	if not Save.feat("grow_pick_isle", false) or not rv.on() or rv.done() or Save.mol_awake_count() == 0:      # 첫 친구도 아직이면 친구가 먼저
		return f if not f.is_empty() else StarHi.pick()      # 다 키웠으면 단짝의 다음 인사 (12-20 03시)
	var need: int = rv.cost() - rv.poured()
	var have := int(Save.d["jelly"])
	var r := {"k": ISLE, "step": rv.step() + 1, "item": str(rv.steps()[rv.step()].get("item", "")), "cost": need, "ok": have >= need, "more": maxi(0, need - have)}
	if f.is_empty():      # 친구를 다 키웠으면 섬
		return r
	if f["ok"]:
		return r if r["ok"] and need <= int(f["cost"]) * float(Save._gv("pick_rv")) else f
	return r if need < int(f["cost"]) else f      # 둘 다 모자라면 더 조금 남은 쪽


static func _isle_text(p: Dictionary) -> String:
	return "섬 %d단계 %s" % [int(p["step"]), ("· %s 열기" % ReviveCard.Games[p["item"]]) if ReviveCard.Games.has(p["item"]) else "살리기"]


static func _friends() -> Array:
	var a: Array = range(Save.DEX_FROM, Save.DEX_TO + 1)
	if Save.box_on() or Save.boxmol_count() > 0:
		for m in Save.BOX_MOLS:
			a.append(str(m["id"]))
	return a


static func who(k) -> String:
	return "b:" + k if k is String else "t:%d" % k


static func name_of(k) -> String:
	return str(Save.box_mol(k)["n"]) if k is String else Save.mol_label(k)


## 그 친구의 레벨 업 카드
static func open(main: Node, k) -> void:
	if k is String and k.begins_with("@goal:"):
		var goal := savings()
		if goal.get("k","")==k:
			preload("res://scripts/ui/isle_nav.gd").ask_open(main,Save.Isles.info(k.substr(6)))
		return
	if k is String and k.begins_with("@star:"):
		var s := StarHi.pick()
		main.menus.open_dex("pals")
		if s.get("k", "") == k: StarHi.confirm(main.menus, s["who"])
		return
	if k is String and k == ISLE:
		main.open_revive()
		return
	if Save.friend_lv(k) <= 0:
		return
	if k is String:
		main.menus.MolCard.open_box(main, k)
	else:
		main.menus.MolCard.open(main, k)


static func _btn(p: Dictionary, txt: String, h: int, sz: int) -> Button:
	var b := DArt.button(txt, false, h, sz)
	b.name = "GrowPick"
	if p.has("star"):
		b.icon = DArt.texture(who(p["who"]))
	elif p.has("goal"):
		b.icon = preload("res://scripts/ui/mol.gd").art("cur_jelly",40)
	elif p.has("step"):
		b.icon = load(UI.ROOT + str(p["item"]) + ".png") if ReviveCard.Games.has(p["item"]) else preload("res://scripts/ui/mol.gd").art("cur_jelly", 40)
	else:
		b.icon = DArt.texture(who(p["k"]))
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("icon_max_width", h - 22)
	b.add_theme_constant_override("h_separation", 10)
	b.set_meta("pick", p["k"])
	b.accessibility_name = txt
	return b


## 도감 「숫자」 탭 맨 아래 버튼 (없으면 null)
static func dex_button(main: Node) -> Button:
	var p := savings() if on() else {}
	if not p.is_empty():
		var goal_btn := _btn(p,goal_text(p),88,26)
		goal_btn.pressed.connect(func(): open(main,p["k"]))
		return goal_btn
	p = pick() if on() else {}
	if p.is_empty() and on():
		p = StarHi.pick()
		if not p.is_empty():
			var star_btn := _btn(p, star_text(p), 88, 26)
			star_btn.pressed.connect(func(): open(main, p["k"]))
			return star_btn
	if p.is_empty():
		return null
	var b: Button
	if p["ok"]:
		b = _btn(p, "키우기 추천 · %s Lv.%d" % [name_of(p["k"]), int(p["lv"]) + 1], 88, 28)
	else:
		b = _btn(p, "젤리 %s개만 더 · %s Lv.%d" % [Core.big_text(p["more"]), name_of(p["k"]), int(p["lv"]) + 1], 88, 26)
	b.pressed.connect(func(): open(main, p["k"]))
	return b


## 판 결과 카드: 보상 줄 바로 아래. 젤리가 되면 누르는 버튼(홈으로 가서 그 친구 카드), 모자라면 누르지 않는 안내
## hide = 이 판에서 새 친구 바가 찼을 때 — 그땐 「친구 데려오기」가 먼저예요
static func goal_text(p:Dictionary) -> String:
	return ("%s 열기  ›" % p["goal"]) if p["ok"] else ("%s까지 젤리 %s개" % [p["goal"],Core.big_text(p["more"])])

static func star_text(p: Dictionary) -> String:
	return "%s에게 %s  ›" % ["단짝" if Save.pal_keys().has(p["who"]) else name_of(p["who"]), p["star"]] if p["ok"] else "%s까지 젤리 %s개" % [p["star"], Core.big_text(p["more"])]

static func result_row(gs, hide: bool) -> void:
	var cv: Node = gs.card_chips.get_parent()
	var old := cv.get_node_or_null("GrowPick")
	if old:
		cv.remove_child(old)
		old.queue_free()
	var p := pick_all() if on() and not hide else {}
	if p.is_empty():
		return
	var isle := p.has("step")
	var b: Button
	if p["ok"]:
		b = _btn(p, star_text(p) if p.has("star") else goal_text(p) if p.has("goal") else (_isle_text(p) + "  ›") if isle else "%s Lv.%d 키우기  ›" % [name_of(p["k"]), int(p["lv"]) + 1], 88, 27)
		b.pressed.connect(func():
			if gs.input_guard > 0 or b.disabled:      # 「최고 기록!」 창의 「확인」을 두 번 눌러 여기까지 눌리지 않게
				return
			b.disabled = true
			Save.next_card = p["k"]
			gs.go_home())
	else:
		b = _btn(p, star_text(p) if p.has("star") else goal_text(p) if p.has("goal") else "젤리 %s개 더 모으면 %s" % [Core.big_text(p["more"]), _isle_text(p) if isle else "%s Lv.%d" % [name_of(p["k"]), int(p["lv"]) + 1]], 72, 24)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(b)
	cv.move_child(b, gs.card_chips.get_index() + 1)
