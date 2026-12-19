extends RefCounted
## 숫자 몰랑이 카드 — 도감 상세 + 레벨 업 축하를 팝업 하나로 (스위치 data/features.json `lvup_one`) [사용자 요청 2026-12-16]
## 모양은 예전 축하 카드(lvup_card.gd)를 기준으로, 정보와 만든 횟수 막대는 예전 도감 상세(home_menus.open_dex_detail)에서.
## 레벨 업해도 창이 바뀌지 않고 그 자리에서 숫자·막대가 바뀌며, 몰랑이 뒤로 노란 빛살과 색종이가 나왔다 사라져요.
## 버튼: 한 번 누르면 1업 · 꾹 누르면(HOLD_AFTER 초 뒤부터) 젤리나 만든 횟수가 모자랄 때까지 계속. 분화 레벨(새 섬이 열림)에선 멈추고 홈으로.
## 상자 친구도 같은 팝업(bid = 상자 몰랑이 id) + 양옆 화살표로 이웃 친구 + 다음 2배 레벨 안내 (스위치 `friend_card`) [자동 결정 2026-12-18 03시]

const A := preload("res://scripts/ui/social_art.gd")
const FX := preload("res://scripts/ui/lvup_card.gd")
const HOLD_AFTER := 0.45      # 이만큼 누르고 있으면 계속 올리기 시작 (초)
const HOLD_GAP := 0.32        # 계속 올릴 때 사이 (초)
const ITEM_N := {"x2": "×2 별", "shake": "흔들기", "hammer": "뿅망치", "undo": "되돌리기", "tilt": "기울이기"}
const FX_TIME := 1.5          # 마지막 레벨 업 뒤 빛살이 남는 시간


static func on() -> bool:
	return Save.feat("lvup_one", true)


## greet = 홈에 왔을 때 저절로 뜬 데려오기 카드: 데려온 뒤 버튼이 「다음 친구 데려오기」/「섬에서 만나기」로 (스위치 bring_go)
static func open(main: Node, t: int, back := Callable(), greet := false) -> void:
	var menus = main.menus
	if not back.is_valid(): back = func(): menus.open_dex("num")
	var c: Control = A.popup(menus, back, 985)
	var card := Card.new()
	card.main = main
	card.t = t
	card.greet = greet
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	A.place(c, card, 0, 0, 640, 985)


static func friend_on() -> bool:
	return on() and Save.econ2() and Save.feat("friend_card")


## 상자 친구 카드 (friend_on 일 때만)
static func open_box(main: Node, id: String, back:=Callable()) -> void:
	var menus = main.menus
	if not back.is_valid(): back=func(): menus.open_dex_back("box")
	var c: Control = A.popup(menus, back, 985)
	var card := Card.new()
	card.main = main
	card.bid = id
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	A.place(c, card, 0, 0, 640, 985)


class Card extends Control:
	var main: Node
	var t := 1
	var bid := ""                # 상자 친구면 그 id ("" = 숫자 몰랑이 t)
	var body: Control             # 레벨마다 다시 그리는 글·막대
	var rays: Control
	var confetti: Control
	var icon: TextureRect
	var btn: Button
	var btn_l: Control
	var head: Control
	var fx_t := 0.0               # 남은 축하 시간
	var held := -1.0              # 누르고 있던 시간 (-1 = 안 누름)
	var next_at := 0.0
	var repeated := false         # 이번에 누르는 동안 꾹 누르기로 올렸나 (뗄 때 한 번 더 안 올라가게)
	var opened := 0
	var awoke := false
	var greet := false            # 홈에서 저절로 뜬 카드
	var meter_v := -1.0

	func _ready() -> void:
		opened = Time.get_ticks_msec()
		var stage := Control.new()
		A.place(self, stage, 13, 122, 614, 350)
		stage.clip_contents = true
		stage.mouse_filter = MOUSE_FILTER_IGNORE
		var pod: Control = A.D.podium("t:%d" % t, 350)      # 평소: 은은한 보라 받침
		pod.get_child(0).hide()
		A.place(stage, pod, 0, 0, 614, 350)
		rays = FX.Rays.new()
		rays.modulate.a = 0.0
		A.place(stage, rays, 0, -8, 614, 366)
		icon = A.pic(stage, A.D.texture(_key()), 143, 22, 328, 292)
		icon.pivot_offset = Vector2(164, 270)
		confetti = Control.new()
		confetti.mouse_filter = MOUSE_FILTER_IGNORE
		A.place(stage, confetti, 0, 0, 614, 350)
		btn = A.button(self, "", 45, 818, 550, 100, Callable(), true, 40)
		btn.set_meta("mol_lvup", true)
		btn.button_down.connect(func():
			held = 0.0; next_at = HOLD_AFTER; repeated = false)
		btn.button_up.connect(func(): held = -1.0)
		btn.pressed.connect(func():
			if not repeated: _step(false))
		if friend_on() and not greet and _others().size() > 1:
			for dir in [-1, 1]:
				var b: Button = A.button(self, "", 22 if dir < 0 else 526, 246, 92, 92, _go.bind(dir), false)
				b.accessibility_name = "이전 친구" if dir < 0 else "다음 친구"
				b.name = "Prev" if dir < 0 else "Next"
				b.draw.connect(func():
					var pts := PackedVector2Array([Vector2(46 - dir * 9, 28), Vector2(46 + dir * 10, 46), Vector2(46 - dir * 9, 64)])
					b.draw_polyline(pts, Mol.Cool.SUB, 8, true)
					for q in pts: b.draw_circle(q, 4, Mol.Cool.SUB, true, -1, true))
		_paint()

	func friend_on() -> bool:      # 바깥 함수는 안쪽 클래스에서 바로 못 불러요
		return main.menus.MolCard.friend_on()

	func _key() -> String:
		return "b:" + bid if bid != "" else "t:%d" % t

	## 화살표로 넘겨 볼 친구들: 만나 본 숫자 또는 모은 상자 친구 (도감 순서)
	func _others() -> Array:
		if bid != "":
			return Save.BOX_MOLS.filter(func(m): return int(Save.boxmol().get(m["id"], 0)) > 0).map(func(m): return str(m["id"]))
		return range(Save.DEX_FROM, Save.DEX_TO + 1).filter(func(k): return int(Save.dex().get(str(k), {}).get("n", 0)) > 0)

	## 창은 그대로 두고 이웃 친구로
	func _go(dir: int) -> void:
		if held >= 0.0 or main.menus.sheet == null or not main.menus.sheet.is_ancestor_of(self):
			return      # 레벨 업 버튼을 누르고 있는 동안(두 손가락) · 닫히는 중
		var L := _others()
		var i := L.find(bid if bid != "" else t)
		if L.size() < 2 or i < 0:
			return
		Snd.sfx("ui_tab")
		if bid != "": bid = L[posmod(i + dir, L.size())]
		else: t = L[posmod(i + dir, L.size())]
		fx_t = 0.0
		rays.modulate.a = 0.0
		for x in confetti.get_children():
			x.queue_free()
		awoke = false
		meter_v = -1.0
		if icon.has_meta("tw"):
			(icon.get_meta("tw") as Tween).kill()
		icon.texture = A.D.texture(_key())
		icon.scale = Vector2(0.9, 0.9)
		var tw := icon.create_tween()
		icon.set_meta("tw", tw)
		tw.tween_property(icon, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_paint()

	func _process(d: float) -> void:
		if fx_t > 0.0:
			fx_t -= d
			rays.modulate.a = minf(1.0, rays.modulate.a + d * 7.0)
			if fx_t <= 0.0:
				_paint_head()
		elif rays.modulate.a > 0.0:
			rays.modulate.a = maxf(0.0, rays.modulate.a - d * 1.6)
		if held >= 0.0:
			if btn.disabled or btn.get_draw_mode() not in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED]:
				if btn.disabled: held = -1.0      # 손가락이 버튼 밖에 있는 동안은 쉬어요
				return
			held += d
			if held >= next_at:
				next_at = held + HOLD_GAP
				repeated = true
				if not _step(true):
					held = -1.0

	## 한 레벨 올리기. holding = 꾹 누르는 중(젤리가 모자라면 창을 띄우지 않고 멈추기만)
	func _step(holding: bool) -> bool:
		if Time.get_ticks_msec() - opened < 300 or main.menus.sheet == null or not main.menus.sheet.is_ancestor_of(self):
			return false      # 열자마자 두 번 들어온 터치 · 닫히는 중
		if greet and awoke:
			if not holding: _leave()
			return false
		if bid != "":
			return _step_box(holding)
		var lv := Save.mol_lv(t)
		var why: String = Save.mol_block(t)
		if why != "":
			Snd.sfx("ui_error")
			if Save.lv_jelly() and why == "젤리가 모자라요" and not holding and main.JellyShort.on():
				var m := main
				var tt := t
				main.JellyShort.open(main, Save.mol_cost(t, lv), "%s %s" % [main.menus.num_name(t), "각성" if lv == 0 else "레벨 업"],
					func(): m.menus.open_dex_detail(tt, Save.dex().get(str(tt), {})))
			return false
		if not Save.mol_lvup(t):
			return false
		Save.buzz(40)
		if lv == 0:
			main.sfx_tone("jg_awaken", 520, 1560, 0.32, 0.1)
		else:
			main.sfx_tone("ui_reward", 660, 1320, 0.12, 0.12)
		main.refresh_ui()
		# 분화 레벨: 창을 닫고 홈에서 새 섬(또는 건너간 알림)을 보여 줘요
		var isle_to: String = main.ISLES.isle_of(t) if main.ISLES.on(Save) and lv + 1 == main.ISLES.evolve_lv() else ""
		if isle_to != "" and Save.econ2() and Save.Story.awake_on() and not Save.Story.awakened(t):      # 각성은 홈에서 눌러야 해요 → 카드는 그대로, 계속 키우기
			main.toast_top("이제 각성할 수 있어요! 홈에서 빛나는 아이를 눌러 봐요" if Save.Story.grown(t) else "귀와 꼬리까지 다 자라면 홈에서 각성할 수 있어요")
		elif isle_to != "" and not Save.isle_bought(isle_to):      # 갈 섬이 아직 잠겨 있으면 여기 남아서 계속 키워요
			main.toast_top("「%s」에 갈 만큼 자랐어요! 섬은 홈 화살표로 열어요" % main.ISLES.name_of(isle_to))
		elif isle_to != "":
			main._toast("%s Lv.%d! %s" % [main.menus.num_name(t), lv + 1, Save.mol_abil_text(t, lv + 1)])
			main.menus.close_sheet()
			main.check_isle_news.call_deferred()
			return false
		awoke = lv == 0
		if awoke and Save.Grow.on(): main.spawn_molangs()      # 홈에 한 마리
		_celebrate()
		_paint()
		if greet: opened = Time.get_ticks_msec() + 400      # 데려온 순간을 볼 틈 — 두 번 누르기가 바로 다음으로 넘기지 않게 (섬을 다시 짓는 시간은 빼고)
		return true

	func _step_box(holding: bool) -> bool:
		var id := bid
		var lv := Save.friend_lv(id)
		if not Save.box_lvup(id):
			Snd.sfx("ui_error")
			if lv < Save.MOL_LV_MAX and not holding and main.JellyShort.on():
				var m := main
				main.JellyShort.open(main, Save.friend_cost(id, lv), "%s 레벨 업" % Save.box_mol(id)["n"], func(): m.menus.MolCard.open_box(m, id))
			return false
		Save.buzz(40)
		main.sfx_tone("ui_reward", 660, 1320, 0.12, 0.12)
		main.refresh_ui()
		_celebrate()
		_paint()
		return true

	## 데려온 뒤: 기다리는 친구가 더 있으면 그 아이 카드로, 없으면 홈으로 (태어나는 장면이 이어져요)
	func _leave() -> void:
		Snd.sfx("ui_tab")
		var nx: int = Save.Grow.bring_ready()
		if nx > 0:
			main.menus.MolCard.open(main, nx, main.menus.close_sheet, true)
		else:
			main.menus.close_sheet()

	func _celebrate() -> void:
		fx_t = FX_TIME
		for x in confetti.get_children():
			x.queue_free()
		A.place(confetti, FX.Confetti.new(), 0, 0, 614, 350)
		if icon.has_meta("tw"):
			(icon.get_meta("tw") as Tween).kill()
		icon.scale = Vector2(1.1, 0.86)      # 말랑하게 눌렸다 튀어 오르기
		var tw := icon.create_tween()
		icon.set_meta("tw", tw)
		tw.tween_property(icon, "scale", Vector2(0.96, 1.08), 0.1)
		tw.tween_property(icon, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	## 제목: 평소엔 이름, 올린 직후엔 월계관 + 「레벨 업!」
	func _paint_head() -> void:
		if is_instance_valid(head):
			head.queue_free()
		head = Control.new()
		head.mouse_filter = MOUSE_FILTER_IGNORE
		A.place(self, head, 0, 0, 640, 140)
		if fx_t > 0.0:
			A.laurels(head, 38, 130)
			A.label(head, ("데려왔어요!" if Save.Grow.on() else "각성!") if awoke else "레벨 업!", 176, 24, 288, 96, 58)
		else:
			A.label(head, str(Save.box_mol(bid)["n"]) if bid != "" else Save.mol_label(t), 90, 24, 460, 96, 54)

	func _toggle_pal() -> void:
		var k = bid if bid!="" else t
		if not Save.toggle_pal(k):
			main.toast_top("단짝은 세 마리까지예요. 단짝 탭에서 한 자리를 비워 주세요")
			return
		_paint()
		main.toast_top("단짝으로 골랐어요" if Save.pals().has(_key()) else "단짝에서 뺐어요")

	func _paint() -> void:
		_paint_head()
		if is_instance_valid(body):
			body.queue_free()
		body = Control.new()
		body.mouse_filter = MOUSE_FILTER_IGNORE
		A.place(self, body, 0, 0, 640, 985)
		move_child(btn, -1)
		if bid!="" or Save.mol_lv(t)>0:
			var pal:=Save.pals().has(_key())
			var fav:=A.button(body,"단짝 해제" if pal else "단짝 +",22,138,142,74,_toggle_pal,pal,24)
			fav.name="PalToggle"
		if bid != "":
			_paint_box()
			return
		var lv := Save.mol_lv(t)
		var e: Dictionary = Save.dex().get(str(t), {})
		var made := int(e.get("n", 0))
		var top := lv >= Save.MOL_LV_MAX
		# 레벨 알약
		var pill: Control = A.panel(body, 95, 480, 450, 84, 42)
		if top:
			A.label(pill, "Lv.%d  ·  최고 레벨" % lv, 15, 0, 420, 84, 40, A.MINT)
		else:
			if lv == 0 and Save.Grow.on():
				A.label(pill, "데려오기 바", 15, 0, 420, 84, 42, A.MINT)
			else:
				A.label(pill, "각성 전" if lv == 0 else "Lv.%d" % lv, 18, 0, 160, 84, 39)
				A.label(pill, "→", 180, 0, 80, 84, 46, A.MINT)
				A.label(pill, "Lv.%d" % (lv + 1), 258, 0, 174, 84, 50, A.MINT)
		# 만든 횟수 막대 (레벨이 바뀌면 부드럽게)
		if not top and Save.econ2() and lv >= 1:      # 레벨 업은 젤리로: 가진 젤리 / 드는 젤리
			var c := Save.mol_cost(t, lv)
			A.label(body, "가진 젤리  %s" % main._comma(int(Save.d["jelly"])), 45, 582, 550, 54, 30, A.MINT if int(Save.d["jelly"]) >= c else Color("#d8ccff"))
		elif not top:
			var need := maxi(1, Save.mol_need(t, lv))
			var meter := ProgressBar.new()
			meter.mouse_filter = MOUSE_FILTER_IGNORE
			meter.show_percentage = false
			meter.max_value = 1.0
			meter.step = 0.0
			meter.add_theme_stylebox_override("background", Mol.sb(Color("#c7d5e4"), Color("#ecf2fa"), 26, Vector2.ZERO, 3))
			meter.add_theme_stylebox_override("fill", Mol.sb(Color("#10c9ac"), Color("#baffef"), 26, Vector2.ZERO, 2))
			A.place(body, meter, 45, 582, 550, 54)
			var to := clampf(float(made) / need, 0.0, 1.0)
			meter.value = to if meter_v < 0.0 else meter_v
			if not is_equal_approx(meter.value, to):
				meter.create_tween().tween_property(meter, "value", to, 0.25)
			meter_v = to
			var ml: Label = A.label(meter, ("다 찼어요!  %d / %d" % [need, need]) if lv == 0 and made >= need and Save.Grow.on() else "만든 횟수  %d / %d" % [made, need], 0, 0, 550, 54, 27)
			ml.add_theme_constant_override("outline_size", 7)
			ml.add_theme_color_override("font_outline_color", Color("#f7fbff"))
		# 지금 / 다음 능력 · 시간당 젤리 · 기록
		if lv == 0 and not Save.species_known(t):
			A.label(body, ("데려오면 어떤 동물로 자랄지 알 수 있어요" if Save.Grow.on() else "각성하면 어떤 동물로 자랄지 알 수 있어요"), 35, 646, 570, 40, 28)
		else:
			A.label(body, _abil("지금", lv), 35, 646, 570, 40, 28)
		var g := Save.farm_day_text(t, lv)
		if lv == 0 and Save.Grow.on():      # 데려오기 전엔 할 일만
			A.label(body, "%s 만들 때마다 한 칸씩 차요" % Mol.josa(main.menus.num_name(t), "을", "를"), 35, 694, 570, 42, 29, A.MINT)
			A.label(body, "데려오면 섬 젤리가 하루 +%s" % Save.day_text(Save.friend_day(t, 1) + Save.nest_friend() * 24.0) if Save.econ2() and Save.nest_friend() > 0 else "데려온 아이는 꺼 둔 동안에도 자라요", 35, 740, 570, 42, 27, A.GOLD)
		elif top:
			A.label(body, "하루 젤리 +" + g, 35, 688, 570, 40, 28, A.GOLD)
		else:
			A.label(body, _abil("다음", lv + 1), 35, 686, 570, 40, 28, A.MINT)
			A.label(body, "하루 젤리 %s  →  +%s%s" % ["0" if lv == 0 else "+" + g, Save.farm_day_text(t, lv + 1), "  2배!" if Save.econ2() and lv + 1 in [5, 10] else ""], 35, 728, 570, 40, 28, A.GOLD)
		if Save.Grow.on() and lv == 0:
			pass
		elif Save.Grow.on():
			A.label(body, Save.Grow.text(t), 35, 772, 570, 38, 27, A.GOLD if Save.Grow.ready(t) else Color("#ffd9f0"))
		else:
			A.label(body, "발견 %d회   ·   반짝이 %d회" % [made, int(e.get("s", 0))], 35, 772, 570, 34, 23, Color("#d8ccff"))
		# 버튼
		if is_instance_valid(btn_l):
			btn_l.queue_free()
		var why: String = Save.mol_block(t)
		var short := why == "젤리가 모자라요"
		btn.visible = not top
		btn.disabled = why != "" and not (short and main.JellyShort.on())
		btn.modulate.a = 1.0 if why == "" else (0.7 if short else 0.5)
		btn_l = Control.new()
		btn_l.mouse_filter = MOUSE_FILTER_IGNORE
		A.place(btn, btn_l, 0, 0, 550, 100)
		var txt := "%s  ·  %s" % ["각성하기" if lv == 0 else "레벨 업", main._comma(Save.mol_cost(t, lv))]
		var pay := Save.lv_jelly() and not (Save.Grow.on() and lv == 0)
		if Save.Grow.on() and lv == 0: txt = "데려오기"
		elif not pay: txt = "레벨 업"
		var foot2 := ""
		if greet and awoke:
			var more := 0
			for k in range(Save.DEX_FROM, Save.DEX_TO + 1):
				if Save.mol_lv(k) == 0 and Save.mol_block(k) == "": more += 1
			btn.disabled = false
			btn.modulate.a = 1.0
			pay = false
			txt = "다음 친구 데려오기" if more > 0 else "섬에서 만나기"
			foot2 = "%d마리가 더 기다려요" % more if more > 0 else "털뭉치로 와서 이제부터 자라요"
		btn.accessibility_name = txt
		var w := Mol.font("b").get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x + 12
		var x0 := (550 - w - 58) * 0.5
		if not pay:
			A.label(btn_l, txt, 10, 0, 530, 100, 44, A.INK)
		else:
			A.pic(btn_l, main._jelly_icon(), x0, 24, 52, 52)
			A.label(btn_l, txt, x0 + 58, 0, w, 100, 40, A.INK)
		var foot := why if why != "" else ("홈에 데려와서 키워요" if lv == 0 and Save.Grow.on() else _hold_text(lv))
		if top: foot = "다 키웠어요!"
		if foot2 != "": foot = foot2
		if top and _star_row(t): return
		A.label(body, foot, 35, 922 if not top else 830, 570, 40, 24 if not top else 34, Color("#d8ccff") if why == "" or foot2 != "" else A.GOLD)

	## 다 키운 친구: 레벨 업 버튼 자리에 다음 인사(별빛 → 무지개 → 은하수) (스위치 star_all) [자동 결정 2026-12-20 04시]
	func _star_row(k) -> bool:
		var Hi = main.menus.StarHi
		if not Hi.on() or not Save.feat("star_all", false) or not Save.star_ok(k):
			return false
		var lv: int = Save.star_lv(k)
		var price: int = Save.star_price(k)
		if price <= 0:
			A.label(body, "다 키웠어요!  ·  %s까지 배웠어요" % Hi.NAMES[lv], 35, 838, 570, 44, 30, A.GOLD)
			return true
		var m := main
		var since := Time.get_ticks_msec()
		var b: Button = A.button(body, "", 45, 818, 550, 92, func():
			if Time.get_ticks_msec() - since > 500:      # 레벨 업을 빠르게 누르던 손가락이 이어서 누르지 않게
				Hi.confirm(m.menus, k, func(): (m.menus.MolCard.open_box(m, k) if k is String else m.menus.MolCard.open(m, k))), false)
		b.name = "StarRow"
		b.accessibility_name = "%s 배우기" % Hi.NAMES[lv + 1]
		A.label(b, "%s  ·  젤리 %s  ›" % [Hi.NAMES[lv + 1], main._comma(price)], 10, 0, 530, 92, 34)
		A.label(body, "다 키웠어요! 이제 톡 누르면 하는 인사를 가르쳐요", 35, 918, 570, 40, 24, A.GOLD)
		return true

	## 능력 한 줄. 아직 안 연 아이템의 능력은 판에서 안 나오니 그렇게 적어요 (예전엔 「뿅망치 +1」이라 쓰고 아무것도 안 줬어요)
	func _abil(head_txt: String, lv: int) -> String:
		var a: Array = Save.MOL_ABIL.get(t, [])
		var k := str(a[0]) if a.size() > 0 else ""
		if friend_on() and ITEM_N.has(k) and not Save.endless_open(k):
			return "%s  %s 연 뒤 +1 (%s%% 확률)" % [head_txt, Mol.josa(ITEM_N[k], "을", "를"), str(snappedf(float(a[1]) * lv, 0.01)).trim_suffix(".0")]
		return head_txt + "  " + Save.mol_abil_text(t, lv)

	## 버튼 아래 글: 다음에 젤리가 2배로 뛰는 레벨까지 (friend_day 의 5·10)
	func _hold_text(lv: int) -> String:
		if not friend_on():
			return "꾹 누르면 계속 올라가요"
		var to := 5 if lv < 5 else 10
		if lv + 1 == to:
			return "꾹 누르면 계속 올라가요"
		return "Lv.%d%s 되면 하루 젤리 2배!  ·  꾹 누르면 계속" % [to, "가" if to == 5 else "이"]

	## 상자 친구: 알약 · 가진 젤리 · 솜털이 가족 · 하루 젤리 · 자란 정도
	func _paint_box() -> void:
		var lv := Save.friend_lv(bid)
		var top := lv >= Save.MOL_LV_MAX
		var pill: Control = A.panel(body, 95, 480, 450, 84, 42)
		if top:
			A.label(pill, "Lv.%d  ·  최고 레벨" % lv, 15, 0, 420, 84, 40, A.MINT)
		else:
			A.label(pill, "Lv.%d" % lv, 18, 0, 160, 84, 39)
			A.label(pill, "→", 180, 0, 80, 84, 46, A.MINT)
			A.label(pill, "Lv.%d" % (lv + 1), 258, 0, 174, 84, 50, A.MINT)
		var cost := 0 if top else Save.friend_cost(bid, lv)
		var ok := int(Save.d["jelly"]) >= cost
		if not top:
			A.label(body, "가진 젤리  %s" % main._comma(int(Save.d["jelly"])), 45, 582, 550, 54, 30, A.MINT if ok else Color("#d8ccff"))
		var fam:=Save.family(bid)
		var next:="가족 완성" if fam>=10 else ("다음 인사 %d마리" % (3 if fam<3 else (6 if fam<6 else 10)))
		A.label(body,"%s · 솜털이 %d/10 · %s"%[Save.RARITY[int(Save.box_mol(bid)["r"])],fam,next],35,650,570,40,25)
		var g := Save.day_text(Save.friend_day(bid, lv))
		A.label(body, ("하루 젤리 +" + g) if top else "하루 젤리 +%s  →  +%s%s" % [g, Save.day_text(Save.friend_day(bid, lv + 1)), "  2배!" if lv + 1 in [5, 10] else ""], 35, 702, 570, 40, 28, A.GOLD)
		if Save.Grow.box_on():
			A.label(body, Save.Grow.text(bid), 35, 754, 570, 38, 27, A.GOLD if Save.Grow.ready(bid) else Color("#ffd9f0"))
		if is_instance_valid(btn_l):
			btn_l.queue_free()
		btn.visible = not top
		btn.disabled = not ok and not main.JellyShort.on()
		btn.modulate.a = 1.0 if ok else 0.7
		btn_l = Control.new()
		btn_l.mouse_filter = MOUSE_FILTER_IGNORE
		A.place(btn, btn_l, 0, 0, 550, 100)
		var txt: String = "레벨 업  ·  " + main._comma(cost)
		btn.accessibility_name = txt
		var w := Mol.font("b").get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x + 12
		var x0 := (550 - w - 58) * 0.5
		A.pic(btn_l, main._jelly_icon(), x0, 24, 52, 52)
		A.label(btn_l, txt, x0 + 58, 0, w, 100, 40, A.INK)
		if top and _star_row(bid): return
		A.label(body, "다 키웠어요!" if top else (_hold_text(lv) if ok else "젤리가 모자라요"), 35, 830 if top else 922, 570, 40, 34 if top else 24, Color("#d8ccff") if ok and not top else A.GOLD)
