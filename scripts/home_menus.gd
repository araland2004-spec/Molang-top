extends Node
## 홈 화면의 창들: 몰랑이 도감 · 랭킹(주간 리그·오늘의 판) · 퀘스트 · 음악 · 설정 · 말풍선 · 처음 안내

const GameCore := preload("res://scripts/game_core.gd")
const MolIcon := preload("res://scripts/ui/mol_icon.gd")
const LvupCard := preload("res://scripts/ui/lvup_card.gd")
const Mark := preload("res://scripts/ui/act_mark.gd")      # 할 일 표시: 빨간 점·딱지 (스위치 act_mark)
const RecFace := preload("res://scripts/ui/rec_face.gd")      # 기록 기계 얼굴 (스위치 story)
var dex_sc:ScrollContainer      # 도감 상자 탭 목록과 보던 자리
var dex_y:=0
const MolCard := preload("res://scripts/ui/mol_card.gd")      # 숫자 몰랑이 카드 (스위치 lvup_one)
const StarHi := preload("res://scripts/ui/star_hi.gd")      # 별빛 · 무지개 · 은하수 인사 (스위치 star_steps)
const Box10Card := preload("res://scripts/ui/box10_card.gd")      # 상자 10개 결과 카드 (스위치 box10_card)
const NameFilter := preload("res://scripts/name_filter.gd")
const ISLES := preload("res://scripts/isles.gd")      # 이름에 못 쓰는 말 (data/name_filter.json)      # 각성·레벨 업 축하 카드 (스위치 lvup_card)

var main: Node3D
var ui: Control
var sheet: Control
var dev_taps := 0
const Social=preload("res://scripts/ui/social_art.gd")
const RA=preload("res://scripts/ui/rank_art.gd")
var rank_tab := "week"
var page_tab := ""
## 숫자 몰랑이 이름 (도감 카드) — 2, 4, 8 ... 순서
## [사용자 요청 2026-12-08] 16·128·256·512·1024 의 특별한 이름은 상자 몰랑이로 옮기고 평범한 이름으로 [자동 결정: 말랑이·동글이·몽실이·쫀득이·보들이]
const NUM_NAMES := ["꼬물이", "찹쌀", "두부", "말랑이", "모찌모찌", "토실이", "동글이", "몽실이", "쫀득이", "보들이", "감자칩", "만두", "방울이", "구름빵", "솜사탕", "별사탕", "몰랑왕"]


## [사용자 결정 2026-12-09] 숫자 몰랑이 이름은 알기 쉽게 숫자 그대로 (2 · 4 · 8 · 16 …). 예전 이름표 NUM_NAMES 는 남겨 둬요
static func num_name(t: int) -> String:
	return GameCore.num_text(t)


static func rarity(t: int) -> int:
	return 1 if t <= 4 else (2 if t <= 8 else (3 if t <= 11 else 4))


func setup(m: Node3D, ui_root: Control) -> void:
	main = m
	ui = ui_root


# ───────────────────────── 창 공통 ─────────────────────────

## [12-08 고침 · 사용자 요청] 페이지 안을 어디를 잡고 끌어도 스크롤되게: 누를 일이 없는 판·줄·칸(PanelContainer 등)이
## 터치를 막고(STOP) 있어서 순위표 줄·시상대·규칙 판 위에서 끌면 안 움직였어요 → 끌기를 스크롤로 넘겨요(PASS). 버튼·입력칸·슬라이더는 그대로.
func _pass_later() -> void:
	await get_tree().process_frame      # 페이지 내용이 다 만들어진 뒤
	if sheet and is_instance_valid(sheet):
		_pass_through(sheet)


static func _pass_through(n: Node) -> void:
	for c in n.get_children():
		if c is Control and not (c is LineEdit or c is TextEdit or c is Range or c is ScrollContainer or c is ScrollBar):
			# 버튼도 PASS: 누르면 그대로 눌리고, 버튼 위에서 시작해 끌면 스크롤돼요 (손가락이 버튼 밖에서 떨어지면 안 눌려요)
			if (c as Control).mouse_filter == Control.MOUSE_FILTER_STOP and not c.has_meta("keep_stop"):
				(c as Control).mouse_filter = Control.MOUSE_FILTER_PASS
		_pass_through(c)

func close_sheet() -> void:
	if sheet:
		main.hud_blocks.erase(sheet)
		if page_tab != "" and page_rise() and sheet.has_meta("rise"):
			_sink(sheet)
		else:
			sheet.queue_free()
		sheet = null
	main.shop_panel = null
	if page_tab != "":
		page_tab = ""
		Mol.page_theme = ""
		main.set_page("")
	main.refresh_ui()


## 페이지가 홈 섬 위로 떠오르기 (스위치 page_rise) [사용자 요청 2026-12-16]: 별하늘 배경 없이 뒤에 섬이 어둡게 비치고,
## 열 때 아래에서 떠올라 자리 잡고, 홈으로 돌아갈 땐 다시 가라앉아요. 같은 페이지 안에서 칸만 바꿀 땐 안 움직여요.
func page_rise() -> bool:
	return Save.feat("page_rise", true)


func _sink(old: Control) -> void:
	var m: Array = old.get_meta("rise")      # [판, 어두운 막]
	old.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED      # 가라앉는 동안엔 안 눌려요
	var p: Control = m[0]
	var dim: Control = m[1]
	main.hud_blocks.erase(p)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if p.has_meta("tw") and (p.get_meta("tw") as Tween).is_valid():
		(p.get_meta("tw") as Tween).kill()
	var tw := old.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(p, "position:y", p.position.y + 120.0, 0.2)
	tw.tween_property(p, "scale", Vector2.ONE * 0.94, 0.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.17)
	tw.tween_property(dim, "modulate:a", 0.0, 0.2)
	tw.chain().tween_callback(old.queue_free)


## 시안 페이지: 하단 선택 탭으로 현재 페이지 표시 (아래 탭은 그대로 보여요). 내용 전체가 안에서 스크롤돼요.
func _page(tab: String) -> VBoxContainer:
	if sheet == null:
		Snd.sfx("ui_open")      # 새로 열 때만 (탭 바꿔 다시 그릴 땐 조용히)
	var from_tab := page_tab      # 열기 전에 보던 페이지 ("" = 홈)
	if sheet:
		main.hud_blocks.erase(sheet)
		sheet.queue_free()
		sheet = null
	page_tab = tab
	Mol.page_theme = tab
	# 말풍선 등이 위·아래 줄을 숨겼어도 페이지에선 다시 보여요
	for c in main.hud_groups:
		if is_instance_valid(c):
			c.visible = true
	main.set_page(tab)
	_pass_later.call_deferred()
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)
	# 아래 탭(bot)보다 밑에 깔아서 탭은 계속 눌려요
	var bot: Control = main.crow_node.get_parent() if is_instance_valid(main.crow_node) else null
	if bot:
		ui.move_child(root, bot.get_index())
	sheet = root
	# 배경은 그대로 두고 뒤쪽 섬의 입력만 차단한다.
	var full_page:=tab in ["shop","rank","dex","quests","profile","friends","play"]
	var popup_on := not full_page and Save.feat("page_popup", true)
	var bg := Control.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(bg)
	ui.move_child(bg,0)
	bg.offset_left = -ui.global_position.x
	bg.offset_right = ui.global_position.x
	root.tree_exited.connect(bg.queue_free)
	var r: Rect2 = main.page_rect()
	var p := PanelContainer.new()
	var st := Mol.sb(Mol.Cool.ICE,Color("#91a6c0",0.8),40,Vector2(22,24),3)
	var adapt:=func():
		var gap:float=main.page_inset()
		st.set_border_width_all(2 if gap<16 else (3 if gap==16 else 4))
		st.content_margin_left=gap+6
		st.content_margin_right=gap+6
	adapt.call()
	st.content_margin_top = 22
	p.add_theme_stylebox_override("panel", StyleBoxEmpty.new() if full_page else st)
	p.position = r.position
	p.size = r.size
	p.custom_minimum_size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(p)
	main.hud_blocks.append(p)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = 12
	if full_page: sc.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER
	p.add_child(sc)
	# 스크롤 막대가 보일 때만 오른쪽을 비워요 (막대가 오른쪽 끝 글자 「남은 시간」 등을 가리던 것)
	var mg := MarginContainer.new()
	mg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(mg)
	var vbar := sc.get_v_scroll_bar()
	vbar.visibility_changed.connect(func(): mg.add_theme_constant_override("margin_right", 14 if vbar.visible else 0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if full_page:
		var stage:=Control.new()
		stage.mouse_filter=Control.MOUSE_FILTER_IGNORE
		mg.add_child(stage)
		stage.add_child(v)
		var fit:=func():
			var zoom:=clampf(minf(sc.size.y/890.0,sc.size.x/680.0),0.78,1.12)
			if tab=="profile": zoom=minf(zoom,minf(sc.size.x/680.0,maxf(.65,sc.size.y/890.0)))
			v.scale=Vector2.ONE*zoom
			v.size=Vector2(minf(890.0,sc.size.x/zoom),0)
			v.position.x=maxf(0,(sc.size.x-v.size.x*zoom)*0.5)
			stage.custom_minimum_size.y=ceilf(v.size.y*zoom)
		sc.resized.connect(fit)
		v.minimum_size_changed.connect(fit)
		fit.call_deferred()
	else:
		mg.add_child(v)
	if popup_on:      # 제목 + 오른쪽 위 X (팝업 창과 같은 모양)
		var tl := Mol.lbl({"shop": "상점", "dex": "도감", "rank": "랭킹", "quests": "퀘스트"}.get(tab, ""), 34, Mol.CREAM, "b")
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tl.custom_minimum_size.y = 60
		v.add_child(tl)
		Mol.ribbon(tl)
		var xs := 64.0
		var x := Mol.close_btn(int(xs))
		x.mouse_filter = Control.MOUSE_FILTER_STOP
		x.set_meta("keep_stop", true)
		x.pressed.connect(close_sheet)
		root.add_child(x)      # 판(스크롤) 밖에 붙여서 내려도 그 자리
		x.size = Vector2(xs, xs)
		var xpos := func(rr: Rect2) -> Vector2:
			if Mol.x_corner_on():      # 모서리 테두리에 걸쳐서 (절반 밖)
				return rr.position + Vector2(rr.size.x - xs * 0.5 - xs * 0.12, -xs * 0.5 + xs * 0.12)
			return rr.position + Vector2(rr.size.x - xs - 14, 16)
		x.position = xpos.call(r)
		root.resized.connect(func(): x.position = xpos.call(main.page_rect()))
		main.hud_blocks.append(x)
	var tw := p.create_tween().set_parallel()
	root.resized.connect(func():
		if not is_instance_valid(p) or not is_instance_valid(bg): return
		if tw.is_valid():
			tw.kill()
			p.modulate.a=1.0
			p.scale=Vector2.ONE
			bg.modulate.a=1.0
		adapt.call()
		var rect:Rect2=main.page_rect()
		p.custom_minimum_size=rect.size
		p.size=rect.size
		p.position=rect.position
		bg.offset_left=-ui.global_position.x
		bg.offset_right=ui.global_position.x, CONNECT_DEFERRED)
	# 피그마 03·04·07: 페이지엔 닫기 X 가 없어요 → 아래 고른 탭을 한 번 더 누르면 홈으로 (예전: 「홈」 탭)
	if full_page and page_rise():
		root.set_meta("rise", [p, bg])
		p.set_meta("tw", tw)
		if from_tab == tab:      # 같은 페이지 안에서 다시 그리기: 안 움직여요
			tw.kill()
			return v
		if from_tab == "":
			bg.modulate.a = 0.0
			tw.tween_property(bg, "modulate:a", 1.0, 0.25)
		p.pivot_offset = Vector2(r.size.x * 0.5, r.size.y)
		p.modulate.a = 0.0
		p.position.y += 150
		p.scale = Vector2.ONE * 0.92
		tw.tween_property(p, "modulate:a", 1.0, 0.2)
		tw.tween_property(p, "position:y", r.position.y, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return v
	p.modulate.a = 0.0
	p.position.y += 30
	tw.tween_property(p, "modulate:a", 1.0, 0.18)
	tw.tween_property(p, "position:y", r.position.y, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return v


func _sheet(title: String, width := 636, closable := true) -> VBoxContainer:
	if sheet == null:
		Snd.sfx("ui_open")
	close_sheet()
	var dim := ColorRect.new()
	dim.color = Color.TRANSPARENT
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.offset_left = -2000      # 폴더블: 가운데 780 폭 밖까지 어둡게
	dim.offset_right = 2000
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(dim)
	main.hud_blocks.append(dim)
	sheet = dim
	if main.empty_hint:
		main.empty_hint.visible = false   # 섬 빈 안내 글이 어두운 막 위로 떠서 창 뒤에 비치던 것 (닫으면 refresh_ui 가 다시 켬)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Mol.jelly_sheet())
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.custom_minimum_size = Vector2(minf(width, ui.get_viewport_rect().size.x - 32), 0)
	dim.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	var tl := Mol.lbl(title if not title.is_empty() else "몰랑이 감상", 36, Mol.CREAM, "b")
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.custom_minimum_size.y = 64
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	v.add_child(tl)
	Mol.ribbon(tl)
	var artwork:={"음악":2,"처음부터 새로 할까요?":15,"다녀왔어요!":6,"내 이름":14}
	if artwork.has(title):
		v.add_child(Mol.hero(artwork[title],108 if title in ["친구","음악"] else 174))
	if closable and Mol.x_corner_on():
		Mol.corner_close(p, close_sheet, 64)
	elif closable:
		var x := Mol.close_btn(60)
		x.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		x.offset_left = -68
		x.offset_right = -8
		x.offset_top = -30
		x.offset_bottom = 30
		x.pressed.connect(close_sheet)
		tl.add_child(x)
	# 내용이 다 붙은 뒤: 글은 가운데, 버튼은 가운데 알약으로 (줄 전체를 쓰는 건 meta "wide")
	(func():
		if not is_instance_valid(v):
			return
		var bw := minf(516.0, p.custom_minimum_size.x - 80)
		for c in v.get_children():
			if c is Label:
				(c as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			elif c is Button and not c.has_meta("wide"):
				c.custom_minimum_size.x = bw
				c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER).call_deferred()
	# [사용자 요청 2026-12-09] 창도 화면 폭에 맞춰 같은 배율로 (폰 세로 720 폭은 1배 그대로, 스위치 ui_fill)
	var fs: float = clampf(ui.size.x / 720.0, 1.0, 1.25) if main.ui_fill() else 1.0
	p.scale = Vector2.ONE * 0.94 * fs
	p.modulate.a = 0.0
	(func():
		p.pivot_offset = p.size / 2
		if fs > 1.0 and p.size.y > 0:      # 긴 창은 화면 높이 안에 들어오게
			fs = maxf(1.0, minf(fs, (ui.size.y - 48.0) / p.size.y))
		var tw := p.create_tween().set_parallel()
		tw.tween_property(p, "scale", Vector2.ONE * fs, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "modulate:a", 1.0, 0.14)).call_deferred()
	return v


func _wrap(text: String, size := 20, col: Color = Mol.TEXT_SUB, width := 560) -> Label:
	var l: Label = main._label(Mol.keep(text), size, Mol.Cool.ink(col), false)      # 밝은 카드 위에서 옅은 글이 안 보이지 않게 (12-19)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = minf(width, ui.get_viewport_rect().size.x - 110)
	return l


## 카드 밖(섬 그림 바로 위)에 놓인 글: 밝은 테두리를 둘러 나무·계단 위에서도 읽히게 (12-19)
func _on_map(l: Label) -> Label:
	l.add_theme_color_override("font_outline_color", Color("#f7fbff", 0.95))
	l.add_theme_constant_override("outline_size", 12)
	return l


func _close_btn(_v: VBoxContainer) -> void:
	pass      # 페이지는 위 X·아래 탭, 팝업은 오른쪽 위 X 로 닫아요 (피그마: 아래 「닫기」 버튼 없음)


## 피그마 젤리 알약 버튼 (gold · mint · cream)
func _jbtn(text: String, kind := "gold", size := 24) -> Button:
	var b: Button = main._px_btn(text, main.C_YELLOW if kind == "gold" else main.C_CREAM, size)
	if kind == "mint":
		Mol.skin(b, "mint")
		b.add_theme_font_override("font", Mol.font("b"))
		for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(st, Mol.MINT_TEXT)
	elif kind == "cream":
		b.add_theme_font_override("font", Mol.font("b"))
	return b


## 피그마 줄 카드: 크림 줄에 왼쪽 이름 · 오른쪽 값 (on = 민트 줄)
func _row(label: String, value: String, on := false) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Mol.glass("mint" if on else "toolbar",Vector2(24,18)))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(hb)
	var a := Mol.lbl(label, 22, Mol.MINT_TEXT if on else Color.WHITE, "b")
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(a)
	hb.add_child(Mol.lbl(value, 22, Mol.MINT_TEXT if on else Color.WHITE, "b"))
	return p


func _scroll(v: VBoxContainer, h: float, cap := 0.5) -> VBoxContainer:
	if page_tab != "":
		# 페이지는 통째로 스크롤돼서 안쪽 스크롤은 안 만들어요
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", 6)
		v.add_child(box)
		return box
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size.y = minf(h, ui.get_viewport_rect().size.y * cap)
	sc.scroll_deadzone = 12
	v.add_child(sc)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 6)
	sc.add_child(inner)
	# [12-08] 창 안 목록도 칸·버튼 위에서 끌면 스크롤되게 (내용이 다 들어온 다음 프레임에)
	(func():
		await get_tree().process_frame
		if is_instance_valid(sc):
			_pass_through(sc)).call()
	return inner


func notice(title: String, text: String, ok: String, cb: Callable) -> void:
	var v := _sheet(title, 636, false)
	var tx := _wrap(text, 22, Mol.TEXT)
	tx.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tx)
	var b: Button = main._px_btn(ok, main.C_YELLOW, 24)
	b.pressed.connect(func():
		close_sheet()
		cb.call())
	v.add_child(b)


func ask_name(_title: String, def: String, cb: Callable, first_name := false) -> void:
	var back:=func():
		close_sheet()
		cb.call(def)
	var c:=Social.popup(self,back,680)
	Social.pic(c,Social.tex(8),105,30,89,89)
	Social.label(c,"내 이름 짓기" if first_name else "이름 바꾸기",196,24,310,104,50)
	var ring:=Panel.new()
	ring.add_theme_stylebox_override("panel",Mol.sb(Color("#098877"),Color("#e8deff"),102,Vector2.ZERO,6))
	ring.get_theme_stylebox("panel").corner_detail=24
	Social.place(c,ring,218,135,204,204)
	Social.pic(ring,DArt.texture(Save.avatar()),12,12,180,180)
	Social.spark(c,170,196,18)
	Social.spark(c,470,252,21)
	var le := LineEdit.new()
	le.text = def
	le.accessibility_name="랭킹에 표시할 이름"
	le.max_length = 10
	le.add_theme_font_override("font", Mol.font("b"))
	le.alignment=HORIZONTAL_ALIGNMENT_CENTER
	le.add_theme_font_size_override("font_size",44)
	le.add_theme_color_override("font_color",Mol.Cool.INK)
	le.add_theme_color_override("caret_color",Social.MINT)
	for k in ["normal","focus","read_only"]:
		le.add_theme_stylebox_override(k,Mol.sb(Color("#f7faff"),Social.MINT if k=="focus" else Color("#deaaff"),44,Vector2(24,8),4))
	Social.place(c,le,54,363,532,104)
	Social.follow_keyboard(c,le)
	var hint:="랭킹에 보여요 · 최대 10자" if first_name or name_edits_left()>=99 else "최대 10자 · 저장하면 변경 기회 1회 사용"
	var err:=Social.label(c,hint,28,469,584,50,25,Social.GOLD)
	le.text_changed.connect(func(_value): err.text=hint)
	Social.button(c,"기본 이름" if first_name else "취소",46,531,264,104,back,false,38)
	var save:=Social.button(c,"저장",330,531,264,104,Callable(),true,42)
	save.pressed.connect(func():
		var nm:=le.text.strip_edges()
		if nm.is_empty():
			err.text="이름을 입력해 주세요"
			le.grab_focus()
			return
		if NameFilter.bad(nm):      # [사용자 요청 2026-12-09] 욕·비방 말 막기
			err.text = "쓸 수 없는 말이 들어 있어요. 다른 이름을 지어 주세요"
			err.visible = true
			Save.buzz(20)
			return
		save.disabled=true
		close_sheet()
		cb.call(nm))
	le.text_submitted.connect(func(_value):
		if not save.disabled and sheet and sheet.is_ancestor_of(save): save.pressed.emit())


## 이름 바꾸기 [사용자 요청 2026-12-09]: 처음 지은 뒤 무료로 한 번 더만 (저장 name_edit, 없으면 0 = 아직 안 바꿈). 스위치 name_once
func name_edits_left() -> int:
	if not Save.feat("name_once", true):
		return 99
	return maxi(0, 1 - int(Save.d.get("name_edit", 0)))


func _rename_btn(after: Callable) -> Button:
	var left := name_edits_left()
	var b: Button = _jbtn(("이름 바꾸기 · 무료 %d번" % left) if left < 99 and left > 0 else ("이름 바꾸기" if left > 0 else "이름은 더 바꿀 수 없어요"), "cream", 24)
	b.disabled = left <= 0
	b.pressed.connect(func():
		if name_edits_left() <= 0:
			return
		var old := str(Save.home()["name"])
		ask_name("내 이름 (랭킹에 보여요)", old, func(nm: String):
			if nm.left(10) != old:
				Save.home()["name"] = nm.left(10)
				Save.d["name_edit"] = int(Save.d.get("name_edit", 0)) + 1
				Save.save()
				main.refresh_names()
				Save.league.push_profile()
			after.call()))
	return b


# ───────────────────────── 말풍선 ─────────────────────────

## go 가 있으면 [스위치 say_choice] 마지막 줄에서 저절로 넘어가지 않고 「나중에」·go 버튼을 보여요(go 를 눌러야 done).
## 세 줄 이상이면 오른쪽 위 「건너뛰기」: 마지막 줄로(go 가 없으면 바로 done) [자동 결정 2026-12-13 03시, 로드맵 F7]
func say(lines: Array, done: Callable, go := "") -> void:
	var choice: bool = go != "" and Save.feat("say_choice", true)
	close_sheet()
	var ov := Control.new()
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(ov)
	main.hud_blocks.append(ov)
	sheet = ov
	# 피그마 01 「16 · 첫 안내」: 말하는 동안 아래 탭은 안 보여요 — 말풍선 아래로 탭 글씨 조각과 빨간 점이 삐져나왔어요. 스위치 say_clean [자동 결정 2026-12-17 05시]
	if Save.feat("say_clean", true):
		ov.set_meta("say", true)
		_dock_for_say()
		ov.tree_exited.connect(_dock_for_say)      # 말풍선이 이어지면 다음 것이 이미 떠 있어서 계속 숨은 채예요
	for c in main.hud_groups:
		c.visible = false
	if main.empty_hint:
		main.empty_hint.visible = false
	var p := PanelContainer.new()
	var rec: bool = Save.Story.on()      # 기록 기계가 말해요 (스위치 story · 끄면 예전 새싹 몰랑이)
	var st := Mol.jelly_sheet(Vector2(26,24))
	if rec:      # 오래된 기계 화면: 짙은 청록 판 + 민트 테두리, 모서리는 덜 둥글게
		st.bg_color = Color("#edf2f7")
		st.border_color = Color("#7ef0c8")
		st.set_corner_radius_all(26)
	st.shadow_color = Color(0, 0, 0, 0.35)
	st.shadow_size = 24
	p.add_theme_stylebox_override("panel", st)
	p.anchor_left = 0.0
	p.anchor_right = 1.0
	p.offset_left = 16
	p.offset_right = -16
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
	var av: Control
	if rec:
		av = RecFace.new()
		av.custom_minimum_size = Vector2(150, 150)
	else:
		var old_av := TextureRect.new()      # 피그마 16: 말풍선 안 노란 새싹 몰랑이
		old_av.texture = load("res://assets/ui/hd/chr_sun.png")
		old_av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		old_av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		av = old_av
		av.custom_minimum_size = Vector2(110, 110)
	av.mouse_filter = Control.MOUSE_FILTER_IGNORE
	av.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hb.add_child(av)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(v)
	var wave: Control
	if rec:      # 이름표 + 소리 물결
		var nr := HBoxContainer.new()
		nr.add_theme_constant_override("separation", 14)
		nr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(nr)
		nr.add_child(Mol.lbl("● " + str(Save.Story.data().get("rec_name", "기록 기계")), 22, Mol.MINT, "b"))
		wave = RecFace.Wave.new()
		wave.custom_minimum_size = Vector2(96, 24)
		wave.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		wave.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nr.add_child(wave)
	var speak := func(b: bool):
		if rec and is_instance_valid(av) and is_instance_valid(wave):
			av.set("talking", b)
			wave.set("talking", b)
	var tl := Mol.lbl("", 27, Color("#dffaf0") if rec else Mol.CREAM, "b")
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.custom_minimum_size = Vector2(100, 110)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(tl)
	var nx := Mol.lbl("눌러서 계속", 20, Mol.MINT, "b")      # TEXT_DIM 은 어두운 말풍선 위에서 깜빡일 때 거의 안 보였어요
	nx.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	nx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(nx)
	var blink := nx.create_tween().set_loops()
	blink.tween_property(nx, "modulate:a", 0.5, 0.6)
	blink.tween_property(nx, "modulate:a", 1.0, 0.6)
	var state := {"i": 0, "tw": null, "end": false}
	# 마지막 줄 고르기 버튼 (go 가 있을 때만): 나중에 = 창만 닫기 · go = done
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 14)
	row.visible = false
	v.add_child(row)
	var finish := func(run: bool):
		if state["end"]:
			return
		state["end"] = true
		if sheet == ov:
			close_sheet()
		if run:
			done.call()
	if choice:
		var later: Button = _jbtn("나중에", "cream", 22)
		later.custom_minimum_size = Vector2(150, 88)
		later.pressed.connect(func(): finish.call(false))
		row.add_child(later)
		var gob: Button = _jbtn(go, "mint", 24)
		gob.custom_minimum_size = Vector2(0, 88)
		gob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gob.pressed.connect(func(): finish.call(true))
		row.add_child(gob)
	var last := func() -> bool: return int(state["i"]) >= lines.size() - 1
	var reveal := func():
		speak.call(false)
		# 마지막 줄 글자가 다 나오면 「눌러서 계속」 대신 버튼 (같은 손가락이 바로 누르지 않게 조금 뒤에)
		if not choice or not last.call() or state["end"]:
			return
		nx.visible = false
		if state.has("sk") and is_instance_valid(state["sk"]):
			(state["sk"] as Control).visible = false      # 이미 마지막 줄이라 건너뛸 게 없어요
		await get_tree().create_timer(0.3).timeout
		if is_instance_valid(row) and not state["end"]:
			row.visible = true
	var show_line := func():
		tl.text = Mol.keep(str(lines[state["i"]]))
		tl.visible_ratio = 0.0
		var tw := tl.create_tween()
		tw.tween_property(tl, "visible_ratio", 1.0, str(lines[state["i"]]).length() * 0.035)
		tw.finished.connect(reveal)
		state["tw"] = tw
		speak.call(true)
		if rec:      # 삑, 삐빅
			main.sfx_tone("rec_beep", 1320, 1320, 0.05, 0.035)
			get_tree().create_timer(0.09).timeout.connect(func(): if is_instance_valid(main) and not state["end"]: main.sfx_tone("rec_beep", 990, 990, 0.04, 0.03))
		else:
			main.sfx_tone("ui_tap", 620 + state["i"] * 40, 760 + state["i"] * 40, 0.06, 0.05)
	if lines.size() >= 3 and Save.feat("say_choice", true):
		var sk := Button.new()
		sk.text = "건너뛰기"
		sk.focus_mode = Control.FOCUS_NONE
		sk.add_theme_font_override("font", Mol.font("b"))
		sk.add_theme_font_size_override("font_size", 24)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			sk.add_theme_color_override(c, Mol.Cool.INK)
		# 섬(3D) 위에서도 읽히게 어두운 알약 (말풍선과 같은 그림자 색)
		var pill := StyleBoxFlat.new()
		pill.bg_color = Mol.Cool.ICE
		pill.set_corner_radius_all(44)
		pill.content_margin_left = 22
		pill.content_margin_right = 22
		for k in ["normal", "hover", "pressed", "focus"]:
			sk.add_theme_stylebox_override(k, pill)
		sk.anchor_left = 1.0
		sk.anchor_right = 1.0
		sk.anchor_top = 1.0
		sk.anchor_bottom = 1.0
		sk.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		sk.grow_vertical = Control.GROW_DIRECTION_BEGIN
		sk.custom_minimum_size = Vector2(170, 88)
		ov.add_child(sk)
		state["sk"] = sk
		# 말풍선 바로 위 오른쪽에 (말풍선 높이가 정해진 다음 프레임에 맞춤)
		var place := func():
			if is_instance_valid(sk) and is_instance_valid(p):
				sk.offset_right = -16
				sk.offset_bottom = -40 - p.size.y - 4
		p.resized.connect(place)
		place.call_deferred()
		sk.pressed.connect(func():
			if state["end"]:
				return
			if not choice:
				finish.call(true)
				return
			sk.visible = false
			if state["tw"]:
				(state["tw"] as Tween).kill()
			state["i"] = lines.size() - 1
			tl.text = Mol.keep(str(lines[state["i"]]))
			tl.visible_ratio = 1.0
			reveal.call())
	ov.gui_input.connect(func(e: InputEvent):
		# 터치·마우스가 둘 다 들어와서 마우스 버튼만 받아요 (한 번 누를 때 두 줄 넘어가던 것)
		var tap: bool = e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT
		if not tap or state["end"]:
			return
		if tl.visible_ratio < 1.0:
			if state["tw"]:
				(state["tw"] as Tween).kill()
			tl.visible_ratio = 1.0
			reveal.call()
			return
		if choice and last.call():
			return      # 마지막 줄은 버튼으로만 (저절로 판에 들어가지 않게)
		state["i"] = int(state["i"]) + 1
		if int(state["i"]) >= lines.size():
			finish.call(true)
			return
		show_line.call())
	show_line.call()


## 기록 기계가 하는 말 (스위치 story, 글 data/story.json rec). 끄면 예전 글
func _rec(key: String, old: Array, vals := {}) -> Array:
	return Save.Story.rec(key, old, vals)


func _dock_for_say() -> void:
	if is_instance_valid(main) and is_instance_valid(main.shared_dock):
		main.shared_dock.modulate.a = 0.0 if is_instance_valid(sheet) and sheet.has_meta("say") else 1.0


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
	say(_rec("boot", ["안녕! 나는 몰랑이야.", "같은 숫자 몰랑이를 던져서 합치면 더 큰 몰랑이가 돼.", "같은 숫자를 여러 번 만들면 친구를 이 섬에 데려올 수 있어!" if Save.Grow.on() else "새 숫자를 만들 때마다 친구들이 이 섬에 놀러 와!", "먼저 랭킹에 보일 이름을 지어 줄래?"]), func():
		ask_name("내 이름 (랭킹에 보여요)", "몰랑", func(nm: String):
			Save.home()["name"] = nm.left(10)
			Save.d["onb"] = "done"
			Save.d["quest"] = 0
			Save.save()
			main.refresh_names()
			say(_rec("named", ["「%s」, 반가워!" % Save.home()["name"],
				"섬을 손가락으로 밀면 살짝 돌고, 두 손가락으로 벌리면 커져.",
				"몰랑이를 누르면 좋아해!"], {"name": Save.home()["name"]}), func(): quest_intro(0,true)),true))
	return true


# ───────────────────────── 퀘스트 ─────────────────────────

func quest_greet() -> bool:
	if str(Save.d.get("onb", "")) != "done" or not Save.quest_ready():
		return false
	if main.island_home and main.island_home.row3():      # 홈 v3: 미션 줄이 줄 긋고 바로 받아요 (창 없이)
		return false
	say(_rec("q_done", ["퀘스트를 깼어요! 「%s」" % Save.quest_cur()["t"], "퀘스트 창에서 %s를 받아요." % ("젤리" if Save.gem_off() else "보석 보상")], {"t": Save.quest_cur()["t"]}), func(): open_quests())
	return true


## ask = true: 퀘스트를 받은 뒤 이어지는 안내 — 판에 바로 들어가지 않고 「하러 가기 / 나중에」로 물어요 (창의 「하러 가기」는 바로)
func quest_intro(i: int, ask := false) -> void:
	if i >= Save.QUESTS.size():
		say(_rec("q_end", ["지금 준비된 퀘스트는 여기까지예요!", "오늘의 판에서 순위를 올려 봐요." if Save.league.daily_only() else "오늘의 판과 주간 리그에서 순위를 올려 봐요."]), func(): pass)
		return
	var q: Dictionary = Save.QUESTS[i]
	match str(q["kind"]):
		"prog":
			say(_rec("q_prog", ["퀘스트: %s!" % q["t"], "스테이지는 판마다 목표가 있는 퍼즐이에요.", "깨면 젤리를 받아요. 젤리는 섬을 살리는 데 써요!" if Save.Revive.on() else "깨면 젤리와 무한 모드에서 쓸 아이템을 받아요."], {"t": q["t"]}), func(): main._go_game("stage:%d" % mini(int(Save.d["prog"]), 196)), "스테이지 하러 가기" if ask else "")
		"endless":
			say(_rec("q_endless", ["이번엔 무한 모드예요!", "양쪽 반원이 다 눌리기 전까지 계속 점수를 쌓아요.",
				"섬을 살릴수록 원이 조금씩 올라가서 더 오래 할 수 있어요." if Save.Revive.on() else "무한 모드 이번 주 최고 점수로 「주간 리그」 순위가 정해져요."]), func(): main._go_game("endless"), "무한 모드 하러 가기" if ask else "")
		"daily":
			say(_rec("q_daily", ["오늘의 판은 하루에 딱 한 번!", "모두 같은 순서로 몰랑이가 나와서, 실력으로 겨뤄요.", "날마다 규칙이 바뀌어요. 랭킹에서 오늘 순위를 볼 수 있어요."]), func(): main.open_daily_or_rank(), "오늘의 판 하러 가기" if ask else "")
		"dex":
			say(_rec("q_dex", ["몰랑이 도감을 채워 봐요!", "같은 숫자를 만들 때마다 바가 한 칸씩 차요.", "다 차면 홈에 데려와서 키워요."] if Save.Grow.on() else ["몰랑이 도감을 채워 봐요!", "판에서 처음 만든 숫자와 상자에서 새로 나온 몰랑이를 모두 세요.", "큰 숫자일수록 젤리를 많이 줘요."]), func(): open_dex())
		# 아래 종류는 예전엔 「하러 가기」를 눌러도 창만 닫히고 아무 일도 없었어요 (12-06 6시)
		"box":
			say(_rec("q_box", ["상점에서 몰랑이 상자를 열어 봐요!", "상자에서는 숫자 몰랑이와 다른 특별한 몰랑이가 나와요."]), func():
				main.shop_tab = "rec"
				main._open_shop())
		"revive":
			main.open_revive()
		"awake", "lvsum":
			say(_rec("q_awake2" if Save.econ2() else "q_awake", ["도감에서 몰랑이를 눌러 봐요!", "데려온 친구는 젤리로 레벨을 올릴 수 있어요." if Save.econ2() else "많이 만들면 데려오고, 더 만들면 레벨을 올릴 수 있어요." if Save.Grow.on() else "많이 만든 몰랑이는 각성하고, 젤리로 레벨을 올릴 수 있어요."]), func(): open_dex())
		"farm":
			if Save.farm_rate() > 0:
				say(_rec("q_farm", [("데려온" if Save.Grow.on() else "각성한") + " 몰랑이들이 농장에서 젤리를 모아 와요.", ("홈 섬 위 「젤리 모으기」 막대를 눌러서 받아요." if Save.feat("farm_bar", true) else "홈에 「몰랑이 농장」 버튼이 보이면 눌러서 받아요.")]), func(): pass)
			else:
				say(_rec("q_farm0", ["먼저 몰랑이를 데려와 봐요!", "데려온 몰랑이가 섬에서 젤리를 모아 와요."] if Save.Grow.on() else ["먼저 도감에서 몰랑이를 각성해 봐요!", "각성한 몰랑이가 농장에서 젤리를 모아 와요."]), func(): open_dex())
		_:
			pass


func _after_claim(q: Dictionary) -> void:
	var lines: Array = ["%s %d개를 받았어요!" % [Save.rw_name(), int(q.get("got", 0))]]
	if q["id"] == "stage5" and Save.gem_off():
		if Save.econ2():
			lines.append("선물 상자도 %d개 받았어요. 상점에서 열어 봐요!" % Save.econ_i("box_gift", "quest_stage5", 0))
		lines.append("젤리는 친구를 키우고 섬을 살리는 데 써요." if Save.econ2() else "젤리는 섬을 살리고 몰랑이 상자를 여는 데 써요." if Save.Revive.on() and Save.box_on() else "젤리는 몰랑이 상자를 여는 데 써요." if Save.box_on() else "젤리는 모아 두면 나중에 열릴 몰랑이 상자에 써요.")
	elif q["id"] == "stage5":
		if Save.stage_cap_on():
			lines.append_array(["보석은 스테이지 입장 횟수를 늘리는 데 써요.",
				"스테이지는 하루 %d번인데, 보석 %d개로 1번 더 들어갈 수 있어요." % [Save.STAGE_DAILY, Save.STAGE_ENTRY_GEM]])
		else:
			lines.append("보석은 상점에서 젤리로 바꾸거나, 자리 비운 보상을 2배로 받을 때 써요.")
	say(_rec("claim_first2" if q["id"] == "stage5" and Save.econ2() else "claim_first" if q["id"] == "stage5" and Save.Revive.on() and Save.box_on() else "claim", lines, {"rw": Save.rw_name(), "n": int(q.get("got", 0)), "box": Save.econ_i("box_gift", "quest_stage5", 0)}) if Save.gem_off() else lines, func(): quest_intro(Save.quest_idx(), true))


func open_quests() -> void:
	var c:=Social.page(self,"quests")
	Social.pic(c,Social.tex(4),215,-51,210,178)
	Social.spark(c,196,35,19)
	Social.spark(c,444,30,20)
	var idx:=clampi(Save.quest_idx(),0,Save.QUESTS.size())
	var past:=[]      # 바로 앞에 깬 퀘스트 둘 (건너뛴 것 빼고)
	var pi:=Save.quest_step(idx,-1)
	while pi>=0 and past.size()<2:
		past.push_front(pi)
		pi=Save.quest_step(pi,-1)
	var done:=past.size()
	for j in done:
		var q:Dictionary=Save.QUESTS[past[j]]
		var row:=Social.panel(c,24,121+j*110,592,99,32,true)
		Social.pic(row,Social.tex(7),16,12,75,75)
		# 「… 채우기 (128 만들기)」처럼 긴 이름은 한 줄에 줄이면 17 까지 작아져서 두 줄로 (가이드: 18 이상) [자동 결정 2026-12-16 05시]
		var cut:int=str(q.t).find(" (")
		if cut>0:
			Social.label(row,str(q.t).substr(0,cut),102,8,329,50,29,Social.INK).horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
			Social.label(row,str(q.t).substr(cut+2).trim_suffix(")"),102,52,329,36,23,Color("#0b5a56")).horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
		else:
			Social.label(row,q.t,102,0,329,99,32,Social.INK).horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
		Social.pic(row,main.gem_icon(),437,12,74,75)
		Social.label(row,str(Save.rw_n(q.gem)),513,0,67,99,36,Social.INK)
	var y:=121+done*110
	var area:=Social.panel(c,22,y,596,706-y,45)
	var h:=int(area.size.y)
	Social.shine(area,8,70,580,h-100)      # 제목(위 10~74) 글자를 반짝이가 가리지 않게 아래로
	Social.pic(area,Social.tex(1),44,72+maxi(0,(h-474)/2),508,mini(h-164,310))
	if idx<Save.QUESTS.size():
		var q:Dictionary=Save.quest_cur()
		Social.label(area,q.t,27,10,542,64,43)
		var ready:=Save.quest_ready()
		var reward:=Social.panel(area,16,h-92,564,82,41)
		Social.pic(reward,main.gem_icon(),15,8,72,66)
		Social.label(reward,"%d/%d  %s %d개"%[mini(Save.quest_val(q),q.need),q.need,Save.rw_name(),Save.rw_n(q.gem)],94,0,253,82,29)
		var claim:=Social.button(reward,"받기" if ready else "하러 가기",357,1,206,80,Callable(),true,34)
		claim.pressed.connect(func():
			if Save.quest_idx()!=idx: return
			claim.disabled=true
			if Save.quest_ready():
				var got:=Save.quest_claim()
				close_sheet()
				main.sfx_tone("ui_reward",660,1320,.12,.12)
				Save.buzz(30)
				_after_claim(got)
			else:
				close_sheet()
				quest_intro(idx))
	else:
		Social.label(area,"모든 퀘스트 완료!",10,16,576,65,42)
	var nxt:=Save.quest_step(idx,1)
	if nxt<Save.QUESTS.size():
		Social.button(c,"다음 퀘스트  ›",23,731,305 if Save.dm_on() else 594,88,func():
			var q:Dictionary=Save.QUESTS[nxt]
			var next:=Social.popup_list(self,"다음 퀘스트",open_quests)
			next.add_child(Social.S.picture(5,180,254))
			next.add_child(DArt.caption(q.t,27))
			next.add_child(DArt.caption("%s %d개"%[Save.rw_name(),Save.rw_n(q.gem)],32,Social.MINT))
			var back:=DArt.button("퀘스트로",true,80,31)
			back.pressed.connect(open_quests)
			next.add_child(back),false,31)
	if Save.dm_on():
		var last:=nxt>=Save.QUESTS.size()
		Social.button(c,"출석 · 미션",23 if last else 340,731,594 if last else 277,88,_daily_tasks,false,31)


func _daily_tasks():
	var v:=Social.popup_list(self,"출석 · 오늘의 미션",open_quests)
	var inner:=_scroll(v,584,.61)
	preload("res://scripts/ui/daily_panel.gd").build(self,inner)
	var back:=DArt.button("퀘스트로",true,78,30)
	back.pressed.connect(open_quests)
	v.add_child(back)


# ───────────────────────── 몰랑이 도감 ─────────────────────────

var dex_tab := "num"
var dex_filter := "first"
const DEX_FILTERS := [["first","첫 친구"],["next","성장"],["rare","전설"],["all","전체"]]      # (예전 숫자 몰랑이 나눔 — 12-08 부터 안 써요)
var box_filter := "all"
const BOX_FILTERS := [["all","전체"],["land","육지"],["sea","호수"],["season","시즌"]]


static func rarity_name(t: int) -> String:
	return ["일반", "일반", "희귀", "특별"][rarity(t) - 1]


func _dex_pass(t: int) -> bool:
	match dex_filter:
		"first": return t<=5
		"next": return t>=6 and t<=10
		"rare": return t>10
	return true


const DArt=preload("res://scripts/ui/dex_art.gd")
const Store=preload("res://scripts/ui/store_art.gd")

func _collection_page()->VBoxContainer:
	var base:=_page("dex")
	var panel:=Store.panel(878)
	base.add_child(panel)
	var v:=VBoxContainer.new()
	v.add_theme_constant_override("separation",12)
	panel.add_child(v)
	return v

func welcome_group() -> void:
	var pending := Save.Grow.waiting()
	if pending.is_empty():
		close_sheet()
		return
	var later := func():
		Save.d["defer_group"] = str(pending)
		Save.save()
		close_sheet()
	var c:=Social.popup(self,later,690)
	Social.label(c,"새 친구 %d마리" % pending.size(),50,30,540,88,49)
	Social.label(c,"먼저 만나고 싶은 친구를 눌러 보세요",40,120,560,48,28)
	for i in mini(6,pending.size()):
		var t:int=pending[i]
		var x:=56+(i%3)*180+(maxi(0,3-pending.size())*90)      # 세 마리까지는 가운데 한 줄 (아래가 비지 않게)
		var y:=(184 if pending.size()>3 else 261)+(i/3)*154
		var b:=Social.button(c,"",x,y,168,144,func(): MolCard.open(main,t,welcome_group,true),false)
		b.accessibility_name=num_name(t)
		Social.pic(b,DArt.texture("t:%d"%t),30,6,108,92)
		Social.label(b,num_name(t),5,98,158,38,26)
	var label:="모두 데려오기 · %d마리"%pending.size()
	Social.button(c,label,48,505,544,94,func():
		if not is_instance_valid(sheet) or not sheet.is_ancestor_of(c): return
		var n:=Save.Grow.bring_group()
		var more:=n*Save.nest_friend()
		close_sheet()
		if n>0:
			main.spawn_molangs()
			main.refresh_ui()
			main._toast("친구 %d마리가 섬에 왔어요!"%n+("\n섬 젤리 시간당 +%s"%Save.day_text(more) if more>0 else "")),true,36)
	Social.button(c,"나중에 도감에서 보기",80,606,480,68,later,false,26)

func _pal_page(v:VBoxContainer) -> void:
	var pals:=Save.pal_keys()
	v.add_child(DArt.caption("나의 단짝   %d / 3"%pals.size(),36))
	v.add_child(DArt.caption("친구 카드에서 단짝을 고르면 섬 앞쪽에 모여요",23))
	for k in pals:
		var row:=HBoxContainer.new()
		row.add_theme_constant_override("separation",10)
		v.add_child(row)
		var pic:=DArt.pic(Save.Story.key_of(k),106,106)
		row.add_child(pic)
		var who:=str(Save.box_mol(k).n) if k is String else Save.mol_label(k)
		var b:=DArt.button("%s  ·  Lv.%d"%[who,Save.friend_lv(k)],false,96,26)
		b.pressed.connect(_show_pal.bind(k))
		row.add_child(b)
		var visit:=DArt.button("만나기",true,96,25)
		visit.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		visit.custom_minimum_size.x=142
		visit.pressed.connect(_visit_pal.bind(k))
		row.add_child(visit)
		if Save.Revive.done():
			if StarHi.on():
				var hi:=StarHi.row(self,k)
				hi.pressed.connect(StarHi.confirm.bind(self,k))
				v.add_child(hi)
				continue
			var stars:=DArt.button("별빛 인사 보유 중" if Save.has_stars(k) else "별빛 인사 꾸미기  ·  젤리 %s"%main._comma(Save.econ_i("growth","memory_price",3000)),false,68,24)
			stars.disabled=Save.has_stars(k)
			stars.pressed.connect(_confirm_stars.bind(k))
			v.add_child(stars)
	if pals.size()<3:
		var go:=DArt.button("단짝 고르기  ›",true,86,30)
		go.pressed.connect(func(): dex_filter="all"; open_dex("num"))
		v.add_child(go)
	StarHi.others(self,v)
	if not Save.Revive.done():
		v.add_child(DArt.caption("섬 복원을 마치면 별빛 인사를 꾸밀 수 있어요",22))

## 막 바뀐 화면을 잠깐 못 누르게: 빠르게 두 번 누른 둘째 터치가 새 화면의 버튼을 누르지 않도록 (12-20 QA)
func rest_sheet(sec:=0.45) -> void:
	var s:=sheet
	if not is_instance_valid(s): return
	s.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_DISABLED
	await main.get_tree().create_timer(sec).timeout
	if is_instance_valid(s) and s==sheet: s.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_INHERITED

func _confirm_stars(k) -> void:
	var price:=Save.econ_i("growth","memory_price",3000)
	var c:=Social.popup(self,open_dex.bind("pals"),540)
	Social.label(c,"별빛 인사",50,34,540,78,46)
	Social.pic(c,DArt.texture(Save.Story.key_of(k)),220,112,200,162)
	Social.label(c,"이 친구를 톡 누르면 별빛이 피어나요",20,278,600,60,29)
	Social.label(c,"한 번 구매하면 단짝을 바꿔도 남아요",20,336,600,45,24)
	var b:=Social.button(c,"젤리 %s개로 구매"%main._comma(price),52,400,536,100,func():
		if is_instance_valid(sheet) and sheet.is_ancestor_of(c) and Save.buy_stars(k):
			open_dex("pals")
			rest_sheet()
			main.toast_top("별빛 인사를 배웠어요! 만나기를 눌러 보세요"),true,32)
	b.disabled=int(Save.d["jelly"])<price
	if b.disabled: b.modulate.a=0.55

func _show_pal(k) -> void:
	if k is String: MolCard.open_box(main,k,open_dex.bind("pals"))
	else: MolCard.open(main,k,open_dex.bind("pals"))

func _visit_pal(k) -> void:
	close_sheet()
	await main.visit_pal(k)

func open_dex(tab := "") -> void:
	if tab!="": dex_tab=tab
	var v:=_collection_page()
	var box:=dex_tab=="box"
	var res_on:=Save.research_on()
	if dex_tab=="res" and not res_on: dex_tab="num"
	var box_tab:=Save.box_on() or Save.boxmol_count()>0      # 상자가 꺼져 있고 모은 것도 없으면 탭을 감춰요
	if box and not box_tab: dex_tab="num"; box=false
	var tab_list:=[["num","숫자"]]
	if box_tab: tab_list.append(["box","상자"])
	if res_on: tab_list.append(["res","연구"])
	if not res_on: tab_list=[["num","숫자 몰랑이"],["box","상자 몰랑이"]] if box_tab else [["num","숫자 몰랑이"]]
	tab_list.insert(0,["pals","단짝"])
	var tabs:=DArt.tabs(tab_list,dex_tab,open_dex)
	v.add_child(tabs)
	if Mark.dex_up(): Mark.dot(tabs.get_child(1))      # 어느 탭에 할 일이 있는지
	if res_on and Mark.research_up(): Mark.dot(tabs.get_child(tabs.get_child_count()-1))
	if dex_tab=="pals":
		_pal_page(v)
		return
	if dex_tab=="res":      # 연구 (젤리로 사는 영구 강화, 스위치 research)
		preload("res://scripts/ui/research_page.gd").build(self,v)
		return
	var count:=DArt.button("모은 몰랑이   %d/%d"%[Save.boxmol_count(),Save.BOX_MOLS.size()] if box else "수집률   %d/%d"%[Save.dex_count(),Save.DEX_TO-Save.DEX_FROM+1],false,65,29)
	count.icon=Store.icon(12 if box else 1)
	count.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
	count.mouse_filter=Control.MOUSE_FILTER_IGNORE
	v.add_child(count)
	if box:
		v.add_child(DArt.tabs(BOX_FILTERS,box_filter,func(k): box_filter=k; open_dex("box")))
	else:
		v.add_child(DArt.tabs(DEX_FILTERS,dex_filter,func(k): dex_filter=k; open_dex("num")))
	if not box:
		var pending:=Save.Grow.waiting()
		if pending.size()>0:
			var bring:=DArt.button("데려올 친구 %d마리  ›"%pending.size(),true,72,28)
			bring.pressed.connect(welcome_group)
			v.add_child(bring)
		if dex_filter!="all":
			var total:=0
			var have:=0
			for t in range(1,Save.DEX_TO+1):
				if _dex_pass(t):
					total+=1
					if Save.dex_has(t): have+=1
			count.text="%s    %d / %d"%[{"first":"2 ~ 32","next":"64 ~ 1,024","rare":"2,048 ~ 16,384"}.get(dex_filter,""),have,total]
	var foot:bool=Save.econ2() and Mark.on() and Save.feat("dex_foot",true)      # 레벨은 칸 아래 줄로
	var grid:=GridContainer.new()
	grid.columns=3 if box or dex_filter!="all" else 4
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if box:
		var sc:=ScrollContainer.new()
		sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		sc.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER
		sc.scroll_deadzone=10
		sc.custom_minimum_size.y=474
		sc.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		v.add_child(sc)
		sc.add_child(grid)
		dex_sc=sc
		for m in Save.BOX_MOLS:
			if box_filter=="season" and not (m.has("season") or int(m.r)==3): continue
			if box_filter=="sea" and not m.get("sea",false): continue
			if box_filter=="land" and m.get("sea",false): continue
			var n:=int(Save.boxmol().get(m.id,0))
			var cell:=DArt.tile("b:"+str(m.id),n>0,true,"")
			cell.accessibility_name=str(m.n) if n>0 else "미발견"
			if n>0 and foot: Mark.foot(cell,Save.friend_lv(str(m.id)),Save.friend_lv(str(m.id))>=Save.MOL_LV_MAX,Save.box_lv_block(str(m.id))=="")
			elif n>0 and Save.econ2() and Save.box_lv_block(str(m.id))=="": Mark.tag(cell,"Lv.%d ▲"%Save.friend_lv(str(m.id)),false)
			cell.pressed.connect(show_box_character.bind(m,n))
			grid.add_child(cell)
		var go:=DArt.button("상자 열기",true,88,35)
		go.icon=Store.icon(12)
		go.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
		go.pressed.connect(func(): main.shop_tab="rec"; main._open_shop())
		v.add_child(go)
	else:
		v.add_child(grid)
		for t in range(Save.DEX_FROM,Save.DEX_TO+1):
			if not _dex_pass(t): continue
			var e:Dictionary=Save.dex().get(str(t),{})
			var owned:=int(e.get("n",0))>0
			var badge:=num_name(t) if owned else ""
			var can_up:=owned and Save.mol_block(t)==""
			if can_up and not Mark.on(): badge+=" ▲"
			elif int(e.get("s",0))>0: badge+=" ★"
			var cell:=DArt.tile("t:%d"%t,owned,false,badge)
			cell.accessibility_name=badge if owned else "미발견"
			if foot and owned and Save.mol_lv(t)>0:
				Mark.foot(cell,Save.mol_lv(t),Save.mol_lv(t)>=Save.MOL_LV_MAX,can_up)
				_corner_num(cell)
			elif can_up: Mark.tag(cell,("데려오기!" if Save.Grow.on() else "각성 가능!") if Save.mol_lv(t)==0 else ("Lv.%d ▲"%Save.mol_lv(t) if Save.econ2() else "레벨 업 가능!"),Save.mol_lv(t)==0)
			cell.pressed.connect(open_dex_detail.bind(t,e))
			if Save.Grow.on() and Save.mol_lv(t)==0: _meet_bar(cell,t,int(e.get("n",0)))
			grid.add_child(cell)
		var pick:=preload("res://scripts/ui/grow_pick.gd").dex_button(main)      # 지금 키우기 좋은 친구 (스위치 grow_pick)
		if pick: v.add_child(pick)

## 아직 안 데려온 칸: 어둡게 + 「데려오기」 바
func _meet_bar(cell:Button,t:int,made:int) -> void:
	var need:=maxi(1,Save.mol_need(t,0))
	if made>0:
		for c in cell.get_children():
			if c is TextureRect: c.modulate=Color(.52,.48,.78)
	var p:=ProgressBar.new()
	p.name="MeetBar"
	p.show_percentage=false
	p.max_value=1.0
	p.step=0.0
	p.value=clampf(float(made)/need,0.0,1.0)
	p.mouse_filter=Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("background",Mol.sb(Color("#c7d5e4"),Color("#ecf2fa"),14,Vector2.ZERO,2))
	p.add_theme_stylebox_override("fill",Mol.sb(Color("#10c9ac"),Color("#baffef"),14,Vector2.ZERO,1))
	cell.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	p.offset_left=12; p.offset_right=-12; p.offset_top=-36; p.offset_bottom=-9
	var l:=DArt.caption("%d/%d"%[mini(made,need),need] if made>0 else "?",20)
	l.add_theme_constant_override("outline_size",5)
	l.add_theme_color_override("font_outline_color",Color("#f7fbff"))
	p.add_child(l)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_corner_num(cell)


## 칸의 숫자 이름표를 왼쪽 위로 (아래는 바·레벨 줄 자리)
func _corner_num(cell:Button) -> void:
	for c in cell.get_children():      # 숫자 이름표만 (바·줄 안의 글은 그대로)
		if c is Label:
			c.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
			var y:=28.0 if cell.has_node("ActTag") else 6.0      # 「데려오기!」 딱지가 붙은 칸은 그 아래로 (숫자가 딱지에 가려지던 것)
			c.offset_top=y; c.offset_bottom=y+26; c.offset_left=12
			c.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
			c.add_theme_constant_override("outline_size",6)
			c.add_theme_color_override("font_outline_color",Color("#f7fbff"))


func _detail_header(v:VBoxContainer,title:String,tab:String):
	var head:=HBoxContainer.new()
	var spacer:=Control.new()
	spacer.custom_minimum_size.x=74
	head.add_child(spacer)
	var name_l:=DArt.caption(title,45)
	name_l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	head.add_child(name_l)
	var x:=DArt.button("×",false,74,44)
	x.size_flags_horizontal=Control.SIZE_SHRINK_END
	x.custom_minimum_size.x=74
	x.pressed.connect(open_dex.bind(tab))
	head.add_child(x)
	v.add_child(head)

## 친구 카드를 닫고 도감으로: 보던 자리까지 다시 내려 줘요 (예전엔 맨 위로 돌아가서 아래쪽 친구를 키울 때마다 다시 내려야 했어요)
func open_dex_back(tab:String) -> void:
	open_dex(tab)
	var sc:=dex_sc
	if tab!="box" or dex_y<=0 or not is_instance_valid(sc): return
	await main.get_tree().process_frame
	if is_instance_valid(sc): sc.scroll_vertical=dex_y

func show_box_character(m:Dictionary,n:int):
	if n>0 and MolCard.friend_on():
		if is_instance_valid(dex_sc): dex_y=dex_sc.scroll_vertical
		MolCard.open_box(main,str(m.id))
		return
	var v:=_collection_page()
	_detail_header(v,m.n,"box")
	var lv_on:=Save.econ2() and n>0
	var stage:=DArt.podium("b:"+str(m.id),330 if lv_on else 454)
	v.add_child(stage)
	var owned:=Save.BOX_MOLS.filter(func(entry): return int(Save.boxmol().get(entry.id,0))>0)
	var idx:=owned.find(m)
	if owned.size()>1:
		for dir in [-1,1]:
			var b:=DArt.button("이전" if dir<0 else "다음",false,78,24)
			stage.add_child(b)
			b.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT if dir<0 else Control.PRESET_CENTER_RIGHT)
			b.offset_left=6 if dir<0 else -84
			b.offset_right=84 if dir<0 else -6
			b.offset_top=-39
			b.offset_bottom=39
			var target:Dictionary=owned[posmod(idx+dir,owned.size())]
			b.pressed.connect(show_box_character.bind(target,int(Save.boxmol()[target.id])))
	var dots:=HBoxContainer.new()
	dots.alignment=BoxContainer.ALIGNMENT_CENTER
	v.add_child(dots)
	for j in owned.size(): dots.add_child(DArt.caption("●",19 if owned.size()<15 else 14,Mol.MINT if j==idx else Color("#a58adb")))
	if lv_on: _box_level(v,m)
	else: v.add_child(DArt.caption("%s  ·  모은 수 %d"%[Save.RARITY[m.r],n],28,Mol.AMBER))
	if n>0 and Save.Grow.box_on(): v.add_child(DArt.caption(Save.Grow.text(str(m.id)),25,Mol.MINT))
	var back:=DArt.button("도감으로",true,110,38)
	back.icon=Store.icon(1)
	back.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
	back.pressed.connect(open_dex.bind("box"))
	v.add_child(back)

## 상자 친구 레벨 업 (스위치 growth_econ): 젤리로 올리고, 같은 친구가 또 나오면 솜털이 가족이 늘어요
func _box_level(v:VBoxContainer,m:Dictionary) -> void:
	var id:=str(m.id)
	var lv:=Save.friend_lv(id)
	var top:=lv>=Save.MOL_LV_MAX
	v.add_child(DArt.caption("%s  ·  Lv.%d%s"%[Save.RARITY[m.r],lv,"  최고 레벨" if top else ""],34,Mol.AMBER))
	var line:="하루 젤리 +"+Save.day_text(Save.friend_day(id,lv))
	if not top: line+="  →  +"+Save.day_text(Save.friend_day(id,lv+1))+("  2배!" if lv+1 in [5,10] else "")
	v.add_child(DArt.caption(line,28))
	v.add_child(DArt.caption("솜털이 가족 %d / %d"%[Save.family(id),int(Save._gv("family_max"))],25,Color("#ffd9f0")))
	if top: return
	var cost:=Save.friend_cost(id,lv)
	var up:=DArt.button("레벨 업  ·  젤리 "+main._comma(cost),true,96,36)
	up.name="BoxLvUp"
	if Save.box_lv_block(id)!="": up.modulate.a=.7
	var t0:=Time.get_ticks_msec()
	up.pressed.connect(func():
		if Time.get_ticks_msec()-t0<120 or Save.friend_lv(id)!=lv: return
		if Save.box_lvup(id):
			Save.buzz(30)
			main.sfx_tone("ui_reward",660,1320,0.12,0.12)
			main.refresh_ui()
			show_box_character(m,int(Save.boxmol()[id]))
			return
		Snd.sfx("ui_error")
		if main.JellyShort.on(): main.JellyShort.open(main,cost,"%s 레벨 업"%m.n,func(): show_box_character(m,int(Save.boxmol()[id])))
		else: main._toast(Save.box_lv_block(id)))
	v.add_child(up)

func open_dex_detail(t:int,e:Dictionary)->void:
	if MolCard.on():      # [사용자 요청 2026-12-16] 상세 + 레벨 업 축하를 팝업 하나로 (스위치 lvup_one, 끄면 아래 예전 두 창)
		MolCard.open(main,t)
		return
	var v:=_collection_page()
	_detail_header(v,Save.mol_label(t),"num")
	v.add_child(DArt.podium("t:%d"%t,324))
	var lv:=Save.mol_lv(t)
	var made:=int(e.get("n",0))
	v.add_child(DArt.caption("Lv.%d   ·   발견 횟수 %d회   ·   반짝이 %d회"%[lv,made,int(e.get("s",0))],27,Mol.AMBER))
	if lv<Save.MOL_LV_MAX:
		var meter:=ProgressBar.new()
		meter.max_value=maxi(1,Save.mol_need(t,lv))
		meter.value=made
		meter.show_percentage=false
		meter.custom_minimum_size.y=60
		meter.add_theme_stylebox_override("background",Mol.sb(Color("#c7d5e4"),Color("#ecf2fa"),30,Vector2.ZERO,3))
		meter.add_theme_stylebox_override("fill",Mol.sb(Color("#10c9ac"),Color("#baffef"),30,Vector2.ZERO,2))
		var label:=DArt.caption("%d / %d   →   Lv.%d"%[made,int(meter.max_value),lv+1],24)
		label.add_theme_constant_override("outline_size",6)
		label.add_theme_color_override("font_outline_color",Color("#f7fbff"))
		meter.add_child(label)
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.add_child(meter)
	var hint:="각성하면 어떤 동물로 자랄지 알 수 있어요"
	if Save.species_known(t):
		hint=Save.mol_abil_text(t,lv)+"  ·  하루 젤리 +"+Save.farm_day_text(t,lv)
	v.add_child(_wrap(hint,22,Color.WHITE,520))
	if lv<Save.MOL_LV_MAX: v.add_child(_wrap("다음 레벨 · "+Save.mol_abil_text(t,lv+1),22,Mol.MINT,520))
	var why := Save.mol_block(t)
	if lv < Save.MOL_LV_MAX:
		var ub := Mol.btn(("각성하기" if lv == 0 else "레벨 업") + " · 젤리 " + main._comma(Save.mol_cost(t, lv)), "primary", 26)
		Store.skin(ub)
		ub.add_theme_font_size_override("font_size",30)
		ub.icon = main._jelly_icon()
		ub.add_theme_constant_override("icon_max_width", 40)
		ub.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT      # [12-16 02시] 가운데 정렬이면 젤리 그림이 「젤리」 글자를 덮었어요
		var jelly_only: bool = why == "젤리가 모자라요" and main.JellyShort.on()      # 젤리만 모자라면 눌러서 「어디서 버나요」 창 (F4)
		ub.disabled = why != "" and not jelly_only
		if jelly_only:
			ub.modulate.a = 0.7
		ub.pressed.connect(func():
			if Save.mol_block(t) == "젤리가 모자라요" and main.JellyShort.on():
				Snd.sfx("ui_error")
				main.JellyShort.open(main, Save.mol_cost(t, lv), "%s %s" % [num_name(t), "각성" if lv == 0 else "레벨 업"],
					func(): open_dex_detail(t, Save.dex().get(str(t), e)))
				return
			if Save.mol_lvup(t):
				Save.buzz(40)
				if lv == 0:
					main.sfx_tone("jg_awaken", 520, 1560, 0.32, 0.1)     # 각성 징글 (파일이 생기면 그 소리)
				else:
					main.sfx_tone("ui_reward", 660, 1320, 0.12, 0.12)
				main.refresh_ui()
				# 분화 레벨이 됐으면 창을 닫고 홈에서 새 섬(또는 건너간 알림)을 보여 줘요
				if main.ISLES.on(Save) and lv + 1 == main.ISLES.evolve_lv() and main.ISLES.isle_of(t) != "":
					main._toast("%s %s! %s" % [num_name(t), "각성" if lv == 0 else "Lv.%d" % (lv + 1), Save.mol_abil_text(t, lv + 1)])
					close_sheet()
					main.check_isle_news.call_deferred()
					return
				if LvupCard.on():      # 각성·레벨 업 축하 카드 (피그마 09 「08 · 레벨 업!」, 스위치 lvup_card)
					LvupCard.open(main, t, lv, func(): open_dex_detail(t, Save.dex().get(str(t), e)))
					return
				main._toast("%s %s! %s" % [num_name(t), "각성" if lv == 0 else "Lv.%d" % (lv + 1), Save.mol_abil_text(t, lv + 1)])
				open_dex_detail(t, Save.dex().get(str(t), e)))
		v.add_child(ub)
		if why != "":
			var wl := Mol.lbl(why, 20, Mol.TEXT, "m")
			wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(wl)
	var back:=DArt.button("도감으로",false,66,26)
	back.pressed.connect(func(): open_dex("num"))
	v.add_child(back)


# ───────────────────────── 랭킹 ─────────────────────────

func open_rank(tab := "") -> void:
	if tab != "":
		rank_tab = tab
	var L = Save.league
	if L.daily_only():      # 랭킹은 오늘의 판만 → 탭 없이 한 화면
		rank_tab = "daily"
	var v := _page("rank")
	if not L.daily_only(): v.add_child(DArt.tabs([["week","주간 리그"],["friends","친구"],["daily","오늘의 판"]],rank_tab,open_rank,true))
	var panel:=Store.panel(770)
	if rank_tab=="daily": panel.get_child(0).hide()
	v.add_child(panel)
	v=VBoxContainer.new()
	v.add_theme_constant_override("separation",10)
	panel.add_child(v)
	if rank_tab == "week":
		await L.refresh_week()
		if sheet == null or not is_instance_valid(v) or not sheet.is_ancestor_of(v):
			return
		_week_view(v)
	elif rank_tab == "friends":
		await L.refresh_friends()
		if sheet == null or not is_instance_valid(v) or not sheet.is_ancestor_of(v):
			return
		_friend_view(v)
	else:
		await L.refresh_daily()
		if sheet == null or not is_instance_valid(v) or not sheet.is_ancestor_of(v):
			return
		_daily_view(v)
	if L.daily_only():
		var notes:=[_on_map(DArt.caption("오늘의 판에는 섬과 몰랑이 효과가 적용되지 않아요",23,Mol.MINT))]
		if not L.online(): notes.append(_on_map(DArt.caption("지금은 이 기기의 연습 상대와 겨뤄요",18,Color("#d9d2ff"))))
		DArt.map_note(v,notes)
	elif not L.online() and rank_tab!="friends":
		v.add_child(DArt.caption("연습 리그  ·  이 기기의 연습 상대와 겨뤄요",18,Color("#d9d2ff")))


func _week_view(v:VBoxContainer):
	var L=Save.league
	var rows:Array=L.board
	var z:Vector2i=L.zones(rows.size())
	var head:=HBoxContainer.new()
	head.alignment=BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation",12)
	var left:=RA.pic(7,63,63)
	left.flip_h=true
	head.add_child(left)
	var shield:=RA.pic(4+mini(L.tier(),2),100,100)
	if L.tier()>2: shield.texture=Mol.art("tier_%d"%L.tier(),96)
	head.add_child(shield)
	head.add_child(DArt.caption(L.tier_name()+" 리그",48))
	head.add_child(RA.pic(7,63,63))
	v.add_child(head)
	if rows.size()>=3: v.add_child(_podium(rows))
	var list:=_rank_list(v)
	for i in rows.size():
		var r:Dictionary=rows[i]
		list.add_child(_rank_row(i+1,str(r.name),int(r.score),r.me,"",str(r.get("avatar",""))))
	var info:="상위 %d명 승급"%z.x if z.x>0 else "최상위 리그"
	if z.y>0: info+="  ·  하위 %d명 강등"%z.y
	list.add_child(DArt.caption(info+"  ·  "+L.left_text(L.week_left_sec())+" 남음",22))
	list.add_child(DArt.caption("내 최고 기록  %s   ·   이번 주  %s"%[GameCore.score_text(int(Save.d.get("best",0))),GameCore.score_text(L.my_best())],24))
	list.add_child(_cta("무한 모드로 기록 올리기","ic_infinity",func():
		close_sheet()
		main._go_game("endless")))


## 피그마 큰 주 버튼 (금색 젤리 · 왼쪽 선 아이콘 · 오른쪽 ›)
func _cta(text: String, ic: String, cb: Callable, kind := "primary") -> Button:
	var b := Mol.btn(text, kind, 30)
	Store.skin(b)
	b.custom_minimum_size.y=78
	if ic != "":
		b.icon = load("res://assets/ui/hd/%s.png" % ic)
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 48)
		b.add_theme_constant_override("h_separation", 14)
		b.add_theme_color_override("icon_normal_color", Mol.ORANGE_TEXT if kind == "primary" else Mol.MINT_TEXT)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT      # CENTER 면 아이콘이 글자 한가운데 겹쳐 그려져요 (12-08 QA)
	b.pressed.connect(cb)
	return b


## 피그마 순위표: 크림 판 하나에 줄을 쌓아요 (내 줄만 민트 알약)
func _rank_list(v: VBoxContainer) -> VBoxContainer:
	var p:=ScrollContainer.new()
	p.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	p.scroll_deadzone=9
	p.custom_minimum_size.y=215 if rank_tab=="week" else 210
	p.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER
	p.size_flags_vertical=Control.SIZE_EXPAND_FILL
	v.add_child(p)
	var box:=VBoxContainer.new()
	box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 2)
	p.add_child(box)
	return box


## 피그마 랭킹: 1~3등 시상대 — 돌 받침 위 몰랑이, 받침 앞 메달, 아래 이름 · ▲점수
func _podium(rows:Array)->Control:
	var stage:=Control.new()
	stage.custom_minimum_size.y=258
	RA.rays(stage)
	var h:=HBoxContainer.new()
	h.alignment=BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation",4)
	stage.add_child(h)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for idx in [1,0,2]:
		var r:Dictionary=rows[idx]
		var col:=VBoxContainer.new()
		col.alignment=BoxContainer.ALIGNMENT_END
		col.add_theme_constant_override("separation",-4)
		h.add_child(col)
		var ic:=DArt.pic(_rank_avatar(r.name,r.me,r.get("avatar","")),160,140 if idx==0 else 104)
		col.add_child(ic)
		if idx==0:
			var crown:=RA.pic(15,0,0)
			ic.add_child(crown)
			crown.set_anchors_preset(Control.PRESET_CENTER_TOP)
			crown.offset_left=-38
			crown.offset_right=38
			crown.offset_top=-32
			crown.offset_bottom=25
		col.add_child(RA.pedestal(idx+1))
	return stage


func _rank_avatar(nm:String,me:bool,av:String)->String:
	if me: return Save.avatar()
	return av if av!="" else "t:%d"%(2+absi(nm.hash())%9)


func _daily_view(v:VBoxContainer):
	var L=Save.league
	var ru:Dictionary=L.rule()
	var hero:=Store.panel(207)
	v.add_child(hero)
	var h:=HBoxContainer.new()
	hero.add_child(h)
	var jelly:=RA.pic(14,272,168)
	h.add_child(jelly)
	var col:=VBoxContainer.new()
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	col.alignment=BoxContainer.ALIGNMENT_CENTER
	h.add_child(col)
	col.add_child(DArt.caption("오늘의 규칙",34))
	col.add_child(DArt.caption(ru.n,56 if str(ru.n).length()<5 else 39))
	var record:=Store.panel(98)
	v.add_child(record)
	var bg:=record.get_child(0).get_child(0)
	bg.material.set_shader_parameter("active",1.0)
	bg.modulate=Color(.91,.97,1.0)
	var line:=HBoxContainer.new()
	line.alignment=BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation",18)
	record.add_child(line)
	line.add_child(RA.pic(13,80,68))
	line.add_child(DArt.caption("내 기록",36))
	line.add_child(DArt.caption(GameCore.score_text(L.today_score()) if L.played_today() else "도전 전",50))
	for label in line.get_children():
		if label is Label: label.add_theme_color_override("font_color",Mol.Cool.INK)
	if not L.played_today():
		var go:=_cta("오늘의 판 도전하기","ic_calendar",func():
			close_sheet()
			main._go_game("daily"))
		go.icon=Social.glyph(6)      # 오늘의 판 창과 같은 분홍 달력 (예전 그림은 검은 선이라 이 화면에서만 튀었어요)
		for st in ["normal","hover","pressed","hover_pressed","focus"]: go.add_theme_color_override("icon_%s_color"%st,Color.WHITE)
		v.add_child(go)
	var table:=Store.panel(0)
	table.size_flags_vertical=Control.SIZE_EXPAND_FILL
	v.add_child(table)
	var inner:=VBoxContainer.new()
	table.add_child(inner)
	var list:=_rank_list(inner)
	var rows:Array=L.daily_board
	if rows.is_empty(): list.add_child(_wrap("아직 아무도 안 했어요. 첫 번째가 되어 봐요!",24))
	for i in rows.size():
		var r:Dictionary=rows[i]
		list.add_child(_rank_row(i+1,str(r.name),int(r.score),r.me,"",str(r.get("avatar",""))))
	# 규칙·연속 두 줄은 목록 안에 있으면 5명부터 첫 줄이 반쯤 잘려 보여서 목록 아래에 늘 보이게 (스위치 rank_foot) [자동 결정 2026-12-18 06시]
	var foot:VBoxContainer=inner if Save.feat("rank_foot",true) else list
	foot.add_child(DArt.caption(ru.d,21))
	foot.add_child(DArt.caption("하루 한 번  ·  %d일 연속  ·  7일마다 %s %d개"%[L.streak(),Save.rw_name(),Save.rw_n(Save.econ_i("daily","streak_gem",30))],22,Mol.MINT))
	# 줄 수가 적을 땐 목록 칸을 내용만큼만. 많으면 430 안에서 줄이 반쯤 잘리지 않는 높이에 멈추고 스크롤
	var sc:=list.get_parent() as ScrollContainer
	(func():
		if not is_instance_valid(sc) or not is_instance_valid(list): return
		if foot==list:
			sc.custom_minimum_size.y=clampf(list.get_combined_minimum_size().y+4,210,430)
			return
		var sep:=float(list.get_theme_constant("separation"))
		var y:=0.0
		for c in list.get_children():
			var hh:float=(c as Control).get_combined_minimum_size().y
			if y+hh>430: break
			y+=hh+sep
		sc.custom_minimum_size.y=maxf(60,y-sep+2)).call_deferred()


func _friend_view(v: VBoxContainer) -> void:
	var L = Save.league
	if not L.online() or L.friend_board.size()<=1:
		var scene:=Control.new()
		scene.size_flags_vertical=Control.SIZE_EXPAND_FILL
		v.add_child(scene)
		var art:=Control.new()
		Social.place(scene,art,0,0,604,720)
		scene.resized.connect(func(): art.position.x=(scene.size.x-604)*.5)
		Social.pic(art,Social.tex(2),38,42,528,373)
		Social.label(art,"아직 친구가 없어요" if L.online() else "친구 순위 연결 대기 중",10,425,584,80,48)
		Social.button(art,"게임 공유하기",39,540,526,116,main.share_game,true,43,Mol.icon("share",true))
		if L.online():
			Social.button(art,"코드로 추가",120,665,364,65,open_friends,false,26)
		else:
			Social.label(art,"서버 연결 후 친구 순위를 볼 수 있어요",4,668,596,55,23)
		return
	_friend_scores(v,L.friend_board)

func _friend_scores(v:VBoxContainer,rows:Array):
	var L=Save.league
	var list := _rank_list(v)
	for i in rows.size():
		var r: Dictionary = rows[i]
		list.add_child(_rank_row(i + 1, str(r["name"]), int(r["score"]), bool(r["me"]), "", str(r.get("avatar", ""))))
	if rows.size() <= 1:
		_friend_empty(v, "아직 친구가 없어요", "친구를 초대해 무한 모드 기록을 겨뤄요.")
	for it in [["친구 초대", "gold", main.share_game], ["코드로 추가", "cream", open_friends]]:
		var fb:=RA.action("친구 초대",10) if it[1]=="gold" else DArt.button(it[0],false,62,26)
		fb.custom_minimum_size.x = 516
		fb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		fb.pressed.connect(it[2])
		if it[1]=="gold": v.add_child(fb)
		else:
			var gap:=Control.new()
			gap.custom_minimum_size.y=38
			list.add_child(gap)
			list.add_child(DArt.caption("이번 주 무한 모드  ·  남은 시간 " + L.left_text(L.week_left_sec()), 22))
			list.add_child(fb)


## 피그마 23: 친구 아이콘 + 큰 글 + 설명 (가운데)
func _friend_empty(v: VBoxContainer, title: String, text: String) -> void:
	var ic := TextureRect.new()
	ic.texture = RA.icon(8)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(0, 120)
	v.add_child(ic)
	var a := Mol.lbl(title, 30, Mol.CREAM, "b")
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(a)
	var b := Mol.lbl(text, 22, Mol.TEXT, "m")
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(b)


func _score_ink(l:Label):
	l.add_theme_constant_override("outline_size",5)
	l.add_theme_color_override("font_outline_color",Color.WHITE)


func _rank_row(n:int,nm:String,sc:int,me:bool,_zone:String,av:="")->Control:
	var p:=PanelContainer.new()
	p.custom_minimum_size.y=116 if rank_tab=="friends" else 80
	var st:=Mol.sb(Color("#edf2f7"),Color("#c2adff85"),24,Vector2(12,2),0)
	st.border_width_bottom=2
	p.add_theme_stylebox_override("panel",st)
	if me:
		var layer:=Control.new()
		layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
		p.add_child(layer)
		var bg:=Store.plate(layer,true,26)
		bg.offset_left=-11
		bg.offset_right=11
		bg.modulate=Color.WHITE
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	p.add_child(row)
	if n<=3:
		row.add_child(RA.pic(n-1,72,68))
	else:
		var num:=DArt.caption(str(n),32)
		num.add_theme_stylebox_override("normal",Mol.sb(Color("#edf2f7"),Color("#a88bfc"),36,Vector2.ZERO,2))
		num.custom_minimum_size=Vector2(70,66)
		num.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		row.add_child(num)
	row.add_child(DArt.pic(_rank_avatar(nm,me,av),82,74))
	var name_l:=Mol.lbl(nm,32,Color.WHITE,"b")
	name_l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	name_l.clip_text=true
	name_l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(name_l)
	row.add_child(RA.pic(3,45,46))
	var points:=DArt.caption(GameCore.score_text(sc) if sc>0 else "-",33 if sc<10000000 else 27)
	points.custom_minimum_size.x=148
	points.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(points)
	if me:
		_score_ink(name_l)
		_score_ink(points)
	return p


## 반짝이가 열렸을 때 한 번 설명
func show_shiny_news() -> bool:
	if not bool(Save.d.get("shiny_news", false)):
		return false
	Save.d.erase("shiny_news")
	Save.save()
	say(_rec("shiny", ["스테이지 %d단계를 깼구나! 이제부터 판에서 반짝이 몰랑이가 나타나." % Save.SHINY_STAGE,"합칠 때 가끔 금빛 테두리 몰랑이가 생겨.",
		"반짝이가 끼어서 합치면 두 배가 아니라 네 배로 뛰어! 32랑 32가 128이 되는 거지.", "도감에도 반짝이는 따로 모여."], {"n": Save.SHINY_STAGE}), func(): pass)
	return true


## 지난주 리그 결과 (새 주 첫 방문 때 한 번)
func show_league_result() -> bool:
	var L = Save.league
	if L.daily_only():
		return false
	var s: Dictionary = L.st()
	if not (s.get("result") is Dictionary):
		return false
	var r: Dictionary = s["result"]
	s.erase("result")
	Save.save()
	rank_tab="week"
	var page:=_page("rank")
	page.add_child(DArt.tabs([["week","주간 리그"],["friends","친구"],["daily","오늘의 판"]],rank_tab,open_rank,true))
	var card:=Store.panel(770)
	page.add_child(card)
	var v:=VBoxContainer.new()
	v.alignment=BoxContainer.ALIGNMENT_CENTER
	card.add_child(v)
	v.add_child(DArt.caption("지난주 리그 결과",46))
	var sh := TextureRect.new()
	sh.texture = preload("res://assets/ui/jelly26/league_medal.png")
	sh.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sh.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sh.custom_minimum_size = Vector2(0, 330)
	v.add_child(sh)
	var tier:=DArt.caption("%s 리그"%L.TIERS[int(r["from"])],24 if int(r["from"])==3 else 28)
	sh.add_child(tier)
	tier.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	tier.offset_top=-87
	tier.offset_bottom=-33
	v.add_child(DArt.caption("%d위"%int(r["rank"]),65))
	v.add_child(DArt.caption("%d명 중 %d위  ·  최고 기록 %s" % [int(r["size"]),int(r["rank"]),GameCore.score_text(int(r["best"]))], 23))
	var mv := ""
	match str(r["moved"]):
		"up":
			mv = "%s 리그로 승급했어요!" % L.TIERS[int(r["to"])]
			Snd.sfx("jg_league_up")
		"down": mv = "%s 리그로 내려갔어요. 다시 올라가 봐요!" % L.TIERS[int(r["to"])]
		_: mv = "이번 주도 %s 리그예요." % L.TIERS[int(r["to"])]
	if int(r["gem"]) > 0:
		mv += "  %s +%d" % ["젤리" if r.has("jelly") else "보석", int(r.get("jelly", r["gem"]))]
	var result_text:=_wrap(mv,24,Mol.MINT,508)
	result_text.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(result_text)
	var okb:=RA.action("좋아요",11)
	okb.pressed.connect(open_rank.bind("week"))
	v.add_child(okb)
	return true


# ───────────────────────── 음악 · 설정 ─────────────────────────

func open_music() -> void:
	var c:=Social.popup(self,open_settings,902)
	Social.spark(c,139,114,20)
	Social.spark(c,488,62,15)
	Social.pic(c,Social.glyph(4),202,12,236,195)
	Social.pic(c,Social.glyph(3),129,36,57,57)
	Social.pic(c,Social.glyph(3),457,123,50,50)
	Social.label(c,"음악",100,199,440,73,56)
	Social.button(c,"시간대에 맞춰 듣기",138,275,364,60,func():
		Bgm.set_auto(not Bgm.auto())
		open_music(),Bgm.auto(),28)
	Social.button(c,"켜짐" if Bgm.is_on() else "꺼짐",43,275,90,60,func():
		Bgm.toggle()
		open_music(),Bgm.is_on(),23)
	Social.button(c,"순차" if Bgm.seq() else "한 곡",507,275,90,60,func():
		Bgm.set_seq(not Bgm.seq())
		open_music(),Bgm.seq(),23)
	for i in Bgm.NAMES.size():
		var idx:int=i
		var unlocked:bool=i<Bgm.tracks_open()
		var playing:bool=Bgm.is_on() and Bgm.cur==i
		var b:=Social.option(c,351+101*i,3,Bgm.NAMES[i] if unlocked else "잠김",func():
			Bgm.set_track(idx)
			open_music())
		b.disabled=not unlocked
		var play:=Social.panel(b,484,10,67,67,34)
		play.get_child(0).material.set_shader_parameter("lavender",1.0)
		var triangle:=Control.new()
		Social.place(play,triangle,0,0,67,67)
		triangle.draw.connect(func():
			var pts:=PackedVector2Array([Vector2(26,18),Vector2(49,33),Vector2(26,48),Vector2(26,18)])
			triangle.draw_colored_polygon(pts.slice(0,3),Color("#40267d"))
			triangle.draw_polyline(pts,Color("#40267d"),3,true))
		if not unlocked: b.modulate.a=.52
		if playing:
			Social.label(b,"재생 중",364,0,123,87,29,Social.MINT)
	Social.button(c,"설정으로",60,773,520,105,open_settings,true,39,Social.glyph(0))


func open_settings() -> void:
	var c:=Social.popup(self,Callable(),976)
	Social.pic(c,Social.glyph(0),195,22,97,97)
	Social.spark(c,173,54,15)
	Social.label(c,"설정",300,18,157,110,57)
	var rename:=_rename_btn(open_settings)
	rename.accessibility_name=rename.text
	rename.text=""
	Store.skin(rename,false)
	Social.place(c,rename,32,139,576,87)
	Social.pic(rename,Social.tex(8),30,9,69,69)
	Social.label(rename,rename.accessibility_name,121,0,430,87,34).horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	if rename.disabled: rename.modulate.a=.65
	Social.sound_row(c,241,1,"효과음",not bool(Save.d.get("muted",false)),func():
		Save.d["muted"]=not bool(Save.d.get("muted",false))
		Save.save()
		open_settings(),"vol_sfx",func(): main.sfx_tone("ui_tap",620,760,.06,.08))
	Social.sound_row(c,410,2,"진동",bool(Save.d.get("vibe",true)),func():
		Save.d["vibe"]=not bool(Save.d.get("vibe",true))
		Save.save()
		Save.buzz(20)
		open_settings())
	Social.sound_row(c,515,3,"배경 음악",Bgm.is_on(),func():
		Bgm.toggle()
		open_settings(),"vol_bgm")
	Social.option(c,684,4,"음악 선택",open_music)
	Social.button(c,"처음부터 새로 하기",32,786,576,82,_ask_reset,false,32).modulate=Color("#ddd6f3")
	if Save.Story.on() and not main.pixel_on():      # 도트 화면은 없애기로 해서(12-16 사용자 결정) 켜 둔 사람에게만 보여요
		Social.button(c,"처음 이야기",34,884,190,57,main.replay_cine,false,23)
	else: Social.button(c,"도트 화면 "+("켜짐" if main.pixel_on() else "꺼짐"),34,884,190,57,func():
		Save.d["pixel_art"]=not main.pixel_on()
		Save.save()
		main.apply_pixel_art()
		open_settings(),false,23)
	# 빌드 번호 + 업데이트 날짜 (폰에서 지금 어느 버전인지 확인용)
	var day: String = main.build_date_text()
	var ver: Button = main._px_btn("몰랑팝 베타 · 빌드 " + preload("res://scripts/build_id.gd").ID + (("\n" + day + " 업데이트") if day != "" else ""), main.C_CREAM, 18)
	ver.flat = true
	ver.set_meta("snd", "none")
	# 납작 버튼이라 진한 크림 글자가 어두운 창 위에서 거의 안 보였어요 → 밝은 글자
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		ver.add_theme_color_override(k, Mol.Cool.SUB)
	ver.pressed.connect(func():
		dev_taps += 1
		if dev_taps >= 7:
			dev_taps = 0
			open_dev())
	ver.custom_minimum_size=Vector2.ZERO
	Social.place(c,ver,232,885,370,60)
	ver.tooltip_text="깬 단계 %d · 도감 %d · 플레이 %d분"%[int(Save.d["prog"]),Save.dex_count(),int(float(Save.d["play_sec"])/60)]


func _ask_reset() -> void:
	var c:=Social.popup(self,Callable(),692,false)
	Social.pic(c,Social.glyph(5),222,36,196,174)
	Social.label(c,"처음부터 새로 할까요?",23,218,594,81,48)
	Social.label(c,"모든 기록이 사라져요.",30,300,580,62,36,Social.GOLD)
	Social.label(c,"단계·별·젤리·%s도감·랭킹은 복구할 수 없어요." % ("" if Save.gem_off() else "보석·"),20,362,600,42,24)
	Social.button(c,"그만둘래요",58,426,524,109,open_settings,true,41)
	var yes:=Social.button(c,"모두 지우고 새로",116,560,408,92,Callable(),false,36)
	yes.get_child(0).material.set_shader_parameter("danger",1.0)
	yes.pressed.connect(func():
		close_sheet()
		Save.reset_all()
		main.get_tree().change_scene_to_file("res://scenes/main.tscn"))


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
		["몰랑이 상자 %s (이번에만)" % ("끄기" if Save.box_on() else "켜기"), func(): Save.features["box_on"] = not Save.box_on()],
		["다음 성장 바로 끝내기", func():
			for t in range(Save.DEX_FROM, Save.DEX_TO + 1):
				if Save.Grow.growing(t): Save.dex()[str(t)]["gt"] = 0.0
			for id in Save.d.get("boxg", {}): Save.d["boxg"][id]["gt"] = 0.0],
		["오늘의 판 다시 하기", func(): Save.league.dst()["played"] = false],
	]
	if Save.gem_off():
		acts.remove_at(1)
	for a in acts:
		var b: Button = _jbtn(str(a[0]), "cream", 24)
		var f: Callable = a[1]
		b.pressed.connect(func():
			f.call()
			Save.save()
			main.spawn_molangs()
			main.toast("했어요: " + str(a[0])))
		v.add_child(b)
	_close_btn(v)


# ───────────────────────── 상자 열기 ─────────────────────────

## 상자 n개 열기 (상점에서): 예전 웹 버전처럼 3D 상자를 손가락으로 돌려서 열어요 (scripts/ui/gift_box.gd)
## 어두운 화면에 상자만 → 옆으로 끌면 돌아가고, 세게 휙 돌리면 「촤라라락」 뒤 뚜껑이 팡. 젤리는 열릴 때 빠져요.
var box_stage: GiftBox      # 지금 떠 있는 상자 (시험·캡처에서 box_stage.start_whirl(1) 로 바로 열기)


class Halo extends Control:
	var col := Color(1, 0.83, 0.36, 0.9)
	var rot := 0.0
	func _process(dt: float) -> void:
		rot += dt * TAU / 6.0
		queue_redraw()
	func _draw() -> void:
		var c := size / 2
		var r := minf(size.x, size.y) / 2
		for i in 16:
			var a := rot + TAU * i / 16.0
			var w := deg_to_rad(4.5)
			draw_colored_polygon(PackedVector2Array([c, c + Vector2(cos(a - w), sin(a - w)) * r, c + Vector2(cos(a + w), sin(a + w)) * r]),
				Color(col.r, col.g, col.b, col.a * 0.3))
		for j in 6:
			draw_circle(c, r * (0.55 - j * 0.07), Color(col.r, col.g, col.b, 0.1))


func open_box(n: int) -> void:
	var price: int = Save.box_price(n)
	if Save.econ2() and not Save.box_can(n) and (n > 1 or Save.box_buy_left() <= 0):
		Snd.sfx("ui_error")
		main._toast("오늘 상자를 다 열었어요 · 내일 또 선물이 와요")
		return
	if not Save.box_can(n):
		Snd.sfx("ui_error")
		if main.JellyShort.on():      # 「어디서 버나요」 창 → 다 모이면 상점으로 (F4, 스위치 jelly_where)
			main.JellyShort.open(main, price, "몰랑이 상자 %d개" % n, main._open_shop)
		else:
			main.toast("젤리가 모자라요")
		return
	if sheet == null:
		Snd.sfx("ui_open")
	close_sheet()
	var dim := ColorRect.new()
	dim.color = Mol.Cool.ICE
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.offset_left = -2000
	dim.offset_right = 2000
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(dim)
	main.hud_blocks.append(dim)
	sheet = dim
	var sbg:=preload("res://scripts/ui/jelly.gd").new()
	dim.add_child(sbg)
	sbg.offset_left=2000
	sbg.offset_right=-2000
	if main.empty_hint:
		main.empty_hint.visible = false
	# 가운데 기둥 (화면 폭 안)
	var col := Control.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 2000
	col.offset_right = -2000
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.add_child(col)
	var vs := col.size
	var W := minf(vs.x, 720.0)
	var cy := vs.y * 0.44
	var halo := Halo.new()
	halo.size = Vector2(620, 620)
	halo.position = Vector2(vs.x / 2 - 310, cy - 150 - 310)
	halo.pivot_offset = halo.size / 2
	halo.scale = Vector2.ONE * 0.2
	halo.modulate.a = 0.0
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(halo)
	var gb := GiftBox.new()
	gb.size = Vector2(W, 560)
	gb.position = Vector2((vs.x - W) / 2, cy - 280)
	col.add_child(gb)
	box_stage = gb
	# 나온 몰랑이 자리 (상자 위)
	var out := VBoxContainer.new()
	out.alignment = BoxContainer.ALIGNMENT_END
	out.size = Vector2(W - 40, 420)
	out.position = Vector2((vs.x - W) / 2 + 20, cy - 280 - 300)
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(out)
	var tag := Mol.lbl("상자를 잡고 옆으로 돌려 보세요", 30, Color.WHITE, "b")
	tag.add_theme_color_override("font_outline_color", Color.WHITE)
	tag.add_theme_constant_override("outline_size", 8)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tag.size = Vector2(W - 60, 44)
	tag.position = Vector2((vs.x - W) / 2 + 30, cy + 250)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(tag)
	var sub := Mol.lbl(("다음 상자는 새 몰랑이 확정!" if Save.box_sure() else "세게 휙 돌리면 뚜껑이 열려요" + ("" if Save.box_stock() >= n else " · 젤리 %s개" % main._comma(price))), 22, Color("#e0daff"), "b")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.size = Vector2(W - 60, 60)
	sub.position = Vector2((vs.x - W) / 2 + 30, cy + 300)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(sub)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 12)
	btns.size = Vector2(W - 60, 88)
	btns.position = Vector2((vs.x - W) / 2 + 30, vs.y - 150)
	col.add_child(btns)
	var align_box:=func():
		var mid:=col.size.x*0.5
		var y:=col.size.y*0.44
		halo.position=Vector2(mid-310,y-460)
		gb.position=Vector2(mid-W/2,y-280)
		out.position=Vector2(mid-W/2+20,y-580)
		tag.position=Vector2(mid-W/2+30,y+250)
		sub.position=Vector2(mid-W/2+30,y+300)
		btns.position=Vector2(mid-W/2+30,col.size.y-150)
	col.resized.connect(align_box)
	align_box.call()
	var quit: Button = main._px_btn("그만두기", main.C_CREAM, 22)
	quit.custom_minimum_size = Vector2(240, 80)
	quit.set_meta("snd", "ui_close")
	quit.pressed.connect(close_sheet)
	btns.add_child(quit)
	var flash := ColorRect.new()
	flash.color = Color(1, 1, 1, 0)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.add_child(flash)
	gb.ticked.connect(func(sp: float):
		var f := 500.0 + minf(1600.0, sp * 0.5)
		main.synth_tone(f, f, 0.025, 0.025))      # 1/4 바퀴마다 딸깍 (빠를수록 높게)
	gb.whirl_started.connect(func():
		tag.text = "촤라라락!"
		sub.text = ""
		quit.disabled = true)
	gb.popped.connect(func():
		var res: Array = Save.box_open(n)
		if res.is_empty():
			close_sheet()
			main.toast("젤리가 모자라요")
			return
		main.refresh_ui()
		if main.empty_hint:
			main.empty_hint.visible = false
		var fresh := res.any(func(o): return bool(o["new"]))
		halo.col = Color(1, 0.83, 0.36, 0.9) if fresh else Color(1, 1, 1, 0.75)      # 새 몰랑이는 노란 빛, 중복은 흰 빛
		flash.color.a = 0.85
		flash.create_tween().tween_property(flash, "color:a", 0.0, 0.45)
		var htw := halo.create_tween().set_parallel()
		htw.tween_property(halo, "modulate:a", 1.0, 0.3)
		htw.tween_property(halo, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		# 불꽃 18개
		for i in 18:
			var sp := ColorRect.new()
			sp.color = Color(["#ffd45c", "#fff0a0", "#ff8fb1"][i % 3]) if fresh else Color(["#ffffff", "#dfe8f5"][i % 2])
			sp.size = Vector2(12, 12)
			sp.position = Vector2(col.size.x / 2 - 6, col.size.y*0.44 - 40)
			sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			col.add_child(sp)
			var a := randf() * TAU
			var dd := randf_range(160.0, 320.0)
			var stw := sp.create_tween().set_parallel()
			stw.tween_property(sp, "position", sp.position + Vector2(cos(a), sin(a)) * dd, 0.9).set_ease(Tween.EASE_OUT)
			stw.tween_property(sp, "modulate:a", 0.0, 0.9)
			stw.chain().tween_callback(sp.queue_free)
		# 소리: 퐁 → 띠링 (새 몰랑이는 더 높게). 파일이 있으면 jg_box_open · jg_rare
		Snd.sfx("jg_box_open", func():
			main.synth_tone(180, 180, 0.12, 0.08)
			get_tree().create_timer(0.12).timeout.connect(func(): main.synth_tone(1046.0 if fresh else 784.0, 1046.0 if fresh else 784.0, 0.16, 0.06))
			get_tree().create_timer(0.26).timeout.connect(func(): main.synth_tone(1568.0 if fresh else 988.0, 1568.0 if fresh else 988.0, 0.22, 0.06)))
		if res.any(func(o): return int(Save.box_mol(o["id"]).get("r", 0)) >= 1):
			get_tree().create_timer(0.4).timeout.connect(func(): Snd.sfx("jg_rare"))      # 희귀·전설이 나오면
		Save.buzz(30)
		# 나온 몰랑이
		var grid := GridContainer.new()
		grid.columns = 1 if res.size() == 1 else 5
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		out.add_child(grid)
		var news := 0
		var dups := 0
		for i in res.size():
			var r: Dictionary = res[i]
			var m: Dictionary = Save.box_mol(r["id"])
			var big := res.size() == 1
			# 피그마 41 · 42: 여러 마리는 크림 칸(몰랑이 + 이름), 한 마리는 크게 + 금색 이름
			var cell := PanelContainer.new()
			var cst: StyleBox = StyleBoxEmpty.new()
			if not big:
				var tst := Mol.glass("slot",Vector2(4,6))      # 노을 크림 칸
				tst.content_margin_bottom = 14
				cst = tst
			cell.add_theme_stylebox_override("panel", cst)
			cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cell.custom_minimum_size = Vector2(420 if big else 116, 0)
			var cb := VBoxContainer.new()
			cb.add_theme_constant_override("separation", 0)
			cb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cell.add_child(cb)
			var ic := MolIcon.new()
			ic.custom_minimum_size = Vector2(0, 250 if big else 96)
			ic.set_who("b:" + str(r["id"]))
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cb.add_child(ic)
			var l := Mol.lbl(str(m["n"]) if big else str(m["n"]).replace(" 몰랑", ""), 36 if big else Mol.T_CAPTION, Mol.AMBER if big else Color.WHITE, "b")
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.clip_text = true
			cb.add_child(l)
			var tg: String = ("첫 발견" if r["new"] else "중복") + (" · "+str(Save.RARITY[int(m["r"])]) if big else "")
			var l2 := Mol.lbl(tg, 22 if big else Mol.T_MICRO, (Mol.CREAM if big else Color("#ffe379")) if r["new"] else (Mol.TEXT_SUB if big else Color(Color.WHITE, 0.6)), "b")
			l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cb.add_child(l2)
			if r["new"]:
				news += 1
			else:
				dups += 1
			grid.add_child(cell)
			cell.scale = Vector2.ONE * 0.2
			cell.modulate.a = 0.0
			(func():
				cell.pivot_offset = cell.size / 2
				var tw := cell.create_tween().set_parallel()
				tw.tween_property(cell, "scale", Vector2.ONE, 0.5).set_delay(0.1 + i * 0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tw.tween_property(cell, "modulate:a", 1.0, 0.25).set_delay(0.1 + i * 0.06)).call_deferred()
		tag.text = "새 몰랑이 %d마리!" % news if news > 0 else "이미 만난 몰랑이예요"
		var parts: Array = []
		if dups > 0:
			parts.append("솜털이 %d마리가 가족이 됐어요" % dups if Save.econ2() else "중복 %d마리는 젤리 +%d" % [dups, res.reduce(func(a, x): return a + int(x.get("back", 0)), 0)])
		if news > 0:
			parts.append("새로 만난 몰랑이는 섬에 놀러 와요")
		sub.text = " · ".join(parts)
		for c2 in btns.get_children():
			c2.queue_free()
		var again: Button = main._px_btn("한 번 더 · %s" % main._comma(Save.box_price(n)), main.C_YELLOW, 24)
		again.custom_minimum_size = Vector2(300, 84)
		again.disabled = int(Save.d["jelly"]) < Save.box_price(n)
		again.pressed.connect(func(): open_box(n))
		btns.add_child(again)
		var ok: Button = _jbtn("좋아요", "cream", 24)
		ok.custom_minimum_size = Vector2(240, 84)
		ok.pressed.connect(close_sheet)
		btns.add_child(ok)
		main.spawn_molangs()
		if res.size() == 1 and Box10Card.on1():
			# [자동 결정 2026-12-11 06시] 피그마 09 「06 · 몰랑이 상자」: 한 마리도 터진 뒤 결과 창으로 (스위치 box1_card)
			out.visible = false
			btns.visible = false
			get_tree().create_timer(0.75).timeout.connect(_box1_later.bind(dim, res[0], n, price))
		if res.size() > 1 and Box10Card.on():
			# [자동 결정 2026-12-11 05시] 피그마 09 「07 · 상자 10개 결과」: 상자가 터지는 걸 잠깐 보여 준 뒤 결과 창으로
			out.visible = false
			btns.visible = false
			get_tree().create_timer(0.75).timeout.connect(func():
				if is_instance_valid(dim) and sheet == dim:
					Box10Card.open(main, res, n, price)))



## 상자 1개 결과 창 (스위치 box1_card): 상자가 터지고 잠깐 뒤, 그 사이 창이 바뀌지 않았을 때만
func _box1_later(dim: Control, r: Dictionary, n: int, price: int) -> void:
	if is_instance_valid(dim) and sheet == dim:
		Box10Card.open1(main, r, n, price)

# ───────────────────────── 프로필 · 친구 ─────────────────────────

const TITLES := preload("res://scripts/titles.gd")


## 타이틀 고르기: 받은 것은 눌러서 달고(민트 = 지금 단 것), 아직 못 받은 것은 흐리게 + 받는 조건
func open_titles() -> void:
	var v := Social.popup_list(self,"타이틀",open_profile)
	v.add_child(_wrap(("친구, 점수, 도감, 오늘의 판" if Save.league.daily_only() else "리그 1등·승급, 친구, 점수, 도감") + " 같은 걸 해내면 받아요 · 하나를 골라 달면 이름 아래에 보여요", 20))
	var list := _scroll(v, 488, 0.6)
	var cur := str(Save.d.get("title", ""))
	for t in TITLES.list():
		var id := str(t.get("id", ""))
		var got := TITLES.has(Save, id)
		if not got and Save.league.daily_only() and (str(t.get("kind", "")).begins_with("league_") or str(t.get("kind", "")) == "tier"):
			continue      # 주간 리그가 쉬는 동안 못 받는 타이틀은 안 보여요
		var row: Button = _jbtn("", "mint" if id == cur else "cream", 22)
		row.custom_minimum_size.y = 92
		row.text = ("✓ " if id == cur else "") + str(t.get("name", "")) + "\n" + str(t.get("desc", "")) if got else "잠김 · " + str(t.get("name", "")) + "\n" + str(t.get("desc", ""))
		row.modulate.a = 1.0 if got else 0.88
		row.disabled = not got
		row.pressed.connect(func():
			TITLES.equip(Save, "" if id == cur else id)      # 단 것을 다시 누르면 떼요
			main.refresh_ui()
			open_titles())
		list.add_child(row)
	var back: Button = _jbtn("프로필로", "gold", 24)
	back.pressed.connect(open_profile)
	v.add_child(back)


func open_profile() -> void:
	var c:=Social.page(self,"profile")
	# 아바타 뒷빛은 장식만 담당하고 버튼 터치는 그대로 통과시킨다.
	var glow:=Control.new()
	Social.place(c,glow,320,146,1,1)
	glow.draw.connect(func():
		for i in 28:
			glow.draw_circle(Vector2.ZERO,124+i*3,Color(.46,.26,1,.026),true,-1,true))
	var face:=Social.button(c,"",202,28,236,236,_profile_edit,false)
	face.accessibility_name="프로필 사진과 타이틀 변경"
	face.get_child(0).material.set_shader_parameter("radius",120.0)
	var ring:=Panel.new()
	ring.add_theme_stylebox_override("panel",Mol.sb(Color("#108979"),Color("#e0e5ff"),120,Vector2.ZERO,5))
	ring.get_theme_stylebox("panel").corner_detail=24
	Social.place(face,ring,12,12,212,212)
	Social.pic(face,DArt.texture(Save.avatar()),24,23,188,188)
	var glass:=Control.new()
	Social.place(face,glass,0,0,236,236)
	glass.draw.connect(func():
		glass.draw_arc(Vector2(118,118),108,3.79,4.35,36,Color(1,1,1,.82),5,true)
		glass.draw_arc(Vector2(118,118),105,.48,1.35,40,Color(.38,1,.95,.63),4,true))
	Social.spark(c,108,181,12)
	Social.spark(c,518,93,15)
	Social.spark(c,169,96,21)
	Social.spark(c,143,126,10)
	Social.spark(c,467,184,21)
	Social.spark(c,491,209,11)
	Social.label(c,str(Save.home()["name"]),36,264,568,78,53)
	var rename:=_rename_btn(open_profile)
	rename.text=""
	rename.accessibility_name="이름 바꾸기"
	Store.skin(rename)
	rename.custom_minimum_size=Vector2.ZERO
	Social.place(c,rename,155,348,330,82)
	Social.pic(rename,Social.tex(8),30,13,56,56)
	Social.label(rename,"이름 바꾸기" if not rename.disabled else "변경 횟수 소진",90,0,214,82,32,Social.INK)
	if rename.disabled: rename.modulate.a=.71
	for i in 2:
		var tile:=Social.button(c,"",25+i*302,446,288,231,open_dex.bind("num") if i==0 else open_rank.bind("week"),false)
		tile.get_child(0).material.set_shader_parameter("radius",39.0)
		tile.accessibility_name="도감" if i==0 else "최고 기록"
		Social.pic(tile,Store.icon(1 if i==0 else 2),67,13,154,95)
		Social.label(tile,tile.accessibility_name,8,101,272,52,32)
		var value:="%d/%d"%[Save.dex_count(),Save.DEX_TO-Save.DEX_FROM+1] if i==0 else GameCore.score_text(int(Save.d.get("best",0)))
		Social.label(tile,value,12,148,264,72,51,Social.GOLD)
	Social.button(c,"친구",25,704,288,104,open_friends,false,42,preload("res://assets/ui/cool/friend.svg"))
	Social.button(c,"공유",327,704,288,104,main.share_game,false,42,preload("res://assets/ui/cool/share.svg"))


func _profile_edit():
	var v:=Social.popup_list(self,"프로필 사진",open_profile)
	var L=Save.league
	if TITLES.on(Save):
		var name_text:=TITLES.current_name(Save)
		var title_button:=DArt.button(name_text+" · 타이틀 변경" if name_text!="" else "타이틀 달기",false,78,28)
		title_button.pressed.connect(open_titles)
		v.add_child(title_button)
	v.add_child(DArt.caption("도감에서 만난 몰랑이를 골라요",25))
	var list:=_scroll(v,420,.5)
	var gc := CenterContainer.new()
	gc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(gc)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	gc.add_child(grid)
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
		b.custom_minimum_size = Vector2(100, 100)
		var on: bool = a == Save.avatar()
		var st := Mol.sb(Color("#8FF5D8") if on else Color("#6245ae"), Color(1, 1, 1, 0.9) if on else Color(0, 0, 0, 0), 24, Vector2(4, 4), 3 if on else 0)      # 피그마 20: 크림 칸, 고른 칸은 민트
		for k in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(k, st)
		var ic:=DArt.pic(a,0,0)
		b.add_child(ic)
		ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ic.offset_left=7
		ic.offset_right=-7
		ic.offset_top=7
		ic.offset_bottom=-7
		var av: String = a
		b.pressed.connect(func():
			Save.home()["avatar"] = av
			Save.save()
			main.refresh_names()
			L.push_profile()
			open_profile())
		grid.add_child(b)
	var back:=DArt.button("프로필로",true,82,30)
	back.pressed.connect(open_profile)
	v.add_child(back)


func open_friends() -> void:
	var L=Save.league
	var c:=Social.page(self,"friends")
	var top:=Social.panel(c,23,122,594,341,46)
	Social.pic(c,Social.tex(6),219,25,202,135)
	Social.spark(c,194,100)
	Social.spark(c,447,77)
	Social.label(top,"내 코드",32,31,324,59,34)
	var code:=Panel.new()
	var st:=Mol.sb(Color("#f9fbff"),Color("#69ffeb"),24,Vector2.ZERO,4)
	st.shadow_size=11
	st.shadow_color=Color("#28ffe683")
	code.add_theme_stylebox_override("panel",st)
	Social.place(top,code,23,94,336,94)
	var code_l:=Social.label(code,"불러오는 중" if L.online() else "서버 미연결",6,0,324,94,38)
	var cp:=Social.button(top,"코드 복사",369,102,204,80,func():
		if L.friend_code()!="":
			DisplayServer.clipboard_set(L.friend_code())
			main.toast("친구 코드를 복사했어요"),true,31)
	cp.disabled=true
	cp.modulate.a=.58
	var inv:=Social.button(top,"초대 링크 보내기" if L.online() else "게임 공유하기",30,212,534,102,main.share_game,true,38,Mol.icon("share",true))
	var bottom:=Social.panel(c,23,489,594,194,38)
	Social.label(bottom,"친구 코드",17,10,182,57,36)
	var le:=LineEdit.new()
	le.placeholder_text="친구 코드 8자리" if L.online() else "서버 연결 후 사용 가능"
	le.accessibility_name="친구 코드"
	le.editable=L.online()
	le.max_length=8
	le.add_theme_font_override("font",Mol.font("b"))
	le.add_theme_font_size_override("font_size",30)
	for key in ["font_color","font_placeholder_color","font_uneditable_color","caret_color"]:
		le.add_theme_color_override(key,Color("#432b77"))
	for key in ["normal","focus","read_only"]:
		le.add_theme_stylebox_override(key,Mol.sb(Color("#f7faff"),Color.WHITE,22,Vector2(18,10),3))
	Social.place(bottom,le,22,78,378,84)
	var ab:=Social.button(bottom,"추가",414,78,157,84,Callable(),true,36)
	ab.disabled=not L.online()
	if ab.disabled: ab.modulate.a=.58
	ab.pressed.connect(func():
		if ab.disabled: return
		if le.text.strip_edges().length()!=8:
			main.toast("친구 코드 8자리를 입력해 주세요")
			le.grab_focus()
			return
		ab.disabled=true
		var msg:String=await L.add_friend(le.text)
		if not is_instance_valid(ab) or not sheet or not sheet.is_ancestor_of(ab): return
		ab.disabled=false
		main.toast(msg)
		if msg.ends_with("됐어요!"): open_rank("friends"))
	le.text_submitted.connect(func(_value):
		if not ab.disabled: ab.pressed.emit())
	Social.button(c,"친구 랭킹 보기  ›",26,707,588,103,_open_friend_scores,false,39,Store.icon(2))
	if L.online():
		inv.disabled=true
		var value:String=await L.ensure_code()
		if is_instance_valid(code_l):
			code_l.text=value if value!="" else "연결 실패"
			code_l.add_theme_font_size_override("font_size",47 if value.length()<=8 else 35)
			cp.disabled=value==""
			cp.modulate.a=.58 if cp.disabled else 1.0
			inv.disabled=false
			if value=="":
				inv.get_child(-1).text="게임 공유하기"
				inv.accessibility_name="게임 공유하기"

func _open_friend_scores():
	var source:=sheet
	if Save.league.online():
		await Save.league.refresh_friends()
		if not is_instance_valid(source) or sheet!=source: return
		if Save.league.friend_board.size()>1:
			open_rank("friends")
			return
	var c:=Social.page(self,"friends",open_friends)
	Social.spark(c,124,226,12)
	Social.spark(c,504,176,14)
	Social.pic(c,Social.tex(2),46,103,548,368)
	Social.label(c,"아직 친구가 없어요" if Save.league.online() else "친구 순위 연결 대기 중",30,481,580,90,48)
	Social.button(c,"게임 공유하기",54,610,532,125,main.share_game,true,43,Mol.icon("share",true))
	if not Save.league.online():
		Social.label(c,"서버 연결 후 친구 순위를 볼 수 있어요",18,752,604,50,24)
