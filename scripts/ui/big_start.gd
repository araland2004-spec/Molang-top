extends RefCounted
## 「최고 몰랑이와 시작」 — 플레이 페이지 틀 아래 줄 + 시작 전 창 (스위치 data/features.json `big_start`) [사용자 요청 2026-12-16]
## 규칙·값은 save.gd 「최고 몰랑이와 시작」 절, 판에 놓기는 game_core.place_big. 여기는 그리기와 누르기만.

const A := preload("res://scripts/ui/social_art.gd")
const GC := preload("res://scripts/game_core.gd")


static func price_text(t := 0) -> String:
	var c := Save.big_start_cost(t)
	if Save.jelly_box_only() and not Save.big_start_free():
		return "내일 또" if Save.big_start_ads() <= 0 else ("무료" if Save.monet.has_no_ads() else "광고 보기")
	return "오늘 무료" if c <= 0 else "젤리 %s" % GC.big_text(c)


## 플레이 페이지 줄 (887 폭 판 기준 좌표)
static func row(main: Node, panel: Control, y: float) -> void:
	var t := Save.big_start_tier()
	var b: Button = A.button(panel, "", 14, int(y), 859, 124, Callable(), false, 40)
	b.accessibility_name = "%s부터 시작" % GC.num_text(t)
	b.set_meta("big_start", true)
	A.pic(b, A.D.texture("t:%d" % t), 24, 10, 120, 104)
	A.label(b, "%s부터 시작하기" % GC.num_text(t), 152, 8, 420, 66, 44).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	A.label(b, "내 최고 몰랑이와 무한 모드", 152, 68, 420, 44, 29, Color("#d8ccff")).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var tag: Control = A.panel(b, 592, 24, 244, 76, 38, true)
	A.label(tag, price_text(), 8, 0, 228, 76, 36, A.INK)
	b.pressed.connect(func(): open(main))


## pick = 고른 숫자 단계(0 이면 내 최고). 큰 숫자는 자리를 많이 차지해 어려워서 더 작은 숫자로도 시작할 수 있어요
static func open(main: Node, pick := 0) -> void:
	var menus = main.menus
	var top := Save.big_start_tier()
	if top <= 0:
		return
	var low := Save.econ_i("big_start", "min_t", 7)
	var t := clampi(pick if pick > 0 else top, low, top)
	var back := func(): main.island_home.v2.open_play_pick()
	var c: Control = A.popup(menus, back, 860)
	A.label(c, "%s부터 시작하기" % GC.num_text(t), 80, 26, 480, 94, 54)
	var pod: Control = A.D.podium("t:%d" % t, 300)
	A.place(c, pod, 13, 118, 614, 300)
	for dir in [-1, 1]:      # ‹ › 숫자 고르기
		if t + dir < low or t + dir > top:
			continue
		var ar: Button = A.button(c, "", 28 if dir < 0 else 526, 226, 86, 86, func(): open(main, t + dir), false)
		ar.accessibility_name = "%s로 바꾸기" % GC.num_text(t + dir)
		ar.set_meta("big_dir", dir)
		ar.draw.connect(func():
			ar.draw_polyline(PackedVector2Array([Vector2(43 - 9 * dir, 25), Vector2(43 + 9 * dir, 43), Vector2(43 - 9 * dir, 61)]), Color.WHITE, 8, true))
	var pill: Control = A.panel(c, 80, 430, 480, 92, 46)
	A.label(pill, "%s + %s" % [GC.num_text(t), GC.num_text(t)], 12, 0, 236, 92, 36)
	A.label(pill, "→", 246, 0, 54, 92, 44, A.MINT)
	A.label(pill, GC.num_text(t + 1), 300, 0, 168, 92, 48, A.MINT)
	A.label(c, "하나를 놓고 시작해요 · 큰 숫자일수록 어려워요", 34, 536, 572, 44, 27)
	A.label(c, "이 판 점수는 최고 기록과 랭킹에 안 올라요", 34, 582, 572, 40, 25, Color("#d8ccff"))
	var run: Dictionary = Save.d.get("run", {})
	if run.get("blobs", []).size() > 0 and not run.get("over", false):
		A.label(c, "하던 무한 모드 판은 사라져요", 34, 626, 572, 42, 27, Color("#ff9db0"))
	var cost := Save.big_start_cost(t)
	var go: Button = A.button(c, "시작하기  ·  " + price_text(t), 55, 690, 530, 112, Callable(), true, 42)
	go.set_meta("big_go", true)
	var opened := Time.get_ticks_msec()
	go.pressed.connect(func():
		if go.disabled or Time.get_ticks_msec() - opened < 350:      # 열자마자 두 번 들어온 터치
			return
		if int(Save.d["jelly"]) < cost and main.JellyShort.on():
			Snd.sfx("ui_error")
			main.JellyShort.open(main, cost, "%s부터 시작" % GC.num_text(t), func(): open(main, t))
			return
		var begin := func():
			if not Save.big_start_pay(t):
				main.toast_top("젤리가 모자라요")
				return
			go.disabled = true
			menus.close_sheet()
			main._go_game("big:%d" % t)
		if Save.jelly_box_only() and not Save.big_start_free():      # 무료 판 다음은 광고 (하루 ads 번)
			if Save.big_start_ads() <= 0:
				main.toast_top("오늘은 다 했어요 · 내일 또 해요")
				return
			Save.monet.rewarded(func(ok: bool):
				if ok: begin.call()
				else: main.toast_top("광고를 불러오지 못했어요"))
			return
		begin.call())
