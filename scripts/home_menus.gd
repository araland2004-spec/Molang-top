extends Node
## 홈 화면의 창들: 몰랑이 도감 · 랭킹(주간 리그·오늘의 판) · 퀘스트 · 음악 · 설정 · 말풍선 · 처음 안내

const GameCore := preload("res://scripts/game_core.gd")
const MolIcon := preload("res://scripts/ui/mol_icon.gd")

var main: Node3D
var ui: Control
var sheet: Control
var dev_taps := 0
var rank_tab := "week"
var page_tab := ""
var hud_hidden: Array = []      # 피그마 페이지가 잠깐 숨긴 위·아래 줄 (닫을 때 다시 보여요)
## 숫자 몰랑이 이름 (도감 카드) — 2, 4, 8 ... 순서
const NUM_NAMES := ["꼬물이", "찹쌀", "두부", "말랑이", "모찌모찌", "토실이", "몽실", "콩순", "라떼", "망고", "감자칩", "만두", "방울이", "구름빵", "솜사탕", "별사탕", "몰랑왕"]


static func num_name(t: int) -> String:
	return NUM_NAMES[clampi(t - 1, 0, NUM_NAMES.size() - 1)]


static func rarity(t: int) -> int:
	return 1 if t <= 4 else (2 if t <= 8 else (3 if t <= 11 else 4))


func setup(m: Node3D, ui_root: Control) -> void:
	main = m
	ui = ui_root


# ───────────────────────── 창 공통 ─────────────────────────

func close_sheet() -> void:
	if sheet:
		main.hud_blocks.erase(sheet)
		sheet.queue_free()
		sheet = null
	main.shop_panel = null
	for c in hud_hidden:
		if is_instance_valid(c):
			c.visible = true
	hud_hidden.clear()
	if page_tab != "":
		page_tab = ""
		main.set_page("")
	main.refresh_ui()


## 시안 페이지: 위 리본 제목 + 큰 딥틸 판 (아래 탭은 그대로 보여요). 내용 전체가 안에서 스크롤돼요.
## fig: 피그마 판 그림(q_panel · s_panel …)을 쓰면 위 리본 대신 판 안에 제목이 들어가고, 위 프로필·재화 줄은 숨겨요.
## full: 아래 탭까지 숨기고 화면 전체를 써요 (피그마 06 상점)
func _page(title: String, tab: String, icon: String, fig := "", full := false) -> VBoxContainer:
	if sheet:
		main.hud_blocks.erase(sheet)
		sheet.queue_free()
		sheet = null
	page_tab = tab
	# 말풍선 등이 위·아래 줄을 숨겼어도 페이지에선 다시 보여요
	for c in main.hud_groups:
		if is_instance_valid(c):
			c.visible = true
	hud_hidden.clear()
	if fig != "":
		for i in mini(3, main.hud_groups.size()):
			hud_hidden.append(main.hud_groups[i])
		if full and main.hud_groups.size() > 0:
			hud_hidden.append(main.hud_groups[main.hud_groups.size() - 1])
		for c in hud_hidden:
			if is_instance_valid(c):
				c.visible = false
	main.set_page(tab)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)
	# 아래 탭(bot)보다 밑에 깔아서 탭은 계속 눌려요
	var bot: Control = main.crow_node.get_parent() if is_instance_valid(main.crow_node) else null
	if bot:
		ui.move_child(root, bot.get_index())
	sheet = root
	var r: Rect2 = main.page_rect()
	if fig != "":
		var vh: float = ui.size.y
		r = Rect2(18, 50, ui.size.x - 36, (vh - 100) if full else (r.end.y - 50))
	var p := PanelContainer.new()
	var st: StyleBox = Mol.card(40)
	if fig != "":
		st = Mol.fig_sb(fig, 64, Vector2(30, 34))
	else:
		st.content_margin_top = 58
		st.content_margin_left = 26
		st.content_margin_right = 26
		st.content_margin_bottom = 24
	p.add_theme_stylebox_override("panel", st)
	p.position = r.position
	p.size = r.size
	p.custom_minimum_size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(p)
	main.hud_blocks.append(p)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = 12
	p.add_child(sc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	if fig != "":
		p.modulate.a = 0.0
		p.create_tween().tween_property(p, "modulate:a", 1.0, 0.18)
		return v
	# 리본 제목 (판 위 가장자리에 걸쳐요)
	var rb := PanelContainer.new()
	var rsb := Mol.bevel(Mol.sb(Color("#0E2C31"), Color(0, 0, 0, 0), 999, Vector2(34, 10)), Color(0.02, 0.08, 0.09, 0.6), Color(0.494, 0.941, 0.784, 0.7))
	rb.add_theme_stylebox_override("panel", rsb)
	rb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rh := HBoxContainer.new()
	rh.add_theme_constant_override("separation", 10)
	rb.add_child(rh)
	var ic := TextureRect.new()
	ic.texture = Mol.art(icon.substr(4), 0) if icon.begins_with("art:") else Mol.art_up(icon, 1.0)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(44, 44)
	rh.add_child(ic)
	rh.add_child(Mol.lbl(title, 34, Mol.CREAM, "b"))
	root.add_child(rb)
	(func():
		rb.position = Vector2(r.position.x + (r.size.x - rb.size.x) / 2, r.position.y - rb.size.y * 0.45)).call_deferred()
	# 닫기 X (홈으로)
	var x := Mol.close_btn(76)
	x.position = Vector2(r.end.x - 86, r.position.y - 30)
	x.pressed.connect(close_sheet)
	root.add_child(x)
	main.hud_blocks.append(x)
	p.modulate.a = 0.0
	p.position.y += 30
	var tw := p.create_tween().set_parallel()
	tw.tween_property(p, "modulate:a", 1.0, 0.18)
	tw.tween_property(p, "position:y", r.position.y, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return v


func _sheet(title: String, width := 640, img := "") -> VBoxContainer:
	close_sheet()
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.16, 0.2, 0.55) if img != "" else Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.offset_left = -2000      # 폴더블: 가운데 780 폭 밖까지 어둡게
	dim.offset_right = 2000
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(dim)
	main.hud_blocks.append(dim)
	sheet = dim
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Mol.fig_sb(img, 64, Vector2(40, 40)) if img != "" else Mol.card(40))
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.custom_minimum_size = Vector2(minf(width, ui.get_viewport_rect().size.x - 32), 0)
	dim.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	if title != "":
		v.add_child(Mol.title_lbl(title, 36))     # 피그마 창 제목: 가운데 흰 굵은 글씨
	p.scale = Vector2.ONE * 0.94
	p.modulate.a = 0.0
	(func():
		p.pivot_offset = p.size / 2
		var tw := p.create_tween().set_parallel()
		tw.tween_property(p, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "modulate:a", 1.0, 0.14)).call_deferred()
	return v


func _wrap(text: String, size := 20, col: Color = Mol.TEXT_SUB, width := 560) -> Label:
	var l: Label = main._label(text, size, col, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = minf(width, ui.get_viewport_rect().size.x - 110)
	return l


func _close_btn(v: VBoxContainer) -> void:
	if page_tab != "":
		return      # 페이지는 위 X·아래 탭으로 닫아요
	var cb: Button = main._px_btn("닫기", main.C_CREAM, 22)
	cb.pressed.connect(close_sheet)
	v.add_child(cb)


func _scroll(v: VBoxContainer, h: float) -> VBoxContainer:
	if page_tab != "":
		# 페이지는 통째로 스크롤돼서 안쪽 스크롤은 안 만들어요
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", 6)
		v.add_child(box)
		return box
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size.y = minf(h, ui.get_viewport_rect().size.y * 0.5)
	sc.scroll_deadzone = 12
	v.add_child(sc)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 6)
	sc.add_child(inner)
	return inner


func notice(title: String, text: String, ok: String, cb: Callable) -> void:
	var v := _sheet(title, 600)
	v.add_child(_wrap(text, 22))
	var b: Button = main._px_btn(ok, main.C_YELLOW, 24)
	b.pressed.connect(func():
		close_sheet()
		cb.call())
	v.add_child(b)


func ask_name(title: String, def: String, cb: Callable) -> void:
	if OS.has_feature("web"):
		var r = JavaScriptBridge.eval("prompt(%s, %s)" % [JSON.stringify(title), JSON.stringify(def)])
		var nm := str(r).strip_edges() if r != null else ""
		cb.call(nm if nm != "" else def)
		return
	var v := _sheet(title, 600)
	var le := LineEdit.new()
	le.text = def
	le.max_length = 10
	le.add_theme_font_size_override("font_size", 26)
	v.add_child(le)
	var b: Button = main._px_btn("좋아요", main.C_YELLOW, 24)
	b.pressed.connect(func():
		var nm := le.text.strip_edges()
		close_sheet()
		cb.call(nm if nm != "" else def))
	v.add_child(b)


# ───────────────────────── 말풍선 ─────────────────────────

func say(lines: Array, done: Callable) -> void:
	close_sheet()
	var ov := Control.new()
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(ov)
	main.hud_blocks.append(ov)
	sheet = ov
	for c in main.hud_groups:
		c.visible = false
	if main.empty_hint:
		main.empty_hint.visible = false
	var p := PanelContainer.new()
	var st := Mol.sb(Mol.PANEL_SOLID, Color(0.494, 0.941, 0.784, 0.22), 36, Vector2(26, 24))
	st.shadow_color = Color(0, 0, 0, 0.35)
	st.shadow_size = 24
	p.add_theme_stylebox_override("panel", st)
	var w := ui.get_viewport_rect().size.x
	p.anchor_left = 0.5 if w > 900 else 0.0
	p.anchor_right = 0.5 if w > 900 else 1.0
	p.offset_left = -380 if w > 900 else 16
	p.offset_right = 380 if w > 900 else -16
	p.anchor_top = 1.0
	p.anchor_bottom = 1.0
	p.offset_bottom = -40
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(p)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 20)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(hb)
	var av: Control = main.face(92)
	av.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hb.add_child(av)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(v)
	v.add_child(Mol.lbl("몰랑이", 22, Mol.AMBER, "b"))
	var tl := Mol.lbl("", 27, Mol.TEXT, "m")
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.custom_minimum_size = Vector2(100, 110)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(tl)
	var nx := Mol.lbl("눌러서 계속 ▸", 18, Mol.TEXT_DIM, "r")
	nx.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	nx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(nx)
	var blink := nx.create_tween().set_loops()
	blink.tween_property(nx, "modulate:a", 0.3, 0.6)
	blink.tween_property(nx, "modulate:a", 1.0, 0.6)
	var state := {"i": 0, "tw": null, "end": false}
	var show_line := func():
		tl.text = str(lines[state["i"]])
		tl.visible_ratio = 0.0
		var tw := tl.create_tween()
		tw.tween_property(tl, "visible_ratio", 1.0, tl.text.length() * 0.035)
		state["tw"] = tw
		main.synth_tone(620 + state["i"] * 40, 760 + state["i"] * 40, 0.06, 0.05)
	ov.gui_input.connect(func(e: InputEvent):
		# 터치·마우스가 둘 다 들어와서 마우스 버튼만 받아요 (한 번 누를 때 두 줄 넘어가던 것)
		var tap: bool = e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT
		if not tap or state["end"]:
			return
		if tl.visible_ratio < 1.0:
			if state["tw"]:
				(state["tw"] as Tween).kill()
			tl.visible_ratio = 1.0
			return
		state["i"] = int(state["i"]) + 1
		if int(state["i"]) >= lines.size():
			state["end"] = true
			if sheet == ov:
				close_sheet()
			done.call()
			return
		show_line.call())
	show_line.call()


# ───────────────────────── 처음 안내 ─────────────────────────
## 이름(랭킹에 보이는 이름) → 첫 퀘스트(스테이지 5단계)로. Save.d["onb"]: "" · name · done

func run_onboarding() -> bool:
	var ob := str(Save.d.get("onb", ""))
	if ob == "done":
		return false
	if ob != "" and ob != "name" and ob != "story":
		Save.d["onb"] = "done"       # 예전 안내(상자·꾸미기) 중이던 사람은 끝난 걸로
		Save.save()
		return false
	Save.d["onb"] = "name"
	Save.save()
	say(["안녕! 나는 몰랑이야.", "같은 숫자 몰랑이를 던져서 합치면 더 큰 몰랑이가 돼.", "새 숫자를 만들 때마다 친구들이 이 섬에 놀러 와!", "먼저 랭킹에 보일 이름을 지어 줄래?"], func():
		ask_name("내 이름 (랭킹에 보여요)", "몰랑", func(nm: String):
			Save.home()["name"] = nm.left(10)
			Save.d["onb"] = "done"
			Save.d["quest"] = 0
			Save.save()
			main.refresh_names()
			say(["「%s」, 반가워!" % Save.home()["name"],
				"섬을 손가락으로 밀면 빙글 돌고, 두 손가락으로 벌리면 커져.",
				"몰랑이를 누르면 좋아해!"], func(): quest_intro(0))))
	return true


# ───────────────────────── 퀘스트 ─────────────────────────

func quest_greet() -> bool:
	if str(Save.d.get("onb", "")) != "done" or not Save.quest_ready():
		return false
	say(["퀘스트를 깼어요! 「%s」" % Save.quest_cur()["t"], "퀘스트 창에서 보석을 받아요."], func(): open_quests())
	return true


func quest_intro(i: int) -> void:
	if i >= Save.QUESTS.size():
		say(["지금 준비된 퀘스트는 여기까지예요!", "오늘의 판과 주간 리그에서 순위를 올려 봐요."], func(): pass)
		return
	var q: Dictionary = Save.QUESTS[i]
	match str(q["kind"]):
		"prog":
			say(["퀘스트: %s!" % q["t"], "스테이지는 판마다 목표가 있는 퍼즐이에요.", "깨면 젤리와 무한 모드에서 쓸 아이템을 받아요."], func(): main._go_game("stage:%d" % mini(int(Save.d["prog"]), 196)))
		"endless":
			say(["이번엔 무한 모드예요!", "양쪽 반원이 다 눌리기 전까지 계속 점수를 쌓아요.",
				"무한 모드 이번 주 최고 점수로 「주간 리그」 순위가 정해져요."], func(): main._go_game("endless"))
		"daily":
			say(["오늘의 판은 하루에 딱 한 번!", "모두 같은 순서로 몰랑이가 나와서, 실력으로 겨뤄요.", "날마다 규칙이 바뀌어요. 랭킹에서 오늘 순위를 볼 수 있어요."], func(): main.open_daily_or_rank())
		"dex":
			say(["몰랑이 도감을 채워 봐요!", "처음 만든 숫자는 도감에 등록되고, 섬에 놀러 와요.", "큰 숫자일수록 젤리를 많이 줘요."], func(): open_dex())
		_:
			pass


func _after_claim(q: Dictionary) -> void:
	var lines: Array = ["보석 %d개를 받았어요!" % int(q.get("gem", 0))]
	if q["id"] == "stage5":
		lines.append_array(["보석은 스테이지 입장 횟수를 늘리는 데 써요.",
			"스테이지는 하루 %d번인데, 보석 %d개로 1번 더 들어갈 수 있어요." % [Save.STAGE_DAILY, Save.STAGE_ENTRY_GEM]])
	say(lines, func(): quest_intro(Save.quest_idx()))


## 퀘스트 종류별 선 아이콘 (피그마 07: 달력 · 별 · 무한 · 책, 나머지는 HD 선 아이콘)
const QUEST_ICON := {"prog": "hd:ic_flag", "endless": "q_icinf", "box": "hd:ic_shop", "daily": "q_icdaily",
	"dex": "q_iccol", "awake": "q_icstar", "lvsum": "q_icstar", "farm": "hd:ic_heart"}
var quest_tab := "day"


func _quest_icon(kind: String) -> TextureRect:
	var k: String = QUEST_ICON.get(kind, "hd:ic_quest")
	var r := Mol.fig_img("q_icstar", Vector2(80, 80))
	r.texture = load("res://assets/ui/hd/%s.png" % k.substr(3)) if k.begins_with("hd:") else Mol.fig(k)
	return r


## 퀘스트 카드 (피그마 07): q_card · 아이콘 · 제목 · 진행 막대 · 오른쪽 상태. 카드를 누르면 받기 / 하러 가기
func _quest_card(q: Dictionary, state: String, val: int) -> Control:
	var need := maxi(1, int(q["need"]))
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	var st := Mol.fig_sb("q_card", 40, Vector2(28, 18), 48)
	if state == "next":
		st.modulate_color = Color(1, 1, 1, 0.7)
	for k in ["normal", "hover", "focus", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(k, st)
	b.custom_minimum_size.y = 170
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 28
	row.offset_right = -28
	row.offset_top = 14
	row.offset_bottom = -22
	row.add_theme_constant_override("separation", 22)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var ic := _quest_icon(str(q["kind"]))
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ic)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 10)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	var tl := Mol.lbl(str(q["t"]), 28, Color("#2B2622"), "b")
	tl.clip_text = true
	tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(tl)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 14)
	bh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(bh)
	var bar := Mol.fig_bar(float(val) / need, 18)
	bh.add_child(bar)
	var txt: String = {"done": "완료", "ready": "받기!", "cur": "진행 중", "next": "다음"}[state]
	var sl := Mol.lbl(txt, 22, Color("#C27A12") if state == "ready" else Color("#3B4A4C"), "b")
	sl.custom_minimum_size.x = 120
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bh.add_child(sl)
	var sub := ("보상 보석 %d · %d/%d" % [int(q.get("gem", 0)), val, need]) if state != "done" else "보석 %d 받음" % int(q.get("gem", 0))
	col.add_child(Mol.lbl(sub, 18, Color(0.23, 0.2, 0.18, 0.6), "m"))
	if state == "ready" or state == "cur":
		b.pressed.connect(func():
			if Save.quest_ready():
				var got := Save.quest_claim()
				close_sheet()
				main.synth_tone(660, 1320, 0.12, 0.12)
				Save.buzz(30)
				_after_claim(got)
			else:
				close_sheet()
				quest_intro(Save.quest_idx()))
	Mol.press(b, "soft")
	return b


func open_quests() -> void:
	var v := _page("퀘스트", "quests", "art:quests", "q_panel")
	v.add_theme_constant_override("separation", 18)
	v.add_child(Mol.title_lbl("퀘스트", 46))
	v.add_child(Mol.fig_tabs([["day", "일일"], ["week", "주간"], ["ach", "업적"]], quest_tab, "q_tabon", "q_taboff", 66, func(k: String):
		quest_tab = k
		open_quests()))
	var idx := Save.quest_idx()
	if quest_tab == "week":
		# 주간 퀘스트는 아직 없어요 (피그마 07 「주간」 탭)
		var w := Mol.lbl("주간 퀘스트는 준비 중이에요!\n곧 매주 새로운 퀘스트가 열려요.", 26, Color(1, 1, 1, 0.8), "m")
		w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		w.custom_minimum_size.y = 300
		w.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		v.add_child(w)
		return
	if quest_tab == "ach":
		# 업적: 지금까지 깬 퀘스트 (최근 것부터)
		if idx == 0:
			var e := Mol.lbl("아직 깬 퀘스트가 없어요.\n일일 탭의 퀘스트를 깨면 여기에 쌓여요.", 26, Color(1, 1, 1, 0.8), "m")
			e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			e.custom_minimum_size.y = 300
			e.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			v.add_child(e)
		for i in range(mini(idx, Save.QUESTS.size()) - 1, -1, -1):
			var q: Dictionary = Save.QUESTS[i]
			v.add_child(_quest_card(q, "done", int(q["need"])))
		return
	# 일일: 지금 퀘스트 + 다음 퀘스트 (+ 바로 전에 깬 것)
	for i in Save.QUESTS.size():
		if i < idx - 1 or i > idx + 2:
			continue
		var q: Dictionary = Save.QUESTS[i]
		var need := maxi(1, int(q["need"]))
		if i < idx:
			v.add_child(_quest_card(q, "done", need))
		elif i == idx:
			v.add_child(_quest_card(q, "ready" if Save.quest_ready() else "cur", mini(Save.quest_val(q), need)))
		else:
			v.add_child(_quest_card(q, "next", 0))
	if idx >= Save.QUESTS.size():
		var d := Mol.lbl("준비된 퀘스트를 모두 깼어요! 곧 새 퀘스트가 생겨요.", 22, Color(1, 1, 1, 0.8), "m")
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(d)


# ───────────────────────── 몰랑이 도감 ─────────────────────────

class DexCell extends Control:
	static var _tx := {}      # 그린 뒤 바로 풀리면 하얀 네모로 나와서, 그림은 붙잡아 둬요
	static func hd(n: int) -> Texture2D:
		if not _tx.has(n):
			_tx[n] = load("res://assets/ui/hd/mol_t%d.png" % clampi(n, 1, 14))
		return _tx[n]
	var t := 1
	var got := false
	var shiny := false
	var card := true          # false: 바깥 카드는 칸(PanelContainer)이 그려요 (피그마 04)
	var font: Font
	func _el(c: Vector2, rx: float, ry: float) -> PackedVector2Array:
		var p := PackedVector2Array()
		for i in 28:
			var a := TAU * i / 28.0
			p.append(c + Vector2(cos(a) * rx, sin(a) * ry))
		return p
	func _draw() -> void:
		var c := size / 2 + Vector2(0, -6)
		var rr := minf(size.x, size.y) * 0.36
		if got:
			# 시안 도감 칸: 크림 카드 위 젤리 몰랑이 (꼭지·속살·광택)
			if card:
				draw_style_box(Mol.panel_tex("blush" if shiny else "cream"), Rect2(Vector2(4, 2), size - Vector2(8, 10)))
			# HD 몰랑이 그림
			var tx: Texture2D = hd(t)
			var sz := minf(size.x, size.y) * 0.86
			var bc := c + Vector2(0, rr * 0.12)
			if shiny:
				draw_circle(bc, sz * 0.46, Color(1, 0.86, 0.35, 0.4))
			draw_texture_rect(tx, Rect2(bc - Vector2(sz, sz) / 2 - Vector2(0, sz * 0.06), Vector2(sz, sz)), false)
			var txt := GameCore.num_text(t)
			var fs := int(rr * (0.82 if txt.length() <= 2 else (0.64 if txt.length() <= 3 else 0.48)))
			var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
			var np := bc + Vector2(-w / 2, sz * 0.27)
			draw_string_outline(font, np, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, Color(1, 1, 1, 0.92))
			draw_string(font, np, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#2a2533"))
		else:
			# 시안: 회색 카드 + 몰랑이 그림자 + ?
			if card:
				var gcard := Mol.panel_tex("cream")
				gcard.modulate_color = Color(0.62, 0.66, 0.68, 0.75)
				draw_style_box(gcard, Rect2(Vector2(4, 2), size - Vector2(8, 10)))
			var sz2 := minf(size.x, size.y) * 0.8
			draw_texture_rect(hd(1), Rect2(c - Vector2(sz2, sz2) / 2, Vector2(sz2, sz2)), false, Color(0.22, 0.27, 0.3, 0.45))
			var fs2 := int(rr * 0.7)
			var w2 := font.get_string_size("?", HORIZONTAL_ALIGNMENT_CENTER, -1, fs2).x
			draw_string(font, c + Vector2(-w2 / 2, fs2 * 0.45), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(1, 1, 1, 0.8))


var dex_tab := "num"
var dex_filter := "all"
const DEX_FILTERS := [["all", "전체"], ["n", "일반"], ["r", "희귀"], ["s", "특별"]]


static func rarity_name(t: int) -> String:
	return ["일반", "일반", "희귀", "특별"][rarity(t) - 1]


func _dex_pass(t: int) -> bool:
	match dex_filter:
		"n": return rarity(t) <= 2
		"r": return rarity(t) == 3
		"s": return rarity(t) == 4
	return true


## 피그마 04 머리: 크림 네모 안 책 아이콘 · 「몰랑이 도감」 · 오른쪽 수집률 n/m + 막대
func _dex_head(title: String, got: int, total: int) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	var ib := PanelContainer.new()
	ib.add_theme_stylebox_override("panel", Mol.sb(Mol.CREAM, Color(0, 0, 0, 0), 18, Vector2(10, 10)))
	ib.custom_minimum_size = Vector2(72, 72)
	h.add_child(ib)
	var ic := TextureRect.new()
	ic.texture = load("res://assets/ui/hd/ic_book.png")
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ib.add_child(ic)
	var tl := Mol.lbl(title, 32, Mol.CREAM, "b")
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(tl)
	var rc := VBoxContainer.new()
	rc.alignment = BoxContainer.ALIGNMENT_CENTER
	rc.add_theme_constant_override("separation", 6)
	rc.custom_minimum_size.x = 250
	h.add_child(rc)
	var rh := HBoxContainer.new()
	rc.add_child(rh)
	var a := Mol.lbl("수집률", 22, Mol.CREAM, "b")
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rh.add_child(a)
	rh.add_child(Mol.lbl("%d/%d" % [got, total], 24, Mol.CREAM, "num"))
	rc.add_child(Mol.bar("mint", float(got) / maxf(1, total), 26))
	return h


## 피그마 04 칸: 크림 카드 안에 몰랑이 · 이름 · ◇ 희귀도 (반짝이는 분홍 카드, 미발견은 회색)
func _dex_tile(t: int, e: Dictionary, font: Font) -> Control:
	var got := int(e.get("n", 0)) > 0
	var shiny := int(e.get("s", 0)) > 0
	var p := PanelContainer.new()
	var st := Mol.panel_tex("blush" if (got and shiny) else "cream", Vector2(6, 8))
	if not got:
		st.modulate_color = Color(0.7, 0.75, 0.78, 0.85)
	p.add_theme_stylebox_override("panel", st)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 0)
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(cell)
	var dc := DexCell.new()
	dc.t = t
	dc.got = got
	dc.shiny = shiny
	dc.card = false
	dc.font = font
	dc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dc.custom_minimum_size = Vector2(120, 112)
	cell.add_child(dc)
	var l := Mol.lbl(num_name(t) if got else "미발견", 21, Mol.CREAM_TEXT if got else Color("#4a5a62"), "b")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.clip_text = true
	cell.add_child(l)
	var lvn := Save.mol_lv(t)
	var can := got and Save.mol_block(t) == ""
	var sub := ""
	if got:
		sub = "각성 가능!" if can and lvn == 0 else ("Lv.%d ▲" % lvn if can else ("Lv.%d" % lvn if lvn > 0 else "◇".repeat(rarity(t))))
	elif Save.dex_reward(t) > 0:
		sub = "젤리 +%d" % Save.dex_reward(t)
	var rl := Mol.lbl(sub, Mol.T_MICRO, ([Color("#8A9AA6"), Color("#2F9C7C"), Color("#8a63e0"), Color("#C98A12")][rarity(t) - 1] if not can else Color("#C2386E")) if got else Color("#4a5a62"), "b" if can else "m")
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.add_child(rl)
	if got:
		var ee: Dictionary = e
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		p.gui_input.connect(func(ev: InputEvent):
			if (ev is InputEventMouseButton or ev is InputEventScreenTouch) and not ev.pressed:
				open_dex_detail(t, ee))
	return p


func open_dex(tab := "") -> void:
	if tab != "":
		dex_tab = tab
	var v := _page("몰랑이 도감", "dex", "art:collection")
	v.add_child(Mol.tabs([["num", "숫자 몰랑이"], ["box", "상자 몰랑이"]], dex_tab, func(k: String): open_dex(k)))
	if dex_tab == "box":
		v.add_child(_dex_head("상자 몰랑이", Save.boxmol_count(), Save.BOX_MOLS.size()))
		_box_dex(v)
		_close_btn(v)
		return
	var total := Save.DEX_TO - Save.DEX_FROM + 1
	v.add_child(_dex_head("몰랑이 도감", Save.dex_count(), total))
	var fr := Mol.tabs(DEX_FILTERS, dex_filter, func(k: String):
		dex_filter = k
		open_dex("num"))
	for b in fr.get_children():
		b.custom_minimum_size.y = 60
	v.add_child(fr)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	var font := load("res://assets/fonts/Poppins-Light.ttf") as Font
	var next_t := -1
	for t in range(Save.DEX_FROM, Save.DEX_TO + 1):
		var e: Dictionary = Save.dex().get(str(t), {})
		if int(e.get("n", 0)) <= 0 and next_t < 0:
			next_t = t
		if _dex_pass(t):
			grid.add_child(_dex_tile(t, e, font))
	if next_t > 0:
		var rwd := Save.dex_reward(next_t)
		v.add_child(_wrap("다음 목표: %s 만들기%s" % [GameCore.num_text(next_t), (" · 젤리 +%d" % rwd) if rwd > 0 else ""], 20, Mol.AMBER))
	if Save.shiny_on():
		v.add_child(_wrap("반짝이 몰랑이: 합칠 때 가끔 금빛 테두리 몰랑이가 나와요. 반짝이가 끼어 합치면 네 배로 뛰어요!", 18, Mol.TEXT_DIM))
	else:
		v.add_child(_wrap("??? 스테이지 %d단계를 깨거나 %s를 만들면 특별한 몰랑이가 나타나요" % [Save.SHINY_STAGE, GameCore.num_text(Save.SHINY_TIER)], 18, Mol.TEXT_DIM))
	_close_btn(v)


## 몰랑이 소개 (피그마 05 칸: 재질 · 성격 · 좋아하는 곳 · 한 줄 설명) — 2, 4, 8 … 순서. 고쳐 써도 돼요
const MOL_INFO := [
	["말랑 젤리", "호기심 많음", "새싹 밭", "머리에 새싹이 난 아기 몰랑이. 무엇이든 꼬물꼬물 따라 해요."],
	["쫀득 찹쌀", "수줍음", "따뜻한 이불 속", "하얗고 쫀득한 몰랑이. 부끄러우면 볼이 분홍빛이 돼요."],
	["보들 두부", "느긋함", "시원한 그늘", "말랑말랑 보들보들. 어디서든 낮잠을 잘 자요."],
	["말랑 젤리", "장난꾸러기", "통통 튀는 언덕", "튕기는 걸 제일 좋아해요. 한시도 가만있지 않아요."],
	["쫀득 떡", "다정함", "친구 옆자리", "꼭 붙어 있는 걸 좋아해요. 안아 주면 쭉 늘어나요."],
	["통통 젤리", "먹보", "간식 창고", "볼이 토실토실한 몰랑이. 간식 냄새를 제일 먼저 맡아요."],
	["구름 솜", "꿈꾸는 성격", "몽글몽글 구름 위", "구름처럼 가벼운 몰랑이. 늘 좋은 꿈을 꿔요."],
	["반질 콩", "씩씩함", "넓은 풀밭", "작지만 용감한 몰랑이. 친구들을 앞장서서 이끌어요."],
	["크림 젤리", "차분함", "햇살 드는 창가", "부드러운 크림빛 몰랑이. 햇살 아래서 쉬는 걸 좋아해요."],
	["과일 젤리", "명랑함", "열대 과일 숲", "새콤달콤 향기가 나는 몰랑이. 웃음소리가 커요."],
	["바삭 젤리", "엉뚱함", "소풍 바구니", "바삭바삭 소리를 좋아하는 엉뚱한 몰랑이예요."],
	["포동 만두피", "든든함", "김 나는 찜통 옆", "속이 꽉 찬 듬직한 몰랑이. 친구들의 든든한 쿠션이에요."],
	["투명 물방울", "맑음", "빗방울 연못", "물방울처럼 맑고 투명한 몰랑이. 비 오는 날 신이 나요."],
	["폭신 빵", "여유로움", "하늘 높은 곳", "구름처럼 부풀어 오른 몰랑이. 하늘 끝까지 둥실 떠올라요."],
]
const MAT_NAMES := ["기본", "진주", "오팔", "크리스탈", "홀로그램"]
const RARITY_TINT := [Color(0.62, 0.66, 0.7), Color(0.45, 0.85, 0.7), Color(1, 1, 1), Color(1.0, 0.82, 0.4)]


static func mol_info(t: int) -> Array:
	return MOL_INFO[clampi(t - 1, 0, MOL_INFO.size() - 1)]


## 도감 상세 (피그마 05): d_panel · 위 d_tab 「몰랑이 도감」 · 닫기 X · 큰 몰랑이 · 크림 기록 카드(희귀도 알약 · 이름 · 설명 · 칸 3개 · 발견 조건 · 수집 진행 · 재질 고르기) · 금색 「몰랑이 감상하기」
func open_dex_detail(t: int, e: Dictionary) -> void:
	var v := _sheet("", 686, "d_panel")
	v.add_theme_constant_override("separation", 10)
	var p: Control = v.get_parent()
	p.add_theme_stylebox_override("panel", Mol.fig_sb("d_panel", 64, Vector2(24, 36)))
	var shiny := int(e.get("s", 0)) > 0
	var info := mol_info(t)
	var dark := Color("#2B2622")
	# 위 제목 탭 + 닫기 X (판 가장자리에 걸쳐요)
	var tab := PanelContainer.new()
	tab.add_theme_stylebox_override("panel", Mol.fig_sb("d_tab", 38, Vector2(30, 4)))
	tab.custom_minimum_size = Vector2(367, 83)
	tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tl := Mol.lbl("몰랑이 도감", 34, Color(1, 1, 1), "b")
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tab.add_child(tl)
	sheet.add_child(tab)
	var x := Mol.fig_x(68)
	x.pressed.connect(func(): open_dex("num"))
	sheet.add_child(x)
	(func():
		await main.get_tree().process_frame
		if not is_instance_valid(p):
			return
		var r := p.get_global_rect()
		tab.global_position = Vector2(r.position.x + (r.size.x - tab.size.x) / 2, r.position.y - 44)
		x.global_position = Vector2(r.end.x - 86, r.position.y + 20)).call_deferred()
	# 큰 몰랑이
	var big := MolIcon.new()
	big.custom_minimum_size = Vector2(348, 300)
	big.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	big.set_who("t:%d" % t, shiny)
	v.add_child(big)
	(func(): Mol.bob(big, 8.0, 1.8)).call_deferred()
	# 크림 기록 카드
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Mol.fig_sb("d_card", 44, Vector2(26, 26), 56))
	v.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 14)
	card.add_child(cv)
	var nh := HBoxContainer.new()
	nh.add_theme_constant_override("separation", 22)
	cv.add_child(nh)
	var chip := PanelContainer.new()
	var csb := Mol.fig_sb("d_chip", 22, Vector2(18, 0))
	csb.modulate_color = RARITY_TINT[rarity(t) - 1]
	chip.add_theme_stylebox_override("panel", csb)
	chip.custom_minimum_size = Vector2(144, 48)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var cl := Mol.lbl("✦ " + rarity_name(t), 22, Color(1, 1, 1), "b")
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip.add_child(cl)
	nh.add_child(chip)
	nh.add_child(Mol.lbl(num_name(t), 44, dark, "b"))
	var desc := Mol.lbl(str(info[3]) + (" 반짝이도 만났어요!" if shiny else ""), 23, Color("#4A403A"), "m")
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cv.add_child(desc)
	var boxes := HBoxContainer.new()
	boxes.add_theme_constant_override("separation", 8)
	cv.add_child(boxes)
	for kv in [["재질", info[0]], ["성격", info[1]], ["좋아하는 곳", info[2]]]:
		var bx := PanelContainer.new()
		bx.add_theme_stylebox_override("panel", Mol.fig_sb("d_box", 26, Vector2(6, 6), 30))
		bx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bx.custom_minimum_size.y = 89
		boxes.add_child(bx)
		var bl := Mol.lbl("%s\n%s" % kv, 20, Color("#3B3430"), "b")
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bl.clip_text = true
		bx.add_child(bl)
	cv.add_child(_detail_sec("발견 조건", "%s 합체 달성 시 도감에 등록" % GameCore.num_text(t)))
	# 수집 진행: 만든 횟수 / 다음 레벨까지 · 각성(레벨 업) 버튼
	var lv := Save.mol_lv(t)
	var sec := PanelContainer.new()
	sec.add_theme_stylebox_override("panel", Mol.fig_sb("d_sec", 30, Vector2(30, 12), 34))
	cv.add_child(sec)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	sec.add_child(sv)
	var sh := HBoxContainer.new()
	sv.add_child(sh)
	var st := Mol.lbl("수집 진행", 26, dark, "b")
	st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh.add_child(st)
	sh.add_child(Mol.lbl("각성 전" if lv == 0 else "Lv.%d / %d" % [lv, Save.MOL_LV_MAX], 22, Color("#2F9C7C") if lv > 0 else Color("#8A7F76"), "b"))
	var why := Save.mol_block(t)
	var need := Save.mol_need(t, lv) if lv < Save.MOL_LV_MAX else maxi(1, int(e.get("n", 0)))
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 18)
	sv.add_child(ph)
	ph.add_child(Mol.lbl("수집 진행   %d / %d" % [mini(int(e.get("n", 0)), need), need], 22, Color("#4A403A"), "b"))
	ph.add_child(Mol.fig_bar(float(int(e.get("n", 0))) / need, 22))
	var ab := Mol.lbl(("능력: " + Save.mol_abil_text(t, lv)) if lv > 0 else ("각성하면: " + Save.mol_abil_text(t, 1)), 19, Color("#6B6058"), "m")
	ab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sv.add_child(ab)
	if lv < Save.MOL_LV_MAX and why == "":
		var ub := Mol.fig_btn(("각성하기" if lv == 0 else "레벨 업") + " · 젤리 " + main._comma(Save.mol_cost(t, lv)), "r_mint", 24, 80)
		ub.pressed.connect(func():
			if Save.mol_lvup(t):
				Save.buzz(40)
				main._toast("%s %s! %s" % [num_name(t), "각성" if lv == 0 else "Lv.%d" % (lv + 1), Save.mol_abil_text(t, lv + 1)])
				main.refresh_ui()
				open_dex_detail(t, Save.dex().get(str(t), e)))
		sv.add_child(ub)
	# 재질 고르기 (기본만 지금 쓸 수 있어요)
	var mp := PanelContainer.new()
	mp.add_theme_stylebox_override("panel", Mol.fig_sb("d_matbg", 40, Vector2(12, 16)))
	cv.add_child(mp)
	var mr := HBoxContainer.new()
	mr.add_theme_constant_override("separation", 4)
	mp.add_child(mr)
	for i in 5:
		var mb := Button.new()
		mb.focus_mode = Control.FOCUS_NONE
		mb.flat = true
		var es := StyleBoxEmpty.new()
		var on_sb := Mol.sb(Color(0.494, 0.941, 0.784, 0.18), Mol.MINT, 22, Vector2(2, 2), 3)
		for k in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
			mb.add_theme_stylebox_override(k, on_sb if i == 0 else es)
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.custom_minimum_size.y = 136
		var mc := VBoxContainer.new()
		mc.set_anchors_preset(Control.PRESET_FULL_RECT)
		mc.alignment = BoxContainer.ALIGNMENT_CENTER
		mc.add_theme_constant_override("separation", 2)
		mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mb.add_child(mc)
		mc.add_child(Mol.fig_img("d_mat%d" % i, Vector2(0, 83)))
		var ml := Mol.lbl(MAT_NAMES[i], 19, Color(1, 1, 1), "b")
		ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mc.add_child(ml)
		if i > 0:
			var mn: String = MAT_NAMES[i]
			mb.pressed.connect(func(): main._toast("%s 재질은 준비 중이에요!" % mn))
		Mol.press(mb, "soft")
		mr.add_child(mb)
	# 금색 「몰랑이 감상하기」 (피그마 15)
	var look := Mol.fig_btn("▶  몰랑이 감상하기", "d_gold", 32, 115)
	look.pressed.connect(func(): open_mol_view(t, e))
	v.add_child(look)


func _detail_sec(title: String, body: String) -> Control:
	var sec := PanelContainer.new()
	sec.add_theme_stylebox_override("panel", Mol.fig_sb("d_sec", 30, Vector2(30, 12), 34))
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 2)
	sec.add_child(sv)
	sv.add_child(Mol.lbl(title, 26, Color("#2B2622"), "b"))
	sv.add_child(Mol.lbl(body, 22, Color("#4A403A"), "m"))
	return sec


## 몰랑이 감상 (피그마 15): 어두운 바탕 · 큰 몰랑이 · 이름 · 「재질 · 희귀도」 · 민트 「도감으로 돌아가기」 · 닫기 X
func open_mol_view(t: int, e: Dictionary) -> void:
	close_sheet()
	var bg := ColorRect.new()
	bg.color = Color("#122A30")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.offset_left = -2000
	bg.offset_right = 2000
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(bg)
	main.hud_blocks.append(bg)
	sheet = bg
	var back := func(): open_dex_detail(t, Save.dex().get(str(t), e))
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 20)
	col.custom_minimum_size.x = minf(600, ui.get_viewport_rect().size.x - 64)
	bg.add_child(col)
	var big := MolIcon.new()
	big.custom_minimum_size = Vector2(470, 412)
	big.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	big.set_who("t:%d" % t, int(e.get("s", 0)) > 0)
	col.add_child(big)
	(func(): Mol.bob(big, 12.0, 2.2)).call_deferred()
	var g1 := Control.new()
	g1.custom_minimum_size.y = 20
	col.add_child(g1)
	col.add_child(Mol.title_lbl(num_name(t), 56))
	var lv := Save.mol_lv(t)
	var sub := Mol.lbl("%s · %s%s" % [mol_info(t)[0], rarity_name(t), (" · Lv.%d" % lv) if lv > 0 else ""], 30, Color("#7EF0D0"), "b")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)
	var g2 := Control.new()
	g2.custom_minimum_size.y = 110
	col.add_child(g2)
	var bb := Mol.fig_btn("도감으로 돌아가기", "v_mint", 32, 108)
	bb.custom_minimum_size.x = 516
	bb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bb.pressed.connect(back)
	col.add_child(bb)
	var x := Mol.fig_x(70)
	x.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	x.offset_left = -110
	x.offset_top = 50
	x.offset_right = -40
	x.offset_bottom = 120
	x.pressed.connect(back)
	bg.add_child(x)
	bg.modulate.a = 0.0
	bg.create_tween().tween_property(bg, "modulate:a", 1.0, 0.2)


# ───────────────────────── 랭킹 ─────────────────────────

func open_rank(tab := "") -> void:
	if tab != "":
		rank_tab = tab
	var L = Save.league
	var v := _page("랭킹", "rank", "art:ranking")
	v.add_child(Mol.tabs([["week", "주간 리그"], ["friends", "친구"], ["daily", "오늘의 판"]], rank_tab, func(k: String): open_rank(k)))
	if not L.online() and rank_tab != "friends":
		v.add_child(_wrap("연습 리그 · 랭킹 서버를 연결하기 전이라 이 기기의 연습 상대와 겨뤄요", Mol.T_CAPTION, Mol.TEXT_DIM))
	if rank_tab == "week":
		await L.refresh_week()
		if sheet == null or not is_instance_valid(v):
			return
		_week_view(v)
	elif rank_tab == "friends":
		await L.refresh_friends()
		if sheet == null or not is_instance_valid(v):
			return
		_friend_view(v)
	else:
		await L.refresh_daily()
		if sheet == null or not is_instance_valid(v):
			return
		_daily_view(v)
	_close_btn(v)


func _tier_badge(t: int) -> Control:
	var L = Save.league
	var col := Color(L.TIER_COL[t])
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var sh := TextureRect.new()
	sh.texture = Mol.art("tier_%d" % t, 56)
	sh.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	box.add_child(sh)
	var b := Mol.lbl(" %s 리그 " % L.TIERS[t], 26, col, "b")
	b.add_theme_stylebox_override("normal", Mol.sb(Color(col, 0.14), Color(col, 0.6), 999, Vector2(18, 6)))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(b)
	return box


## 피그마 03 랭킹 머리: 방패 + 「브론즈 리그 / 상위 6명 승급」 · 오른쪽 「남은 시간 / 2일 10시간」
func _league_head(z: Vector2i) -> Control:
	var L = Save.league
	var t: int = L.tier()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	var sh := TextureRect.new()
	sh.texture = Mol.art("tier_%d" % t, 68)
	sh.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	sh.custom_minimum_size = Vector2(68, 68)
	head.add_child(sh)
	var lc := VBoxContainer.new()
	lc.add_theme_constant_override("separation", -2)
	lc.alignment = BoxContainer.ALIGNMENT_CENTER
	lc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(lc)
	lc.add_child(Mol.lbl("%s 리그" % L.TIERS[t], 30, Color(L.TIER_COL[t]).lerp(Mol.CREAM, 0.35), "b"))
	lc.add_child(Mol.lbl(("상위 %d명 승급" % z.x if z.x > 0 else "맨 위 리그") + (" · 하위 %d명 강등" % z.y if z.y > 0 else ""), Mol.T_CAPTION, Mol.TEXT_SUB, "m"))
	var rc := VBoxContainer.new()
	rc.add_theme_constant_override("separation", -2)
	rc.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(rc)
	var a := Mol.lbl("남은 시간", Mol.T_CAPTION, Mol.TEXT_SUB, "m")
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rc.add_child(a)
	var b := Mol.lbl(L.left_text(L.week_left_sec()), 24, Mol.CREAM, "b")
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rc.add_child(b)
	return head


func _week_view(v: VBoxContainer) -> void:
	var L = Save.league
	var rows: Array = L.board
	var z: Vector2i = L.zones(rows.size())
	v.add_child(_league_head(z))
	if rows.size() >= 3:
		v.add_child(_podium(rows))
	var list := _rank_list(v)
	for i in rows.size():
		if i < 3 and rows.size() >= 3:
			continue
		var r: Dictionary = rows[i]
		var zone := "up" if i < z.x else ("down" if (z.y > 0 and i >= rows.size() - z.y) else "")
		list.add_child(_rank_row(i + 1, str(r["name"]), int(r["score"]), bool(r["me"]), zone, str(r.get("avatar", ""))))
	v.add_child(_best_footer(L.my_best()))
	v.add_child(_cta("무한 모드로 기록 올리기", "ic_infinity", func():
		close_sheet()
		main._go_game("endless")))


## 피그마 큰 주 버튼 (금색 젤리 · 왼쪽 선 아이콘 · 오른쪽 ›)
func _cta(text: String, ic: String, cb: Callable, kind := "primary") -> Button:
	var b := Mol.btn(text + "  ›", kind, 30)
	b.custom_minimum_size.y = 104
	if ic != "":
		b.icon = load("res://assets/ui/hd/%s.png" % ic)
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 48)
		b.add_theme_constant_override("h_separation", 14)
		b.add_theme_color_override("icon_normal_color", Mol.ORANGE_TEXT if kind == "primary" else Mol.MINT_TEXT)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.pressed.connect(cb)
	return b


## 피그마 순위표: 크림 판 하나에 줄을 쌓아요 (내 줄만 민트 알약)
func _rank_list(v: VBoxContainer) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Mol.panel_tex("cream", Vector2(14, 12)))
	v.add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	p.add_child(box)
	return box


## 피그마 랭킹: 1~3등 시상대 — 돌 받침 위 몰랑이, 받침 앞 메달, 아래 이름 · ▲점수
func _podium(rows: Array) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var rims := [Color("#DCE3EA"), Color("#FFD36A"), Color("#EDB48C")]
	var heights := [96, 124, 84]
	var avs := ["t:4", "t:6", "t:3"]
	for k in 3:
		var idx: int = [1, 0, 2][k]
		var r: Dictionary = rows[idx]
		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_END
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 0)
		var ic := MolIcon.new()
		var s := 176 if idx == 0 else 148
		ic.custom_minimum_size = Vector2(s, s)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic.show_num = false
		var av := str(r.get("avatar", ""))
		if bool(r.get("me", false)):
			av = Save.avatar()
		ic.set_who(av if av != "" else avs[k])
		col.add_child(ic)
		var ped := PanelContainer.new()
		var st := Mol.sb(Color("#2A5560") if idx == 0 else Color("#244C56"), Color(0, 0, 0, 0), 20, Vector2(8, 6))
		st.border_color = rims[k]
		st.border_width_top = 6
		st.shadow_color = Color(0.02, 0.08, 0.09, 0.55)
		st.shadow_size = 1
		st.shadow_offset = Vector2(0, 8)
		ped.add_theme_stylebox_override("panel", st)
		ped.custom_minimum_size.y = heights[k]
		col.add_child(ped)
		var md := TextureRect.new()
		md.texture = Mol.art("medal_%d" % (idx + 1), 64)
		md.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		md.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ped.add_child(md)
		var nm := Mol.lbl(str(r["name"]) + (" (나)" if bool(r.get("me", false)) else ""), 22, Mol.CREAM, "b")
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		col.add_child(nm)
		var sc := Mol.lbl(("▲ " + GameCore.score_text(int(r["score"]))) if int(r["score"]) > 0 else "-", 20, Mol.MINT, "num")
		sc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(sc)
		h.add_child(col)
	return h


## 피그마 랭킹 아래: 크림 띠 한 줄 「내 최고 기록 182,304 · 이번 주 119,810」
func _best_footer(week_best: int) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Mol.panel_tex("cream", Vector2(28, 14)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(h)
	var items := [["내 최고 기록", int(Save.d.get("best", 0))], ["이번 주", week_best]]
	for i in items.size():
		var it: Array = items[i]
		if i > 0:
			var gap := Control.new()
			gap.custom_minimum_size.x = 28
			h.add_child(gap)
		var a := Mol.lbl(str(it[0]), 22, Color(Mol.CREAM_TEXT, 0.75), "m")
		a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(a)
		h.add_child(Mol.lbl(GameCore.score_text(int(it[1])) if int(it[1]) > 0 else "-", 28, Mol.CREAM_TEXT, "num"))
	return p


func _daily_view(v: VBoxContainer) -> void:
	var L = Save.league
	var ru: Dictionary = L.rule()
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Mol.sb(Color(1.0, 0.757, 0.443, 0.1), Color(1.0, 0.757, 0.443, 0.4), 24, Vector2(20, 14)))
	v.add_child(box)
	var bv := VBoxContainer.new()
	box.add_child(bv)
	bv.add_child(Mol.lbl("오늘의 규칙 · " + str(ru["n"]), 26, Mol.AMBER, "b"))
	var dl := Mol.lbl(str(ru["d"]), 20, Mol.TEXT, "r")
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bv.add_child(dl)
	var stk: int = L.streak()
	bv.add_child(Mol.lbl(("오늘 기록 %s" % GameCore.score_text(L.today_score())) if L.played_today() else "아직 안 했어요 · 하루 한 번만 기록돼요", 20, Mol.TEXT_SUB, "m"))
	if stk > 0:
		bv.add_child(Mol.lbl("%d일 연속 · 7일마다 보석 30" % stk, 18, Mol.MINT, "m"))
	var list := _rank_list(v)
	var rows: Array = L.daily_board
	if rows.is_empty():
		list.add_child(_wrap("아직 아무도 안 했어요. 첫 번째가 되어 봐요!", 20))
	for i in rows.size():
		var r: Dictionary = rows[i]
		list.add_child(_rank_row(i + 1, str(r["name"]), int(r["score"]), bool(r["me"]), ""))
	var go := _cta("오늘의 판 도전하기" if not L.played_today() else "내일 또 만나요", "ic_calendar", func():
		close_sheet()
		main._go_game("daily"))
	go.disabled = L.played_today()
	v.add_child(go)


func _friend_view(v: VBoxContainer) -> void:
	var L = Save.league
	if not L.online():
		v.add_child(_wrap("친구 랭킹은 랭킹 서버를 연결하면 열려요. 그때 친구 코드나 초대 링크로 친구를 추가할 수 있어요.", 20))
		return
	v.add_child(_wrap("친구끼리 이번 주 무한 모드 최고 점수 · 남은 시간 " + L.left_text(L.week_left_sec()), 19))
	var list := _rank_list(v)
	var rows: Array = L.friend_board
	for i in rows.size():
		var r: Dictionary = rows[i]
		list.add_child(_rank_row(i + 1, str(r["name"]), int(r["score"]), bool(r["me"]), "", str(r.get("avatar", ""))))
	if rows.size() <= 1:
		list.add_child(_wrap("아직 친구가 없어요. 아래 「친구 초대」로 링크를 보내 봐요!", 20))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var inv: Button = main._px_btn("친구 초대", main.C_YELLOW, 22)
	inv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inv.pressed.connect(main.share_game)
	row.add_child(inv)
	var add: Button = main._px_btn("코드로 추가", main.C_CREAM, 22)
	add.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add.pressed.connect(open_friends)
	row.add_child(add)


func _rank_row(n: int, nm: String, sc: int, me: bool, zone: String, av := "") -> Control:
	# 피그마 03: 크림 판 안의 한 줄 — 순위 · 작은 몰랑이 · 이름 · 점수. 내 줄만 민트 알약
	var p := PanelContainer.new()
	var st := Mol.sb(Mol.MINT if me else Color(0, 0, 0, 0), Color.WHITE if me else Color(0, 0, 0, 0), 18, Vector2(10, 4), 2)
	if not me:
		st.border_color = Color(Mol.CREAM_UNDER, 0.45)
		st.border_width_bottom = 1
		st.corner_radius_bottom_left = 0
		st.corner_radius_bottom_right = 0
	p.add_theme_stylebox_override("panel", st)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	p.add_child(row)
	if n <= 3:
		var md := TextureRect.new()
		md.texture = Mol.art("medal_%d" % n, 48)
		md.custom_minimum_size = Vector2(54, 52)
		md.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		row.add_child(md)
	else:
		var nl := Mol.lbl(str(n), 24, Color(Mol.CREAM_TEXT, 0.75), "num")
		nl.custom_minimum_size = Vector2(54, 52)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(nl)
	var ic := MolIcon.new()
	ic.custom_minimum_size = Vector2(46, 46)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.show_num = false
	if me:
		av = Save.avatar()
	ic.set_who(av if av != "" else "t:%d" % (2 + absi(nm.hash()) % 9))
	row.add_child(ic)
	var name_l := Mol.lbl(nm + (" (나)" if me else ""), 22, Mol.CREAM_TEXT, "b" if me else "m")
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(name_l)
	var arrow := "▲ " if zone == "up" else ("▼ " if zone == "down" else "")
	var col := Mol.CREAM_TEXT
	if not me:
		col = Color("#178a66") if zone == "up" else (Color("#c8402f") if zone == "down" else Mol.CREAM_TEXT)
	row.add_child(Mol.lbl(arrow + (GameCore.score_text(sc) if sc > 0 else "-"), 22, col, "num"))
	return p


## 반짝이가 열렸을 때 한 번 설명
func show_shiny_news() -> bool:
	if not bool(Save.d.get("shiny_news", false)):
		return false
	Save.d.erase("shiny_news")
	Save.save()
	say(["고비를 넘었구나! 이제부터 반짝이 몰랑이가 나타나.", "합칠 때 가끔 금빛 테두리 몰랑이가 생겨.",
		"반짝이가 끼어서 합치면 두 배가 아니라 네 배로 뛰어! 32랑 32가 128이 되는 거지.", "도감에도 반짝이는 따로 모여."], func(): pass)
	return true


## 지난주 리그 결과 (새 주 첫 방문 때 한 번)
func show_league_result() -> bool:
	var L = Save.league
	var s: Dictionary = L.st()
	if not (s.get("result") is Dictionary):
		return false
	var r: Dictionary = s["result"]
	s.erase("result")
	Save.save()
	var title := "지난주 리그 결과"
	var line := "%s 리그 %d등 (%d명 중) · 최고 %s" % [L.TIERS[int(r["from"])], int(r["rank"]), int(r["size"]), GameCore.score_text(int(r["best"]))]
	match str(r["moved"]):
		"up": line += "\n%s 리그로 승급했어요!" % L.TIERS[int(r["to"])]
		"down": line += "\n%s 리그로 내려갔어요. 이번 주에 다시 올라가 봐요!" % L.TIERS[int(r["to"])]
		_: line += "\n이번 주도 %s 리그예요." % L.TIERS[int(r["to"])]
	if int(r["gem"]) > 0:
		line += "\n보석 +%d" % int(r["gem"])
	notice(title, line, "좋아요", func(): main.refresh_ui())
	return true


# ───────────────────────── 음악 · 설정 ─────────────────────────

func open_music() -> void:
	var v := _sheet("음악", 600)
	var open: int = Bgm.tracks_open()
	var au: Button = main._px_btn(("✓ " if Bgm.auto() else "") + "시간대에 맞춰 듣기 (아침·낮·저녁·밤)", main.C_YELLOW if Bgm.auto() else main.C_CREAM, 20)
	au.pressed.connect(func():
		Bgm.set_auto(not Bgm.auto())
		open_music())
	v.add_child(au)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	var on_b: Button = main._px_btn("♪ 켜짐" if Bgm.is_on() else "♪ 꺼짐", main.C_YELLOW if Bgm.is_on() else main.C_CREAM, 22)
	on_b.pressed.connect(func():
		Bgm.toggle()
		open_music())
	top.add_child(on_b)
	var sq_b: Button = main._px_btn("차례대로 듣기" if Bgm.seq() else "한 곡만 듣기", main.C_CREAM, 22)
	sq_b.pressed.connect(func():
		Bgm.set_seq(not Bgm.seq())
		open_music())
	top.add_child(sq_b)
	v.add_child(top)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	for i in Bgm.NAMES.size():
		var idx: int = i
		var playing: bool = Bgm.is_on() and Bgm.cur == i
		var label: String = (("▶ " if playing else "%d. " % (i + 1)) + Bgm.NAMES[i]) if i < open else "잠김"
		var b: Button = main._px_btn(label, main.C_YELLOW if playing else main.C_CREAM, 20)
		b.custom_minimum_size = Vector2(270, 56)
		b.disabled = i >= open
		b.pressed.connect(func():
			Bgm.set_track(idx)
			open_music())
		grid.add_child(b)
	v.add_child(grid)
	var back: Button = main._px_btn("설정으로", main.C_CREAM, 22)
	back.pressed.connect(open_settings)
	v.add_child(back)


## 피그마 08 설정 줄: 크림 카드 안 — 왼쪽 이름 · 오른쪽 스위치 그림 (줄 전체를 눌러요)
func _set_row(text: String, on: bool, cb: Callable) -> Control:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 106
	var e := StyleBoxEmpty.new()
	for k in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(k, e)
	var l := Mol.lbl(text, 30, Color("#3B2E26"), "b")
	l.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	l.offset_top = -22
	l.offset_bottom = 22
	b.add_child(l)
	var tg := Mol.fig_img("set_swon" if on else "set_swoff", Vector2(110, 52))
	tg.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	tg.offset_left = -110
	tg.offset_right = 0
	tg.offset_top = -26
	tg.offset_bottom = 26
	b.add_child(tg)
	b.pressed.connect(cb)
	return b


const GFX_NAMES := ["낮음", "보통", "높음"]


func open_settings() -> void:
	var v := _sheet("", 644, "set_panel")
	v.add_theme_constant_override("separation", 20)
	v.add_child(Mol.title_lbl("설정", 50))
	# 크림 카드: 배경음 · 효과음 · 진동 (+ 도트 화면) · 그래픽 품질
	var cp := PanelContainer.new()
	cp.add_theme_stylebox_override("panel", Mol.fig_sb("set_card", 48, Vector2(44, 18), 64))
	v.add_child(cp)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 0)
	cp.add_child(cv)
	cv.add_child(_set_row("배경음", Bgm.is_on(), func():
		Bgm.toggle()
		open_settings()))
	cv.add_child(_set_row("효과음", not bool(Save.d.get("muted", false)), func():
		Save.d["muted"] = not bool(Save.d.get("muted", false))
		Save.save()
		open_settings()))
	cv.add_child(_set_row("진동", bool(Save.d.get("vibe", true)), func():
		Save.d["vibe"] = not bool(Save.d.get("vibe", true))
		Save.save()
		Save.buzz(20)
		open_settings()))
	cv.add_child(_set_row("도트 화면", bool(Save.d.get("pixel_art", true)), func():
		Save.d["pixel_art"] = not bool(Save.d.get("pixel_art", true))
		Save.save()
		main.apply_pixel_art()
		open_settings()))
	var gl := Mol.lbl("그래픽 품질", 30, Color("#3B2E26"), "b")
	gl.custom_minimum_size.y = 70
	gl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cv.add_child(gl)
	var cur := int(Save.d.get("gfx", 1))
	var qrow := HBoxContainer.new()
	qrow.add_theme_constant_override("separation", 12)
	cv.add_child(qrow)
	for i in 3:
		var qb := Mol.fig_btn(GFX_NAMES[i], "set_qon" if i == cur else "set_qoff", 26, 72, Color(1, 1, 1))
		var lv := i
		qb.pressed.connect(func():
			Save.d["gfx"] = lv
			Save.save()
			main.apply_gfx()
			open_settings())
		qrow.add_child(qb)
	var gap := Control.new()
	gap.custom_minimum_size.y = 14
	cv.add_child(gap)
	# 음악 · 이름 · 처음부터 · 빌드 (작은 글자 링크)
	var links := HFlowContainer.new()
	links.alignment = FlowContainer.ALIGNMENT_CENTER
	v.add_child(links)
	var ln := [["음악 · " + (Bgm.NAMES[Bgm.cur] if Bgm.is_on() else "꺼짐"), open_music],
		["이름 · " + str(Save.home()["name"]), func():
			ask_name("내 이름 (랭킹에 보여요)", str(Save.home()["name"]), func(nm: String):
				Save.home()["name"] = nm.left(10)
				Save.save()
				main.refresh_names()
				open_settings())],
		["처음부터 새로 하기", _ask_reset],
		["빌드 " + preload("res://scripts/build_id.gd").ID, func():
			dev_taps += 1
			if dev_taps >= 7:
				dev_taps = 0
				open_dev()]]
	for it in ln:
		var lb := Mol.btn(str(it[0]), "ghost", 20)
		lb.add_theme_color_override("font_color", Mol.ALERT if str(it[0]).begins_with("처음") else Color(1, 1, 1, 0.72))
		lb.pressed.connect(it[1])
		links.add_child(lb)
	var close := Mol.fig_btn("닫기", "set_gold", 32, 110)
	close.pressed.connect(close_sheet)
	v.add_child(close)


func _ask_reset() -> void:
	var v := _sheet("처음부터 새로 할까요?", 600)
	v.add_child(_wrap("깬 단계·별·젤리·보석·도감·랭킹 기록이 모두 지워지고 처음 안내부터 다시 시작해요. 되돌릴 수 없어요.", 21, Mol.ALERT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var no: Button = main._px_btn("그만둘래요", main.C_CREAM, 22)
	no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	no.pressed.connect(open_settings)
	row.add_child(no)
	var yes: Button = main._px_btn("모두 지우고 새로", main.C_YELLOW, 22)
	yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	yes.pressed.connect(func():
		close_sheet()
		Save.reset_all()
		main.get_tree().change_scene_to_file("res://scenes/main.tscn"))
	row.add_child(yes)


## 숨은 개발자 메뉴 (버전 글씨 7번)
func open_dev() -> void:
	var v := _sheet("개발자 메뉴", 600)
	var acts := [
		["젤리 +99,999", func(): Save.d["jelly"] = int(Save.d["jelly"]) + 99999],
		["보석 +500", func(): Save.d["gem"] = Save.gem() + 500],
		["상점 아이템 각 20개", func():
			for k in ["undo", "hammer", "tilt", "x2", "shake"]:
				Save.d["bag"][k] = Save.bag_count(k) + 20],
		["스테이지 전부 열기", func(): Save.d["prog"] = Save.data.get("stages", []).size()],
		["도감 전부 + 반짝이", func():
			for t in range(Save.DEX_FROM, Save.DEX_TO + 1):
				Save.dex()[str(t)] = {"n": 1, "s": 1 if t % 3 == 0 else 0}],
		["오늘의 판 다시 하기", func(): Save.league.dst()["played"] = false],
	]
	for a in acts:
		var b: Button = main._px_btn(a[0], main.C_YELLOW, 20)
		var f: Callable = a[1]
		b.pressed.connect(func():
			f.call()
			Save.save()
			main.spawn_molangs()
			main.toast("했어요: " + str(a[0])))
		v.add_child(b)
	_close_btn(v)


func _box_dex(v: VBoxContainer) -> void:
	v.add_child(_wrap("상점에서 몰랑이 상자를 열면 나와요 · 모은 몰랑이 %d/%d · 섬에 놀러 와요" % [Save.boxmol_count(), Save.BOX_MOLS.size()], 20))
	var list := _scroll(v, 720)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	list.add_child(grid)
	for m in Save.BOX_MOLS:
		var n := int(Save.boxmol().get(m["id"], 0))
		var cell := VBoxContainer.new()
		cell.custom_minimum_size = Vector2(136, 0)
		cell.add_theme_constant_override("separation", 0)
		var ic := MolIcon.new()
		ic.custom_minimum_size = Vector2(130, 110)
		ic.set_who("b:" + str(m["id"]), false, n <= 0)
		cell.add_child(ic)
		var rc := Color(Save.RARITY_COL[int(m["r"])])
		var l := Mol.lbl(str(m["n"]) if n > 0 else "???", Mol.T_CAPTION, Mol.TEXT if n > 0 else Mol.TEXT_DIM, "m")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.clip_text = true
		cell.add_child(l)
		var l2 := Mol.lbl(Save.RARITY[int(m["r"])] + ((" · %d" % n) if n > 0 else ""), Mol.T_MICRO, rc, "r")
		l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(l2)
		grid.add_child(cell)
	var go: Button = main._px_btn("상점에서 상자 열기", main.C_YELLOW, 22)
	go.pressed.connect(func():
		close_sheet()
		main.shop_tab = "pay"      # 몰랑이 상자는 「패키지」 탭에 있어요
		main._open_shop())
	v.add_child(go)


# ───────────────────────── 상자 열기 ─────────────────────────

class GiftDraw extends Control:
	var t := 0.0
	var open := false
	func _process(dt: float) -> void:
		t += dt
		queue_redraw()
	func _draw() -> void:
		var c := size / 2
		var w := minf(size.x, size.y) * 0.55
		var shake := 0.0 if open else sin(t * 38.0) * minf(t * 6.0, 6.0)
		var o := c + Vector2(shake, 0)
		var body := Rect2(o + Vector2(-w / 2, -w * 0.15), Vector2(w, w * 0.62))
		draw_rect(body, Color("#ff8fb0"))
		draw_rect(Rect2(o + Vector2(-w * 0.08, -w * 0.15), Vector2(w * 0.16, w * 0.62)), Color("#ffe27a"))
		var lift := w * 0.5 if open else 0.0
		var lid := Rect2(o + Vector2(-w * 0.56, -w * 0.32 - lift), Vector2(w * 1.12, w * 0.2))
		draw_rect(lid, Color("#ff6f9c"))
		draw_rect(Rect2(o + Vector2(-w * 0.08, -w * 0.32 - lift), Vector2(w * 0.16, w * 0.2)), Color("#ffd23a"))
		draw_circle(o + Vector2(-w * 0.12, -w * 0.38 - lift), w * 0.1, Color("#ffd23a"))
		draw_circle(o + Vector2(w * 0.12, -w * 0.38 - lift), w * 0.1, Color("#ffd23a"))
		if open:
			for k in 12:
				var a := TAU * k / 12.0 + t
				draw_circle(c + Vector2(cos(a), sin(a)) * w * (0.6 + 0.1 * sin(t * 4 + k)), 5, Color(1, 0.95, 0.6, 0.8))


## 상자 n개 열기 (상점에서): 상자가 흔들리다 퐁 → 나온 몰랑이 카드
func open_box(n: int) -> void:
	var res: Array = Save.box_open(n)
	if res.is_empty():
		main.toast("젤리가 모자라요")
		return
	main.refresh_ui()
	var v := _sheet("몰랑이 상자", 640)
	var gd := GiftDraw.new()
	gd.custom_minimum_size = Vector2(0, 300)
	v.add_child(gd)
	main.synth_tone(300, 520, 0.6, 0.06)
	await get_tree().create_timer(0.9).timeout
	if not is_instance_valid(gd):
		return
	gd.open = true
	main.synth_tone(660, 1320, 0.14, 0.12)
	Save.buzz(30)
	await get_tree().create_timer(0.35).timeout
	if not is_instance_valid(v):
		return
	gd.queue_free()
	var grid := GridContainer.new()
	grid.columns = 1 if res.size() == 1 else 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)
	var news := 0
	var dups := 0
	for i in res.size():
		var r: Dictionary = res[i]
		var m: Dictionary = Save.box_mol(r["id"])
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 0)
		var big := res.size() == 1
		cell.custom_minimum_size = Vector2(560 if big else 108, 0)
		var ic := MolIcon.new()
		ic.custom_minimum_size = Vector2(0, 260 if big else 96)
		ic.set_who("b:" + str(r["id"]))
		cell.add_child(ic)
		var rc := Color(Save.RARITY_COL[int(m["r"])])
		var l := Mol.lbl(str(m["n"]) if big else str(m["n"]).replace(" 몰랑", ""), 30 if big else Mol.T_CAPTION, rc, "b")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.clip_text = true
		cell.add_child(l)
		var tag: String = ("NEW · " if r["new"] else "") + str(Save.RARITY[int(m["r"])])
		var l2 := Mol.lbl(tag, 22 if big else Mol.T_MICRO, Mol.AMBER if r["new"] else Mol.TEXT_SUB, "m")
		l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(l2)
		if r["new"]:
			news += 1
		else:
			dups += 1
		grid.add_child(cell)
		cell.scale = Vector2.ONE * 0.3
		cell.modulate.a = 0.0
		(func():
			cell.pivot_offset = cell.size / 2
			var tw := cell.create_tween().set_parallel()
			tw.tween_property(cell, "scale", Vector2.ONE, 0.25).set_delay(i * 0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(cell, "modulate:a", 1.0, 0.15).set_delay(i * 0.06)).call_deferred()
	var sum := "새 몰랑이 %d마리" % news
	if dups > 0:
		sum += " · 중복 %d마리는 젤리 +%d" % [dups, dups * Save.BOX_DUP_JELLY]
	v.add_child(_wrap(sum + " · 새로 만난 몰랑이는 섬에 놀러 와요", 19))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var again: Button = main._px_btn("한 번 더 · %d" % Save.BOX_PRICE, main.C_YELLOW, 22)
	again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	again.disabled = int(Save.d["jelly"]) < Save.BOX_PRICE
	again.pressed.connect(func(): open_box(1))
	row.add_child(again)
	var ok: Button = main._px_btn("좋아요", main.C_CREAM, 22)
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok.pressed.connect(close_sheet)
	row.add_child(ok)
	main.spawn_molangs()


# ───────────────────────── 프로필 · 친구 ─────────────────────────

func open_profile() -> void:
	var v := _sheet("프로필", 640)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	v.add_child(head)
	var big := MolIcon.new()
	big.custom_minimum_size = Vector2(150, 140)
	big.show_num = false
	big.set_who(Save.avatar())
	head.add_child(big)
	var hv := VBoxContainer.new()
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hv)
	hv.add_child(Mol.lbl(str(Save.home()["name"]), 34, Mol.TEXT, "b"))
	var L = Save.league
	hv.add_child(Mol.lbl("%s 리그 · 최고 %s" % [L.tier_name(), GameCore.score_text(int(Save.d.get("best", 0)))], 20, Mol.TEXT_SUB, "m"))
	var code_l := Mol.lbl("친구 코드 · " + ("불러오는 중…" if L.online() else "랭킹 서버 연결 후"), 20, Mol.AMBER, "m")
	hv.add_child(code_l)
	var nb: Button = main._px_btn("이름 바꾸기", main.C_CREAM, 20)
	nb.pressed.connect(func():
		ask_name("내 이름 (랭킹에 보여요)", str(Save.home()["name"]), func(nm: String):
			Save.home()["name"] = nm.left(10)
			Save.save()
			main.refresh_names()
			L.push_profile()
			open_profile()))
	v.add_child(nb)
	v.add_child(Mol.lbl("프로필 사진 · 모은 몰랑이 중에서 골라요", 20, Mol.TEXT_SUB, "m"))
	var list := _scroll(v, 420)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	list.add_child(grid)
	var opts: Array = ["t:1"]
	for t in range(2, Save.DEX_TO + 1):
		if Save.dex_has(t):
			opts.append("t:%d" % t)
	for m in Save.BOX_MOLS:
		if int(Save.boxmol().get(m["id"], 0)) > 0:
			opts.append("b:" + str(m["id"]))
	for a in opts:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(104, 100)
		var on: bool = a == Save.avatar()
		var st := Mol.sb(Color(0.494, 0.941, 0.784, 0.18) if on else Color(0.02, 0.07, 0.08, 0.6), Mol.MINT if on else Color(0.494, 0.941, 0.784, 0.14), 20, Vector2(4, 4), 3 if on else 1)
		for k in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(k, st)
		var ic := MolIcon.new()
		ic.set_anchors_preset(Control.PRESET_FULL_RECT)
		ic.show_num = a.begins_with("t:")
		ic.set_who(a)
		b.add_child(ic)
		var av: String = a
		b.pressed.connect(func():
			Save.home()["avatar"] = av
			Save.save()
			main.refresh_names()
			L.push_profile()
			open_profile())
		grid.add_child(b)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var fr: Button = main._px_btn("친구", main.C_CREAM, 22)
	fr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fr.pressed.connect(open_friends)
	row.add_child(fr)
	var sh: Button = main._px_btn("공유", main.C_YELLOW, 22)
	sh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh.pressed.connect(main.share_game)
	row.add_child(sh)
	_close_btn(v)
	if L.online():
		var code: String = await L.ensure_code()
		if is_instance_valid(code_l):
			code_l.text = "친구 코드 · " + (code if code != "" else "연결 실패")


func open_friends() -> void:
	var L = Save.league
	var v := _sheet("친구", 640)
	if not L.online():
		v.add_child(_wrap("친구 기능은 랭킹 서버를 연결하면 열려요.\n지금은 「공유」로 게임 링크를 보낼 수 있어요.", 21))
		var sh0: Button = main._px_btn("게임 공유하기", main.C_YELLOW, 22)
		sh0.pressed.connect(main.share_game)
		v.add_child(sh0)
		_close_btn(v)
		return
	var code_l := Mol.lbl("내 친구 코드 · 불러오는 중…", 26, Mol.AMBER, "b")
	v.add_child(code_l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var cp: Button = main._px_btn("코드 복사", main.C_CREAM, 22)
	cp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cp.pressed.connect(func():
		DisplayServer.clipboard_set(L.friend_code())
		main.toast("친구 코드를 복사했어요"))
	row.add_child(cp)
	var inv: Button = main._px_btn("초대 링크 보내기", main.C_YELLOW, 22)
	inv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inv.pressed.connect(main.share_game)
	row.add_child(inv)
	v.add_child(Mol.lbl("친구 코드로 추가", 20, Mol.TEXT_SUB, "m"))
	var arow := HBoxContainer.new()
	arow.add_theme_constant_override("separation", 10)
	v.add_child(arow)
	var le := LineEdit.new()
	le.placeholder_text = "예: 3FA9C21B"
	le.max_length = 8
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le.add_theme_font_size_override("font_size", 26)
	arow.add_child(le)
	var ab: Button = main._px_btn("추가", main.C_YELLOW, 22)
	ab.custom_minimum_size.x = 120
	ab.pressed.connect(func():
		var msg: String = await L.add_friend(le.text)
		main.toast(msg)
		if msg.ends_with("됐어요!"):
			open_rank("friends"))
	arow.add_child(ab)
	var rk: Button = main._px_btn("친구 랭킹 보기", main.C_CREAM, 22)
	rk.pressed.connect(func(): open_rank("friends"))
	v.add_child(rk)
	_close_btn(v)
	var code: String = await L.ensure_code()
	if is_instance_valid(code_l):
		code_l.text = "내 친구 코드 · " + (code if code != "" else "연결 실패")
