extends Control
## 몰랑팝 숫자 게임 화면 — 웹 버전 게임 화면(점수·버튼·판·아이템·결과 카드·단계 목록·가이드)을 옮긴 것.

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

const Skins := preload("res://scripts/skins.gd")
var board_look := ""
var hud := preload("res://scripts/ui/play_hud.gd").new()
var core: GameCore
var synth: Node
var font_num: Font
var font_txt: Font
var font_bold: Font

var board_area: Control
var frame := preload("res://scripts/ui/glass_board.gd").new()
var hint_lbl: Label
var toast_lbl: Label
var toast_t := 0.0
var mission: PanelContainer
var mission_t := 0.0
var card: Control
var card_hero: TextureRect
var card_title: Label
var card_stars: Label
var card_big: Label
var card_note: Label
var card_main: Button
var card_menu: Button
var card_act := "retry"
var card_swap := false      # 큰 버튼 = 「친구 데려오기」(홈으로), 하던 일은 옆 버튼 (스위치 bring_go)
var menu: Control
var menu_grid_box: VBoxContainer
var guide: Control
var guide_done: Callable

var dragging := false
var drag_start := Vector2.ZERO
var acc := 0.0
var board_scale := 1.0
var board_zoom := 1.0     # 판을 HUD 보다 얼마나 크게 그리나 (물리 좌표는 그대로 — 그림만 확대)


var input_guard := 0.0
var tut := preload("res://scripts/ui/item_tutorial.gd").new()      # 아이템 튜토리얼 (스위치 item_tutorial)


func _ready() -> void:
	# 화면이 바뀔 때 손을 뗀 터치가 새 화면 버튼에 눌리지 않게 잠깐 입력을 막아요
	get_viewport().gui_disable_input = true
	get_tree().create_timer(0.35).timeout.connect(func(): get_viewport().gui_disable_input = false)
	input_guard = 0.35
	font_num = Mol.font("num")
	font_txt = Mol.font("r")
	font_bold = Mol.font("b")
	add_child(hud)
	synth = Synth.new()
	add_child(synth)
	synth.muted = bool(Save.d.get("muted", false))
	core = GameCore.new()
	# 판 위 숫자 몰랑이는 예전 글꼴(얇은 Poppins Light·Noto Light) 그대로
	core.num_font = preload("res://assets/fonts/Jua-Regular.ttf")
	core.txt_font = load("res://assets/fonts/NotoSansKR-Medium-ui.otf")
	core.synth = synth
	core.merge_sfx_soft = Save.feat("merge_sfx_soft", true)     # 말랑한 「뽁」 합치기·닿기 소리 (sobosuba 처럼)
	core.merge_sfx_v2 = Save.feat("merge_sfx_v2", true)     # 연쇄마다 올라가는 합치기 소리 · 2048 도잉 · 4096+ 또잉
	core.stages = Save.data.get("stages", [])
	var iu: Dictionary = Save.data.get("itemUnlock", {})
	if iu.has("stage"):
		core.item_at = iu["stage"]
		core.endless_at = iu["endless"]
	if Save.Revive.on():      # 아이템은 섬 살리기로 열려요
		core.endless_at = {}
		for k in ITEM_NAMES:
			core.endless_at[k] = 0 if Save.endless_open(k) else 9999
	core.sensor_lift = Save.Revive.lift()
	core.best = int(Save.d["best"])
	core.prog = int(Save.d["prog"])
	Save.check_shiny_unlock()
	var look: Dictionary = Skins.for_game()      # 상점에서 산 몰랑이 스킨 · 플레이 화면 (없으면 기본)
	core.skin = "jelly" if look["mol"] == "jelly" or (not Skins.on() and Save.skin_on() == "jelly") else "basic"
	core.wear = look["mol"] if core.SkinArt.PATTERN.has(look["mol"]) else ""
	core.wear_tex = core.SkinArt.pattern(core.wear)
	board_look = look["board"]
	core.shiny_p = (Save.SHINY_P + Save.mol_bonus("shiny") / 100.0) if Save.shiny_on() else 0.0     # 반짝이는 고비를 넘은 뒤부터 (+ 몰랑이 능력)
	core.made.connect(_on_made)
	_build_ui()
	if board_look != "":
		frame.theme = board_look
		frame.queue_redraw()
		hud.sky_cols = core.SkinArt.board(board_look)["sky"]
		hud.queue_redraw()
	hud.setup(self)
	preload("res://scripts/ui/back_tidy.gd").attach(self, true)      # 창과 겹치는 위 줄·아이템 칸은 창이 떠 있는 동안 쉬어요 (스위치 back_tidy)
	tut.setup(self)
	add_child(tut)
	hint_lbl.add_theme_color_override("font_color",Color.WHITE)
	core.score_changed.connect(func(s):
		if core.mode == "daily" and not core.over:
			Save.league.note_daily(s)
		_paint_soon())
	core.buzz.connect(func(ms: int): Save.buzz(ms))
	core.info_changed.connect(_paint_soon)
	core.toast.connect(_toast)
	core.items_changed.connect(_paint_items)
	core.finished.connect(_on_finished)
	resized.connect(_layout)
	hud.resized.connect(_layout)
	_layout()
	var nm := Save.next_mode
	Save.next_mode = ""
	if OS.has_feature("web") and str(JavaScriptBridge.eval("location.hash")) in ["#bench", "#benchgd"]:
		_bench.call_deferred()
		return
	if nm == "daily":
		start_daily()
	elif nm.begins_with("stage:"):
		start_stage(int(nm.substr(6)))
	elif nm.begins_with("big:"):      # 최고 몰랑이와 시작 (값은 홈에서 치렀어요)
		start_endless(false, int(nm.substr(4)))
	elif nm == "menu":
		core.new_game()
		show_menu()
	else:
		start_endless()


# ───────────────────────── UI 만들기 (UI 리뉴얼 v4) ─────────────────────────

var goal_name := ""
var goal_val := ""
var card_head: Label
var card_chips: HBoxContainer
var card_idle := ""      # 보상 칩 아래 작은 줄 「섬 수입 약 N분치」 — _show_card 가 쓰고 비워요 (F2-3)
var card_retry: Button
var card_links: HBoxContainer
var card_rows: VBoxContainer      # 결과 카드 기록 줄 (스위치 result_card15, scripts/ui/result_card.gd)
var card_home2: Button            # 결과 카드 아래 「홈으로」 (result_card15)
var card_rowdata: Array = []      # 다음 _show_card 에 쓸 기록 줄 — 부르기 전에 채우고 _show_card 가 비워요
var menu_sc: ScrollContainer


func _btn(text: String, _bg := BTN, _fg := MILK, size := 26) -> Button:
	return Mol.btn(text, "sec", size)


func _lbl(text: String, size: int, col := Mol.TEXT, font: Font = null) -> Label:
	var l := Mol.lbl(text, size, col, "r")
	if font:
		l.add_theme_font_override("font", font)
	return l


func _build_ui() -> void:
	# 판
	board_area = Control.new()
	# 웹 원본처럼 판 밖(아래 빈 곳 등) 어디를 눌러도 손가락과 가장 가까운 대기 숫자를 잡아요.
	# 판도 PASS 라서 눌림이 화면 전체(_gui_input)로 올라가 한곳에서 처리돼요.
	board_area.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(board_area)
	board_area.add_child(frame)
	var crop:=Control.new()
	crop.mouse_filter=Control.MOUSE_FILTER_IGNORE
	crop.clip_contents=true
	board_area.add_child(crop)
	crop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	crop.add_child(core)
	core.draw.connect(func():
		frame.sync(core)
		if not is_equal_approx(_lay_h, GameCore.H):     # [12-14] 판 높이가 모드마다 다를 수 있어 (스위치 sobo_board) 바뀌면 자리 다시
			_layout())

	hint_lbl = Mol.lbl("위에 있는 숫자 하나를 골라\n끌었다 놓으면 그 방향으로 날아가요.\n같은 숫자끼리 닿으면 합쳐져요.\n양쪽 반원이 납작해지면 끝나요.", 26, Color("#dad6ff"), "r")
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
	mission.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mission.visible = false
	add_child(mission)
	var mvb := VBoxContainer.new()
	mvb.alignment = BoxContainer.ALIGNMENT_CENTER
	mvb.add_theme_constant_override("separation", 14)
	mission.add_child(mvb)
	preload("res://scripts/ui/social_art.gd").frame(mission,Vector2(38,32),46)
	for i in 3:      # 피그마 29: STAGE(흰) → 목표(금색 크게) → 던지기·아이템(민트)
		var l := Mol.lbl("", [30, 40, 24][i], [Mol.CREAM, Mol.AMBER, Mol.MINT][i], "b")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mvb.add_child(l)

	# 결과 카드 (반지름 24, 위 테두리 민트 하이라이트, 점선 구분선, 주 버튼만 발광)
	card = _overlay(Color.TRANSPARENT)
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
	card_hero=Mol.hero(13,150)
	cv.add_child(card_hero)
	card_title = Mol.lbl("", 36, Mol.CREAM, "b")
	card_head = Mol.lbl("", 24, Mol.MINT, "b")
	card_stars = Mol.lbl("", 56, Mol.STAR, "b")
	card_stars.add_theme_color_override("font_color", Color("#ffc23d"))      # 밝은 카드 위 별은 금색 + 갈색 테두리 (12-19)
	card_stars.add_theme_color_override("font_outline_color", Color("#884313"))
	card_stars.add_theme_constant_override("outline_size", 8)
	card_big = Mol.lbl("", 88, Mol.AMBER, "b")
	card_note = Mol.lbl("", 24, Mol.TEXT, "m")
	for l in [card_title, card_head, card_stars, card_big, card_note]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 520
		cv.add_child(l)
	Mol.ribbon(card_title)
	card_chips = HBoxContainer.new()
	card_chips.alignment = BoxContainer.ALIGNMENT_CENTER
	card_chips.add_theme_constant_override("separation", 14)
	cv.add_child(card_chips)
	card_main = Mol.btn("다시 하기", "glow", 32)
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
	if ResultCard.on():
		ResultCard.build(self)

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
	guide = _overlay(Color.TRANSPARENT)


func _bg_tex() -> GradientTexture2D:
	var g := Gradient.new()
	# 시안: 밝은 하늘 (판은 그대로 딥틸이라 숫자는 잘 보여요)
	g.set_color(0, Color("#edf2f7"))
	g.add_point(0.5, Color("#d6e0eb"))
	g.set_color(g.get_point_count() - 1, Color("#b6c7dc"))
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


const BOARD_ZOOM_MAX := 1.1


var _lay_h := 0.0

func _layout() -> void:
	_lay_h = GameCore.H
	var full := size
	var cw := minf(full.x, COL_W)
	var x0 := (full.x - cw) / 2.0
	var vs := Vector2(cw, full.y)
	var mx := 44.0
	hud.fit()
	var k := hud.canvas.scale.x
	# Align the board with the score card and reserve equal gaps for the item rail.
	var landscape := size.x / maxf(1.0, size.y) >= 1.15
	board_zoom = 1.0 if landscape else minf(BOARD_ZOOM_MAX, 384.0 / GameCore.W)
	board_scale = k * board_zoom
	var bw := GameCore.W * board_scale
	var bh := GameCore.H * board_scale
	# 가로: 예전 판(높이 W × ASPECT)의 가운데에 맞춰요 — 판 높이가 다른 무한 sobo 판(스위치 sobo_board)이 위에 붙고 아래가 비던 것 [야간 QA 2026-12-15, PR #33]
	var top := 216.0 + (GameCore.W * GameCore.ASPECT - GameCore.H) * board_zoom / 2.0 if landscape else (156.0 + 732.0 - GameCore.H * board_zoom) / 2.0
	board_area.position = hud.canvas.position + Vector2((412*k-bw)/2, top*k)
	board_area.size = Vector2(bw,bh)
	core.scale = Vector2.ONE * board_scale
	frame.rim = hud.rim
	frame.queue_redraw()
	frame.scale = core.scale
	frame.sync(core)
	hint_lbl.position = board_area.position + Vector2(0, bh * 0.38)
	hint_lbl.size = Vector2(bw, 0)
	mission.size = Vector2(vs.x * 0.8, 0)
	mission.position = Vector2((size.x-mission.size.x)*0.5, board_area.position.y + 120)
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


## 판에서 점수·정보가 바뀌었을 때: 한 화면에 한 번만 다시 그려요 (합칠 때마다 두세 번씩 배치까지 다시 해서 움찔했음) [2026-12-18]
var _paint_wait := false
func _paint_soon() -> void:
	if _paint_wait:
		return
	_paint_wait = true
	_paint_now.call_deferred()


func _paint_now() -> void:
	_paint_wait = false
	_paint_info(_lay_h != GameCore.H)


func _paint_info(lay := true) -> void:
	if core.mode == "stage":
		var st: Dictionary = core.stages[core.stage_idx]
		match str(st["goal"]):
			"score":
				goal_name = "목표 점수"
				goal_val = "%s / %s" % [GameCore.score_text(core.score), GameCore.score_text(int(st["v"]))]
			"tier":
				goal_name = "목표 · " + GameCore.num_text(int(st["t"])) + " 만들기"
				# [자동 결정 2026-12-14 04시] 아직 합친 적 없으면(단계 0) 「1」 대신 「0」 — 숫자 몰랑이에 1 은 없어요
				goal_val = "%s / %s" % [_tier_txt(core.board_tier), GameCore.num_text(int(st["t"]))]
			"up":
				goal_name = "목표 · 대기줄 합치기"
				goal_val = "%d / %d" % [mini(core.up_count, int(st["v"])), int(st["v"])]
			_:
				goal_name = "목표 · 대기줄에서 " + GameCore.num_text(int(st["t"]))
				goal_val = "%s / %s" % [_tier_txt(core.up_tier), GameCore.num_text(int(st["t"]))]
	hud.refresh()
	if lay: _layout()


func _tier_txt(t: int) -> String:
	return "0" if t <= 0 else GameCore.num_text(t)


# ───────────────────────── 흐름 ─────────────────────────

func _apply_daily() -> void:
	var dl := {}
	for k in ITEM_NAMES:
		dl[k] = (Save.daily_left(k) if Save.endless_open(k) else 0) + Save.bag_count(k)
	core.daily_left = dl


func start_endless(resume := true, big := 0) -> void:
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
		run_made = {}      # 판 도중 「다시 시작」하면 앞 판에서 만든 수가 결과 카드 바에 섞이던 것 [2026-12-17 02시]
		if big > 0:
			core.place_big(big)
			_toast("%s 몰랑이와 시작! 하나 더 만들면 %s" % [GameCore.num_text(big), GameCore.num_text(big + 1)])
		_mol_items()
	_close_overlays()
	_paint_info()
	hint_lbl.visible = not bool(Save.d["seen_hint"])
	if not Save.d["guides"].has("endless"):
		show_guide("endless", func(): pass)
	tut.arm()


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
	var msg := []
	if got.size() > 0:
		msg.append("몰랑이 덕분에 %s +1!" % ", ".join(got))
	# 연구 「출발 선물」: 열린 아이템 중 하나 +1 (확률은 economy.json research, 무한 모드 새 판만)
	var opened: Array = ITEM_NAMES.keys().filter(func(k): return Save.endless_open(k))
	if not opened.is_empty() and randf() * 100.0 < Save.research_val("item"):
		var k: String = opened[randi() % opened.size()]
		core.daily_left[k] = int(core.daily_left.get(k, 0)) + 1
		mol_extra[k] = int(mol_extra.get(k, 0)) + 1
		msg.append("출발 선물 · %s +1!" % ITEM_NAMES[k])
	if msg.size() > 0:
		core.refresh_items()
		_toast("\n".join(msg))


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
	_close_overlays()
	_paint_info()
	hint_lbl.visible = false
	_toast("오늘의 판 · %s\n%s" % [Save.league.rule()["n"], Save.league.rule()["d"]])


## 판에서 숫자를 만들 때마다: 도감 기록 (처음 만든 숫자면 젤리 보상)
var run_made := {}      # 이 판에서 만든 숫자 {단계: 횟수} — 결과 카드의 「데려오기」 바가 얼마나 찼는지


func _on_made(t: int, shiny: bool) -> void:
	var first := not Save.dex_has(t)
	var r := Save.dex_add(t, shiny)
	if Save.Grow.on():
		run_made[t] = int(run_made.get(t, 0)) + 1
		if Save.mol_lv(t) == 0 and int(Save.dex().get(str(t), {}).get("n", 0)) == Save.mol_need(t, 0):
			_toast("%s 바가 다 찼어요! 홈에서 데려와요" % GameCore.num_text(t))
			Save.buzz(40)
		elif shiny and int(Save.dex().get(str(t), {}).get("s", 0)) == 1:
			_toast("반짝이 %s 몰랑이를 처음 만들었어요!" % GameCore.num_text(t))
		return
	if first and t >= Save.DEX_FROM and t <= Save.DEX_TO and t >= 4:
		_toast("도감에 %s 몰랑이 등록!%s" % [GameCore.num_text(t), (" 젤리 +%d" % r) if r > 0 else ""])
	elif shiny and int(Save.dex().get(str(t), {}).get("s", 0)) == 1:
		_toast("반짝이 %s 몰랑이를 도감에 등록했어요!" % GameCore.num_text(t))


func start_stage(i: int) -> void:
	i = clampi(i, 0, core.stages.size() - 1)
	# 하루 입장 횟수 (처음 안내 중인 1단계는 빼고)
	# 처음 5단계(첫 퀘스트)까지는 횟수를 안 써요
	if Save.stage_cap_on() and int(Save.d["prog"]) >= 5 and str(Save.d.get("onb", "")) != "stage" and not Save.use_stage_entry():
		show_menu()
		_toast("오늘 입장 %d번을 다 썼어요" % Save.STAGE_DAILY + ("" if Save.gem_off() else " · 보석 %d개로 1번 더 들어갈 수 있어요" % Save.STAGE_ENTRY_GEM))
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
	run_made = {}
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
	if g == "low" and not Save.feat("stage_sensor_rule", true):
		g = null      # 반원이 안 내려오는 설정이면 안내도 없음
	if g and not Save.d["guides"].has(g):
		show_guide(g, func(): _show_mission(i))
	else:
		_show_mission(i)
	tut.arm()


func _close_overlays() -> void:
	card.visible = false
	menu.visible = false
	guide.visible = false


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
		Save.d["best"] = maxi(int(Save.d["best"]), core.best)      # 판 중간에 나가도 최고 점수는 바로 남겨요 (PR #7 옮김)
		Save.save()


func _notification(what: int) -> void:
	# 웹은 탭을 바꾸거나 화면을 끌 때 창 포커스 아웃(WM_WINDOW_FOCUS_OUT)으로 알려 줘요 (PR #7 옮김)
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_cancel_drag()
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
	labels[0].text = "스테이지 %d%s" % [i + 1, " · 고비" if jump else ""]
	labels[0].add_theme_color_override("font_color", Color("#5b3fb8") if jump else Mol.Cool.INK)      # 밝은 카드로 바뀐 뒤 크림색 글이 안 보였어요 (12-19)
	labels[1].text = core.goal_text(st)
	var has_items := false
	for k in core.item_at:
		if i + 1 >= int(core.item_at[k]):
			has_items = true
	labels[2].text = ("던지기 %d번" % int(st["throws"]) if int(st["throws"]) else "던지기 무제한") + (" · 아이템 각 1번" if has_items else "")
	mission.reset_size()
	mission.position.x=(size.x-mission.size.x)*0.5
	mission.visible = true
	mission.modulate.a = 1
	mission_t = 2.9
	_toast_clear()


func _toast(text: String) -> void:
	toast_lbl.text = Mol.keep(text)
	toast_lbl.visible = true
	# 긴 글(「오늘의 판 · 규칙 — 설명」)이 화면 밖으로 나가지 않게: 한 줄로 안 들어가면 화면 폭 안에서 줄바꿈
	toast_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	toast_lbl.custom_minimum_size.x = 0
	var max_w := size.x - 48
	if toast_lbl.get_minimum_size().x > max_w:
		toast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		toast_lbl.custom_minimum_size.x = max_w
	toast_lbl.reset_size()
	# 처음 안내 글이 떠 있으면 그 위쪽(대기줄 아래)에, 아니면 판 가운데쯤
	var ty := 0.22 if hint_lbl.visible else 0.55
	toast_lbl.position = Vector2((size.x - toast_lbl.size.x) / 2, board_area.position.y + board_area.size.y * ty)
	_toast_clear()
	toast_t = 1.65


## 스테이지를 시작할 때 뜨는 목표 카드와 알림이 같은 자리라 알림 글 가운데가 가려졌어요 → 알림을 카드 바로 아래로 (12-20 QA)
func _toast_clear() -> void:
	if mission.visible and toast_lbl.visible:
		var m := Rect2(mission.position, mission.size * mission.scale)
		if m.grow(8).intersects(Rect2(toast_lbl.position, toast_lbl.size)):
			toast_lbl.position.y = m.end.y + 16




func _paint_items() -> void:
	hud.refresh_items()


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
			if core.hammer_left > 0 and not core.over and core.clear_t <= 0:
				core.hammer_armed = not core.hammer_armed
				_toast("판 안의 숫자를 눌러요" if core.hammer_armed else "뿅망치를 내려놨어요")
		"tilt":
			if core.do_tilt():
				_spend("tilt", endless)
		"x2":
			if core.x2_left > 0 and not core.over and core.clear_t <= 0:
				core.x2_armed = not core.x2_armed
				_toast("다음에 던지는 숫자가 별이 돼요" if core.x2_armed else "별을 내려놨어요")
	_paint_items()


# ───────────────────────── 입력 ─────────────────────────

func _cancel_drag() -> void:
	if dragging:
		dragging = false
		core.release(false)


func _aim_at(pos: Vector2) -> void:
	var offset := (pos - drag_start).rotated(-board_area.rotation)
	var distance := offset.length() * board_zoom / maxf(board_scale, 0.001)
	var dead_zone := 9.0 if core.bead_phys else 12.0
	var full := 146.0 if core.bead_phys else 162.0
	core.pull = clampf(inverse_lerp(dead_zone, full, distance), 0.0, 1.0)
	core.aim = atan2(offset.x, offset.y) if core.pull > 0 else 0.0


func _gui_input(e: InputEvent) -> void:
	_board_input(e)


## e.position 은 화면(이 Control) 좌표
func _board_input(e: InputEvent, from_tut := false) -> void:
	if ad_wait or input_guard > 0 or hud.modal or card.visible or guide.visible or menu.visible or (tut.blocking() and not from_tut):
		_cancel_drag()
		return
	if e is InputEventMouseButton and e.canceled:
		_cancel_drag()
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		var lp: Vector2 = (board_area.get_transform().affine_inverse() * e.position) / board_scale     # 기울여 돌아간 판도 정확히
		if e.pressed:
			if core.over or core.clear_t > 0 or dragging:
				return
			if core.hammer_armed:
				if core.hammer_at(lp.x, lp.y) if Rect2(Vector2.ZERO, board_area.size).has_point(lp * board_scale) else false:     # 판이 기울어 돌아가 있어도 판 안인지 정확히 (PR #5 옮김)
					_spend("hammer", core.mode == "endless")
					_paint_items()
				return
			if core.grab(lp.x):
				mission_t = 0.0
				mission.hide()
				dragging = true
				drag_start = e.position
				Save.buzz(8)
		else:
			if dragging:
				# 빠른 터치는 중간 이동 이벤트 없이 손을 떼기도 해요.
				_aim_at(e.position)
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
		_aim_at(e.position)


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


const STEP := 1.0 / 60
var _beat_p := 0.0      # 화면 한 장 평균 시간

## 이번 화면에 더할 시간. 화면 주기(60·120Hz)를 재서 딱 떨어지면 들쭉날쭉한 시간 대신 고른 박자로 → 한 장 쉬었다 두 번 움직이는 떨림이 없어요
func _beat(raw: float, dt: float) -> float:
	if not Save.feat("smooth_beat", true):
		return dt
	if _beat_p <= 0.0:
		_beat_p = dt
	if raw < _beat_p * 1.5 and raw > _beat_p * 0.5:
		_beat_p += (raw - _beat_p) * 0.05
	elif raw < _beat_p:
		_beat_p += (raw - _beat_p) * 0.02
	else:
		_beat_p += (minf(raw, 0.05) - _beat_p) * 0.01
	for k in [1, 2]:
		var p: float = STEP / k
		if absf(_beat_p - p) < p * 0.04:
			return minf(0.05, p * maxf(1.0, roundf(raw / p)))
	return dt


func _process(delta: float) -> void:
	if dragging and (hud.modal or card.visible or menu.visible or guide.visible):
		_cancel_drag()
	if hud.modal: return
	if input_guard > 0:
		input_guard -= delta
	tut.tick(delta)
	var dt := minf(0.05, delta)
	if core.tilt_t > 0:
		_read_tilt()
	# 기울이는 만큼 판 전체가 같이 돌아가 보이게 (숫자 각도의 40%)
	board_area.pivot_offset = board_area.size / 2
	var want := deg_to_rad(core.tilt_now * 0.4)
	if absf(board_area.rotation - want) > 0.0005:
		board_area.rotation = lerpf(board_area.rotation, want, minf(1.0, dt * 8.0))
	if not card.visible and not menu.visible and not guide.visible and not tut.blocking():
		acc += _beat(delta, dt)
		# 밀린 시간 따라잡기: 계산이 무거울 땐(숫자가 많을 때) 한 프레임에 한 번만.
		# 예전엔 최대 3번 → 느린 기기에서 한 프레임이 3배로 길어지고 또 밀려서 점점 뚝뚝 끊겼어요.
		var cap := 1 if sim_ms > 3.0 else 2      # 무거우면 따라잡기 안 함 (느린 폰에서 끊김이 몰리던 것)
		var steps := 0
		while acc >= STEP - 0.0001 and steps < cap:
			var t0 := Time.get_ticks_usec()
			core.sim_step(1.0 / 60)
			var elapsed := (Time.get_ticks_usec() - t0) / 1000.0
			sim_ms += (elapsed - sim_ms) * 0.1
			acc -= STEP
			steps += 1
			if elapsed > 5.0:
				break  # 합체 등으로 이번 계산이 무거웠으면 같은 화면에서 한 번 더 돌리지 않아요.
		# [2026-12-18] 밀린 한 번 치 넘는 시간만 버려요. 예전엔 남은 시간을 다 버려서(acc = 0) 숫자가 많아지면
		# 화면 두 번에 한 번만 움직이고 게임이 약 0.6배로 느려졌어요 — 쌓이면 버벅이던 가장 큰 까닭
		if not Save.feat("smooth_beat", true):
			if steps >= cap: acc = 0
		else:
			acc = clampf(acc, 0.0, STEP)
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
	var pool: Array = GOAL_ITEMS.filter(func(x): return Save.endless_open(x))      # 열린 아이템만
	if pool.is_empty():
		return
	while core.score >= endless_goal(core.got_items) and core.got_items < ENDLESS_GOAL_MAX:
		var it: String = pool[randi() % pool.size()]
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
	var pool: Array = Save.items_unlocked()      # 아직 안 열린 아이템은 안 줘요 (10단계까지는 아이템 없음)
	var out: Array = []
	if pool.is_empty():
		return out
	for k in n:
		var it: String = pool[randi() % pool.size()]
		Save.d["bag"][it] = Save.bag_count(it) + 1
		out.append(it)
	Save.save()
	return out


# ───────────────────────── 결과 ─────────────────────────

var ad_wait := false      # 전면 광고를 기다리는 동안 (판을 누를 수 없음)


func _on_finished(kind: String, reason: String) -> void:
	dragging = false
	Bgm.set_scene("result")
	if core.mode == "endless":
		Save.d["run"] = {}
	# 전면 광고를 봐도 되는 판: 무한 모드를 끝냈거나 스테이지를 깼을 때만. 실패한 스테이지(바로 다시 하고 싶은 때) · 오늘의 판 · 최고 기록 · 바가 다 찬 판(축하할 때)은 안 떠요
	var good: bool = kind == "clear" or core.mode == "endless"
	if core.mode == "endless" and core.big_start == 0 and core.score > int(Save.d["best"]):
		good = false
	if Save.Grow.on() and run_made.keys().any(func(t): return Save.mol_lv(t) == 0 and Save.mol_block(t) == ""):
		good = false
	if kind == "clear":
		_stage_clear()
		_shiny_unlocked()       # 스테이지 고비(SHINY_STAGE)를 깼으면 반짝이 열림
	else:
		_game_over(reason)
	if kind == "clear" or core.mode != "stage":      # 오늘 첫 판 선물 상자 (스위치 growth_econ)
		if Save.box_gift("play") > 0:
			_toast("오늘 첫 판 선물! 상자 1개를 받았어요")
	if Save.monet.full_due(good):
		# 결과 카드 전에: 판이 끝난 걸 볼 틈(1초)을 주고 광고 → 닫히면 결과 카드. 보상·기록은 위에서 이미 저장됨
		card.visible = false
		ad_wait = true
		await get_tree().create_timer(Save.econ_f("ad_full", "delay", 1.0)).timeout
		Save.monet.full_show(func():
			ad_wait = false
			card.visible = true
			_fit_card())


func _game_over(reason: String) -> void:
	card_stars.text = ""
	var prev_best := int(Save.d["best"])
	if core.mode == "stage":
		var st: Dictionary = core.stages[core.stage_idx]
		var top := GameCore.num_text(core.top_tier())
		if ResultCard.on():
			card_rowdata = [{"ic": "chart", "k": "가장 큰 숫자", "v": top}, {"ic": "medal", "k": "목표", "v": core.goal_text(st)}]
			_show_card("게임 종료", top, reason, "", "다시 하기", true)
		else:
			_show_card(reason, top, "목표 " + core.goal_text(st) + " · 가장 큰 숫자 " + top, "", "다시 하기", true)
		card_act = "retry"
		Snd.sfx("jg_game_over")
	elif core.mode == "daily":
		var rw: String = Save.league.finish_daily(core.score)
		var stk: int = Save.league.streak()
		if ResultCard.on():
			card_rowdata = [{"ic": "chart", "k": "점수", "v": GameCore.score_text(core.score)}, {"ic": "medal", "k": "가장 큰 숫자", "v": GameCore.num_text(core.max_tier)}]
		_show_card("게임 종료" if ResultCard.on() else reason, GameCore.score_text(core.score), (reason + "\n" if ResultCard.on() else "") + "오늘의 판 · %s · 가장 큰 숫자 %s%s\n랭킹에서 다른 사람 점수와 비교해 봐요" % [Save.league.rule()["n"], GameCore.num_text(core.max_tier), (" · %d일 연속" % stk) if stk > 1 else ""], rw, "홈으로", false)
		card_act = "home"
		Snd.sfx("jg_game_over")
	else:
		# 각성한 몰랑이 능력: 최종 점수 +%
		var mb := int(core.score * Save.mol_bonus("score") / 100.0)
		if mb > 0:
			core.score += mb
			if core.big_start == 0: core.best = maxi(core.best, core.score)
			hud.refresh()
		if core.big_start == 0:      # 최고 몰랑이와 시작한 판은 랭킹·최고 기록에 안 올려요
			Save.league.submit_week(core.score)
			Save.d["best"] = maxi(int(Save.d["best"]), core.best)
		# 징글: 최고 기록이면 jg_new_record (파일이 있을 때만 소리)
		Snd.sfx("jg_new_record" if core.score > prev_best and core.score > 0 and core.big_start == 0 else "jg_game_over")
		Save.bump("endless")
		var reward := ""
		var j := 0
		if int(Save.d.get("erew_rid", -1)) == core.run_id:
			reward = "이 판 보상은 이미 받았어요"
		elif Save.endless_paid_left() > 0:
			Save.d["erew_rid"] = core.run_id      # 같은 판 보상은 한 번만 (홈·목록·이어 하기 어디로 나가도)
			j = int(Save.endless_jelly(core.score, core.board_sobo, core.bead_phys != null) * (1.0 + (Save.mol_bonus("jelly") + Skins.ab("ejelly")) / 100.0))
			# 끝까지 한 판 보너스 (정상 종료 + 발사 20번·1,000점 이상, 같은 하루 5판·판당 1번 안에서) [GPT #19 승인 2026-12-07]
			var jb: int = Save.endless_bonus(core.score, core.thrown)
			j += jb
			# [자동 결정 2026-12-12 06시] 젤리 0 판은 하루 보상 판 횟수를 안 써요 (스위치 erew_zero_free, 끄면 예전처럼 씀) — 야간 QA PR #28 남김
			var count_play: bool = j > 0 or not Save.feat("erew_zero_free", true)
			if count_play:
				var e: Dictionary = Save.d["erew"]
				if e.get("day", "") != Save.kst_day():
					e = {"day": Save.kst_day(), "n": 0}
				e["n"] = int(e["n"]) + 1
				Save.d["erew"] = e
			Save.add_jelly(j)
			Save.d["last_reward"] = j
			x2_jelly = j
			if j > 0:
				reward = "보상 젤리 +%d" % j + (" (끝까지 한 판 +%d)" % jb if jb > 0 else "")
				# [자동 결정 2026-12-16 04시] 하루 보상 판이 몇 번 남았는지 결과 카드에서 바로 보이게 (예전엔 다 쓴 뒤에야 알았어요)
				reward += "\n오늘 보상 판 %d번 남음" % Save.endless_paid_left() if Save.endless_paid_left() > 0 else "\n오늘 보상 판을 다 썼어요"
			elif not count_play:
				reward = "보상 판은 안 썼어요 (오늘 %d번 남음)" % Save.endless_paid_left()
			else:
				reward = ""
		else:
			reward = "오늘 보상 판(%d번)을 다 썼어요" % Save.endless_paid_max()
		Save.save()
		card_idle = IdleLink.text(j)
		if ResultCard.on():
			card_rowdata = [{"ic": "chart", "k": "점수", "v": GameCore.score_text(core.score)}, {"ic": "medal", "k": "최고 기록", "v": GameCore.score_text(core.best)}]
			_show_card("게임 종료", GameCore.score_text(core.score), "%s · 가장 큰 숫자 %s%s" % [reason, GameCore.num_text(maxi(core.max_tier, core.big_start)) + ("\n%s 몰랑이와 시작한 판 · 최고 기록엔 안 올라요" % GameCore.num_text(core.big_start) if core.big_start > 0 else ""), ("\n몰랑이 보너스 +%s" % GameCore.score_text(mb)) if mb > 0 else ""], reward, "다시 하기", false)
		else:
			_show_card(reason, GameCore.score_text(core.score), "최고 기록 %s · 가장 큰 숫자 %s%s" % [GameCore.score_text(core.best), GameCore.num_text(core.max_tier), ("\n몰랑이 보너스 +%s" % GameCore.score_text(mb)) if mb > 0 else ""], reward, "다시 하기", false)
		card_act = "retry"
		if core.score > prev_best and core.big_start == 0: hud.show_dialog(6,GameCore.score_text(maxi(core.best, core.score)))      # 되돌리기로 점수가 줄면 저장된 최고 기록과 다른 숫자가 뜨던 것 [2026-12-16 03시]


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
	var replay_out := false
	if not first and not Save.stage_cap_on() and not Save.use_replay_reward():
		j = 0      # 입장 제한이 없는 대신 다시 깨기 젤리는 하루 5번까지
		replay_out = true
	Save.add_jelly(j)
	Save.bump("stage_win")      # 오늘의 미션 「스테이지 깨기」 (F6)
	Snd.sfx("jg_stage_clear")
	var throws0 := int(st["throws"])
	var stars0 := 3
	if throws0:
		stars0 = 3 if core.throws_left >= throws0 * 0.3 else (2 if core.throws_left >= throws0 * 0.12 else 1)
	var gift := _stage_items(i, first, stars0)
	var extra := ""
	if first and not Save.Revive.on():
		var n := i + 1
		for k in core.endless_at:
			if int(core.endless_at[k]) == n:
				extra += "\n새 아이템 「%s」 해금!" % ITEM_NAMES[k]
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
		note += "\n퀘스트 완료! 「%s」 · 홈에서 보상을 받아요" % Save.quest_cur()["t"]
	card_idle = IdleLink.text(j)
	var ttl := "모든 단계를 깼어요!" if last else "클리어!"
	if ResultCard.on():
		# 피그마 15: 큰 기록 줄 하나(그림 · 이름 · 큰 민트 숫자 · 남은 던지기) — 나머지 안내만 아래 글로
		card_rowdata = [{"ic": "medal", "k": "목표 달성" if st["goal"] == "tier" else "점수", "v": big, "big": true,
			"sub": ("던지기 %d번 남기고 성공" % core.throws_left) if throws else ""}]
		note = note.substr(note.find("\n") + 1) if note.find("\n") >= 0 and throws else ("" if throws else note)
		if not last:
			ttl = "스테이지 완료!"
	_show_card(ttl, big, note,
		("오늘 다시 깨기 보상 %d번을 다 받았어요" % Save.STAGE_DAILY) if replay_out else (("첫 클리어 " if first else "다시 깨기 ") + "젤리 +%d" % j + (" · 아이템 %d개" % gift.size() if gift.size() > 0 else "")), "목록으로" if last else "다음 단계 · %d" % (i + 2), not last)
	card_act = "menu" if last else "next"
	card_retry.visible = true
	if ResultCard.on():
		ResultCard.links_fix(self)


func _show_card(title: String, big: String, note: String, reward: String, main: String, with_menu: bool) -> void:
	if core.mode == "stage":
		var i: int = core.stage_idx
		var jump := i >= 24 and (i + 1) % 5 == 0
		card_head.text = "스테이지 %d%s" % [i + 1, " · 고비" if jump else ""]
	elif core.mode == "daily":
		card_head.text = "오늘의 판"
	else:
		card_head.text = "무한 모드"
	card_hero.texture=Mol.reward(14 if title in ["클리어!","모든 단계를 깼어요!","스테이지 완료!"] else 13)
	card_title.text = title
	card_big.text = big
	card_note.text = Mol.keep(note)
	card_stars.visible = card_stars.text != ""
	for c in card_chips.get_children():
		c.queue_free()
	if reward != "":
		var chip := PanelContainer.new()      # 피그마 31: 민트 보상 줄
		chip.add_theme_stylebox_override("panel", Mol.sb(Color("#8FF5D8"), Color(0, 0, 0, 0), 22, Vector2(24, 14), 0))
		chip.custom_minimum_size.x = 516
		var cl := Mol.lbl(Mol.keep(reward), 24, Mol.MINT_TEXT, "b")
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
	if x2_jelly > 0 and Save.res_x2_left() > 0 and Save.monet.available():
		_add_x2(x2_jelly)
	x2_jelly = 0
	card_chips.visible = reward != ""
	card_idle = ""
	card_main.text = main
	card_retry.visible = main != "다시 하기" and core.mode != "daily"     # card_act 는 이 함수가 끝난 뒤에 정해져서(앞 판 값) 여기서 보면 안 돼요
	card_menu.visible = true
	card_links.visible = core.mode != "daily"      # 오늘의 판은 「홈으로」 하나만
	if ResultCard.on():
		ResultCard.paint(self, title in ["클리어!", "모든 단계를 깼어요!", "스테이지 완료!"], card_rowdata)
		ResultCard.links_fix(self)
	card_rowdata = []
	card.visible = true
	var cp: Control = card.get_child(0)
	cp.reset_size()
	# 긴 안내 글(「이제 무한 모드에서 … 무료로」)은 글을 바꾼 그 프레임엔 줄바꿈 전 폭으로 재져서
	# 카드가 1100 넘게 넓어진 채 오른쪽 화면 밖으로 밀렸어요 → 다음 프레임에 한 번 더 줄이고 가운데로
	_fit_card.call_deferred()


var x2_jelly := 0      # 이 판에서 번 젤리 (결과 카드의 「광고 보고 2배」가 쓰고 비워요)


## 결과 카드 보상 줄 옆: 광고 보고 이번 젤리 2배 [사용자 요청 2026-12-16] — 하루 economy.json ad_x2.per_day 번
func _add_x2(j: int) -> void:
	for c in card_chips.get_children():      # 보상 글 칸은 왼쪽 반으로
		if c is PanelContainer and not c.is_queued_for_deletion():
			c.custom_minimum_size.x = 274
			for l in c.find_children("*", "Label", true, false):
				l.custom_minimum_size.x = 226
				l.add_theme_font_size_override("font_size", 21)
	var b := Mol.btn("", "sec", 24)
	b.name = "X2Btn"
	preload("res://scripts/ui/store_art.gd").skin(b, false)
	b.add_theme_font_size_override("font_size", 25)
	b.custom_minimum_size = Vector2(236, 96)
	b.text = ("무료로" if Save.monet.has_no_ads() else "광고 보고") + "\n젤리 +%d 더" % Save.res_x2_jelly(j)
	b.pressed.connect(func():
		if input_guard > 0:      # 「최고 기록!」 창의 「확인」을 두 번 누르면 바로 뒤에 있는 이 버튼이 눌려 광고가 열리던 것
			return
		b.disabled = true
		Save.monet.rewarded(func(ok: bool):
			if not is_instance_valid(b): return
			var got := Save.res_x2_take(j) if ok else 0
			if got > 0:
				b.text = "젤리 +%d\n받았어요!" % got
				preload("res://scripts/ui/grow_pick.gd").result_row(self, card_main.text == "친구 데려오기")      # 젤리가 늘었으니 키울 친구도 다시
				_fit_card()
				Snd.sfx("ui_reward")
				Save.buzz(30)
			else:
				b.disabled = false
				_toast("광고를 불러오지 못했어요")))
	card_chips.add_child(b)


func _fit_card() -> void:
	var cp: Control = card.get_child(0)
	for k in 2:      # 줄바꿈 글 높이·폭이 자리 잡을 때까지 두 프레임 기다려요
		await get_tree().process_frame
		if not is_instance_valid(cp) or not card.visible:
			return
	var gp := cp.find_child("GrowPick", true, false) as Control
	if gp and cp.get_combined_minimum_size().y > card.size.y:      # 가로 화면처럼 낮아서 카드가 넘치면 「키우기」 줄부터 빼요
		gp.visible = false
	cp.size = cp.get_combined_minimum_size()
	cp.position = ((card.size - cp.size) / 2.0).max(Vector2.ZERO)


func _on_card_main() -> void:
	if card_swap:
		go_home()
	else:
		card_run()


func card_run() -> void:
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
		Save.league.finish_daily(core.score)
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
	mission.visible = false      # 앞 단계 목표 카드가 안내 창 뒤에 비치지 않게
	if GuideCard.on():
		GuideCard.build(self, g, k, _guide_ok.bind(k, done))
		guide.visible = true
		return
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
	Mol.ribbon(tt)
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
	var ok := Mol.btn("해 볼게요!", "glow", 30)
	ok.custom_minimum_size = Vector2(516, 96)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.pressed.connect(_guide_ok.bind(k, done))
	v.add_child(ok)
	guide.visible = true


func _guide_ok(k: String, done: Callable) -> void:
	if not guide.visible:
		return      # 두 번 들어온 터치
	var arr: Array = Save.d["guides"]
	if not arr.has(k):
		arr.append(k)
	Save.save()
	guide.visible = false
	done.call()


## 성능 측정용 (주소 끝 #bench): 막 던지며 1200프레임 물리만 돌리고 결과를 window.__bench 에
func _bench() -> void:
	Save.d["guides"] = ["endless"]
	core.mode = "endless"
	_apply_daily()
	core.use_native = str(JavaScriptBridge.eval("location.hash")) != "#benchgd"     # 판 물리 C++ 끄고 비교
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
	JavaScriptBridge.eval("window.__bench = '%s %.2f ms/step, worst %.1f ms, blobs %d'" % ["C++" if core.nat else "GDScript", ms, worst / 1000.0, core.blobs.size()])


## 웹 버전 「저장 백업」 코드 붙여넣기 (브라우저 입력 창)
func _import_web() -> void:
	var js := "(function(){var c=prompt('원래 몰랑팝 → 스테이지 목록 → 「저장 백업」에서 복사한 코드를 붙여 넣어 주세요');if(!c)return '';try{return decodeURIComponent(escape(atob(c.trim())));}catch(e){return 'ERR';}})()"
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
