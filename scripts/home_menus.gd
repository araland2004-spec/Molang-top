extends Node
## 홈 화면의 창들: 몰랑이 도감 · 랭킹(주간 리그·오늘의 판) · 퀘스트 · 음악 · 설정 · 말풍선 · 처음 안내

const GameCore := preload("res://scripts/game_core.gd")
const MolIcon := preload("res://scripts/ui/mol_icon.gd")
const LvupCard := preload("res://scripts/ui/lvup_card.gd")
const Box10Card := preload("res://scripts/ui/box10_card.gd")      # 상자 10개 결과 카드 (스위치 box10_card)
const NameFilter := preload("res://scripts/name_filter.gd")
const ISLES := preload("res://scripts/isles.gd")      # 이름에 못 쓰는 말 (data/name_filter.json)      # 각성·레벨 업 축하 카드 (스위치 lvup_card)

var main: Node3D
var ui: Control
var sheet: Control
var dev_taps := 0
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
		sheet.queue_free()
		sheet = null
	main.shop_panel = null
	if page_tab != "":
		page_tab = ""
		Mol.page_theme = ""
		main.set_page("")
	main.refresh_ui()


## 시안 페이지: 하단 선택 탭으로 현재 페이지 표시 (아래 탭은 그대로 보여요). 내용 전체가 안에서 스크롤돼요.
func _page(tab: String) -> VBoxContainer:
	if sheet == null:
		Snd.sfx("ui_open")      # 새로 열 때만 (탭 바꿔 다시 그릴 땐 조용히)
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
	# Backdrop behind the existing profile and tab controls, above the island.
	# [사용자 요청 2026-12-09] 페이지를 팝업처럼: 뒤 섬이 어둡게 비치고 오른쪽 위 X 로 바로 홈 (스위치 page_popup)
	var popup_on := tab!="shop" and Save.feat("page_popup", true)
	var bg: Control
	if popup_on:
		var dim := ColorRect.new()
		dim.color = Color(0.045, 0.03, 0.16, 0.62)
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg = dim
	elif tab=="shop":
		var sky:=TextureRect.new()
		sky.texture=preload("res://assets/ui/jelly26/store_sky.png")
		sky.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		sky.mouse_filter=Control.MOUSE_FILTER_IGNORE
		sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg=sky
	else:
		bg = preload("res://scripts/ui/jelly.gd").new()
	ui.add_child(bg)
	ui.move_child(bg,0)
	bg.offset_left = -ui.global_position.x
	bg.offset_right = ui.global_position.x
	root.tree_exited.connect(bg.queue_free)
	var r: Rect2 = main.page_rect()
	var p := PanelContainer.new()
	var st := Mol.sb(Color("#191246",0.72),Color("#9385db",0.5),40,Vector2(22,24),3)
	var adapt:=func():
		var gap:float=main.page_inset()
		st.set_border_width_all(2 if gap<16 else (3 if gap==16 else 4))
		st.content_margin_left=gap+6
		st.content_margin_right=gap+6
	adapt.call()
	st.content_margin_top = 22
	p.add_theme_stylebox_override("panel", StyleBoxEmpty.new() if tab=="shop" else st)
	p.position = r.position
	p.size = r.size
	p.custom_minimum_size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(p)
	main.hud_blocks.append(p)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = 12
	if tab=="shop": sc.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER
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
	if tab=="shop":
		var stage:=Control.new()
		stage.mouse_filter=Control.MOUSE_FILTER_IGNORE
		mg.add_child(stage)
		stage.add_child(v)
		var fit:=func():
			var zoom:=clampf(minf(sc.size.y/890.0,sc.size.x/680.0),0.78,1.12)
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
	root.resized.connect(func():
		adapt.call()
		var rect:Rect2=main.page_rect()
		p.custom_minimum_size=rect.size
		p.size=rect.size
		p.position=rect.position
		bg.offset_left=-ui.global_position.x
		bg.offset_right=ui.global_position.x)
	# 피그마 03·04·07: 페이지엔 닫기 X 가 없어요 → 아래 「홈」 탭으로 돌아가요
	p.modulate.a = 0.0
	p.position.y += 30
	var tw := p.create_tween().set_parallel()
	tw.tween_property(p, "modulate:a", 1.0, 0.18)
	tw.tween_property(p, "position:y", r.position.y, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return v


func _sheet(title: String, width := 636, closable := true) -> VBoxContainer:
	if sheet == null:
		Snd.sfx("ui_open")
	close_sheet()
	var dim := ColorRect.new()
	dim.color = Color(0.045, 0.03, 0.16, 0.68)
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
	var l: Label = main._label(text, size, col, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = minf(width, ui.get_viewport_rect().size.x - 110)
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


func ask_name(_title: String, def: String, cb: Callable) -> void:
	var v := _sheet("내 이름", 636, false)
	v.add_child(Mol.lbl("랭킹에 보여요", 22, Mol.TEXT, "m"))
	var le := LineEdit.new()
	le.text = def
	le.max_length = 10
	le.add_theme_font_override("font", Mol.font("b"))
	le.add_theme_font_size_override("font_size", 30)
	le.add_theme_color_override("font_color", Mol.CREAM_TEXT)
	le.add_theme_color_override("caret_color", Mol.CREAM_TEXT)
	for k in ["normal", "focus", "read_only"]:
		le.add_theme_stylebox_override(k, Mol.sb(Mol.CREAM, Color(0, 0, 0, 0), 28, Vector2(28, 20), 0))
	v.add_child(le)
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",14)
	v.add_child(row)
	var cancel:=Mol.btn("취소","sec",24)
	var save:=Mol.btn("저장","glow",24)
	for button in [cancel,save]:
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(button)
	cancel.pressed.connect(func():
		close_sheet()
		cb.call(def))
	var err := Mol.lbl("", 20, Color("#ff8a9a"), "b")
	err.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	err.visible = false
	v.add_child(err)
	v.move_child(err, row.get_index())
	save.pressed.connect(func():
		var nm:=le.text.strip_edges()
		if NameFilter.bad(nm):      # [사용자 요청 2026-12-09] 욕·비방 말 막기
			err.text = "쓸 수 없는 말이 들어 있어요. 다른 이름을 지어 주세요"
			err.visible = true
			Save.buzz(20)
			return
		close_sheet()
		cb.call(nm if nm!="" else def))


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
	for c in main.hud_groups:
		c.visible = false
	if main.empty_hint:
		main.empty_hint.visible = false
	var p := PanelContainer.new()
	var st := Mol.jelly_sheet(Vector2(26,24))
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
	var av := TextureRect.new()      # 피그마 16: 말풍선 안 노란 새싹 몰랑이
	av.texture = load("res://assets/ui/hd/chr_sun.png")
	av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	av.custom_minimum_size = Vector2(110, 110)
	av.mouse_filter = Control.MOUSE_FILTER_IGNORE
	av.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hb.add_child(av)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(v)
	var tl := Mol.lbl("", 27, Mol.CREAM, "b")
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
		tl.text = str(lines[state["i"]])
		tl.visible_ratio = 0.0
		var tw := tl.create_tween()
		tw.tween_property(tl, "visible_ratio", 1.0, tl.text.length() * 0.035)
		tw.finished.connect(reveal)
		state["tw"] = tw
		main.sfx_tone("ui_tap", 620 + state["i"] * 40, 760 + state["i"] * 40, 0.06, 0.05)
	if lines.size() >= 3 and Save.feat("say_choice", true):
		var sk := Button.new()
		sk.text = "건너뛰기 ▸▸"
		sk.focus_mode = Control.FOCUS_NONE
		sk.add_theme_font_override("font", Mol.font("b"))
		sk.add_theme_font_size_override("font_size", 24)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			sk.add_theme_color_override(c, Mol.CREAM)
		# 섬(3D) 위에서도 읽히게 어두운 알약 (말풍선과 같은 그림자 색)
		var pill := StyleBoxFlat.new()
		pill.bg_color = Color(0.10, 0.07, 0.22, 0.72)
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
			tl.text = str(lines[state["i"]])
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
	if main.island_home and main.island_home.row3():      # 홈 v3: 미션 줄이 줄 긋고 바로 받아요 (창 없이)
		return false
	say(["퀘스트를 깼어요! 「%s」" % Save.quest_cur()["t"], "퀘스트 창에서 보석을 받아요."], func(): open_quests())
	return true


## ask = true: 퀘스트를 받은 뒤 이어지는 안내 — 판에 바로 들어가지 않고 「하러 가기 / 나중에」로 물어요 (창의 「하러 가기」는 바로)
func quest_intro(i: int, ask := false) -> void:
	if i >= Save.QUESTS.size():
		say(["지금 준비된 퀘스트는 여기까지예요!", "오늘의 판과 주간 리그에서 순위를 올려 봐요."], func(): pass)
		return
	var q: Dictionary = Save.QUESTS[i]
	match str(q["kind"]):
		"prog":
			say(["퀘스트: %s!" % q["t"], "스테이지는 판마다 목표가 있는 퍼즐이에요.", "깨면 젤리와 무한 모드에서 쓸 아이템을 받아요."], func(): main._go_game("stage:%d" % mini(int(Save.d["prog"]), 196)), "스테이지 하러 가기 ▶" if ask else "")
		"endless":
			say(["이번엔 무한 모드예요!", "양쪽 반원이 다 눌리기 전까지 계속 점수를 쌓아요.",
				"무한 모드 이번 주 최고 점수로 「주간 리그」 순위가 정해져요."], func(): main._go_game("endless"), "무한 모드 하러 가기 ▶" if ask else "")
		"daily":
			say(["오늘의 판은 하루에 딱 한 번!", "모두 같은 순서로 몰랑이가 나와서, 실력으로 겨뤄요.", "날마다 규칙이 바뀌어요. 랭킹에서 오늘 순위를 볼 수 있어요."], func(): main.open_daily_or_rank(), "오늘의 판 하러 가기 ▶" if ask else "")
		"dex":
			say(["몰랑이 도감을 채워 봐요!", "처음 만든 숫자는 도감에 등록되고, 섬에 놀러 와요.", "큰 숫자일수록 젤리를 많이 줘요."], func(): open_dex())
		# 아래 종류는 예전엔 「하러 가기」를 눌러도 창만 닫히고 아무 일도 없었어요 (12-06 6시)
		"box":
			say(["상점에서 몰랑이 상자를 열어 봐요!", "상자에서는 숫자 몰랑이와 다른 특별한 몰랑이가 나와요."], func():
				main.shop_tab = "rec"
				main._open_shop())
		"awake", "lvsum":
			say(["도감에서 몰랑이를 눌러 봐요!", "많이 만든 몰랑이는 각성하고, 젤리로 레벨을 올릴 수 있어요."], func(): open_dex())
		"farm":
			if Save.farm_rate() > 0:
				say(["각성한 몰랑이들이 농장에서 젤리를 모아 와요.", ("홈 섬 위 「젤리 모으기」 막대를 눌러서 받아요." if Save.feat("farm_bar", true) else "홈에 「몰랑이 농장」 버튼이 보이면 눌러서 받아요.")], func(): pass)
			else:
				say(["먼저 도감에서 몰랑이를 각성해 봐요!", "각성한 몰랑이가 농장에서 젤리를 모아 와요."], func(): open_dex())
		_:
			pass


func _after_claim(q: Dictionary) -> void:
	var lines: Array = ["보석 %d개를 받았어요!" % int(q.get("gem", 0))]
	if q["id"] == "stage5":
		if Save.stage_cap_on():
			lines.append_array(["보석은 스테이지 입장 횟수를 늘리는 데 써요.",
				"스테이지는 하루 %d번인데, 보석 %d개로 1번 더 들어갈 수 있어요." % [Save.STAGE_DAILY, Save.STAGE_ENTRY_GEM]])
		else:
			lines.append("보석은 상점에서 젤리로 바꾸거나, 자리 비운 보상을 2배로 받을 때 써요.")
	say(lines, func(): quest_intro(Save.quest_idx(), true))


func open_quests() -> void:
	var v := _page("quests")
	# 피그마 43: 가운데 안내 줄 → 끝낸 퀘스트(크림 줄 · 완료) → 지금 퀘스트(큰 크림 카드 + 금색 받기) → 다음 퀘스트(민트 글)
	var hl := Mol.lbl("보석 %d개 · 입장 1회에 보석 %d개" % [Save.gem(), Save.STAGE_ENTRY_GEM], 22, Mol.TEXT, "m")
	hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hl)
	preload("res://scripts/ui/daily_panel.gd").build(self, v)      # 출석 7일 + 오늘의 미션 (F6, 스위치 daily_mission)
	var idx := Save.quest_idx()
	for i in Save.QUESTS.size():
		var q: Dictionary = Save.QUESTS[i]
		var done := i < idx
		var cur := i == idx
		if i > idx + 1:
			break
		if done and i < idx - 2:
			continue
		var rw := "보석 %d개" % int(q.get("gem", 0))
		if done:
			v.add_child(_row(str(q["t"]), "완료"))
		elif cur:
			var p := PanelContainer.new()
			p.add_theme_stylebox_override("panel", Mol.glass("toolbar",Vector2(28,32)))
			v.add_child(p)
			var col := VBoxContainer.new()
			col.add_theme_constant_override("separation", 16)
			p.add_child(col)
			var tl := Mol.lbl(str(q["t"]), 28, Color.WHITE, "b")
			tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			col.add_child(tl)
			col.add_child(Mol.hero(1,210))
			var pl := Mol.lbl("%d / %d   ·   %s" % [mini(Save.quest_val(q), int(q["need"])), int(q["need"]), rw], 22, Color.WHITE, "b")
			pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			col.add_child(pl)
			var ready := Save.quest_ready()
			var b: Button = _jbtn("받기" if ready else "하러 가기", "gold" if ready else "mint", 26)
			b.custom_minimum_size.x = 440
			b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			b.pressed.connect(func():
				if Save.quest_ready():
					var got := Save.quest_claim()
					close_sheet()
					main.sfx_tone("ui_reward", 660, 1320, 0.12, 0.12)
					Save.buzz(30)
					_after_claim(got)
				else:
					close_sheet()
					quest_intro(Save.quest_idx()))
			col.add_child(b)
		else:
			var n1 := Mol.lbl("다음 퀘스트 · %s" % rw, 22, Mol.MINT, "b")
			n1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(n1)
			var n2 := Mol.lbl(str(q["t"]), 24, Mol.CREAM, "b")
			n2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			n2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(n2)
	if idx >= Save.QUESTS.size():
		v.add_child(_wrap("준비된 퀘스트를 모두 깼어요! 곧 새 퀘스트가 생겨요.", 20))
	_close_btn(v)


# ───────────────────────── 몰랑이 도감 ─────────────────────────

class DexCell extends Control:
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
			# 피그마 04: HD 젤리 캐릭터 + 얼굴 아래 숫자 (MolIcon.draw_hd)
			var sz := minf(size.x, size.y) * 0.92
			var bc := c + Vector2(0, rr * 0.06)
			if shiny:
				draw_circle(bc, sz * 0.48, Color(1, 0.86, 0.35, 0.4))
			MolIcon.draw_hd(self, bc, sz, t, font, MolIcon.mol2d_tex("t%d" % t) == null)      # 2D 캐릭터면 숫자는 칸 아래 이름 줄에만
			if true:      # 피그마 04: 칸 오른쪽 위 하트 (예전 128~1024 특별 그림은 상자 몰랑이로 옮김)
				var hs := size.x * 0.17
				draw_texture_rect(MolIcon._hd_tex("ic_heart"), Rect2(Vector2(size.x - hs - 6, 2), Vector2(hs, hs)), false)
		else:
			# 시안: 회색 카드 + 몰랑이 그림자 + ?
			if card:
				var gcard := Mol.panel_tex("cream")
				gcard.modulate_color = Color(0.62, 0.66, 0.68, 0.75)
				draw_style_box(gcard, Rect2(Vector2(4, 2), size - Vector2(8, 10)))
			# 피그마 리소스 c10: 회색 몰랑이 그림자 + ?
			var ut := MolIcon._hd_tex("dex_unknown")
			var uw := size.x * 0.92
			var uh := uw * ut.get_height() / ut.get_width()
			draw_texture_rect(ut, Rect2(Vector2((size.x - uw) / 2, (size.y - uh) / 2 + 4), Vector2(uw, uh)), false)


var dex_tab := "num"
var dex_filter := "all"
const DEX_FILTERS := [["all", "전체"], ["n", "일반"], ["r", "희귀"], ["s", "특별"]]      # (예전 숫자 몰랑이 나눔 — 12-08 부터 안 써요)
var box_filter := "all"
const BOX_FILTERS := [["all", "전체"], ["0", "일반"], ["1", "희귀"], ["2", "에픽"], ["3", "이벤트"]]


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
	rc.add_child(Mol.bar("cream", float(got) / maxf(1, total), 26))
	return h


## 피그마 04 칸: 크림 카드 안에 몰랑이 · 이름 · ◇ 희귀도 (반짝이는 분홍 카드, 미발견은 회색)
func _dex_tile(t: int, e: Dictionary, font: Font) -> Control:
	var got := int(e.get("n", 0)) > 0
	var shiny := int(e.get("s", 0)) > 0
	var p := PanelContainer.new()
	# 피그마 리소스: 크림 칸(꼬물이) · 회색 칸(미발견) · 반짝이는 분홍 판
	var st: StyleBoxTexture = Mol.glass("slot" if got else "toolbar",Vector2(6,8))      # 크림 정원 칸 (반짝이는 노란 테두리)
	st.content_margin_bottom = 16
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
	var l := Mol.lbl(num_name(t) if got else "미발견", 21, Color.WHITE if got else Color("#c3bce9"), "b")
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
	rl.add_theme_color_override("font_color",Color("#ffdf7d") if can else Color("#dddbff"))
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.add_child(rl)
	if got:
		var ee: Dictionary = e
		# PASS: 칸 위에서 끌어도 페이지(ScrollContainer)가 스크롤돼요 (STOP 이면 칸이 끌기를 먹어서 폰에서 도감이 거의 안 내려갔음, 12-05·06 QA)
		# 왼쪽 버튼(폰 터치도 왼쪽 클릭으로 같이 들어와요)을 누른 자리 근처에서 뗄 때만 열어요 — 휠·오른쪽 클릭·끌어서 스크롤은 안 열림
		p.mouse_filter = Control.MOUSE_FILTER_PASS
		var down := {"at": Vector2.INF}
		p.gui_input.connect(func(ev: InputEvent):
			if not (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT):
				return
			if ev.pressed:
				down["at"] = ev.global_position
			else:
				var near: bool = down["at"] != Vector2.INF and ev.global_position.distance_to(down["at"]) < 16.0
				down["at"] = Vector2.INF
				if near:
					open_dex_detail(t, ee))
	return p


func open_dex(tab := "") -> void:
	if tab != "":
		dex_tab = tab
	var v := _page("dex")
	v.add_child(Mol.tabs([["num", "숫자 몰랑이"], ["box", "상자 몰랑이"]], dex_tab, func(k: String): open_dex(k)))
	if dex_tab == "box":
		v.add_child(_dex_head("상자 몰랑이", Save.boxmol_count(), Save.BOX_MOLS.size()))
		_box_dex(v)
		_close_btn(v)
		return
	var total := Save.DEX_TO - Save.DEX_FROM + 1
	v.add_child(_dex_head("숫자 몰랑이", Save.dex_count(), total))
	# [사용자 요청 2026-12-08] 숫자 몰랑이는 일반·희귀 나눔 없이 숫자 순서대로만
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
		grid.add_child(_dex_tile(t, e, font))
	if next_t > 0:
		var rwd := Save.dex_reward(next_t)
		v.add_child(_wrap("다음 목표: %s 만들기%s" % [GameCore.num_text(next_t), (" · 젤리 +%d" % rwd) if rwd > 0 else ""], 20, Mol.AMBER))
	if Save.shiny_on():
		v.add_child(_wrap("반짝이 몰랑이: 합칠 때 가끔 금빛 테두리 몰랑이가 나와요. 반짝이가 끼어 합치면 네 배로 뛰어요!", 18, Mol.TEXT_DIM))
	else:
		v.add_child(_wrap("??? 스테이지 %d단계를 깨면 판에서 반짝이 몰랑이가 나타나요" % Save.SHINY_STAGE, 18, Mol.TEXT_DIM))
	_close_btn(v)


## 도감 상세 (시안 05_collection 오른쪽): 큰 몰랑이 + 실제 기록
func open_dex_detail(t: int, e: Dictionary) -> void:
	# 피그마 34 · 35: 가운데 동그란 몰랑이 → 금색 상태(각성 전 · Lv) → 크림 줄 3개 → 능력 글 → 알약 버튼
	var v := _sheet("숫자 몰랑이 · " + Save.mol_label(t), 636)      # 1차 각성 뒤엔 「16 다람쥐」처럼 동물 이름까지
	var cc := CenterContainer.new()
	v.add_child(cc)
	var ring := PanelContainer.new()
	ring.add_theme_stylebox_override("panel", Mol.sb(Mol.CREAM, Color(1, 1, 1, 0.9), 999, Vector2(12, 12), 4))
	cc.add_child(ring)
	var big := MolIcon.new()
	big.custom_minimum_size = Vector2(150, 150)
	big.set_who("t:%d" % t, int(e.get("s", 0)) > 0)
	ring.add_child(big)
	var lv := Save.mol_lv(t)
	v.add_child(Mol.lbl("각성 전" if lv == 0 else "Lv.%d / %d" % [lv, Save.MOL_LV_MAX], 28, Mol.AMBER, "b"))
	if Save.feat("species_reveal", true) and not Save.species(t).is_empty():
		# [사용자 요청 2026-12-09] 1차 각성을 하면 어떤 동물로 자랄지 알 수 있어요 (각성 전엔 비밀)
		var sp: Dictionary = Save.species(t)
		var stxt := "각성하면 어떤 동물로 자랄지 알 수 있어요"
		if Save.species_known(t):
			var isle_nm: String = ISLES.name_of(str(sp.get("isle", "")))
			stxt = "%s 자라요 · Lv.%d 에 %s 돋고 「%s」에서 살아요" % [Mol.josa(str(sp.get("animal", "")), "으로", "로"), ISLES.evolve_lv(), Mol.josa(str(sp.get("stage2", "귀·꼬리")).split(" (")[0], "이", "가"), isle_nm]
		var sl := _wrap(stxt, 22, Mol.MINT if Save.species_known(t) else Mol.TEXT_SUB)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(sl)
	for row in [["만든 횟수", "%d번" % int(e.get("n", 0))], ["반짝이", "%d번" % int(e.get("s", 0))], ["발견 조건", "%s 만들기" % GameCore.num_text(t)]]:
		v.add_child(_row(str(row[0]), str(row[1])))
	v.add_child(Mol.lbl(("지금 · " + Save.mol_abil_text(t, lv) + "  (시간당 젤리 +%s)" % Save.farm_gain_text(t, lv)) if lv > 0 else "각성하면 능력이 생겨요", 22, Mol.TEXT, "m"))
	if lv < Save.MOL_LV_MAX:
		v.add_child(Mol.lbl(("다음 레벨 · " if lv > 0 else "각성하면 · ") + Save.mol_abil_text(t, lv + 1), 22, Mol.MINT, "b"))
		var need := Save.mol_need(t, lv)
		v.add_child(Mol.lbl("%d / %d" % [int(e.get("n", 0)), need], 20, Mol.AMBER, "b"))
	for c in v.get_children():
		if c is Label:
			(c as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			(c as Label).custom_minimum_size.x = 540
	var why := Save.mol_block(t)
	if lv < Save.MOL_LV_MAX:
		var ub := Mol.btn(("각성하기" if lv == 0 else "레벨 업") + " · 젤리 " + main._comma(Save.mol_cost(t, lv)), "primary", 26)
		ub.icon = main._jelly_icon()
		ub.add_theme_constant_override("icon_max_width", 32)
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
	var back: Button = _jbtn("도감으로", "cream", 24)
	back.pressed.connect(func(): open_dex("num"))
	v.add_child(back)


# ───────────────────────── 랭킹 ─────────────────────────

func open_rank(tab := "") -> void:
	if tab != "":
		rank_tab = tab
	var L = Save.league
	var v := _page("rank")
	v.add_child(Mol.tabs([["week", "주간 리그"], ["friends", "친구"], ["daily", "오늘의 판"]], rank_tab, func(k: String): open_rank(k)))
	if not L.online() and rank_tab != "friends":
		v.add_child(_wrap("연습 리그 · 랭킹 서버를 연결하기 전이라 이 기기의 연습 상대와 겨뤄요", Mol.T_CAPTION, Color("#d9d2ff")))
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
	var ln := Mol.lbl("%s 리그" % L.TIERS[t], 30, Color(L.TIER_COL[t]).lerp(Mol.CREAM, 0.35), "b")
	var lz := Mol.lbl(("상위 %d명 승급" % z.x if z.x > 0 else "맨 위 리그") + (" · 하위 %d명 강등" % z.y if z.y > 0 else ""), Mol.T_CAPTION, Mol.TEXT_SUB, "m")
	# 좁은 폰에서 이 줄이 길면 오른쪽 「남은 시간」이 판 밖으로 밀려 잘렸어요 → 넘치면 … 으로
	for l in [ln, lz]:
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.custom_minimum_size.x = 60
		lc.add_child(l)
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
		b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT      # CENTER 면 아이콘이 글자 한가운데 겹쳐 그려져요 (12-08 QA)
	b.pressed.connect(cb)
	return b


## 피그마 순위표: 크림 판 하나에 줄을 쌓아요 (내 줄만 민트 알약)
func _rank_list(v: VBoxContainer) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Mol.glass("toolbar",Vector2(20,22)))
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
		var st := Mol.sb(Color("#975c22") if idx == 0 else Color("#534397"), Color(0, 0, 0, 0), 20, Vector2(8, 6))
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
	p.add_theme_stylebox_override("panel", Mol.glass("toolbar",Vector2(24,18)))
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
		var a := Mol.lbl(str(it[0]), 22, Color(Color.WHITE, 0.75), "m")
		a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(a)
		h.add_child(Mol.lbl(GameCore.score_text(int(it[1])) if int(it[1]) > 0 else "-", 28, Color.WHITE, "num"))
	return p


func _daily_view(v: VBoxContainer) -> void:
	var L = Save.league
	var ru: Dictionary = L.rule()
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Mol.tex9("kit:sm_row_dark", 26, 26, 26, 30, Vector2(22, 16)))      # Sky Mint: 짙은 청록 줄 (밝은 글씨)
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
		_friend_empty(v, "아직 친구가 없어요", "랭킹 서버에 연결하면 친구 랭킹이 열려요.")
		var sb0: Button = _jbtn("게임 공유하기", "gold", 24)
		sb0.custom_minimum_size.x = 516
		sb0.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		sb0.pressed.connect(main.share_game)
		v.add_child(sb0)
		return
	v.add_child(_wrap("친구끼리 이번 주 무한 모드 최고 점수 · 남은 시간 " + L.left_text(L.week_left_sec()), 19))
	var list := _rank_list(v)
	var rows: Array = L.friend_board
	for i in rows.size():
		var r: Dictionary = rows[i]
		list.add_child(_rank_row(i + 1, str(r["name"]), int(r["score"]), bool(r["me"]), "", str(r.get("avatar", ""))))
	if rows.size() <= 1:
		_friend_empty(v, "아직 친구가 없어요", "친구를 초대해 무한 모드 기록을 겨뤄요.")
	for it in [["친구 초대", "gold", main.share_game], ["코드로 추가", "cream", open_friends]]:
		var fb: Button = _jbtn(str(it[0]), str(it[1]), 24)
		fb.custom_minimum_size.x = 516
		fb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		fb.pressed.connect(it[2])
		v.add_child(fb)


## 피그마 23: 친구 아이콘 + 큰 글 + 설명 (가운데)
func _friend_empty(v: VBoxContainer, title: String, text: String) -> void:
	var ic := TextureRect.new()
	ic.texture = Mol.reward(3)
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
		var nl := Mol.lbl(str(n), 24, Color(Mol.MINT_TEXT if me else Color.WHITE,0.9), "num")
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
	var name_l := Mol.lbl(nm + (" (나)" if me else ""), 22, Mol.MINT_TEXT if me else Color.WHITE, "b" if me else "m")
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(name_l)
	var arrow := "▲ " if zone == "up" else ("▼ " if zone == "down" else "")
	var col := Mol.MINT_TEXT
	if not me:
		col = Color("#74ffd2") if zone == "up" else (Color("#ff9cb6") if zone == "down" else Color.WHITE)
	row.add_child(Mol.lbl(arrow + (GameCore.score_text(sc) if sc > 0 else "-"), 22, col, "num"))
	return p


## 반짝이가 열렸을 때 한 번 설명
func show_shiny_news() -> bool:
	if not bool(Save.d.get("shiny_news", false)):
		return false
	Save.d.erase("shiny_news")
	Save.save()
	say(["스테이지 %d단계를 깼구나! 이제부터 판에서 반짝이 몰랑이가 나타나." % Save.SHINY_STAGE,"합칠 때 가끔 금빛 테두리 몰랑이가 생겨.",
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
	var v := _sheet("지난주 리그 결과", 636, false)
	var sh := TextureRect.new()
	sh.texture = Mol.reward(12)
	sh.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sh.custom_minimum_size = Vector2(0, 170)
	v.add_child(sh)
	v.add_child(Mol.lbl("%s 리그  %d등" % [L.TIERS[int(r["from"])], int(r["rank"])], 32, Mol.AMBER, "b"))
	v.add_child(Mol.lbl("최고 기록  %s  ·  %d명 중" % [GameCore.score_text(int(r["best"])), int(r["size"])], 22, Mol.CREAM, "b"))
	var mv := ""
	match str(r["moved"]):
		"up":
			mv = "%s 리그로 승급했어요!" % L.TIERS[int(r["to"])]
			Snd.sfx("jg_league_up")
		"down": mv = "%s 리그로 내려갔어요. 다시 올라가 봐요!" % L.TIERS[int(r["to"])]
		_: mv = "이번 주도 %s 리그예요." % L.TIERS[int(r["to"])]
	if int(r["gem"]) > 0:
		mv += "  보석 +%d" % int(r["gem"])
	v.add_child(Mol.lbl(mv, 24, Mol.MINT, "b"))
	var okb: Button = _jbtn("좋아요", "gold", 24)
	okb.pressed.connect(func():
		close_sheet()
		main.refresh_ui())
	v.add_child(okb)
	return true


# ───────────────────────── 음악 · 설정 ─────────────────────────

func open_music() -> void:
	var v := _sheet("음악", 636)
	var open: int = Bgm.tracks_open()
	var au: Button = _jbtn(("✓ " if Bgm.auto() else "") + "시간대에 맞춰 듣기", "gold" if Bgm.auto() else "cream", 24)
	au.pressed.connect(func():
		Bgm.set_auto(not Bgm.auto())
		open_music())
	v.add_child(au)
	# 피그마 45: 두 칸 알약 (켜짐 · 한 곡만 듣기) — 켜진 쪽이 민트
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	for it in [["켜짐" if Bgm.is_on() else "꺼짐", Bgm.is_on(), func(): Bgm.toggle()], ["차례대로 듣기" if Bgm.seq() else "한 곡만 듣기", Bgm.seq(), func(): Bgm.set_seq(not Bgm.seq())]]:
		var sb_: Button = Mol.btn(str(it[0]), "sec", 22)
		var on: bool = it[1]
		var st := Mol.sb(Color("#8FF5D8") if on else Color("#644ca6"), Color(0, 0, 0, 0), 22, Vector2(16, 12), 0)
		for k in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
			sb_.add_theme_stylebox_override(k, st)
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			sb_.add_theme_color_override(k, Mol.MINT_TEXT if on else Mol.CREAM)
		sb_.add_theme_font_override("font", Mol.font("b"))
		sb_.custom_minimum_size.y = 62
		sb_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var act: Callable = it[2]
		sb_.pressed.connect(func():
			act.call()
			open_music())
		top.add_child(sb_)
	v.add_child(top)
	for i in Bgm.NAMES.size():
		var idx: int = i
		var playing: bool = Bgm.is_on() and Bgm.cur == i
		var b: Button = Mol.row_btn(("%d   %s" % [i + 1, Bgm.NAMES[i]]) if i < open else ("%d   잠김" % (i + 1)), "재생 중" if playing else "", playing, 64)
		b.disabled = i >= open
		if i >= open:
			b.modulate.a = 0.55
		b.pressed.connect(func():
			Bgm.set_track(idx)
			open_music())
		v.add_child(b)
	var back: Button = _jbtn("설정으로", "cream", 24)
	back.pressed.connect(open_settings)
	v.add_child(back)


func open_settings() -> void:
	var v := _sheet("설정", 636)
	v.add_child(Mol.lbl("깬 단계 %d/%d · 도감 %d/%d · 플레이 %d분" % [int(Save.d["prog"]), Save.data.get("stages", []).size(), Save.dex_count(), Save.DEX_TO - Save.DEX_FROM + 1, int(float(Save.d["play_sec"]) / 60)], 20, Mol.TEXT, "m"))
	v.add_child(_rename_btn(open_settings))
	v.add_child(Mol.toggle_row("효과음", not bool(Save.d.get("muted", false)), func():
		Save.d["muted"] = not bool(Save.d.get("muted", false))
		Save.save()
		open_settings()))
	v.add_child(_vol_row("효과음 크기", "vol_sfx", Snd.VOL_SFX_DEFAULT, func():
		main.sfx_tone("ui_tap", 620, 760, 0.06, 0.08)))      # 바꾼 크기로 한 번 들려줘요
	v.add_child(Mol.toggle_row("진동", bool(Save.d.get("vibe", true)), func():
		Save.d["vibe"] = not bool(Save.d.get("vibe", true))
		Save.save()
		Save.buzz(20)
		open_settings()))
	v.add_child(Mol.toggle_row("배경 음악", Bgm.is_on(), func():
		Bgm.toggle()
		open_settings()))
	v.add_child(_vol_row("배경 음악 크기", "vol_bgm", Snd.VOL_BGM_DEFAULT, func(): Bgm.apply_volume()))
	v.add_child(Mol.toggle_row("도트 화면 (섬)", main.pixel_on(), func():
		Save.d["pixel_art"] = not main.pixel_on()
		Save.save()
		main.apply_pixel_art()
		open_settings()))
	var mu: Button = _jbtn("음악 · %s" % (Bgm.NAMES[Bgm.cur] if Bgm.is_on() else "꺼짐"), "mint", 24)
	mu.pressed.connect(open_music)
	v.add_child(mu)
	var rb: Button = _jbtn("처음부터 새로 하기", "cream", 24)
	rb.pressed.connect(_ask_reset)
	v.add_child(rb)
	# 빌드 번호 + 업데이트 날짜 (폰에서 지금 어느 버전인지 확인용)
	var day: String = main.build_date_text()
	var ver: Button = main._px_btn("몰랑팝 베타 · 빌드 " + preload("res://scripts/build_id.gd").ID + (("\n" + day + " 업데이트") if day != "" else ""), main.C_CREAM, 18)
	ver.flat = true
	ver.set_meta("snd", "none")
	# 납작 버튼이라 진한 크림 글자가 어두운 창 위에서 거의 안 보였어요 → 밝은 글자
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		ver.add_theme_color_override(k, Color(Mol.CREAM, 0.6))
	ver.pressed.connect(func():
		dev_taps += 1
		if dev_taps >= 7:
			dev_taps = 0
			open_dev())
	v.add_child(ver)
	_close_btn(v)


## 볼륨 한 줄: 이름 · [−] 60% [+] (10%씩, 저장에 남김)
func _vol_row(text: String, key: String, def: float, changed: Callable) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Mol.glass("toolbar",Vector2(20,6)))      # 피그마 44: 크림 줄
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", Mol.GAP_S)
	p.add_child(h)
	var name_l := Mol.lbl(text, 22, Color.WHITE, "b")
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(name_l)
	var pct := Mol.lbl("", 22, Color.WHITE, "b")
	pct.custom_minimum_size.x = 76
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pct.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var cur := func() -> int: return int(round(clampf(float(Save.d.get(key, def)), 0.0, 1.0) * 10.0))
	var paint := func(): pct.text = "%d%%" % (cur.call() * 10)
	paint.call()
	for dv in [-1, 1]:
		var b := Mol.btn("−" if dv < 0 else "+", "sec", 30)
		b.custom_minimum_size = Vector2(Mol.H_TOUCH, 64)
		b.flat = true
		for k in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(k, StyleBoxEmpty.new())
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(k, Color.WHITE)
		b.set_meta("snd", "none")      # 바꾼 크기로 changed 에서 들려줘요
		var step: int = dv
		b.pressed.connect(func():
			var n := clampi(cur.call() + step, 0, 10)
			Save.d[key] = n / 10.0
			Save.save()
			paint.call()
			changed.call())
		if dv < 0:
			h.add_child(b)
			h.add_child(pct)
		else:
			h.add_child(b)
	return p


func _ask_reset() -> void:
	var v := _sheet("처음부터 새로 할까요?", 636, false)
	var t1 := _wrap("깬 단계와 별, 젤리, 보석, 도감, 랭킹 기록이\n모두 지워지고 처음 안내부터 다시 시작해요.", 22, Mol.CREAM)
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t1)
	v.add_child(Mol.lbl("한 번 지우면 되돌릴 수 없어요.", 22, Mol.AMBER, "b"))
	var no: Button = _jbtn("그만둘래요", "mint", 24)
	no.pressed.connect(open_settings)
	v.add_child(no)
	var yes: Button = _jbtn("모두 지우고 새로", "cream", 24)
	yes.modulate=Color("#ffb1c4")
	yes.pressed.connect(func():
		close_sheet()
		Save.reset_all()
		main.get_tree().change_scene_to_file("res://scenes/main.tscn"))
	v.add_child(yes)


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
		var b: Button = _jbtn(str(a[0]), "cream", 24)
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
	# [사용자 요청 2026-12-08] 등급으로 골라 보기: 전체 · 일반 · 희귀 · 에픽 · 이벤트
	var fr := Mol.tabs(BOX_FILTERS, box_filter, func(k: String):
		box_filter = k
		open_dex("box"))
	for b in fr.get_children():
		b.custom_minimum_size.y = 60
	v.add_child(fr)
	var list := _scroll(v, 720)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	list.add_child(grid)
	for m in Save.BOX_MOLS:
		if box_filter != "all" and int(m["r"]) != int(box_filter):
			continue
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
		if n > 0 and Save.feat("boxmol_view", true):
			# [12-08 05시] 피그마 15 오팔몰랑 감상: 모은 몰랑이 칸을 누르면 큰 그림 창 (도감 칸처럼 끌면 스크롤, 누른 자리에서 뗄 때만)
			cell.mouse_filter = Control.MOUSE_FILTER_PASS
			var mm: Dictionary = m
			var nn := n
			var down := {"at": Vector2.INF}
			cell.gui_input.connect(func(ev: InputEvent):
				if not (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT):
					return
				if ev.pressed:
					down["at"] = ev.global_position
				else:
					var near: bool = down["at"] != Vector2.INF and ev.global_position.distance_to(down["at"]) < 16.0
					down["at"] = Vector2.INF
					if near:
						Snd.sfx("ui_tap")
						load("res://scripts/ui/boxmol_view.gd").open(self, mm, nn))
		var tile:=PanelContainer.new()
		tile.add_theme_stylebox_override("panel",Mol.glass("slot" if n>0 else "toolbar",Vector2(6,12)))
		tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		grid.add_child(tile)
		tile.add_child(cell)
	var go: Button = main._px_btn("상점에서 상자 열기", main.C_YELLOW, 22)
	go.pressed.connect(func():
		close_sheet()
		main._open_shop())
	v.add_child(go)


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
	var price: int = Save.BOX10_PRICE if n >= 10 else Save.BOX_PRICE * n
	if int(Save.d["jelly"]) < price:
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
	dim.color = Color("#3d2f63")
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
	tag.add_theme_color_override("font_outline_color", Color("#24194e"))
	tag.add_theme_constant_override("outline_size", 8)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tag.size = Vector2(W - 60, 44)
	tag.position = Vector2((vs.x - W) / 2 + 30, cy + 250)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(tag)
	var sub := Mol.lbl("세게 휙 돌리면 뚜껑이 열려요 · 젤리 %s개" % main._comma(price), 22, Color("#e0daff"), "b")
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
			parts.append("중복 %d마리는 젤리 +%d" % [dups, dups * Save.BOX_DUP_JELLY])
		if news > 0:
			parts.append("새로 만난 몰랑이는 섬에 놀러 와요")
		sub.text = " · ".join(parts)
		for c2 in btns.get_children():
			c2.queue_free()
		var again: Button = main._px_btn("한 번 더 · %s" % main._comma(price), main.C_YELLOW, 24)
		again.custom_minimum_size = Vector2(300, 84)
		again.disabled = int(Save.d["jelly"]) < price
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
	var v := _sheet("타이틀", 636)
	v.add_child(_wrap("리그 1등·승급, 친구, 점수, 도감 같은 걸 해내면 받아요 · 하나를 골라 달면 이름 아래에 보여요", 20))
	var list := _scroll(v, 760, 0.66)
	var cur := str(Save.d.get("title", ""))
	for t in TITLES.list():
		var id := str(t.get("id", ""))
		var got := TITLES.has(Save, id)
		var row: Button = _jbtn("", "mint" if id == cur else "cream", 22)
		row.custom_minimum_size.y = 92
		row.text = ("✓ " if id == cur else "") + str(t.get("name", "")) + "\n" + str(t.get("desc", "")) if got else "잠김 · " + str(t.get("name", "")) + "\n" + str(t.get("desc", ""))
		row.modulate.a = 1.0 if got else 0.5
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
	var v := _sheet("프로필", 636)
	var L = Save.league
	# 가운데 큰 사진 (크림 동그라미)
	var cc := CenterContainer.new()
	v.add_child(cc)
	var ring := PanelContainer.new()
	ring.add_theme_stylebox_override("panel", Mol.sb(Mol.CREAM, Color(1, 1, 1, 0.9), 999, Vector2(10, 10), 4))
	cc.add_child(ring)
	var big := MolIcon.new()
	big.custom_minimum_size = Vector2(124, 124)
	big.show_num = false
	big.set_who(Save.avatar())
	ring.add_child(big)
	v.add_child(Mol.lbl(str(Save.home()["name"]), 34, Mol.CREAM, "b"))
	if TITLES.on(Save):
		# 타이틀 (사용자 요청 2026-12-08): 단 칭호 + 고르기
		var tn := TITLES.current_name(Save)
		var tb: Button = _jbtn(("「%s」" % tn if tn != "" else "타이틀 달기") + "  ·  %d/%d" % [TITLES.owned(Save).size(), TITLES.list().size()], "mint", 22)
		tb.pressed.connect(open_titles)
		v.add_child(tb)
	v.add_child(Mol.lbl("%s 리그 · 최고 %s" % [L.tier_name(), GameCore.score_text(int(Save.d.get("best", 0)))], 22, Mol.TEXT, "m"))
	var code_l := Mol.lbl("친구 코드 · " + ("불러오는 중…" if L.online() else "랭킹 서버 연결 후"), 22, Mol.AMBER, "b")
	v.add_child(code_l)
	v.add_child(_rename_btn(open_profile))
	v.add_child(Mol.lbl("프로필 사진을 골라요 · 끌어서 더 보기", 22, Mol.TEXT, "m"))
	# [사용자 요청 2026-12-09] 창이 세로로 너무 길어서 사진 목록은 두 줄 높이로 줄이고 안에서 스크롤 (예전 620 · 12-08)
	var list := _scroll(v, 226, 0.3) if Save.feat("profile_compact", true) else _scroll(v, 620, 0.62)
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
		var st := Mol.sb(Color("#8FF5D8") if on else Mol.CREAM, Color(1, 1, 1, 0.9) if on else Color(0, 0, 0, 0), 24, Vector2(4, 4), 3 if on else 0)      # 피그마 20: 크림 칸, 고른 칸은 민트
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
	var fr: Button = _jbtn("친구", "mint", 24)
	fr.pressed.connect(open_friends)
	var sh: Button = _jbtn("공유", "gold", 24)
	sh.pressed.connect(main.share_game)
	if Save.feat("profile_compact", true):      # 친구 · 공유를 한 줄에
		var brow := HBoxContainer.new()
		brow.add_theme_constant_override("separation", 12)
		v.add_child(brow)
		for bb in [fr, sh]:
			bb.set_meta("wide", true)
			bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			brow.add_child(bb)
	else:
		v.add_child(fr)
		v.add_child(sh)
	if L.online():
		var code: String = await L.ensure_code()
		if is_instance_valid(code_l):
			code_l.text = "친구 코드 · " + (code if code != "" else "연결 실패")


func open_friends() -> void:
	var L = Save.league
	var v := _sheet("친구", 636)
	v.add_child(Mol.hero(3,144))
	if not L.online():
		# 위 큰 그림(hero 3)과 같은 그림을 한 번 더 붙이던 것 지움 (야간 QA 2026-12-12: 친구 창에 하트 몰랑이가 두 번 보였음)
		var t0 := _wrap("랭킹 서버에 연결하면 친구 기능이 열려요.\n지금은 게임 링크를 공유할 수 있어요.", 22, Mol.TEXT)
		t0.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t0)
		var sh0: Button = _jbtn("게임 공유하기", "gold", 24)
		sh0.pressed.connect(main.share_game)
		v.add_child(sh0)
		return
	v.add_child(Mol.lbl("내 친구 코드", 22, Mol.TEXT, "m"))
	var code_l := Mol.lbl("불러오는 중…", 44, Mol.AMBER, "b")
	v.add_child(code_l)
	var cp: Button = _jbtn("코드 복사", "cream", 24)
	cp.pressed.connect(func():
		DisplayServer.clipboard_set(L.friend_code())
		main.toast("친구 코드를 복사했어요"))
	v.add_child(cp)
	var inv: Button = _jbtn("초대 링크 보내기", "gold", 24)
	inv.pressed.connect(main.share_game)
	v.add_child(inv)
	v.add_child(Mol.lbl("친구 코드로 추가", 22, Mol.TEXT, "m"))
	var le := LineEdit.new()
	le.placeholder_text = "예시  3FA9C21B"
	le.max_length = 8
	le.add_theme_font_override("font", Mol.font("b"))
	le.add_theme_font_size_override("font_size", 26)
	le.add_theme_color_override("font_color", Mol.CREAM_TEXT)
	le.add_theme_color_override("font_placeholder_color", Color(Mol.CREAM_TEXT, 0.55))
	le.add_theme_color_override("caret_color", Mol.CREAM_TEXT)
	for k in ["normal", "focus", "read_only"]:
		le.add_theme_stylebox_override(k, Mol.sb(Mol.CREAM, Color(0, 0, 0, 0), 24, Vector2(26, 16), 0))
	v.add_child(le)
	var ab: Button = _jbtn("추가", "mint", 24)
	ab.pressed.connect(func():
		var msg: String = await L.add_friend(le.text)
		main.toast(msg)
		if msg.ends_with("됐어요!"):
			open_rank("friends"))
	v.add_child(ab)
	var rk: Button = _jbtn("친구 랭킹 보기", "cream", 24)
	rk.pressed.connect(func(): open_rank("friends"))
	v.add_child(rk)
	var code: String = await L.ensure_code()
	if is_instance_valid(code_l):
		code_l.text = code if code != "" else "연결 실패"
