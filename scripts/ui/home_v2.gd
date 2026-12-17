extends Control
## 홈 화면 v2 (기획 claude/기획-홈-UX-반응형-v0.1.md, 사용자 승인 2026-12-09 · 스위치 data/features.json `home_v2`, 끄면 예전 홈)
## 위 공용 줄(프로필·재화·설정, main.shared_top)과 아래 탭 4칸(main.shared_dock)은 그대로 두고, 그 사이를 화면에 맞춰 다시 배치해요.
##  ② 목표 알약(지금 퀘스트 · 받을 게 있으면 빨간 점) ③ 섬(남는 높이 전부) + 섬 위 「젤리 받기」 말풍선 + 친구 동그란 버튼
##  ④ 큰 「무한 모드」 + 작은 「스테이지 N」. 오늘의 판은 프로필 오른쪽(예전 퀘스트 자리).
## 그림은 홈 리소스 그대로: 버튼 판 = assets/ui/jelly26 의 늘어나는 젤리 판(mint·violet·toolbar), 아이콘 = home_atlas.png 에서 오린 것.
## 화면 폭·높이가 바뀔 때마다(_layout) 자리를 다시 계산해요 → 폰마다 좌우·위아래를 꽉 채워요.

const UI = preload("res://scripts/ui/jelly.gd")
const GameCore = preload("res://scripts/game_core.gd")
const GrowChip = preload("res://scripts/ui/grow_chip.gd")
const ReviveCard := preload("res://scripts/ui/revive_card.gd")
## 아이콘: 홈 그림(home_atlas.png)에서 오려 배경을 투명하게 한 것 — tools/make_home_icons.py 가 만든 home_icons.png (칸 160×160, 순서대로)
const ATLAS = preload("res://assets/ui/jelly26/home_icons.png")
const IC_JELLY := Rect2(0, 0, 160, 160)
const IC_CAL := Rect2(160, 0, 160, 160)
const IC_FLAG := Rect2(320, 0, 160, 160)
const IC_INF := Rect2(480, 0, 160, 160)
const IC_FRIEND := Rect2(640, 0, 160, 160)

var main
var home        # island_home (섬 만지는 영역·카메라가 여기 값을 써요)
var area := Rect2()          # 섬 영역 (이 노드 좌표)
var _built := false
# 다시 그릴 때 바꾸는 것들
var goal_l: Label
var goal_dot: Control
var bubble: Button
var bubble_l: Label
var stage_l: Label
var best_l: Label
var daily_l: Label
var daily_dot: Control
var _t := 0.0


static func part(parent: Control, r: Rect2, x: float, y: float, w: float, h: float) -> TextureRect:
	var a := AtlasTexture.new()
	a.atlas = ATLAS
	a.region = r
	a.filter_clip = true
	var img := TextureRect.new()
	img.texture = a
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	UI.place(parent, img, x, y, w, h)
	return img


func setup(m, h) -> void:
	main = m
	home = h
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	resized.connect(_layout)
	main.ui_root.resized.connect(_layout)
	_layout.call_deferred()
	set_process(true)


## 공용 위 줄의 아래 끝 · 아래 탭의 위 끝 (이 노드 좌표)
func _bounds() -> Vector2:
	var off: Vector2 = main.ui_root.global_position - global_position
	var st: Control = main.shared_top
	var top := off.y + st.position.y + 271.0 * st.scale.y
	var dock: Control = main.shared_dock
	var bot := off.y + dock.position.y - 18.0      # 고른 탭이 위로 17 튀어 올라와요
	return Vector2(top, bot)


func _layout() -> void:
	if not is_inside_tree() or size.x <= 0:
		return
	for c in get_children():
		if c != home.nav:
			c.queue_free()
	if home.row3():
		_layout3()
		return
	var b := _bounds()
	var st: Control = main.shared_top
	var u := st.scale.x / 0.855          # 폰 세로 기준 1 (공용 위 줄과 같은 배율)
	var off: Vector2 = main.ui_root.global_position - global_position
	var col_x := off.x
	var col_w: float = main.ui_root.size.x
	var gap := 16.0 * u
	var x0 := col_x + gap
	var w := col_w - gap * 2
	# 오늘의 판: 프로필 오른쪽 (예전 퀘스트 자리, 공용 위 줄 좌표 570,118 · 256×132)
	var dq := Rect2(off + st.position + Vector2(570, 122) * st.scale, Vector2(256, 124) * st.scale)
	var dbtn := UI.hit(self, "오늘의 판", dq.position.x, dq.position.y, dq.size.x, dq.size.y, main.open_daily_or_rank)
	UI.art(dbtn, "violet", 0, 0, dq.size.x, dq.size.y)
	part(dbtn, IC_CAL, 2 * u, dq.size.y * 0.5 - 40 * u, 80 * u, 80 * u)
	daily_l = UI.label(dbtn, "", 72 * u, 0, dq.size.x - 80 * u, dq.size.y, int(22 * u))
	daily_dot = _dot(dbtn, dq.size.x - 18 * u, -4 * u, u)
	# ② 목표 알약
	var py := b.x + 6 * u
	var ph := 74.0 * u
	var goal := UI.hit(self, "목표", x0, py, w, ph, func(): main.menus.open_quests())
	UI.art(goal, "toolbar", 0, 0, w, ph)
	var gi := TextureRect.new()
	gi.texture = load("res://assets/ui/art/quests.png")
	gi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	UI.place(goal, gi, 14 * u, ph * 0.5 - 22 * u, 44 * u, 44 * u)
	goal_l = UI.label(goal, "", 66 * u, 0, w - 120 * u, ph, int(22 * u))
	goal_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.label(goal, "›", w - 50 * u, 0, 36 * u, ph, int(34 * u))
	goal_dot = _dot(goal, w - 24 * u, -6 * u, u)
	# ④ 플레이 줄 (아래 탭 바로 위)
	var bh := 128.0 * u
	var by := b.y - 14 * u - bh
	var ew := w * 0.62
	var en := UI.hit(self, "무한 모드", x0, by, ew, bh, func(): main._go_game("endless"))
	UI.art(en, "violet", 0, 0, ew, bh)
	part(en, IC_INF, 4 * u, bh * 0.5 - 60 * u, 120 * u, 120 * u)
	UI.label(en, "무한 모드", 112 * u, bh * 0.12, ew - 124 * u, bh * 0.5, int(36 * u))
	best_l = UI.label(en, "", 112 * u, bh * 0.56, ew - 124 * u, bh * 0.32, int(20 * u), Color("#fff1a8"))
	var sw := w - ew - 12 * u
	var sg := UI.hit(self, "스테이지", x0 + ew + 12 * u, by, sw, bh, home._stage)
	UI.art(sg, "mint", 0, 0, sw, bh)
	part(sg, IC_FLAG, sw * 0.5 - 50 * u, -6 * u, 100 * u, 100 * u)
	stage_l = UI.label(sg, "", 4 * u, bh * 0.56, sw - 8 * u, bh * 0.36, int(26 * u), UI.DARK)
	# ③ 섬 영역 (목표 알약 아래 ~ 플레이 줄 위)
	area = Rect2(col_x, py + ph + 6 * u, col_w, maxf(120.0, by - 6 * u - (py + ph + 6 * u)))
	if home.nav:
		home.nav.reparent(self, false)
		home.nav.scale = Vector2.ONE
		home.nav.position = area.position
		home.nav.size = area.size
		home.nav._layout_to(area.size)
	# 섬 위 「젤리 받기」 말풍선
	var bw := minf(w * 0.7, 420.0 * u)
	var bhh := 76.0 * u
	bubble = UI.hit(self, "젤리 받기", area.get_center().x - bw * 0.5, area.position.y + 10 * u, bw, bhh, home._collect)
	UI.art(bubble, "mint", 0, 0, bw, bhh)
	part(bubble, IC_JELLY, -6 * u, bhh * 0.5 - 56 * u, 112 * u, 112 * u)
	bubble_l = UI.label(bubble, "", 86 * u, 0, bw - 96 * u, bhh, int(24 * u), UI.DARK)
	bubble.pivot_offset = Vector2(bw, bhh) * 0.5
	# 친구 동그란 버튼 (섬 오른쪽 위)
	var blocks := [dbtn, goal, en, sg, bubble]
	if not Save.feat("friend_top", true):      # 켜져 있으면 친구는 위 줄 설정 옆 (island_home)
		var fs := 84.0 * u
		var fr := UI.hit(self, "친구", area.end.x - fs - gap, area.position.y + 10 * u, fs, fs, func(): main.menus.open_friends())
		part(fr, IC_FRIEND, -fs * 0.1, -fs * 0.1, fs * 1.2, fs * 1.2)
		blocks.append(fr)
	for n in blocks:
		main.hud_blocks.append(n)
	# 알림 줄: 예전 홈 자리(296)면 목표 알약·젤리 말풍선을 덮어요 → 말풍선 아래로 [자동 결정 2026-12-09 02시]
	if main.toast_label:
		main.toast_label.offset_top = area.position.y + bhh + 22 * u - off.y
	_built = true
	refresh()
	main._update_camera()


func _dot(p: Control, x: float, y: float, u: float) -> Control:
	var d := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#ff506c")
	sb.set_corner_radius_all(99)
	sb.border_color = Color.WHITE
	sb.set_border_width_all(2)
	d.add_theme_stylebox_override("panel", sb)
	UI.place(p, d, x, y, 24 * u, 24 * u)
	return d


func refresh() -> void:
	if _built and home.row3():
		_refresh3()
		return
	if not _built or not is_instance_valid(goal_l):
		return
	# 목표: 지금 퀘스트 (다 했으면 다음 도감 목표)
	var q: Dictionary = Save.quest_cur()
	if not q.is_empty():
		var val: int = mini(Save.quest_val(q), int(q["need"]))
		if Save.quest_ready():
			UI.set_label(goal_l, "받기! %s · %s +%d" % [str(q["t"]), Save.rw_name(), Save.rw_n(int(q.get("gem", 0)))], goal_l.get_theme_font_size("font_size"))
		else:
			UI.set_label(goal_l, "%s  %d/%d" % [str(q["t"]), val, int(q["need"])], goal_l.get_theme_font_size("font_size"))
	else:
		var nt := -1
		for t in range(Save.DEX_FROM, Save.DEX_TO + 1):
			if not Save.dex_has(t):
				nt = t
				break
		UI.set_label(goal_l, ("다음 친구: %s %d/%d" % [GameCore.num_text(nt), int(Save.dex().get(str(nt), {}).get("n", 0)), Save.mol_need(nt, 0)] if Save.Grow.on() else "다음 목표: %s 만들기" % GameCore.num_text(nt)) if nt > 0 else "모든 숫자 몰랑이를 만났어요!", goal_l.get_theme_font_size("font_size"))
	goal_dot.visible = Save.quest_ready()
	# 오늘의 판
	UI.set_label(daily_l, ("오늘의 판\n오늘 완료" if Save.league.played_today() else "오늘의 판\n" + str(Save.league.rule()["n"])), daily_l.get_theme_font_size("font_size"))
	daily_dot.visible = not Save.league.played_today()
	# 플레이
	UI.set_label(stage_l, "스테이지 %d" % mini(int(Save.d.get("prog", 0)) + 1, Save.data["stages"].size()), stage_l.get_theme_font_size("font_size"))
	var best := int(Save.d.get("best", 0))
	UI.set_label(best_l, ("최고 " + GameCore.score_text(best)) if best > 0 else "끝없이 던져 합쳐요", best_l.get_theme_font_size("font_size"))
	# 말풍선
	var rate := Save.farm_rate()
	if rate <= 0:
		UI.set_label(bubble_l, _nobody(), bubble_l.get_theme_font_size("font_size"))
	else:
		var p := Save.farm_pending()
		UI.set_label(bubble_l, ("젤리 %s 받기!" % main._cur_text(p)) if p > 0 else ("모으는 중 · " + Save.farm_rate_label(main._cur_text(rate))), bubble_l.get_theme_font_size("font_size"))


func _nobody() -> String:
	return "몰랑이를 데려오면 젤리가 모여요" if Save.Grow.on() else "도감에서 각성하면 젤리가 모여요"


func _process(dt: float) -> void:
	if not _built or not is_instance_valid(bubble) or not is_visible_in_tree():
		return
	_t += dt
	# 가득 차면 통통 (받을 게 있으면 살짝 숨쉬기)
	var rate := Save.farm_rate()
	var full := rate > 0 and Save.farm_pending() >= maxi(1, int(Save.farm_rate_f() * Save.farm_cap_h()))
	var some := rate > 0 and Save.farm_pending() > 0
	var k := 1.0
	if full:
		k = 1.0 + 0.06 * absf(sin(_t * 5.0))
	elif some:
		k = 1.0 + 0.02 * sin(_t * 2.4)
	bubble.scale = Vector2.ONE * k
	if int(_t * 2.0) != int((_t - dt) * 2.0):
		refresh()      # 0.5초마다 글자 갱신 (쌓이는 젤리)
		if home.row3():
			_maybe_complete()


## 카메라가 섬을 이 영역 가운데에 오게: 화면 세로 가운데에서 얼마나 아래인지 (−0.5~0.5)
func view_shift() -> float:
	if area.size.y <= 0 or size.y <= 0:
		return 0.0
	return area.get_center().y / size.y - 0.5



# ───────── 홈 v3 [사용자 요청 2026-12-09] (스위치 data/features.json `home_row3`) ─────────
# 아래: 무한 모드 · 스테이지 · 오늘의 판 — 같은 크기 버튼 3개를 가운데 정렬 (화면이 넓어도 폰 크기 그대로)
# 위: 퀘스트 = 위 줄 오른쪽 작은 아이콘(누르면 숨김/보임) + 그 아래 반투명 미션 줄(체크 칸 + 글).
#     미션을 해내면 체크 → 글에 줄이 찍 그어짐 → 사라짐 → 보석 받고 다음 미션이 나타나요. 미션 줄을 누르면 퀘스트 창.
var tracker: PanelContainer
var tr_check: Control
var tr_label: Label
var tr_strike: Strike
var tr_right := 0.0
var tr_top := 0.0
var tr_center := false
var tr_max_w := 0.0      # >0: 미션 줄을 이 폭 안 한 줄로 (글자 줄여서)
var tr_mid_y := 0.0      # >0: 미션 줄 세로 가운데
var farm_line: PanelContainer
var revive_card: Button      # 「다음 아이템까지」 큰 칸 (scripts/ui/revive_card.gd, 스위치 revive)
var grow_chip: Button      # 「쑥 자란 친구」 알림 줄 (scripts/ui/grow_chip.gd, 스위치 grow_chip)
var farm_amt: Label
var farm_y := 0.0
var _col := Vector2.ZERO      # 열 x · 폭
var _anim := false
var _s := 1.0


class PlayIcon extends Control:
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		draw_circle(c, r, Color(1, 1, 1, 0.16))
		draw_arc(c, r - 2, 0, TAU, 48, Color(1, 1, 1, 0.55), 3.0, true)
		var t := PackedVector2Array([c + Vector2(-r * 0.32, -r * 0.46), c + Vector2(r * 0.5, 0), c + Vector2(-r * 0.32, r * 0.46)])
		draw_colored_polygon(t, Color.WHITE)
		draw_polyline(PackedVector2Array([t[0], t[1], t[2], t[0]]), Color.WHITE, r * 0.12, true)


class Check extends Control:
	var on := false
	var col := Color.WHITE
	func _draw() -> void:
		var r := Rect2(Vector2(2, 2), size - Vector2(4, 4))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.49, 0.94, 0.78, 0.9) if on else Color(1, 1, 1, 0.08)
		sb.border_color = Color(1, 1, 1, 0.85)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(int(size.x * 0.25))
		draw_style_box(sb, r)
		if on:
			var a := Vector2(size.x * 0.24, size.y * 0.52)
			var m := Vector2(size.x * 0.43, size.y * 0.72)
			var e := Vector2(size.x * 0.78, size.y * 0.3)
			draw_polyline(PackedVector2Array([a, m, e]), Color("#0b3b3a"), maxf(2.0, size.x * 0.12), true)


var tr_dot: Label


static func _dm_dot() -> bool:
	return Save.dm_any_ready() or Save.att_ready()


## 위 줄 「퀘스트」 버튼의 빨간 점: 홈에선 미션 줄에 점이 따로 있으니 줄을 숨겼을 때만,
## 다른 페이지(상점·도감·랭킹·프로필…)에선 미션 줄이 안 보이니 버튼에. 퀘스트 페이지에선 없음
static func quest_btn_dot(tab: String) -> bool:
	if tab == "quests" or not Save.quest_dot():
		return false
	return tab != "" or tracker_hidden()


func _dm_dot_refresh() -> void:
	if is_instance_valid(tr_dot):
		tr_dot.visible = _dm_dot() and not tracker_hidden() and is_instance_valid(tracker)
		if tr_dot.visible:
			tr_dot.position = tracker.position + Vector2(-12, -24)      # 오른쪽 끝은 화면 밖으로 잘려서 왼쪽 위에


## [사용자 요청 2026-12-10] 홈 미션 줄은 늘 보여요 (퀘스트를 해낼 때만 지워지고 다음 퀘스트로) — 스위치 quest_popup, 끄면 예전처럼 숨김/보임
static func tracker_hidden() -> bool:
	if Save.feat("quest_popup", true):
		return false
	return bool(Save.d.get("qt_hide", false))


func toggle_tracker() -> void:
	if Save.feat("quest_popup", true):      # 퀘스트 탭·아이콘 = 퀘스트 창 (할 퀘스트·끝낸 퀘스트 목록)
		main.menus.open_quests()
		return
	Save.d["qt_hide"] = not tracker_hidden()
	Save.save()
	Snd.sfx("ui_tab")
	if is_instance_valid(tracker):
		if tracker_hidden():
			var tw := tracker.create_tween()
			tw.tween_property(tracker, "modulate:a", 0.0, 0.16)
			tw.tween_callback(func(): tracker.visible = false)
		else:
			tracker.visible = true
			tracker.modulate.a = 0.0
			tracker.create_tween().tween_property(tracker, "modulate:a", 1.0, 0.2)
	if is_instance_valid(home.dot):
		home.dot.visible = quest_btn_dot(main.page_tab)
		_dm_dot_refresh()


func _layout3() -> void:
	var b := _bounds()
	var st: Control = main.shared_top
	var u := st.scale.x / 0.855
	var s := minf(u, 1.0)      # 버튼·미션 줄은 넓은 화면에서도 폰 크기 그대로 (너무 크지 않게)
	_s = s
	var off: Vector2 = main.ui_root.global_position - global_position
	var col_x := off.x
	var col_w: float = main.ui_root.size.x
	_col = Vector2(col_x, col_w)
	var gap := 16.0 * u
	# 미션 줄: 위 줄 아래, 오른쪽(퀘스트 아이콘 아래)에 붙여요
	tr_right = off.x + st.position.x + 832.0 * st.scale.x
	tr_top = b.x + 4 * s
	tr_center = true      # 프로필·퀘스트 아래 가운데
	revive_card = null
	if ReviveCard.on() and not Save.Revive.done():      # 큰 목표 칸이 위, 퀘스트 줄은 그 아래로 [사용자 결정 2026-12-17]
		var rx: float = maxf(col_x + 18.0 * s, off.x + st.position.x + 20.0 * st.scale.x)
		var rr: float = col_x + col_w - 18.0 * s
		if home.ads and is_instance_valid(home.ads.reward):
			rr = home.ads.reward.get_global_rect().position.x - global_position.x - 12.0 * s
		revive_card = ReviveCard.attach(self, main, rx, tr_top, minf(rr - rx, 560.0 * s), s)
		main.hud_blocks.append(revive_card)
		tr_top += ReviveCard.height(s) + 10.0 * s
	tracker = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.04, 0.23, 0.74)
	sb.set_corner_radius_all(int(22 * s))
	sb.content_margin_left = 14 * s
	sb.content_margin_right = 18 * s
	sb.content_margin_top = 8 * s
	sb.content_margin_bottom = 8 * s
	tracker.add_theme_stylebox_override("panel", sb)
	tracker.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(tracker)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(10 * s))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tracker.add_child(row)
	tr_check = Check.new()
	tr_check.custom_minimum_size = Vector2(36, 36) * s
	if Save.feat("quest_top_right", true):
		tr_check.custom_minimum_size = Vector2(30, 30) * s
	tr_check.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tr_check.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(tr_check)
	tr_label = Label.new()
	tr_label.add_theme_font_override("font", UI.symbol_font if UI.symbol_font else UI.FONT)
	tr_label.add_theme_font_size_override("font_size", int(27 * s))
	tr_label.add_theme_color_override("font_color", Color.WHITE)
	tr_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
	tr_label.add_theme_constant_override("shadow_offset_y", 2)
	tr_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(tr_label)
	tr_strike = Strike.new()
	tr_strike.lab = tr_label
	tr_strike.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_strike.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr_label.add_child(tr_strike)
	tracker.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed and not _anim:
			main.menus.open_quests())
	tracker.resized.connect(_place_tracker)
	# 글이 짧아지면 알약도 줄어들게, 체크 칸이 없을 땐(퀘스트를 다 깬 뒤) 글이 왼쪽 위 빨간 점 밑에 깔리지 않게 [2026-12-17 05시]
	tracker.minimum_size_changed.connect(func(): tracker.reset_size.call_deferred())
	tr_check.visibility_changed.connect(func(): sb.content_margin_left = (14 if tr_check.visible else 26) * s)
	tracker.visible = not tracker_hidden()
	# 오늘의 미션·출석에 받을 게 있으면 미션 줄 오른쪽 위에 빨간 점 (누르면 퀘스트 창, F6) [자동 결정 2026-12-10 03시]
	tr_dot = Label.new()
	tr_dot.text = "●"
	tr_dot.add_theme_font_size_override("font_size", 34)
	tr_dot.add_theme_color_override("font_color", Color("#ff506c"))
	tr_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tr_dot)      # 미션 줄(PanelContainer) 안에 넣으면 칸에 맞춰 늘어나서 옆에 따로 두고 _place_tracker 가 자리를 맞춰요
	_dm_dot_refresh()
	# 플레이 줄 [사용자 요청 2026-12-09]: 오른쪽 큰 「무한 모드」 하나, 왼쪽에 「오늘의 판」·「스테이지」를 위아래로(무한 높이의 절반씩)
	# 스위치 home_split 을 끄면 같은 크기 3개 가로 줄
	var g := 12.0 * s
	var by: float
	var en: Button
	var sg: Button
	var dbtn: Button
	if main.dock_play():
		# [사용자 요청 2026-12-09] 플레이는 아래 탭 가운데 칸 → 홈엔 따로 버튼 없음. 오늘의 판 빨간 점은 그 칸 위에
		by = b.y - 6 * s
		en = null; sg = null; dbtn = null
		if main.dock_btns.has("play"):
			var pb: Control = main.dock_btns["play"]
			daily_dot = _dot(pb, 0, -4, 1.0)
			daily_dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			daily_dot.offset_left = -34; daily_dot.offset_right = -10; daily_dot.offset_top = -4; daily_dot.offset_bottom = 20
		else:
			daily_dot = _dot(self, -100, -100, s)
		best_l = null
	elif Save.feat("play_one", true):
		# [사용자 요청 2026-12-09] 버튼 하나 「게임 플레이」 → 팝업에서 무한 모드 · 스테이지 · 오늘의 판 고르기 (스위치 play_one)
		var hh := 164.0 * s
		var rw := 190.0 * s
		by = b.y - 14 * s - hh
		var rx := col_x + col_w - gap - rw
		if is_instance_valid(main.shared_dock):
			var dk: Control = main.shared_dock
			rx = off.x + dk.position.x + dk.size.x * dk.scale.x - 8 * s - rw
		en = UI.hit(self, "게임 플레이", rx, by, rw, hh, open_play_pick)
		en.set_meta("coach", "play")      # 처음 안내 화살표 (first_coach.gd)
		UI.art(en, "violet", 0, 0, rw, hh)
		var pi := PlayIcon.new()      # 흰 둥근 재생 삼각형 (코드로 그림)
		UI.place(en, pi, rw * 0.5 - 40 * s, 14 * s, 80 * s, 80 * s)
		UI.label(en, "게임 플레이", 6 * s, hh * 0.6, rw - 12 * s, hh * 0.22, int(30 * s))
		best_l = UI.label(en, "", 6 * s, hh * 0.8, rw - 12 * s, hh * 0.14, int(18 * s), Color("#fff1a8"))
		daily_dot = _dot(en, rw - 20 * s, -6 * s, s)
		sg = en
		dbtn = en
	elif Save.feat("home_split", true):
		# [사용자 요청 2026-12-09] 더 작게: 무한 모드는 오른쪽 끝에 붙여서, 오늘의 판·스테이지는 왼쪽 끝에 붙여서 좁게 (가운데는 섬이 보이게)
		var hh := 164.0 * s
		by = b.y - 14 * s - hh
		var lw := 232.0 * s
		var rw := 190.0 * s
		var sh := (hh - 10 * s) * 0.5
		var lx := col_x + gap
		var rx := col_x + col_w - gap - rw
		if is_instance_valid(main.shared_dock):      # [사용자 요청 2026-12-09] 아래 탭(퀘스트 왼쪽 끝 · 상점 오른쪽 끝)과 줄을 맞춰요
			var dk: Control = main.shared_dock
			var dl: float = off.x + dk.position.x + 8 * s
			var dr: float = off.x + dk.position.x + dk.size.x * dk.scale.x - 8 * s
			lx = dl
			rx = dr - rw
		# 오른쪽: 무한 모드
		en = UI.hit(self, "무한 모드", rx, by, rw, hh, func(): main._go_game("endless"))
		en.set_meta("coach", "endless")      # 처음 안내 화살표 (first_coach.gd)
		UI.art(en, "violet", 0, 0, rw, hh)
		part(en, IC_INF, rw * 0.5 - 70 * s, -16 * s, 140 * s, 140 * s)
		UI.label(en, "무한 모드", 6 * s, hh * 0.58, rw - 12 * s, hh * 0.22, int(31 * s))
		best_l = UI.label(en, "", 6 * s, hh * 0.79, rw - 12 * s, hh * 0.15, int(19 * s), Color("#fff1a8"))
		# 왼쪽 위: 오늘의 판
		dbtn = UI.hit(self, "오늘의 판", lx, by, lw, sh, main.open_daily_or_rank)
		dbtn.set_meta("coach", "daily")
		UI.art(dbtn, "apricot", 0, 0, lw, sh)
		part(dbtn, IC_CAL, -10 * s, sh * 0.5 - 52 * s, 104 * s, 104 * s)
		UI.label(dbtn, "오늘의 판", 86 * s, sh * 0.08, lw - 92 * s, sh * 0.5, int(26 * s), Color("#5a2a12"))
		daily_l = UI.label(dbtn, "", 86 * s, sh * 0.56, lw - 92 * s, sh * 0.34, int(18 * s), Color("#7a3d1c"))
		daily_dot = _dot(dbtn, lw - 20 * s, -6 * s, s)
		# 왼쪽 아래: 스테이지
		sg = UI.hit(self, "스테이지", lx, by + sh + 10 * s, lw, sh, home._stage)
		sg.set_meta("coach", "stage")
		UI.art(sg, "mint", 0, 0, lw, sh)
		part(sg, IC_FLAG, -8 * s, sh * 0.5 - 54 * s, 104 * s, 104 * s)
		stage_l = UI.label(sg, "", 86 * s, sh * 0.08, lw - 92 * s, sh * 0.5, int(26 * s), UI.DARK)
		UI.label(sg, "단계 깨기", 86 * s, sh * 0.56, lw - 92 * s, sh * 0.34, int(18 * s), Color(UI.DARK, 0.75))
	else:
		var bh := 150.0 * s
		var bw := minf(212.0 * s, (col_w - gap * 2 - g * 2) / 3.0)
		var total3 := bw * 3 + g * 2
		var x3 := col_x + (col_w - total3) * 0.5
		by = b.y - 14 * s - bh
		en = UI.hit(self, "무한 모드", x3, by, bw, bh, func(): main._go_game("endless"))
		UI.art(en, "violet", 0, 0, bw, bh)
		part(en, IC_INF, bw * 0.5 - 42 * s, -4 * s, 84 * s, 84 * s)
		UI.label(en, "무한 모드", 4 * s, bh * 0.46, bw - 8 * s, bh * 0.28, int(31 * s))
		best_l = UI.label(en, "", 4 * s, bh * 0.72, bw - 8 * s, bh * 0.2, int(21 * s), Color("#fff1a8"))
		sg = UI.hit(self, "스테이지", x3 + bw + g, by, bw, bh, home._stage)
		UI.art(sg, "mint", 0, 0, bw, bh)
		part(sg, IC_FLAG, bw * 0.5 - 42 * s, -4 * s, 84 * s, 84 * s)
		stage_l = UI.label(sg, "", 4 * s, bh * 0.46, bw - 8 * s, bh * 0.28, int(31 * s), UI.DARK)
		UI.label(sg, "단계 깨기", 4 * s, bh * 0.72, bw - 8 * s, bh * 0.2, int(21 * s), Color(UI.DARK, 0.75))
		dbtn = UI.hit(self, "오늘의 판", x3 + (bw + g) * 2, by, bw, bh, main.open_daily_or_rank)
		UI.art(dbtn, "apricot", 0, 0, bw, bh)
		part(dbtn, IC_CAL, bw * 0.5 - 38 * s, 0, 76 * s, 76 * s)
		UI.label(dbtn, "오늘의 판", 4 * s, bh * 0.46, bw - 8 * s, bh * 0.28, int(31 * s), Color("#5a2a12"))
		daily_l = UI.label(dbtn, "", 4 * s, bh * 0.72, bw - 8 * s, bh * 0.2, int(21 * s), Color("#7a3d1c"))
		daily_dot = _dot(dbtn, bw - 20 * s, -6 * s, s)
	# 젤리: 작은 [젤리 + 초록 받기] 버튼 + 그 아래 글자 줄 「모으는 중 · 시간당 N」 (스위치 farm_simple, 끄면 큰 말풍선)
	var atop: float
	var bhh := 76.0 * s
	if Save.feat("farm_simple", true):
		var fy := tr_top + 58 * s
		if home.top_compact():      # 위 줄이 짧아져서 미션 줄 바로 아래로
			fy = off.y + st.position.y + 232.0 * st.scale.y
		var fbw := 168.0 * s
		var fbh := 58.0 * s
		bubble = UI.hit(self, "젤리 받기", col_x + (col_w - fbw) * 0.5, fy, fbw, fbh, home._collect)
		UI.art(bubble, "mint", 0, 0, fbw, fbh)
		# 젤리 그림: 위 줄 젤리 칩과 같은 깨끗한 그림 (예전 오린 그림은 위에 남색 그림자가 깔려 보였어요)
		var jic := TextureRect.new()
		jic.texture = main._jelly_icon()
		jic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		jic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		UI.place(bubble, jic, 8 * s, fbh * 0.5 - 24 * s, 54 * s, 48 * s)
		farm_amt = UI.label(bubble, "받기", 64 * s, 0, fbw - 72 * s, fbh, int(23 * s), UI.DARK)
		bubble.pivot_offset = Vector2(fbw, fbh) * 0.5
		farm_line = _text_pill(s)
		farm_line.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
				home._collect())
		bubble_l = farm_line.get_meta("label")
		farm_y = fy + fbh + 16 * s      # 버튼과 글자 줄 사이를 조금 띄워요
		farm_line.resized.connect(func(): farm_line.position = Vector2(col_x + (col_w - farm_line.size.x) * 0.5, farm_y))
		main.hud_blocks.append(farm_line)
		atop = farm_y + 48 * s
		bhh = fbh + 50 * s
	else:
		atop = tr_top + 58 * s
	# 섬 영역
	area = Rect2(col_x, atop, col_w, maxf(120.0, by - 6 * s - atop))
	if home.nav:
		home.nav.reparent(self, false)
		home.nav.scale = Vector2.ONE
		home.nav.position = area.position
		home.nav.size = area.size
		home.nav._layout_to(area.size)
	if not Save.feat("farm_simple", true):
		# 섬 위 「젤리 받기」 말풍선
		var bw2 := minf((col_w - gap * 2) * 0.7, 420.0 * s)
		bubble = UI.hit(self, "젤리 받기", area.get_center().x - bw2 * 0.5, area.position.y + 10 * s, bw2, bhh, home._collect)
		UI.art(bubble, "mint", 0, 0, bw2, bhh)
		part(bubble, IC_JELLY, -6 * s, bhh * 0.5 - 56 * s, 112 * s, 112 * s)
		bubble_l = UI.label(bubble, "", 86 * s, 0, bw2 - 96 * s, bhh, int(24 * s), UI.DARK)
		bubble.pivot_offset = Vector2(bw2, bhh) * 0.5
	if bubble:
		bubble.set_meta("coach", "farm")      # 처음 안내 화살표 (first_coach.gd)
		if farm_line:
			bubble.set_meta("coach_under", farm_line)      # 화살표·글 알약이 아래 「모으는 중 · 시간당 N」 글을 가리지 않게 그 아래에서 가리켜요 (coach_side 끈 때)
	grow_chip = null
	if GrowChip.on():
		grow_chip = GrowChip.attach(self, main, area, s)
		main.hud_blocks.append(grow_chip)
	for n in [tracker, en, sg, dbtn, bubble].filter(func(x): return x != null):
		main.hud_blocks.append(n)
	if main.toast_label:
		main.toast_label.offset_top = (atop if Save.feat("farm_simple", true) else area.position.y + bhh) + 22 * s - off.y
	_built = true
	refresh()
	main._update_camera()


## 반투명 글자 줄 (미션 줄과 같은 모양)
func _text_pill(s: float) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.02, 0.12, 0.42)
	sb.set_corner_radius_all(int(20 * s))
	sb.content_margin_left = 16 * s
	sb.content_margin_right = 16 * s
	sb.content_margin_top = 6 * s
	sb.content_margin_bottom = 6 * s
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_STOP
	var l := Label.new()
	l.add_theme_font_override("font", UI.symbol_font if UI.symbol_font else UI.FONT)
	l.add_theme_font_size_override("font_size", int(26 * s))
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(l)
	pc.set_meta("label", l)
	add_child(pc)
	return pc


## 미션 글이 폭을 넘으면 조금만 줄이고(읽을 수 있는 크기까지), 그래도 길면 띄어쓰기에서 나눠 여러 줄로
## (엔진 줄바꿈은 한글을 글자 중간에서 잘라서 직접 나눠요)
var tr_raw := ""
func _set_tracker_text(t: String) -> void:
	tr_raw = t
	tr_label.text = t
	if tr_max_w <= 0:
		return
	var f: Font = tr_label.get_theme_font("font")
	var sz := int(25 * _s)
	var room := tr_max_w - (30 + 8 + 26) * _s
	while sz > int(20 * _s) and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > room:
		sz -= 1
	tr_label.add_theme_font_size_override("font_size", sz)
	tr_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	tr_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x <= room:
		return
	var lines: Array = []
	var cur := ""
	for w in t.replace("  ", " ").split(" ", false):
		var tryl: String = w if cur == "" else cur + " " + w
		if cur != "" and f.get_string_size(tryl, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > room:
			lines.append(cur)
			cur = w
		else:
			cur = tryl
	if cur != "":
		lines.append(cur)
	tr_label.text = "\n".join(lines)


## 줄 긋기: 글 줄마다 한 줄씩 (p = 0~1 그어진 정도)
class Strike extends Control:
	var lab: Label
	var p := 0.0:
		set(v):
			p = v
			queue_redraw()
	func _draw() -> void:
		if lab == null or p <= 0.0:
			return
		var n := maxi(1, lab.get_line_count())
		var lh := lab.size.y / n
		for i in n:
			var y := lh * (i + 0.52)
			draw_line(Vector2(0, y), Vector2(lab.size.x * p, y), Color(1, 1, 1, 0.95), maxf(2.0, lh * 0.09), true)


func _place_tracker() -> void:
	_place_tracker2()
	_dm_dot_refresh()


func _place_tracker2() -> void:
	if is_instance_valid(tracker):
		if tr_max_w > 0:
			tracker.position = Vector2(tr_right - tracker.size.x, tr_mid_y - tracker.size.y * 0.5)
		elif tr_center:
			tracker.scale = Vector2.ONE
			var tx := _col.x + (_col.y - tracker.size.x) * 0.5
			# 글이 길면 오른쪽 광고 아이콘(ad_icons)이 「0/1」을 가리던 것 → 아이콘 앞에서 끝나게 왼쪽으로, 그래도 넓으면 줄여요 [2026-12-16 03시]
			if home.ads and is_instance_valid(home.ads.reward):
				var lim: float = home.ads.reward.get_global_rect().position.x - global_position.x - 10.0 * _s
				var lo: float = _col.x + 22.0 * _s      # 왼쪽 빨간 점 자리
				var k := clampf((lim - lo) / maxf(1.0, tracker.size.x), 0.6, 1.0)
				tracker.scale = Vector2(k, k)
				tx = maxf(lo, minf(tx, lim - tracker.size.x * k))
			tracker.position = Vector2(tx, tr_top)
		else:
			tracker.position = Vector2(tr_right - tracker.size.x, tr_top)


func _quest_text() -> String:
	var q: Dictionary = Save.quest_cur()
	if not q.is_empty():
		return "%s  %d/%d" % [str(q["t"]), mini(Save.quest_val(q), int(q["need"])), int(q["need"])]
	var nt := -1
	for t in range(Save.DEX_FROM, Save.DEX_TO + 1):
		if not Save.dex_has(t):
			nt = t
			break
	return ("다음 친구: %s %d/%d" % [GameCore.num_text(nt), int(Save.dex().get(str(nt), {}).get("n", 0)), Save.mol_need(nt, 0)] if Save.Grow.on() else "다음 목표: %s 만들기" % GameCore.num_text(nt)) if nt > 0 else "모든 숫자 몰랑이를 만났어요!"


func _refresh3() -> void:
	if is_instance_valid(revive_card):
		revive_card.refresh()
	if not is_instance_valid(tr_label):
		return
	if not _anim:
		var t := _quest_text()
		if tr_raw != t:
			_set_tracker_text(t)
			tracker.reset_size()
			_place_tracker.call_deferred()
		(tr_check as Check).on = Save.quest_ready()
		tr_check.visible = not Save.quest_cur().is_empty()
		tr_check.queue_redraw()
	if is_instance_valid(home.dot):
		home.dot.visible = quest_btn_dot(main.page_tab)
		_dm_dot_refresh()
	if is_instance_valid(daily_l):
		UI.set_label(daily_l, "오늘 완료" if Save.league.played_today() else str(Save.league.rule()["n"]), daily_l.get_theme_font_size("font_size"))
	daily_dot.visible = not Save.league.played_today()
	if is_instance_valid(stage_l):
		UI.set_label(stage_l, "스테이지 %d" % mini(int(Save.d.get("prog", 0)) + 1, Save.data["stages"].size()), stage_l.get_theme_font_size("font_size"))
	var best := int(Save.d.get("best", 0))
	if is_instance_valid(best_l):
		UI.set_label(best_l, ("최고 " + GameCore.score_text(best)) if best > 0 else "끝없이 던져요", best_l.get_theme_font_size("font_size"))
	var rate := Save.farm_rate()
	if is_instance_valid(farm_line):      # 글자 줄 + 작은 받기 버튼
		var p := Save.farm_pending()
		var t := _nobody() if rate <= 0 else ("모으는 중 · " + Save.farm_rate_label(main._cur_text(rate)))
		if bubble_l.text != t:
			bubble_l.text = t
			farm_line.reset_size()
		bubble.visible = rate > 0
		UI.set_label(farm_amt, ("+%s" % main._cur_text(p)) if p > 0 else "받기", int(23 * _s))
		bubble.modulate.a = 1.0 if p > 0 else 0.6
		return
	if rate <= 0:
		UI.set_label(bubble_l, _nobody(), bubble_l.get_theme_font_size("font_size"))
	else:
		var p := Save.farm_pending()
		UI.set_label(bubble_l, ("젤리 %s 받기!" % main._cur_text(p)) if p > 0 else ("모으는 중 · " + Save.farm_rate_label(main._cur_text(rate))), bubble_l.get_theme_font_size("font_size"))


## 미션을 해냈으면: 체크 → 줄 긋기 → 사라짐 → 보석 받기 → 다음 미션 나타남 (홈이 보이고 창이 없을 때만)
func _maybe_complete() -> void:
	if _anim or not is_instance_valid(tracker) or not tracker.visible or not Save.quest_ready():
		return
	if str(Save.d.get("onb", "")) != "done" or main.menus.sheet != null or main.menus.page_tab != "":
		return
	_anim = true
	var pending_quest:=Save.quest_idx()
	(tr_check as Check).on = true
	tr_check.queue_redraw()
	tr_strike.p = 0.0
	var tw := create_tween()
	tw.tween_interval(0.25)
	tw.tween_property(tr_strike, "p", 1.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.35)
	tw.tween_property(tracker, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func():
		var got:Dictionary={}
		if main.menus.sheet==null and main.menus.page_tab=="" and Save.quest_idx()==pending_quest:
			got=Save.quest_claim()
		if not got.is_empty():
			main.sfx_tone("ui_reward", 660, 1320, 0.12, 0.12)
			main.toast("퀘스트 완료! %s +%d" % [Save.rw_name(), int(got.get("got", 0))])
		tr_strike.p = 0.0
		_set_tracker_text(_quest_text())
		(tr_check as Check).on = Save.quest_ready()
		tr_check.visible = not Save.quest_cur().is_empty()
		tr_check.queue_redraw()
		tracker.reset_size()
		_place_tracker()
		tracker.position.y += 14 * _s)
	tw.tween_interval(0.05)
	tw.set_parallel(true)
	tw.tween_property(tracker, "modulate:a", 1.0, 0.3)
	tw.tween_property(tracker, "position:y", (tr_mid_y - tracker.size.y * 0.5) if tr_max_w > 0 else tr_top, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.set_parallel(false)
	tw.tween_callback(func(): _anim = false)



## 「게임 플레이」 팝업: 무한 모드 · 스테이지 · 오늘의 판 중 하나 고르기 [사용자 요청 2026-12-09]
func open_play_pick() -> void:
	var menus = main.menus
	var as_page: bool = main.dock_toggle()      # [사용자 요청 2026-12-16] 다른 탭처럼 페이지로 — X 없음, 아래 탭이 보이고 「플레이」를 한 번 더 누르면 홈
	var panel := Control.new()
	panel.size = Vector2(887,1246)
	const BigStart := preload("res://scripts/ui/big_start.gd")
	var big_row: bool = as_page and Save.big_start_on() and Save.big_start_tier() > 0
	var big_h := 148.0      # 틀 아래 「최고 몰랑이와 시작」 줄 높이
	if as_page:
		var v: VBoxContainer = menus._page("play")
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(holder)
		holder.add_child(panel)
		var fit_page := func():
			if not is_instance_valid(holder) or not holder.is_inside_tree(): return
			var rect: Rect2 = main.page_rect()
			var zoom := maxf(0.01, v.scale.x)
			var room := (rect.size.y - 4.0) / zoom
			var full := 1246.0 + (big_h if big_row else 0.0)
			var factor := maxf(0.01, minf(holder.size.x / 887.0, room / full))
			panel.scale = Vector2.ONE * factor
			panel.position = Vector2((holder.size.x - 887.0 * factor) / 2, maxf(0.0, (room - full * factor) * 0.35))
			holder.custom_minimum_size.y = panel.position.y + full * factor
		holder.resized.connect(fit_page)
		menus.sheet.resized.connect(fit_page, CONNECT_DEFERRED)
		fit_page.call_deferred()
	else:
		menus.close_sheet()
		Snd.sfx("ui_open")
		var dim := ColorRect.new()
		dim.color = Color("#100a32ad")
		menus.ui.add_child(dim)
		dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		dim.offset_left = -2000
		dim.offset_right = 2000
		menus.sheet = dim
		main.hud_blocks.append(dim)
		dim.add_child(panel)
		var fit := func():
			var factor := minf((menus.ui.size.x-16)/887.0,(dim.size.y-36)/1246.0)
			panel.scale = Vector2.ONE * maxf(0.01,factor)
			panel.position = (dim.size-panel.size*panel.scale)/2
		dim.resized.connect(fit)
		fit.call()
	_picker_art(panel,"frame_nox" if as_page else "frame",panel.size)
	if big_row: BigStart.row(main, panel, 1262.0)
	var best := GameCore.score_text(int(Save.d.get("best",0)))
	var stage := mini(int(Save.d.get("prog",0))+1,Save.data["stages"].size())
	var daily := "오늘 완료 · 내일 또" if Save.league.played_today() else "오늘 규칙 · "+str(Save.league.rule()["n"])      # [사용자 요청 2026-12-09] 「랭킹 보기」 뺌
	var endless := UI.hit(panel,"무한 모드",31,168,825,359,func(): menus.close_sheet(); main._go_game("endless"))
	_picker_art(endless,"endless",endless.size)
	endless.set_meta("coach","endless")      # 처음 안내 화살표 (first_coach.gd)
	UI.label(endless,best,513,211,225,78,48,Color("#ffe48c"))
	var stage_label := "스테이지 %d"%stage
	var choice := UI.hit(panel,stage_label,31,545,825,308,func(): menus.close_sheet(); home._stage())
	_picker_art(choice,"stage",choice.size)
	choice.set_meta("coach","stage")
	# [사용자 요청 2026-12-10] 스테이지·오늘의 판: 제목 + 작은 줄을 카드 가운데 높이에 같은 줄 간격으로 (그림 속 글자·네모는 지우고 화살표도 가운데로)
	UI.label(choice,stage_label,430,75,340,80,62,Color("#093c30"))
	UI.label(choice,"목표를 깨는 퍼즐",430,160,340,50,38,Color("#0b4a36"))
	var today := UI.hit(panel,"오늘의 판 · "+daily,31,872,825,312,func(): menus.close_sheet(); main.open_daily_or_rank())
	_picker_art(today,"daily",today.size)
	if not Save.league.played_today():
		today.set_meta("coach","daily")
		menus.Mark.dot(today, 40.0, -6.0, 2.0)      # 아래 탭 「플레이」 빨간 점이 가리키는 것
	UI.label(today,"오늘의 판",430,78,340,80,62,Color("#6b2414"))
	UI.label(today,daily,430,163,340,50,38,Color("#653410"))
	if not as_page:
		var close := UI.hit(panel,"닫기",761,8,98,98,menus.close_sheet)
		_picker_art(close,"close",close.size)

func _picker_art(parent:Control,key:String,extent:Vector2) -> void:
	var image := TextureRect.new()
	parent.add_child(image)
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.texture=load("res://assets/ui/mode_picker/%s.png"%key)
	image.size=extent
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE
