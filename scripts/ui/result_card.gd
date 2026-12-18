class_name ResultCard
## 판 결과 카드 — 피그마 09 「15 · 스테이지 완료」(145:225) · 「16 · 게임 종료」(145:231) 모양
## [자동 결정 2026-12-12 05시, 로드맵 F9] 스위치 `result_card15` (끄면 예전 카드 그대로)
## 큰 깃발 제목(깸 = 민트 / 끝남 = 보라) · 유리 기록 줄(그림 + 이름 + 큰 민트 숫자) · 아래 「홈으로」+ 주 버튼 나란히
## game_screen.gd 는 노드만 만들어 두고, 모양·줄 채우기는 여기서 해요.


const PopArt=preload("res://scripts/ui/social_art.gd")
const MeetRow=preload("res://scripts/ui/meet_row.gd")

static func on() -> bool:
	return Save.feat("result_card15")


## _build_ui 끝에서 한 번: 버튼을 나란히 놓고, 기록 줄 상자를 큰 숫자 자리에 끼워요
static func build(gs) -> void:
	var cp: PanelContainer = gs.card.get_child(0)
	PopArt.frame(cp,Vector2(40,40),60)
	var cv: VBoxContainer = cp.get_child(0)
	cv.add_theme_constant_override("separation", 16)
	gs.card_hero.custom_minimum_size = Vector2(220, 195)
	Mol.bob(gs.card_hero, 6.0, 1.8)
	# 제목: 큰 깃발
	gs.card_title.add_theme_font_size_override("font_size", 44)
	gs.card_title.custom_minimum_size = Vector2(548, 92)
	# 기록 줄 (큰 숫자 대신)
	var rows := VBoxContainer.new()
	rows.name = "ResultRows"
	rows.add_theme_constant_override("separation", 12)
	cv.add_child(rows)
	cv.move_child(rows, gs.card_big.get_index() + 1)
	gs.card_rows = rows
	gs.card_note.add_theme_font_size_override("font_size", 22)
	gs.card_note.add_theme_color_override("font_color", Mol.Cool.SUB)
	# 버튼 줄: 홈으로(보라) + 주 버튼(민트 빛)
	var row := HBoxContainer.new()
	row.name = "ResultBtns"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	cv.add_child(row)
	cv.move_child(row, gs.card_main.get_index())
	var home := Mol.btn("홈으로", "sec", 30)
	PopArt.S.skin(home,false)
	PopArt.S.skin(gs.card_main,true)
	home.name = "ResultHome"
	home.custom_minimum_size = Vector2(196, 100)
	home.pressed.connect(func(): gs.card_run() if gs.card_swap else gs.go_home())
	row.add_child(home)
	gs.card_home2 = home
	gs.card_main.reparent(row)
	gs.card_main.custom_minimum_size = Vector2(336, 100)
	gs.card_main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 다시 하기는 큰 버튼 대신 아래 작은 글 버튼으로 (단계 목록 옆)
	var links: HBoxContainer = gs.card_links
	for c in links.get_children():
		if c is Button and c.text == "홈으로":
			c.visible = false
			c.name = "OldHome"
		elif c is Label:
			c.name = "Dot"
	gs.card_retry.queue_free()
	var rt := Mol.btn("다시 하기", "ghost", 26)
	rt.name = "ResultRetry"
	rt.pressed.connect(gs._restart_same)
	links.add_child(rt)
	links.move_child(rt, 0)
	gs.card_retry = rt
	var dot := Mol.lbl("·", 26, Mol.TEXT_DIM)
	dot.name = "Dot2"
	links.add_child(dot)
	links.move_child(dot, 1)


## _show_card 안에서: 제목 깃발 색 · 기록 줄 · 버튼 보이기
static func paint(gs, clear: bool, rows: Array) -> void:
	var t: Label = gs.card_title
	var st: StyleBox = Mol.jelly_tab(clear)
	t.add_theme_stylebox_override("normal", st)
	t.add_theme_color_override("font_color", Mol.Cool.INK)
	gs.card_big.visible = rows.is_empty()
	var box: VBoxContainer = gs.card_rows
	for c in box.get_children():
		c.queue_free()
	for r in rows:
		box.add_child(_row(r))
	var meet := MeetRow.make(gs.run_made) if Save.Grow.on() else null      # 이 판에서 찬 「데려오기」 바
	if meet: box.add_child(meet)
	var bring := _bring(gs.run_made)
	gs.run_made = {}
	box.visible = not rows.is_empty() or meet != null
	gs.card_note.visible = gs.card_note.text.strip_edges() != ""
	# 주 버튼이 이미 「홈으로」(오늘의 판)면 옆 홈 버튼은 숨겨요
	gs.card_home2.visible = gs.card_main.text != "홈으로"
	gs.card_main.custom_minimum_size.x = 336 if gs.card_home2.visible else 548
	_paint_bring(gs, bring)
	preload("res://scripts/ui/grow_pick.gd").result_row(gs, bring == 2)      # 이 젤리로 누구를 키울까


## 바가 다 찬 친구가 있나 (스위치 bring_go, 로드맵 F10) [자동 결정 2026-12-17 04시]
## 0 없음 · 1 예전부터 기다리는 친구만 · 2 이 판에서 막 찼거나 아직 첫 친구도 안 데려옴
static func _bring(made: Dictionary) -> int:
	if not Save.Grow.on() or not Save.feat("bring_go") or Save.Grow.bring_ready() == 0:
		return 0
	if Save.mol_awake_count() == 0:
		return 2
	for t in made:
		if Save.mol_lv(t) == 0 and Save.mol_block(t) == "" and int(Save.dex()[str(t)].get("n", 0)) - int(made[t]) < Save.mol_need(t, 0):
			return 2
	return 1


## 2 = 큰 민트 버튼이 「친구 데려오기」(홈으로 가서 데려오기 카드), 하던 일(다음 단계·다시 하기)은 옆 보라 버튼으로
## 1 = 자리는 그대로 두고 「홈으로」에 빨간 점만. 처음 온 날 첫 친구 바가 1~2분이면 차는데 「다음 단계」만 눌러 5단계 뒤에야 데려오던 것
static func _paint_bring(gs, bring: int) -> void:
	var home: Button = gs.card_home2
	var dot := home.get_node_or_null("ActDot")
	if dot:
		home.remove_child(dot)
		dot.queue_free()
	gs.card_swap = bring == 2 and home.visible
	home.text = gs.card_main.text if gs.card_swap else "홈으로"
	home.custom_minimum_size.x = 240 if gs.card_swap else 196
	home.add_theme_font_size_override("font_size", 27 if gs.card_swap else 32)
	if bring == 2:
		gs.card_main.text = "친구 데려오기"
		if gs.card_swap: gs.card_main.custom_minimum_size.x = 292
	elif bring == 1:
		preload("res://scripts/ui/act_mark.gd").dot(home)
		dot = home.get_node_or_null("ActDot")
		if dot: dot.z_index = 0      # 「최고 기록!」 창 위로 점이 비치지 않게


## 링크 줄 「다시 하기 · 단계 목록」 점은 둘 다 보일 때만
static func links_fix(gs) -> void:
	var links: HBoxContainer = gs.card_links
	var d2 := links.get_node_or_null("Dot2")
	if d2:
		d2.visible = gs.card_retry.visible and gs.card_menu.visible
	var d := links.get_node_or_null("Dot")
	if d:
		d.visible = false      # 예전 「단계 목록 · 홈으로」 점 (홈은 위 버튼 줄로 옮김)


## 기록 줄 하나: {"ic": "medal"|"chart"|"jelly"|"throw", "k": 이름, "v": 값, "sub": 작은 글(없어도 됨), "big": true(크게)}
static func _row(r: Dictionary) -> Control:
	var big := bool(r.get("big", false))
	var p := PanelContainer.new()
	PopArt.frame(p,Vector2(26,14 if not big else 20),40)
	p.custom_minimum_size = Vector2(548, 96 if not big else 128)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	h.alignment = BoxContainer.ALIGNMENT_CENTER if big else BoxContainer.ALIGNMENT_BEGIN
	p.add_child(h)
	h.add_child(_icon(str(r.get("ic", "medal")), 84 if big else 60))
	var k := Mol.lbl(str(r.get("k", "")), 26 if not big else 26, Mol.CREAM, "b")
	var vs := str(r.get("v", ""))
	var wordy := false      # 「위로 1번 합치기」「128 만들기」 같은 글 목표는 작게 + 한글 글꼴 (숫자 글꼴은 숫자만)
	for ch in vs:
		if not ch in "0123456789,.+-%KMB ":
			wordy = true
			break
	var v := Mol.lbl(vs, (30 if wordy else 44) if not big else (40 if wordy else 60), Mol.MINT, "b" if wordy else "num")
	v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wordy else TextServer.AUTOWRAP_OFF
	if wordy and not big:
		v.custom_minimum_size.x = 300
	v.add_theme_color_override("font_outline_color", Color("#f7fbff"))
	v.add_theme_constant_override("outline_size", 6)
	if big:
		# 피그마 15: 그림 옆에 이름(작게) 위 · 큰 숫자 아래
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", -4)
		vb.add_child(k)
		vb.add_child(v)
		if str(r.get("sub", "")) != "":
			vb.add_child(Mol.lbl(str(r["sub"]), 20, Mol.Cool.SUB, "m"))
		h.add_child(vb)
	else:
		# 피그마 16: 그림 · 이름 … 오른쪽 큰 숫자
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		k.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(k)
		h.add_child(v)
	return p


static func _icon(kind: String, px: int) -> Control:
	if kind == "chart":
		var c := _Chart.new()
		c.custom_minimum_size = Vector2(px, px)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return c
	var idx := {"medal": 12, "jelly": 8, "gem": 11}.get(kind, 12) as int
	var pic := Mol.hero(idx, px)
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return pic


## 점수 그림: 막대 셋, 흰 카드 위라 색을 넣음 (피그마 16 「점수」 줄 왼쪽)
class _Chart extends Control:
	func _draw() -> void:
		var s := size
		var w := s.x * 0.18
		var hs := [0.42, 0.78, 0.6]
		for i in 3:
			var hh: float = s.y * hs[i] * 0.8
			var x := s.x * 0.16 + i * (w + s.x * 0.08)
			var r := Rect2(x, s.y * 0.88 - hh, w, hh)
			var sb := StyleBoxFlat.new()
			sb.bg_color = [Color("#8d7bea"), Color("#19b89b"), Color("#f0a640")][i]
			sb.set_corner_radius_all(int(w * 0.3))
			draw_style_box(sb, r)
