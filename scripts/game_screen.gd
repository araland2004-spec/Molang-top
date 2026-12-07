extends Control
## 몰랑탑 숫자 게임 화면 — 웹 버전 게임 화면(점수·버튼·판·아이템·결과 카드·단계 목록·가이드)을 옮긴 것.

const GameCore := preload("res://scripts/game_core.gd")
const Synth := preload("res://scripts/synth.gd")
const IdleLink := preload("res://scripts/ui/idle_link.gd")     # 결과 카드 「섬 수입 약 N분치」 (F2-3)

const PAGE := Color("#29292c")
const BTN := Color("#38383d")
const BTN2 := Color("#4a4a50")
const MILK := Color("#f4f4f2")
const SOFT := Color("#a3a3a8")
const INK := Color("#111113")
const ITEM_NAMES := {"shake": "흔들기", "undo": "되돌리기", "hammer": "뿅망치", "tilt": "기울이기", "x2": "×2 별"}
const SECTIONS := {0: "기본", 5: "6단계부터 · 위로 던져서 합치기", 11: "12단계부터 · 섞어서 연습", 17: "18단계부터 · 흔들기", 22: "23단계부터 · 흔들기 게이지",
	25: "26단계부터 · 새 아이템 「되돌리기」", 29: "30단계부터 · 판 모양이 바뀌어요", 40: "41단계부터 · 새 아이템 「뿅망치」", 45: "46단계부터 · 장애물 + 뿅망치",
	55: "56단계부터 · 새 아이템 「기울이기」", 60: "61단계부터 · 장애물 + 기울이기", 70: "71단계부터 · 새 아이템 「×2 별」", 75: "76단계부터 · 모두 함께",
	85: "86단계부터 · 판 모양 섞기", 100: "101단계부터 · 2048 도전", 150: "151단계부터 · 마지막 구간"}

var core: GameCore
var synth: Node
var font_num: Font
var font_txt: Font
var font_bold: Font

var score_lbl: Label
var info_lbl: Label
var restart_btn: Button
var mute_btn: Button
var board_area: Control
var items_box: HBoxContainer
var item_btns := {}
var tilt_l: Button
var tilt_r: Button
var hint_lbl: Label
var toast_lbl: Label
var toast_t := 0.0
var mission: PanelContainer
var mission_t := 0.0
var card: Control
var card_title: Label
var card_stars: Label
var card_big: Label
var card_note: Label
var card_reward: Label
var card_main: Button
var card_menu: Button
var card_act := "retry"
var menu: Control
var menu_grid_box: VBoxContainer
var guide: Control
var guide_done: Callable
var armed_t := 0.0

var dragging := false
var drag_start := Vector2.ZERO
var acc := 0.0
var board_scale := 1.0


var input_guard := 0.0


func _ready() -> void:
	# 화면이 바뀔 때 손을 뗀 터치가 새 화면 버튼에 눌리지 않게 잠깐 입력을 막아요
	get_viewport().gui_disable_input = true
	get_tree().create_timer(0.35).timeout.connect(func(): get_viewport().gui_disable_input = false)
	input_guard = 0.35
	font_num = Mol.font("num")
	font_txt = Mol.font("r")
	font_bold = Mol.font("b")
	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/hd/sky_day.jpg")      # 피그마 게임 배경: 구름 낀 하늘
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	synth = Synth.new()
	add_child(synth)
	synth.muted = bool(Save.d.get("muted", false))
	core = GameCore.new()
	# 판 위 숫자 몰랑이는 예전 글꼴(얇은 Poppins Light·Noto Light) 그대로
	core.num_font = load("res://assets/fonts/Poppins-Regular.ttf")     # Light 는 작은 숫자가 흐려 보였음
	core.txt_font = load("res://assets/fonts/NotoSansKR-Medium-ui.otf")
	core.synth = synth
	core.stages = Save.data.get("stages", [])
	var iu: Dictionary = Save.data.get("itemUnlock", {})
	if iu.has("stage"):
		core.item_at = iu["stage"]
		core.endless_at = iu["endless"]
	core.best = int(Save.d["best"])
	core.prog = int(Save.d["prog"])
	Save.check_shiny_unlock()
	core.skin = Save.skin_on()
	core.shiny_p = (Save.SHINY_P + Save.mol_bonus("shiny") / 100.0) if Save.shiny_on() else 0.0     # 반짝이는 고비를 넘은 뒤부터 (+ 몰랑이 능력)
	core.made.connect(_on_made)
	_build_ui()
	core.score_changed.connect(func(s):
		score_lbl.text = GameCore.score_text(s)
		if core.mode == "daily" and not core.over:
			Save.league.note_daily(s)      # 오늘의 판: 중간에 앱을 닫아도 그때까지 점수는 남게 (12-03 QA)
		_paint_info())
	core.buzz.connect(func(ms: int): Save.buzz(ms))
	core.info_changed.connect(_paint_info)
	core.toast.connect(_toast)
	core.items_changed.connect(_paint_items)
	core.finished.connect(_on_finished)
	resized.connect(_layout)
	_layout()
	var nm := Save.next_mode
	Save.next_mode = ""
	if OS.has_feature("web") and str(JavaScriptBridge.eval("location.hash")) == "#bench":
		_bench.call_deferred()
		return
	if nm == "daily":
		start_daily()
	elif nm.begins_with("stage:"):
		start_stage(int(nm.substr(6)))
	elif nm == "menu":
		core.new_game()
		show_menu()
	else:
		start_endless()


# ───────────────────────── UI 만들기 (UI 리뉴얼 v4) ─────────────────────────

const ITEM_ICON := {"shake": "item_shake", "undo": "item_undo", "hammer": "item_hammer", "tilt": "tilt_right", "x2": "item_x2star"}
var stage_lbl: Label
var throws_lbl: Label
var goal_row: Control
var goal_name: Label
var goal_val: Label
var goal_bar: Control
var goal_frac := 0.0
var item_badges := {}
var card_head: Label
var card_chips: HBoxContainer
var card_idle := ""      # 보상 칩 아래 작은 줄 「섬 수입 약 N분치」 — _show_card 가 쓰고 비워요 (F2-3)
var card_retry: Button
var card_links: HBoxContainer
var menu_sc: ScrollContainer


func _btn(text: String, _bg := BTN, _fg := MILK, size := 26) -> Button:
	return Mol.btn(text, "sec", size)


func _lbl(text: String, size: int, col := Mol.TEXT, font: Font = null) -> Label:
	var l := Mol.lbl(text, size, col, "r")
	if font:
		l.add_theme_font_override("font", font)
	return l


class GoalBar extends Control:
	var frac := 0.0
	var tk: Texture2D = preload("res://assets/ui/hd/gp_track.png")
	var fl: Texture2D = preload("res://assets/ui/hd/gp_fill.png")
	var star: Texture2D = preload("res://assets/ui/hd/gp_star.png")
	var stars := true
	func _draw() -> void:
		# 피그마 02 「목표 진행」: 청록 유리 트랙 + 금색 채움 + 별 3개
		var h := size.y + 20
		var r0 := Rect2(0, -10, size.x, h)
		draw_style_box(_nine(tk, 24, 20), r0)
		var f := clampf(frac, 0, 1)
		var inner := Rect2(r0.position + Vector2(9, 9), r0.size - Vector2(18, 20))
		if f > 0.001:
			draw_style_box(_nine(fl, 14, 12), Rect2(inner.position, Vector2(maxf(28, inner.size.x * f), inner.size.y)))
		if stars:
			var ss := h * 1.25
			for t in [0.22, 0.56, 0.88]:
				draw_texture_rect(star, Rect2(Vector2(size.x * t - ss / 2, r0.position.y + h / 2 - ss / 2 - 2), Vector2(ss, ss)), false)
	func _nine(t: Texture2D, mx: int, my: int) -> StyleBoxTexture:
		var sbx := StyleBoxTexture.new()
		sbx.texture = t
		sbx.texture_margin_left = mx
		sbx.texture_margin_right = mx
		sbx.texture_margin_top = my
		sbx.texture_margin_bottom = my
		return sbx
	func _old() -> void:
		return
		var r := Rect2(0, 0, size.x, size.y)
		draw_rect(r, Color(0.494, 0.941, 0.784, 0.10))
		var w := size.x * clampf(frac, 0, 1)
		if w > 0:
			for k in 8:
				var t0 := float(k) / 8
				var c := Color("#4CC6B1").lerp(Color("#7EF0C8"), t0)
				draw_rect(Rect2(w * t0, 0, w / 8 + 1, size.y), c)
			draw_rect(Rect2(0, -3, w, size.y + 6), Color(0.494, 0.941, 0.784, 0.12))
		for k in [1, 2, 3]:
			var x: float = size.x * k / 4.0
			draw_line(Vector2(x, -6), Vector2(x, size.y + 6), Color(0.494, 0.941, 0.784, 0.35), 2)


func _build_ui() -> void:
	# 위: 점수 + 아이콘 버튼
	var top := HBoxContainer.new()
	top.name = "Top"
	top.add_theme_constant_override("separation", 12)
	add_child(top)
	# 시안: 점수는 딥틸 알약 카드 (크림 글자)
	var sp := PanelContainer.new()
	sp.name = "ScorePill"
	# 피그마 02 「점수 182,340」: 청록 유리 알약 안에 한 줄 (흰 글씨)
	var ssb := Mol.tex9("gp_pill_big", 74, 46, 74, 46, Vector2(36, 18))
	sp.add_theme_stylebox_override("panel", ssb)
	sp.custom_minimum_size.y = 96
	sp.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	sp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(sp)
	var sv := HBoxContainer.new()
	sv.add_theme_constant_override("separation", 12)
	sv.alignment = BoxContainer.ALIGNMENT_CENTER
	sp.add_child(sv)
	sv.add_child(Mol.lbl("점수", 26, Color.WHITE, "b"))
	score_lbl = Mol.lbl("0", 34, Color.WHITE, "b")
	score_lbl.custom_minimum_size.x = 70
	score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sv.add_child(score_lbl)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(gap)
	mute_btn = Mol.square_icon("sound", true)
	mute_btn.modulate.a = 0.4 if synth.muted else 1.0
	mute_btn.pressed.connect(func():
		synth.muted = not synth.muted
		Save.d["muted"] = synth.muted
		Save.save()
		mute_btn.modulate.a = 0.4 if synth.muted else 1.0
		_toast("효과음 꺼짐" if synth.muted else "효과음 켜짐"))
	top.add_child(mute_btn)
	var hb := Mol.square_icon("home", true)
	hb.pressed.connect(go_home)
	top.add_child(hb)
	var mb := Mol.square_icon("pause", true)
	mb.pressed.connect(func():
		persist()
		show_menu())
	top.add_child(mb)
	# 피그마 02 「Ⅱ」: 청록 유리 동그라미 + 밝은 아이콘
	for rb in [mb, hb, mute_btn]:
		var rst := StyleBoxTexture.new()
		rst.texture = load("res://assets/ui/hd/gp_round.png")
		for m in ["content_margin_left", "content_margin_right", "content_margin_top"]:
			rst.set(m, 24)
		rst.content_margin_bottom = 28
		for st in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
			rb.add_theme_stylebox_override(st, rst)
		rb.custom_minimum_size = Vector2(94, 94)
	mb.icon = Mol.icon("pause", false)
	hb.icon = Mol.icon("home", false)
	mute_btn.icon = Mol.icon("sound", false)
	# 시안 배치: 왼쪽 일시정지·홈·소리, 오른쪽 점수
	top.move_child(mb, 0)
	top.move_child(hb, 1)
	top.move_child(mute_btn, 2)
	top.move_child(sp, top.get_child_count() - 1)
	restart_btn = Mol.btn("새 판", "sec", 24)     # 단계 목록 안에서 씀
	restart_btn.pressed.connect(_on_restart)
	# 한 줄 정보: 「45단계 · 고비 ‑‑ 던지기 31 남음」
	var info := HBoxContainer.new()
	info.name = "Info"
	info.add_theme_constant_override("separation", 16)
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(info)
	stage_lbl = Mol.lbl("", 26, Mol.CREAM, "b")
	stage_lbl.add_theme_color_override("font_color", Color.WHITE)
	stage_lbl.custom_minimum_size.y = 64
	stage_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stage_lbl.add_theme_stylebox_override("normal", Mol.tex9("gp_pill", 46, 30, 46, 30, Vector2(40, 8)))      # 피그마 02 「STAGE 13」 알약
	info.add_child(stage_lbl)
	var dl := Mol.DashLine.new(Color(0.07, 0.21, 0.24, 0.35))
	dl.custom_minimum_size = Vector2(56, 4)
	dl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_child(dl)
	throws_lbl = Mol.lbl("", 28, Color("#143F47"), "b")
	info.add_child(throws_lbl)
	info_lbl = Label.new()      # 예전 코드 호환용 (보이지 않음)
	info_lbl.visible = false
	add_child(info_lbl)
	# 목표 막대
	goal_row = VBoxContainer.new()
	goal_row.name = "Goal"
	goal_row.add_theme_constant_override("separation", 10)
	add_child(goal_row)
	var gh := HBoxContainer.new()
	goal_row.add_child(gh)
	goal_name = Mol.lbl("목표 점수", 26, Color("#143F47"), "b")
	goal_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gh.add_child(goal_name)
	goal_val = Mol.lbl("", 28, Color("#12363C"), "num")
	gh.add_child(goal_val)
	goal_bar = GoalBar.new()
	goal_bar.custom_minimum_size.y = 24
	goal_row.add_child(goal_bar)

	# 판
	board_area = Control.new()
	# 웹 원본처럼 판 밖(아래 빈 곳 등) 어디를 눌러도 손가락과 가장 가까운 대기 숫자를 잡아요.
	# 판도 PASS 라서 눌림이 화면 전체(_gui_input)로 올라가 한곳에서 처리돼요.
	board_area.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(board_area)
	board_area.add_child(core)

	# 아래: ◀ · 아이템(아이콘 + 이름 + 개수 배지) · ▶
	items_box = HBoxContainer.new()
	items_box.add_theme_constant_override("separation", 12)
	add_child(items_box)
	tilt_l = Mol.icon_btn("tilt_left", "", false, 148)
	_glass_item(tilt_l, "tilt_left")
	tilt_l.button_down.connect(func(): core.tilt_btn = -1)
	tilt_l.button_up.connect(func(): core.tilt_btn = 0)
	items_box.add_child(tilt_l)
	for k in ["shake", "undo", "hammer", "tilt", "x2"]:
		var b := Mol.icon_btn(ITEM_ICON[k], ITEM_NAMES[k], false, 148)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var kk: String = k
		b.set_meta("snd", "none")      # 아이템 소리(it_*)는 판에서 울려요
		b.pressed.connect(func(): _use_item(kk))
		var badge := Mol.lbl("1", 24, Color("#3a2408"), "num")
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.add_theme_stylebox_override("normal", Mol.sb(Mol.STAR, Color(0, 0, 0, 0), 999, Vector2(6, 0)))
		badge.custom_minimum_size = Vector2(44, 44)
		badge.position = Vector2(0, 8)
		b.add_child(badge)
		item_badges[k] = badge
		b.resized.connect(func(): badge.position = Vector2(b.size.x * 0.5 + 14, 8))
		_glass_item(b, ITEM_ICON[k])
		items_box.add_child(b)
		item_btns[k] = b
	tilt_r = Mol.icon_btn("tilt_right", "", false, 148)
	_glass_item(tilt_r, "tilt_right")
	tilt_r.button_down.connect(func(): core.tilt_btn = 1)
	tilt_r.button_up.connect(func(): core.tilt_btn = 0)
	items_box.add_child(tilt_r)

	hint_lbl = Mol.lbl("위에 있는 숫자 하나를 골라\n끌었다 놓으면 그 방향으로 날아가요.\n같은 숫자끼리 닿으면 합쳐져요.\n양쪽 반원이 납작해지면 끝나요.", 26, Color("#2F5F68"), "r")
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.visible = false
	add_child(hint_lbl)

	toast_lbl = Mol.lbl("", 26, Mol.TEXT, "m")
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.add_theme_stylebox_override("normal", Mol.toast_sb())
	toast_lbl.visible = false
	add_child(toast_lbl)

	# 단계 시작 배너
	mission = PanelContainer.new()
	mission.add_theme_stylebox_override("panel", Mol.popup(Vector2(44, 40)))
	mission.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mission.visible = false
	add_child(mission)
	var mvb := VBoxContainer.new()
	mvb.alignment = BoxContainer.ALIGNMENT_CENTER
	mvb.add_theme_constant_override("separation", 14)
	mission.add_child(mvb)
	for i in 3:      # 피그마 29: STAGE(흰) → 목표(금색 크게) → 던지기·아이템(민트)
		var l := Mol.lbl("", [30, 40, 24][i], [Mol.CREAM, Mol.AMBER, Mol.MINT][i], "b")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mvb.add_child(l)

	# 결과 카드 (반지름 24, 위 테두리 민트 하이라이트, 점선 구분선, 주 버튼만 발광)
	card = _overlay(Color(0.01, 0.04, 0.05, 0.72))
	var cp := PanelContainer.new()
	cp.add_theme_stylebox_override("panel", Mol.popup(Vector2(44, 44)))
	cp.custom_minimum_size = Vector2(636, 0)
	cp.set_anchors_preset(Control.PRESET_CENTER)
	cp.grow_horizontal = Control.GROW_DIRECTION_BOTH
	cp.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.add_child(cp)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 18)
	cp.add_child(cv)
	# 피그마 30~33: 제목(흰) → 모드(민트) → 별 → 큰 숫자(금색) → 설명 → 보상 줄(민트) → 가운데 알약 버튼
	card_title = Mol.lbl("", 36, Mol.CREAM, "b")
	card_head = Mol.lbl("", 24, Mol.MINT, "b")
	card_stars = Mol.lbl("", 56, Mol.STAR, "b")
	card_big = Mol.lbl("", 88, Mol.AMBER, "b")
	card_note = Mol.lbl("", 24, Mol.TEXT, "m")
	for l in [card_title, card_head, card_stars, card_big, card_note]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 520
		cv.add_child(l)
	card_chips = HBoxContainer.new()
	card_chips.alignment = BoxContainer.ALIGNMENT_CENTER
	card_chips.add_theme_constant_override("separation", 14)
	cv.add_child(card_chips)
	card_reward = Mol.lbl("", 30, Mol.JELLY, "num")   # 칩 안 글자
	card_main = Mol.btn("다시 하기", "primary", 32)
	card_main.custom_minimum_size = Vector2(516, 100)
	card_main.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card_main.pressed.connect(_on_card_main)
	cv.add_child(card_main)
	card_retry = Mol.btn("다시 하기", "sec", 30)
	card_retry.custom_minimum_size = Vector2(516, 96)
	card_retry.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card_retry.pressed.connect(_restart_same)
	cv.add_child(card_retry)
	card_links = HBoxContainer.new()
	card_links.alignment = BoxContainer.ALIGNMENT_CENTER
	cv.add_child(card_links)
	card_menu = Mol.btn("단계 목록", "ghost", 26)
	card_menu.pressed.connect(show_menu)
	card_links.add_child(card_menu)
	card_links.add_child(Mol.lbl("·", 26, Mol.TEXT_DIM))
	var ch := Mol.btn("홈으로", "ghost", 26)
	ch.pressed.connect(go_home)
	card_links.add_child(ch)

	# 단계 목록 (스테이지 지도)
	menu = _overlay(Color(0.02, 0.07, 0.08, 1.0))
	var mbg := TextureRect.new()
	mbg.texture = _bg_tex()
	mbg.set_anchors_preset(Control.PRESET_FULL_RECT)
	mbg.stretch_mode = TextureRect.STRETCH_SCALE
	mbg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(mbg)
	var sc := ScrollContainer.new()
	menu_sc = sc
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.offset_top = 40
	sc.offset_bottom = -30
	sc.offset_left = 40
	sc.offset_right = -40
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu.add_child(sc)
	menu_grid_box = VBoxContainer.new()
	menu_grid_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_grid_box.add_theme_constant_override("separation", 14)
	sc.add_child(menu_grid_box)

	# 가이드 카드
	guide = _overlay(Color(0.01, 0.04, 0.05, 0.72))


## 피그마 02 아래 알약(「다음」·대기줄)처럼: 청록 유리 알약 + 밝은 아이콘·글씨
func _glass_item(b: Button, ic_name: String) -> void:
	var st := Mol.tex9("gp_pill_big", 74, 60, 74, 60, Vector2(10, 10))
	for k in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(k, st)
	var ds := Mol.tex9("gp_pill_big", 74, 60, 74, 60, Vector2(10, 10))
	ds.modulate_color = Color(1, 1, 1, 0.5)
	b.add_theme_stylebox_override("disabled", ds)
	var ic: TextureRect = b.find_child("Icon", true, false)
	if ic:
		ic.texture = Mol.icon(ic_name, false)      # 밝은 선 아이콘
	var tx: Label = b.find_child("Text", true, false)
	if tx:
		tx.add_theme_color_override("font_color", Mol.CREAM)


func _bg_tex() -> GradientTexture2D:
	var g := Gradient.new()
	# 시안: 밝은 하늘 (판은 그대로 딥틸이라 숫자는 잘 보여요)
	g.set_color(0, Color("#8FCDEB"))
	g.add_point(0.5, Color("#CDEBF8"))
	g.set_color(g.get_point_count() - 1, Color("#9AD3E6"))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = Vector2(0.5, 0.0)
	t.fill_to = Vector2(0.5, 1.0)
	t.width = 64
	t.height = 128
	return t


func _outline() -> StyleBoxFlat:
	return Mol.secondary()


func _overlay(col: Color) -> Control:
	var o := ColorRect.new()
	o.color = col
	o.set_anchors_preset(Control.PRESET_FULL_RECT)
	o.mouse_filter = Control.MOUSE_FILTER_STOP
	o.visible = false
	add_child(o)
	return o


## 가로 화면(PC 웹·폴드·태블릿)에서는 폰 폭 기둥 하나로 가운데에 모아요. 화면 끝까지 늘어나면 눈이 멀리 오가요.
const COL_W := 760.0


func _layout() -> void:
	var full := size
	var cw := minf(full.x, COL_W)
	var x0 := (full.x - cw) / 2.0
	var vs := Vector2(cw, full.y)
	var mx := 44.0
	var top: Control = get_node("Top")
	top.position = Vector2(x0 + mx, 36)
	top.size = Vector2(vs.x - mx * 2, 104)
	var info: Control = get_node("Info")
	info.position = Vector2(x0 + mx, 162)      # 위 버튼(아래 끝 157)과 「무한 모드」 알약이 5 겹치던 것 → 띄움
	info.size = Vector2(vs.x - mx * 2, 40)
	var goal: Control = get_node("Goal")
	goal.position = Vector2(x0 + mx, 216)
	goal.size = Vector2(vs.x - mx * 2, 60)
	# 판을 크게: 좌우 여백은 작게(12), 위는 정보 줄 바로 아래, 아래는 아이템 줄 바로 위에 붙여요 (남는 칸은 위로)
	# 판은 글자 기둥(COL_W)에 묶지 않고 화면 폭·높이 안에서 최대로 (폴드처럼 넓은 화면에서도 크게)
	# 위는 목표 막대 바로 아래(+12), 아래 버튼과는 32 띄움. 남는 칸은 위 1/3 · 아래 2/3
	var top_h := (280.0 if goal_row.visible else 204.0) + 26.0
	var bottom_h := (188.0 if items_box.visible else 28.0) + 32.0
	var avail := Vector2((full.x - 8) / 1.1, full.y - top_h - bottom_h)    # 양옆 반원이 판 밖으로 4%쯤 튀어나와서 그만큼 남김
	board_scale = minf(avail.x / GameCore.W, avail.y / GameCore.H)
	var bw := GameCore.W * board_scale
	var bh := GameCore.H * board_scale
	board_area.position = Vector2((full.x - bw) / 2, top_h + maxf(0, avail.y - bh) * 0.33)
	board_area.size = Vector2(bw, bh)
	core.scale = Vector2.ONE * board_scale
	items_box.position = Vector2(x0 + mx, vs.y - 180)
	items_box.size = Vector2(vs.x - mx * 2, 148)
	hint_lbl.position = board_area.position + Vector2(0, bh * 0.38)
	hint_lbl.size = Vector2(bw, 0)
	mission.position = Vector2(x0 + vs.x * 0.1, board_area.position.y + 120)
	mission.size = Vector2(vs.x * 0.8, 0)
	if menu_sc:
		menu_sc.offset_left = x0 + 40
		menu_sc.offset_right = -(x0 + 40)


## 점수·정보줄·목표 막대 갱신
## 연속 합치기·판 기세 배율 (게임 화면 정보 줄)
func _bonus_str() -> String:
	var t := ""
	if core.streak > 0:
		t += " · 연속 ×%s" % str(1.0 + core.streak * GameCore.STREAK_STEP)
	if core.momentum() > 0:
		t += " · 기세 +%d%%" % roundi(core.momentum() * 100)
	return t


func _paint_info() -> void:
	if core.mode == "daily":
		stage_lbl.text = "오늘의 판 · " + str(Save.league.rule()["n"])
		throws_lbl.text = (("던지기 %d 남음" % core.throws_left) if core.limited() else "던진 %d번" % core.thrown) + _bonus_str()
		goal_row.visible = false
	elif core.mode != "stage":
		stage_lbl.text = "무한 모드"
		throws_lbl.text = "던진 %d번 · 최고 %s" % [core.thrown, GameCore.score_text(core.best)] + _bonus_str()
		# 무한 모드는 목표 게이지·아이템 보상 없음 (아이템이 너무 빨리 쌓였음 → 아이템은 스테이지에서)
		goal_row.visible = false
	else:
		var i: int = core.stage_idx
		var st: Dictionary = core.stages[i]
		var jump := i >= 24 and (i + 1) % 5 == 0
		stage_lbl.text = "%d단계%s" % [i + 1, " · 고비" if jump else ""]
		throws_lbl.text = (("던지기 %d 남음" % core.throws_left) if int(st["throws"]) else "던지기 무제한") + _bonus_str()
		goal_row.visible = true
		match str(st["goal"]):
			"score":
				goal_name.text = "목표 점수"
				goal_val.text = "%s / %s" % [GameCore.score_text(core.score), GameCore.score_text(int(st["v"]))]
				goal_frac = float(core.score) / maxf(1.0, float(st["v"]))
			"tier":
				goal_name.text = "목표 · " + GameCore.num_text(int(st["t"])) + " 만들기"
				goal_val.text = "%s / %s" % [GameCore.num_text(maxi(0, core.board_tier)), GameCore.num_text(int(st["t"]))]
				goal_frac = pow(2.0, core.board_tier - int(st["t"]))
			"up":
				goal_name.text = "목표 · 대기줄 합치기"
				goal_val.text = "%d / %d" % [mini(core.up_count, int(st["v"])), int(st["v"])]
				goal_frac = float(core.up_count) / maxf(1.0, float(st["v"]))
			_:
				goal_name.text = "목표 · 대기줄에서 " + GameCore.num_text(int(st["t"]))
				goal_val.text = "%s / %s" % [GameCore.num_text(maxi(0, core.up_tier)), GameCore.num_text(int(st["t"]))]
				goal_frac = pow(2.0, core.up_tier - int(st["t"]))
		goal_bar.frac = goal_frac
		goal_bar.queue_redraw()
	_layout()


# ───────────────────────── 흐름 ─────────────────────────

func _apply_daily() -> void:
	var dl := {}
	for k in ITEM_NAMES:
		dl[k] = (Save.daily_left(k) if Save.endless_open(k) else 0) + Save.bag_count(k)
	core.daily_left = dl


func start_endless(resume := true) -> void:
	core.mode = "endless"
	Bgm.set_scene("play")
	_apply_daily()
	var run: Dictionary = Save.d.get("run", {})
	if str(Save.d.get("onb", "")) == "endless":
		resume = false        # 안내 판은 늘 새 판(짧게)
	if resume and run.get("blobs", []).size() > 0 and not run.get("over", false):
		core.restore(run)
		_toast("하던 무한 모드를 이어서 해요")
	else:
		core.new_game()
		_mol_items()
	restart_btn.text = "새 판"
	_close_overlays()
	_paint_info()
	hint_lbl.visible = not bool(Save.d["seen_hint"])
	if not Save.d["guides"].has("endless"):
		show_guide("endless", func(): pass)


## 새 무한 판 시작: 각성한 몰랑이 능력으로 아이템 +1 (확률)
var mol_extra := {}


## 몰랑이가 준 아이템을 먼저 써요 (하루 무료·가방은 그대로)
func _spend(k: String, endless: bool) -> void:
	if int(mol_extra.get(k, 0)) > 0:
		mol_extra[k] = int(mol_extra[k]) - 1
		return
	Save.spend_item(k, endless)


func _mol_items() -> void:
	mol_extra = {}
	var got := []
	for k in ["x2", "shake", "hammer", "undo", "tilt"]:
		var p := Save.mol_bonus(k) / 100.0
		if p > 0 and Save.endless_open(k) and randf() < p:
			core.daily_left[k] = int(core.daily_left.get(k, 0)) + 1
			mol_extra[k] = 1
			got.append(ITEM_NAMES[k])
	if got.size() > 0:
		core.refresh_items()
		_toast("몰랑이 덕분에 %s +1!" % ", ".join(got))


## 고비를 넘어 반짝이가 열림: 바로 이 판부터 나와요
func _shiny_unlocked() -> void:
	if not Save.check_shiny_unlock():
		return
	if core.mode != "daily":
		core.shiny_p = Save.SHINY_P
	_toast("스테이지 %d단계를 깼어요! 이제 판에서 반짝이 몰랑이가 나와요 · 반짝이가 끼어 합치면 네 배!" % Save.SHINY_STAGE)
	Save.buzz(40)


## 오늘의 판: 하루 한 번 기록 · 모두 같은 순서 · 규칙 하나 (scripts/league.gd)
func start_daily() -> void:
	if not Save.league.start_daily():
		_toast("오늘의 판은 이미 했어요 · 내일 또 만나요")
		go_home.call_deferred()
		return
	core.mode = "daily"
	Bgm.set_scene("daily")
	core.shiny_p = 0.0         # 오늘의 판은 모두 같게 (반짝이 없음)
	core.daily_rule = str(Save.league.rule()["id"])
	core.daily_left = Save.league.rule_items()
	core.new_game()
	restart_btn.text = "새 판"
	_close_overlays()
	_paint_info()
	hint_lbl.visible = false
	_toast("오늘의 판 · %s — %s" % [Save.league.rule()["n"], Save.league.rule()["d"]])


## 판에서 숫자를 만들 때마다: 도감 기록 (처음 만든 숫자면 젤리 보상)
func _on_made(t: int, shiny: bool) -> void:
	var first := not Save.dex_has(t)
	var r := Save.dex_add(t, shiny)
	if first and t >= Save.DEX_FROM and t <= Save.DEX_TO and t >= 4:
		_toast("도감에 %s 몰랑이 등록!%s" % [GameCore.num_text(t), (" 젤리 +%d" % r) if r > 0 else ""])
	elif shiny and int(Save.dex().get(str(t), {}).get("s", 0)) == 1:
		_toast("반짝이 %s 몰랑이를 도감에 등록했어요!" % GameCore.num_text(t))


func start_stage(i: int) -> void:
	i = clampi(i, 0, core.stages.size() - 1)
	# 하루 입장 횟수 (처음 안내 중인 1단계는 빼고)
	# 처음 5단계(첫 퀘스트)까지는 횟수를 안 써요
	if int(Save.d["prog"]) >= 5 and str(Save.d.get("onb", "")) != "stage" and not Save.use_stage_entry():
		show_menu()
		_toast("오늘 입장 %d번을 다 썼어요 · 보석 %d개로 1번 더 들어갈 수 있어요" % [Save.STAGE_DAILY, Save.STAGE_ENTRY_GEM])
		return
	core.mode = "stage"
	core.stage_idx = i
	Bgm.set_scene("play")
	# 입장 팝업에서 고른 가방 아이템: 이번 판에 +1씩 (가방에서 꺼냄, 이 판에서만)
	core.bonus = {}
	for k in Save.next_items:
		if Save.bag_count(k) > 0:
			Save.d["bag"][k] = Save.bag_count(k) - 1
			core.bonus[k] = int(core.bonus.get(k, 0)) + 1
	Save.next_items = []
	Save.save()
	core.new_game()
	restart_btn.text = "다시"
	_close_overlays()
	_paint_info()
	var st: Dictionary = core.stages[i]
	var tips: Array = Save.d.get("tips_seen", [])
	# 저장(JSON)을 다시 읽으면 숫자가 3.0 처럼 실수라 tips.has(3) 이 못 찾아요 → 정수로 비교
	if st.get("tip") and not tips.any(func(v): return int(v) == i):
		# 단계 안내문은 그 단계를 처음 할 때만
		hint_lbl.text = str(st["tip"]).replace("<br>", "\n")
		hint_lbl.visible = true
		tips.append(i)
		Save.d["tips_seen"] = tips
	else:
		hint_lbl.visible = false
	var g = st.get("guide")
	if g and not Save.d["guides"].has(g):
		show_guide(g, func(): _show_mission(i))
	else:
		_show_mission(i)


func _close_overlays() -> void:
	card.visible = false
	menu.visible = false
	guide.visible = false


func _on_restart() -> void:
	if core.mode == "daily" and not core.over:
		_toast("오늘의 판은 하루 한 번이에요 · 끝까지 가 봐요!")
		return
	if core.over:
		_restart_same()
		return
	if armed_t > 0:
		armed_t = 0
		_restart_same()
		return
	armed_t = 2.5
	restart_btn.text = "정말요?"


func _restart_same() -> void:
	if core.mode == "daily":
		go_home()
		return
	if core.mode == "stage":
		start_stage(core.stage_idx)
	else:
		start_endless(false)


func persist() -> void:
	# core.over 는 게임 오버뿐 아니라 「목록」을 열었을 때도 켜짐 → 그때 저장하면 이어 하기가 사라져서 건너뜀
	# (「목록」 버튼은 목록을 열기 전에 먼저 저장하고, 진짜 게임 오버는 _on_finished 에서 run 을 비움)
	if core and core.mode == "endless" and not core.over and int(Save.d.get("erew_rid", -1)) != core.run_id:
		Save.d["run"] = core.snapshot()
		Save.save()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		persist()


func go_home() -> void:
	_flush_clear()
	if core and core.mode == "daily" and not core.over:
		core.over = true
		Save.league.finish_daily(core.score)      # 나가면 그때 점수로 기록 (하루 한 번이라 다시 못 들어와요)
	persist()
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _show_mission(i: int) -> void:
	var st: Dictionary = core.stages[i]
	var jump := i >= 24 and (i + 1) % 5 == 0
	var labels := mission.get_child(0).get_children()
	labels[0].text = "STAGE %d%s" % [i + 1, " · 고비" if jump else ""]
	labels[0].add_theme_color_override("font_color", Mol.VIOLET if jump else Mol.CREAM)
	labels[1].text = core.goal_text(st)
	var has_items := false
	for k in core.item_at:
		if i + 1 >= int(core.item_at[k]):
			has_items = true
	labels[2].text = ("던지기 %d번" % int(st["throws"]) if int(st["throws"]) else "던지기 무제한") + (" · 아이템 각 1번" if has_items else "")
	mission.visible = true
	mission.modulate.a = 1
	mission_t = 2.9


func _toast(text: String) -> void:
	toast_lbl.text = text
	toast_lbl.visible = true
	toast_lbl.reset_size()
	# 처음 안내 글이 떠 있으면 그 위쪽(대기줄 아래)에, 아니면 판 가운데쯤
	var ty := 0.22 if hint_lbl.visible else 0.55
	toast_lbl.position = Vector2((size.x - toast_lbl.size.x) / 2, board_area.position.y + board_area.size.y * ty)
	toast_t = 1.65


var _item_sb := {}


func _paint_items() -> void:
	var any := false
	for k in item_btns:
		var b: Button = item_btns[k]
		var open: bool = core.item_open(k)
		# 무한 모드: 오늘 횟수를 다 써서 0개여도 버튼이 사라지지 않게 (스테이지에서 한 번 연 아이템은 늘 보임, 0개면 꺼짐)
		if core.mode == "endless" and int(Save.d.get("prog", 0)) + 1 >= int(core.item_at.get(k, 9999)):
			open = true
		b.visible = open
		any = any or open
		var left: int = {"shake": core.shake_left, "undo": core.undo_left, "hammer": core.hammer_left, "tilt": core.tilt_left, "x2": core.x2_left}[k]
		item_badges[k].text = str(left)
		item_badges[k].visible = left > 0
		b.disabled = left <= 0 and not (k == "hammer" and core.hammer_armed) and not (k == "x2" and core.x2_armed)
		var on: bool = (k == "hammer" and core.hammer_armed) or (k == "x2" and core.x2_armed) or (k == "tilt" and core.tilt_t > 0)
		if not _item_sb.has(on):
			_item_sb[on] = Mol.tex("gold", Vector2(10, 10)) if on else Mol.tex9("gp_pill_big", 74, 60, 74, 60, Vector2(10, 10))
		for sk in ["normal", "hover", "focus"]:
			b.add_theme_stylebox_override(sk, _item_sb[on])
		var tl: Label = b.find_child("Text", true, false)
		if tl:
			# 기울이는 동안엔 「N초」만 (「기울이기 N초」는 칸을 넘쳐 옆 버튼 글자와 겹쳤음)
			tl.text = ("%d초" % ceili(core.tilt_t)) if (k == "tilt" and core.tilt_t > 0) else ITEM_NAMES[k]
			tl.clip_text = true
	var tilting: bool = core.tilt_t > 0
	tilt_l.visible = tilting
	tilt_r.visible = tilting
	if items_box.visible != any:
		items_box.visible = any
		_layout()


func _use_item(k: String) -> void:
	var endless: bool = core.mode == "endless"     # 오늘의 판 아이템은 가방에서 안 꺼내요
	match k:
		"shake":
			if core.do_shake():
				_spend("shake", endless)
		"undo":
			if core.do_undo():
				_spend("undo", endless)
		"hammer":
			if core.hammer_left > 0 and not core.over:
				core.hammer_armed = not core.hammer_armed
				_toast("판 안의 숫자를 눌러요" if core.hammer_armed else "뿅망치를 내려놨어요")
		"tilt":
			if core.do_tilt():
				_spend("tilt", endless)
		"x2":
			if core.x2_left > 0 and not core.over:
				core.x2_armed = not core.x2_armed
				_toast("다음에 던지는 숫자가 별이 돼요" if core.x2_armed else "별을 내려놨어요")
	_paint_items()


# ───────────────────────── 입력 ─────────────────────────

func _gui_input(e: InputEvent) -> void:
	_board_input(e)


## e.position 은 화면(이 Control) 좌표
func _board_input(e: InputEvent) -> void:
	if input_guard > 0:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		var lp: Vector2 = (board_area.get_transform().affine_inverse() * e.position) / board_scale     # 기울여 돌아간 판도 정확히
		if e.pressed:
			if core.over or core.clear_t > 0 or dragging:
				return
			if core.hammer_armed:
				if core.hammer_at(lp.x, lp.y) if board_area.get_rect().has_point(e.position) else false:
					_spend("hammer", core.mode == "endless")
					_paint_items()
				return
			if core.grab(lp.x):
				dragging = true
				drag_start = e.position
				Save.buzz(8)
		else:
			if dragging:
				dragging = false
				var used: String = core.release(true)
				Save.buzz(8)
				if used == "x2":
					_spend("x2", core.mode == "endless")
				if hint_lbl.visible and core.mode != "stage":
					hint_lbl.visible = false
					Save.d["seen_hint"] = true
					Save.save()
				elif hint_lbl.visible and core.score == 0:
					pass
				_paint_items()
	elif e is InputEventMouseMotion and dragging:
		var dv: Vector2 = (e.position - drag_start) / board_scale
		var l := dv.length()
		core.pull = minf(1, maxf(0, l - 12) / 150.0)
		if l > 12:
			core.aim = atan2(dv.x, dv.y)


# ───────────────────────── 매 프레임 ─────────────────────────

## 폰 기울기(좌우, 도 단위): 웹은 deviceorientation, 앱은 중력 센서
var tilt_js := false


func _read_tilt() -> void:
	if OS.has_feature("web"):
		if not tilt_js:
			tilt_js = true
			JavaScriptBridge.eval("""(function(){try{var f=function(){window.addEventListener('deviceorientation',function(e){if(e.gamma!=null)window.__tilt=e.gamma;});};
				if(window.DeviceOrientationEvent&&DeviceOrientationEvent.requestPermission){DeviceOrientationEvent.requestPermission().then(function(r){if(r=='granted')f();}).catch(function(){});}else f();}catch(e){}})()""")
		var v = JavaScriptBridge.eval("window.__tilt||0")
		core.tilt_deg = clampf(float(v), -50, 50)
	else:
		var g := Input.get_gravity()
		if g.length() > 1.0:
			core.tilt_deg = clampf(rad_to_deg(atan2(-g.x, -g.y if absf(g.y) > absf(g.z) else -g.z)), -50, 50)


var sim_ms := 0.0      # 물리 한 번에 걸리는 시간 (평균)


func _process(delta: float) -> void:
	if input_guard > 0:
		input_guard -= delta
	var dt := minf(0.05, delta)
	if core.tilt_t > 0:
		_read_tilt()
	# 기울이는 만큼 판 전체가 같이 돌아가 보이게 (숫자 각도의 40%)
	board_area.pivot_offset = board_area.size / 2
	var want := deg_to_rad(core.tilt_now * 0.4)
	if absf(board_area.rotation - want) > 0.0005:
		board_area.rotation = lerpf(board_area.rotation, want, minf(1.0, dt * 8.0))
	if not card.visible and not menu.visible and not guide.visible:
		acc += dt
		# 밀린 시간 따라잡기: 계산이 무거울 땐(숫자가 많을 때) 한 프레임에 한 번만.
		# 예전엔 최대 3번 → 느린 기기에서 한 프레임이 3배로 길어지고 또 밀려서 점점 뚝뚝 끊겼어요.
		var cap := 1 if sim_ms > 3.0 else 2      # 무거우면 따라잡기 안 함 (느린 폰에서 끊김이 몰리던 것)
		var steps := 0
		while acc >= 1.0 / 60 and steps < cap:
			var t0 := Time.get_ticks_usec()
			core.sim_step(1.0 / 60)
			sim_ms += ((Time.get_ticks_usec() - t0) / 1000.0 - sim_ms) * 0.1
			acc -= 1.0 / 60
			steps += 1
		if steps >= cap:
			acc = 0
	if card.visible or menu.visible or guide.visible:
		core.queue_redraw()
	if core.tilt_t > 0:
		_paint_items()
	if toast_t > 0:
		toast_t -= delta
		if toast_t <= 0:
			toast_lbl.visible = false
	if mission_t > 0:
		mission_t -= delta
		mission.modulate.a = clampf(mission_t * 2, 0, 1)
		if mission_t <= 0:
			mission.visible = false
	if armed_t > 0:
		armed_t -= delta
		if armed_t <= 0:
			restart_btn.text = "다시" if core.mode == "stage" else "새 판"


# ───────────────────────── 무한 모드 목표 게이지 ─────────────────────────
## 점수 목표: 2000 · 6500 · 13500 · 22500 … (k+1)^1.75 배. 스테이지를 깰수록 목표가 낮아져요(150단계에서 절반).
const GOAL_ITEMS := ["shake", "undo", "hammer", "tilt"]


## 무한 모드 점수 목표 보상 (밸런스: 판마다 최대 ENDLESS_GOAL_MAX개, 목표가 빠르게 멀어져요)
## 5,000 · 23,000 · 56,000 · 106,000 · 173,000
const ENDLESS_GOAL_MAX := 5


func endless_goal(k: int) -> int:
	return snappedi(int(5000.0 * pow(k + 1, 2.2)), 1000)


func _check_endless_goal() -> void:
	if core.mode != "endless" or core.over:
		return
	var got := false
	while core.score >= endless_goal(core.got_items) and core.got_items < ENDLESS_GOAL_MAX:
		var it: String = GOAL_ITEMS[randi() % GOAL_ITEMS.size()]
		Save.d["bag"][it] = Save.bag_count(it) + 1
		core.daily_left[it] = int(core.daily_left.get(it, 0)) + 1
		match it:
			"shake": core.shake_left += 1
			"undo": core.undo_left += 1
			"hammer": core.hammer_left += 1
			"tilt": core.tilt_left += 1
		core.got_items += 1
		_toast("목표 달성! %s +1" % ITEM_NAMES[it])
		got = true
	if got:
		Save.buzz(30)
		core.sfx("ui_reward", func(): synth.tone(660, 1320, 0.12, 0.12))
		persist()       # 받은 아이템 수(got)도 이어 하기 기록에 같이 저장 (웹 새로고침 뒤 같은 목표 보상을 또 받던 문제)
		Save.save()
		_paint_items()


## 스테이지 클리어 보상: 무한 모드에서 쓸 아이템을 가방에. 첫 클리어 1개 · 별 3개면 +1 · 다시 깨기는 없음 (밸런스). 70단계부터 ×2 별도 나와요.
func _stage_items(i: int, first: bool, stars: int) -> Array:
	var n := (1 if first else 0) + (1 if (first and stars >= 3) else 0)
	var pool: Array = GOAL_ITEMS.duplicate()
	if i >= 9:
		pool.append("x2")
	var out: Array = []
	for k in n:
		var it: String = pool[randi() % pool.size()]
		Save.d["bag"][it] = Save.bag_count(it) + 1
		out.append(it)
	Save.save()
	return out


# ───────────────────────── 결과 ─────────────────────────

func _on_finished(kind: String, reason: String) -> void:
	dragging = false
	Bgm.set_scene("result")
	if core.mode == "endless":
		Save.d["run"] = {}
	if kind == "clear":
		_stage_clear()
		_shiny_unlocked()       # 스테이지 고비(SHINY_STAGE)를 깼으면 반짝이 열림
	else:
		_game_over(reason)
	Save.monet.game_finished()       # 몇 판에 한 번 전면 광고 (광고 제거 샀으면 없음)


func _game_over(reason: String) -> void:
	card_stars.text = ""
	var prev_best := int(Save.d["best"])
	if core.mode == "stage":
		var st: Dictionary = core.stages[core.stage_idx]
		var top := GameCore.num_text(core.top_tier())
		_show_card(reason, top, "목표 " + core.goal_text(st) + " · 가장 큰 숫자 " + top, "", "다시 하기", true)
		card_act = "retry"
		Snd.sfx("jg_game_over")
	elif core.mode == "daily":
		var rw: String = Save.league.finish_daily(core.score)
		var stk: int = Save.league.streak()
		_show_card(reason, GameCore.score_text(core.score), "오늘의 판 · %s · 가장 큰 숫자 %s%s\n랭킹에서 다른 사람 점수와 비교해 봐요" % [Save.league.rule()["n"], GameCore.num_text(core.max_tier), (" · %d일 연속" % stk) if stk > 1 else ""], rw, "홈으로", false)
		card_act = "home"
		Snd.sfx("jg_game_over")
	else:
		# 각성한 몰랑이 능력: 최종 점수 +%
		var mb := int(core.score * Save.mol_bonus("score") / 100.0)
		if mb > 0:
			core.score += mb
			core.best = maxi(core.best, core.score)
			score_lbl.text = GameCore.score_text(core.score)
		Save.league.submit_week(core.score)
		Save.d["best"] = maxi(int(Save.d["best"]), core.best)
		# 징글: 최고 기록이면 jg_new_record (파일이 있을 때만 소리)
		Snd.sfx("jg_new_record" if core.score > prev_best and core.score > 0 else "jg_game_over")
		Save.bump("endless")
		var reward := ""
		var j := 0
		if int(Save.d.get("erew_rid", -1)) == core.run_id:
			reward = "이 판 보상은 이미 받았어요"
		elif Save.endless_paid_left() > 0:
			Save.d["erew_rid"] = core.run_id      # 같은 판 보상은 한 번만 (홈·목록·이어 하기 어디로 나가도)
			j = int(Save.endless_jelly(core.score) * (1.0 + Save.mol_bonus("jelly") / 100.0))
			# 끝까지 한 판 보너스 (정상 종료 + 발사 20번·1,000점 이상, 같은 하루 5판·판당 1번 안에서) [GPT #19 승인 2026-12-07]
			var jb: int = Save.endless_bonus(core.score, core.thrown)
			j += jb
			var e: Dictionary = Save.d["erew"]
			if e.get("day", "") != Save.kst_day():
				e = {"day": Save.kst_day(), "n": 0}
			e["n"] = int(e["n"]) + 1
			Save.d["erew"] = e
			Save.add_jelly(j)
			Save.d["last_reward"] = j
			reward = ("무한 모드 보상 젤리 +%d" % j + (" (끝까지 한 판 +%d 포함)" % jb if jb > 0 else "")) if j > 0 else ""
		else:
			reward = "오늘 보상 판(%d번)을 다 썼어요" % Save.ENDLESS_PAID
		Save.save()
		card_idle = IdleLink.text(j)
		_show_card(reason, GameCore.score_text(core.score), "최고 기록 %s · 가장 큰 숫자 %s%s" % [GameCore.score_text(core.best), GameCore.num_text(core.max_tier), ("\n몰랑이 보너스 +%s" % GameCore.score_text(mb)) if mb > 0 else ""], reward, "다시 하기", false)
		card_act = "retry"


func _stage_clear() -> void:
	var i: int = core.stage_idx
	var st: Dictionary = core.stages[i]
	var last := i == core.stages.size() - 1
	var first := i + 1 > int(Save.d["prog"])
	Save.d["prog"] = maxi(int(Save.d["prog"]), i + 1)
	if str(Save.d.get("onb", "")) == "stage":
		Save.d["onb"] = "done"     # 처음 안내 끝
	core.prog = int(Save.d["prog"])
	var j := Save.stage_jelly(i, first)
	Save.add_jelly(j)
	Snd.sfx("jg_stage_clear")
	var throws0 := int(st["throws"])
	var stars0 := 3
	if throws0:
		stars0 = 3 if core.throws_left >= throws0 * 0.3 else (2 if core.throws_left >= throws0 * 0.12 else 1)
	var gift := _stage_items(i, first, stars0)
	var extra := ""
	if first:
		var n := i + 1
		for k in core.endless_at:
			if int(core.endless_at[k]) == n:
				extra += " · 이제 무한 모드에서 %s를 하루 한 번 무료로 쓸 수 있어요!" % ITEM_NAMES[k]
	var throws := int(st["throws"])
	var stars := 3
	if throws:
		stars = 3 if core.throws_left >= throws * 0.3 else (2 if core.throws_left >= throws * 0.12 else 1)
	var sd: Dictionary = Save.d["stars"]
	sd[str(i)] = maxi(int(sd.get(str(i), 0)), stars)
	Save.save()
	card_stars.text = "★".repeat(stars) + "☆".repeat(3 - stars)
	card_stars.visible = true
	var big := GameCore.num_text(int(st["t"])) if st["goal"] == "tier" else GameCore.score_text(core.score)
	var cnt := {}
	for k in gift:
		cnt[k] = int(cnt.get(k, 0)) + 1
	var names: Array = []
	for k in cnt:
		names.append(ITEM_NAMES[k] + (" %d개" % cnt[k] if int(cnt[k]) > 1 else ""))
	var note := ("던지기 %d번 남기고 성공" % core.throws_left if throws else "점수 " + GameCore.score_text(core.score)) + extra
	if names.size() > 0:
		note += "\n무한 모드 가방에 %s" % " · ".join(names)
	if Save.quest_ready():
		note += "\n퀘스트 완료! 「%s」 · 홈에서 보석을 받아요" % Save.quest_cur()["t"]
	card_idle = IdleLink.text(j)
	_show_card("모든 단계를 깼어요!" if last else "클리어!", big, note,
		("첫 클리어 " if first else "다시 깨기 ") + "젤리 +%d · 아이템 %d개" % [j, gift.size()], "목록으로" if last else "다음 단계 · %d" % (i + 2), not last)
	card_act = "menu" if last else "next"
	card_retry.visible = true


func _show_card(title: String, big: String, note: String, reward: String, main: String, with_menu: bool) -> void:
	if core.mode == "stage":
		var i: int = core.stage_idx
		var jump := i >= 24 and (i + 1) % 5 == 0
		card_head.text = "STAGE %d%s" % [i + 1, " · 고비" if jump else ""]
	elif core.mode == "daily":
		card_head.text = "DAILY"
	else:
		card_head.text = "ENDLESS"
	card_title.text = title
	card_big.text = big
	card_note.text = note
	card_stars.visible = card_stars.text != ""
	for c in card_chips.get_children():
		c.queue_free()
	if reward != "":
		var chip := PanelContainer.new()      # 피그마 31: 민트 보상 줄
		chip.add_theme_stylebox_override("panel", Mol.sb(Color("#8FF5D8"), Color(0, 0, 0, 0), 22, Vector2(24, 14), 0))
		chip.custom_minimum_size.x = 516
		var cl := Mol.lbl(reward, 24, Mol.MINT_TEXT, "b")
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cl.custom_minimum_size.x = 468      # 줄바꿈 글은 폭을 정해 줘야 높이가 제대로 나와요
		if card_idle != "":
			# 판 보상 ↔ 섬 수입 잇는 한 줄 (F2-3): 같은 칩 안 아래에 작게
			var cbox := VBoxContainer.new()
			cbox.add_theme_constant_override("separation", 2)
			cbox.add_child(cl)
			var il := Mol.lbl(card_idle, 20, Color(Mol.MINT_TEXT, 0.78), "m")
			il.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			il.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			il.custom_minimum_size.x = 468
			il.name = "IdleLine"
			cbox.add_child(il)
			chip.add_child(cbox)
		else:
			chip.add_child(cl)
		card_chips.add_child(chip)
	card_chips.visible = reward != ""
	card_idle = ""
	card_main.text = main
	card_retry.visible = main != "다시 하기" and core.mode != "daily"     # card_act 는 이 함수가 끝난 뒤에 정해져서(앞 판 값) 여기서 보면 안 돼요
	card_menu.visible = true
	card_links.visible = core.mode != "daily"      # 오늘의 판은 「홈으로」 하나만
	card.visible = true
	var cp: Control = card.get_child(0)
	cp.reset_size()
	# 긴 안내 글(「이제 무한 모드에서 … 무료로」)은 글을 바꾼 그 프레임엔 줄바꿈 전 폭으로 재져서
	# 카드가 1100 넘게 넓어진 채 오른쪽 화면 밖으로 밀렸어요 → 다음 프레임에 한 번 더 줄이고 가운데로
	_fit_card.call_deferred()


func _fit_card() -> void:
	var cp: Control = card.get_child(0)
	for k in 2:      # 줄바꿈 글 높이·폭이 자리 잡을 때까지 두 프레임 기다려요
		await get_tree().process_frame
		if not is_instance_valid(cp) or not card.visible:
			return
	cp.size = cp.get_combined_minimum_size()
	cp.position = ((card.size - cp.size) / 2.0).max(Vector2.ZERO)


func _on_card_main() -> void:
	match card_act:
		"next": start_stage(core.stage_idx + 1)
		"menu": show_menu()
		"home": go_home()
		_: _restart_same()


# ───────────────────────── 단계 목록 ─────────────────────────

var open_chapter := -1


func _chapter_name(start: int) -> String:
	var bk := -1
	for k in SECTIONS:
		if int(k) <= start + 4 and int(k) > bk:
			bk = int(k)
	var n: String = SECTIONS.get(bk, "기본")
	var cut := n.find("· ")
	return n.substr(cut + 2) if cut >= 0 else n


## 스테이지 목표를 이룬 뒤 클리어 연출(0.8초) 사이에 목록·홈을 누르면 클리어가 사라지던 문제: 그 자리에서 클리어 처리
func _flush_clear() -> bool:
	if core and core.mode == "stage" and core.clear_t > 0 and not core.over:
		core.over = true
		core.clear_t = 0
		_stage_clear()
		return true
	return false


## 스테이지 목록 화면은 없앴어요 → 홈으로 돌아가서 「스테이지 입장」 팝업을 열어요
func show_menu() -> void:
	if _flush_clear():
		return      # 클리어 카드를 먼저 보여 줌
	if core and core.mode == "daily" and not core.over:
		Save.league.finish_daily(core.score)      # 오늘의 판 도중 「목록」: 그때 점수로 기록 (안 하면 0점으로 잠겼어요, 11-30 QA)
	core.over = true
	Save.home_popup = "stage"
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func show_guide(k: String, done: Callable) -> void:
	var g: Dictionary = Save.data.get("guides", {}).get(k, {})
	if g.is_empty():
		done.call()
		return
	for c in guide.get_children():
		c.queue_free()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Mol.popup(Vector2(44, 44)))
	p.custom_minimum_size = Vector2(636, 0)
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	guide.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	# 피그마 28: 가운데 제목 → 설명 → 크림 줄(차례) → 가운데 알약 버튼
	var tt := Mol.lbl(str(g.get("title", "")), 36, Mol.CREAM, "b")
	tt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tt.custom_minimum_size.y = 64
	tt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	v.add_child(tt)
	var rib := Mol.lbl(str(g.get("rib", "")), 24, Mol.MINT, "b")
	rib.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(rib)
	var tx := Mol.lbl(str(g.get("text", "")), 22, Mol.TEXT, "m")
	tx.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tx.custom_minimum_size.x = 540
	v.add_child(tx)
	for s in g.get("steps", []):
		var sp := PanelContainer.new()
		sp.add_theme_stylebox_override("panel", Mol.sb(Mol.CREAM, Color(0, 0, 0, 0), 22, Vector2(24, 12), 0))
		var sl := Mol.lbl(str(s), 22, Mol.CREAM_TEXT, "b")
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.custom_minimum_size.x = 480
		sp.add_child(sl)
		v.add_child(sp)
	var ok := Mol.btn("해 볼게요!", "primary", 30)
	ok.custom_minimum_size = Vector2(516, 96)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.pressed.connect(func():
		var arr: Array = Save.d["guides"]
		if not arr.has(k):
			arr.append(k)
		Save.save()
		guide.visible = false
		done.call())
	v.add_child(ok)
	guide.visible = true


## 성능 측정용 (주소 끝 #bench): 막 던지며 1200프레임 물리만 돌리고 결과를 window.__bench 에
func _bench() -> void:
	Save.d["guides"] = ["endless"]
	core.mode = "endless"
	_apply_daily()
	core.new_game()
	seed(5)
	var t0 := Time.get_ticks_usec()
	var worst := 0
	for f in 1200:
		if f % 40 == 0 and core.queue.size() and not core.over and core.busy <= 0:
			core.sel = core.queue[randi() % core.queue.size()]
			core.aim = randf_range(-0.6, 0.6)
			core.pull = randf_range(0.3, 0.9)
			core.release(true)
		var a := Time.get_ticks_usec()
		core.sim_step(1.0 / 60)
		worst = maxi(worst, Time.get_ticks_usec() - a)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / 1200.0
	JavaScriptBridge.eval("window.__bench = '%.2f ms/step, worst %.1f ms, blobs %d'" % [ms, worst / 1000.0, core.blobs.size()])


## 웹 버전 「저장 백업」 코드 붙여넣기 (브라우저 입력 창)
func _import_web() -> void:
	var js := "(function(){var c=prompt('원래 몰랑탑 → 스테이지 목록 → 「저장 백업」에서 복사한 코드를 붙여 넣어 주세요');if(!c)return '';try{return decodeURIComponent(escape(atob(c.trim())));}catch(e){return 'ERR';}})()"
	var r := str(JavaScriptBridge.eval(js))
	if r == "":
		return
	if r != "ERR" and Save.import_web(r):
		core.prog = int(Save.d["prog"])
		core.best = int(Save.d["best"])
		_toast("불러왔어요! %d단계까지 깼고 젤리 %d개예요" % [int(Save.d["prog"]), int(Save.d["jelly"])])
		show_menu()
	else:
		_toast("코드가 올바르지 않아요")
