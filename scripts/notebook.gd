class_name Notebook
extends CanvasLayer
## 관찰 수첩: 가방 · 마을 · 달력 · 도감 탭 (기획: docs/기획_인벤토리_마을맵_랜드맵_v0.1.md)
## - 열려 있는 동안 게임 시간이 멈춰요 (get_tree().paused).
## - PC: Tab / I 열고 닫기, Q / E 탭 이동, Esc 닫기
## - 게임패드: View(Back) 열고 닫기, LB / RB 탭 이동, B 닫기
## - 섬(랜드 맵) 탭은 지역이 2곳 이상 생기면 추가 예정.

const TABS := ["할 일", "가방", "마을", "달력", "도감", "사람"]
const PAPER := Color(0.97, 0.94, 0.86)
const INK := Color(0.27, 0.24, 0.2)
const INK_SOFT := Color(0.45, 0.41, 0.35)
const GREEN_INK := Color(0.36, 0.5, 0.42)

var _state: GameState
var _clock: GameClock
var _level: Level
var _player: Node3D
var _hud: Hud
var _tab := 0
var _tab_buttons: Array[Button] = []
var _content: Control
const BAG_FILTERS := [["all", "전체"], ["seed", "종자"], ["soil", "흙"], ["flower", "꽃"], ["item", "재료"]]
var _bag_filter := "all"
var _trigger_down := {JOY_AXIS_TRIGGER_LEFT: false, JOY_AXIS_TRIGGER_RIGHT: false}   # 가방 종류 바꾸기용 LT·RT 가 눌려 있는지
var _bag_detail_key: StringName = &""
## 가방 목록 스크롤 위치 — 고를 때마다 탭을 다시 그려도 제자리에 두려고 기억해요 (2026-12-15)
var _bag_scroll := 0
var _cal_season := -1
var quests: QuestManager
var events: StoryEvents   # 달력의 '이야기가 있는 날' 표시
var friendship: Friendship   # '사람' 탭 (호감도·들은 이야기)
var orders: DeliveryOrders   # '할 일' 탭 받아 둔 주민 주문 [제안 2026-12-10]
var _ppl := 0         # '사람' 탭에서 고른 사람
var _ppl_story := 0   # 고른 들은 이야기 (다시 듣기)
var _hint: Label      # 탭 줄 옆 조작 안내 (마지막 입력 장치에 맞춰 바뀜)
var _hint_ver := -1
## 탭 안의 키 안내 글들 [Label, 글을 만드는 Callable] — 입력 장치가 바뀌면 글만 다시 써요
## (탭을 다시 그리면 스크롤·포커스가 처음으로 돌아가서 글만 바꿔요, 2026-12-15)
var _key_labels: Array = []


func setup(state: GameState, clock: GameClock, level: Level, player: Node3D, hud: Hud) -> void:
	_state = state
	_clock = clock
	_level = level
	_player = player
	_hud = hud
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.08, 0.1, 0.1, 0.45)
	add_child(dim)

	# 폰 세로 화면(좁음)에서는 탭 줄이 화면 밖으로 넘치지 않게 여백·탭 크기를 줄여요
	var narrow := _narrow()
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10 if narrow else 28)
	add_child(margin)

	var book := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = PAPER
	st.set_corner_radius_all(18)
	st.border_color = Color(0.72, 0.62, 0.48)
	st.set_border_width_all(3)
	st.content_margin_left = 10 if narrow else 18
	st.content_margin_right = 10 if narrow else 18
	st.content_margin_top = 12
	st.content_margin_bottom = 14
	st.shadow_color = Color(0, 0, 0, 0.25)
	st.shadow_size = 10
	book.add_theme_stylebox_override("panel", st)
	margin.add_child(book)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	book.add_child(col)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4 if narrow else 6)
	col.add_child(tabs)
	for i in TABS.size():
		var b := Button.new()
		b.text = TABS[i]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 34) if narrow else Vector2(76, 34)
		b.add_theme_font_size_override("font_size", 14 if narrow else 16)
		var idx := i
		b.pressed.connect(func(): _show_tab(idx))
		tabs.add_child(b)
		_tab_buttons.append(b)
	var hint := Label.new()
	_hint = hint
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", INK_SOFT)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# 좁은 창(5:4·4:3 + 'UI 크게')에서 안내 글이 길면 '닫기' 를 화면 밖으로 밀어내서 → 넘치는 부분은 … 로 줄여요 (2026-12-15)
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hint.clip_text = true
	tabs.add_child(hint)
	var close := Button.new()
	close.text = "닫기"
	close.focus_mode = Control.FOCUS_NONE
	close.add_theme_font_size_override("font_size", 15)
	close.pressed.connect(close_book)
	_style_button(close, Color(0.85, 0.78, 0.66), false)
	tabs.add_child(close)

	var sep := HSeparator.new()
	col.add_child(sep)

	_content = Control.new()
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.clip_contents = true
	col.add_child(_content)


func is_open() -> bool:
	return visible


func toggle(tab := -1) -> void:
	if visible:
		close_book()
	else:
		open_book(tab)


func _pause(on: bool) -> void:
	var main := get_tree().get_first_node_in_group("main")
	if main:
		main.call("set_pause", "notebook", on)
	else:
		get_tree().paused = on


signal opened(tab: int)


func open_book(tab := -1) -> void:
	visible = true
	_pause(true)
	_cal_season = -1
	# 달리던(RT) 채로 열어도 가방 종류가 저절로 넘어가지 않게
	_trigger_down = {JOY_AXIS_TRIGGER_LEFT: false, JOY_AXIS_TRIGGER_RIGHT: Input.is_action_pressed("sprint")}
	_show_tab(_tab if tab < 0 else tab)
	opened.emit(_tab)


func close_book() -> void:
	visible = false
	_pause(false)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("notebook") or event.is_action_pressed("ui_cancel"):
		close_book()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).physical_keycode
		if k == KEY_Q:
			_show_tab((_tab + TABS.size() - 1) % TABS.size())
			get_viewport().set_input_as_handled()
		elif k == KEY_E:
			_show_tab((_tab + 1) % TABS.size())
			get_viewport().set_input_as_handled()
	if _tab == 1 and _bag_input(event):
		get_viewport().set_input_as_handled()
		return
	if _tab == 5 and _people_input(event):
		get_viewport().set_input_as_handled()
		return
	if _tab != 1 and _other_tab_input(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.pressed:
		var jb := (event as InputEventJoypadButton).button_index
		if jb == JOY_BUTTON_LEFT_SHOULDER:
			_show_tab((_tab + TABS.size() - 1) % TABS.size())
		elif jb == JOY_BUTTON_RIGHT_SHOULDER:
			_show_tab((_tab + 1) % TABS.size())
		elif jb == JOY_BUTTON_B:
			close_book()


## 가방 탭 키보드·게임패드 조작: 방향키/십자키 고르기 · Enter/A 손에 들기 · Z·C / X·Y 핫바 앞·뒤로 ·
## 숫자 1~5 / LT·RT 종류(전체·종자·흙·꽃·재료) 바꾸기. 처리했으면 true
func _bag_input(event: InputEvent) -> bool:
	var step := 0
	var act := ""
	if event is InputEventJoypadMotion:
		var ax := (event as InputEventJoypadMotion).axis
		if not _trigger_down.has(ax):
			return false
		# 방아쇠는 누른 깊이가 이어서 들어와요 → 깊이 누르는 순간에 한 번만
		var down: bool = (event as InputEventJoypadMotion).axis_value > (0.3 if _trigger_down[ax] else 0.5)
		if down and not _trigger_down[ax]:
			_step_bag_filter(1 if ax == JOY_AXIS_TRIGGER_RIGHT else -1)
		_trigger_down[ax] = down
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		var fi := (event as InputEventKey).physical_keycode - KEY_1
		if fi >= 0 and fi < BAG_FILTERS.size():
			_set_bag_filter(fi)
			return true
	if event is InputEventKey and event.pressed:
		match (event as InputEventKey).physical_keycode:
			KEY_LEFT, KEY_A:
				step = -1
			KEY_RIGHT, KEY_D:
				step = 1
			KEY_UP, KEY_W:
				step = -_bag_columns()
			KEY_DOWN, KEY_S:
				step = _bag_columns()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_F:
				act = "hold"
			KEY_Z:
				act = "earlier"
			KEY_C:
				act = "later"
	elif event is InputEventJoypadButton and event.pressed:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_DPAD_LEFT:
				step = -1
			JOY_BUTTON_DPAD_RIGHT:
				step = 1
			JOY_BUTTON_DPAD_UP:
				step = -_bag_columns()
			JOY_BUTTON_DPAD_DOWN:
				step = _bag_columns()
			JOY_BUTTON_A:
				act = "hold"
			JOY_BUTTON_X:
				act = "earlier"
			JOY_BUTTON_Y:
				act = "later"
	if step != 0:
		var items := _bag_items()
		if not items.is_empty():
			var i := items.find(_bag_detail_key)
			_bag_detail_key = items[clampi(i + step, 0, items.size() - 1)] if i >= 0 else items[0]
			_show_tab(1)
		return true
	match act:
		"hold":
			if _bag_detail_key != &"" and not String(_bag_detail_key).begins_with("flower:"):
				_state.select(_bag_detail_key)
				_show_tab(1)
			return true
		"earlier", "later":
			_move_detail(-1 if act == "earlier" else 1)
			return true
	return false


func _set_bag_filter(i: int) -> void:
	_bag_filter = BAG_FILTERS[i][0]
	_show_tab(1)


func _step_bag_filter(dir: int) -> void:
	var cur := 0
	for i in BAG_FILTERS.size():
		if BAG_FILTERS[i][0] == _bag_filter:
			cur = i
	_set_bag_filter((cur + dir + BAG_FILTERS.size()) % BAG_FILTERS.size())


## 할 일·마을·달력·도감 탭: 위/아래(방향키·십자키·W/S)로 스크롤, 달력은 좌/우로 계절 넘기기. 처리했으면 true
func _other_tab_input(event: InputEvent) -> bool:
	var dir := Vector2i.ZERO
	if event is InputEventKey and event.pressed:
		match (event as InputEventKey).physical_keycode:
			KEY_UP, KEY_W:
				dir = Vector2i(0, -1)
			KEY_DOWN, KEY_S:
				dir = Vector2i(0, 1)
			KEY_LEFT, KEY_A:
				dir = Vector2i(-1, 0)
			KEY_RIGHT, KEY_D:
				dir = Vector2i(1, 0)
	elif event is InputEventJoypadButton and event.pressed:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_DPAD_UP:
				dir = Vector2i(0, -1)
			JOY_BUTTON_DPAD_DOWN:
				dir = Vector2i(0, 1)
			JOY_BUTTON_DPAD_LEFT:
				dir = Vector2i(-1, 0)
			JOY_BUTTON_DPAD_RIGHT:
				dir = Vector2i(1, 0)
	if dir == Vector2i.ZERO:
		return false
	if _tab == 3 and dir.x != 0:
		var n := _clock.rules.season_names.size()
		var cur := _clock.season() if _cal_season < 0 else _cal_season
		_cal_season = (cur + dir.x + n) % n
		_show_tab(3)
		return true
	if dir.y != 0:
		var sc := _find_scroll(_content)
		if sc:
			sc.scroll_vertical += dir.y * 80
		return true
	return false


func _find_scroll(n: Node) -> ScrollContainer:
	for c in n.get_children():
		if c.is_queued_for_deletion():
			continue
		if c is ScrollContainer:
			return c
		var found := _find_scroll(c)
		if found:
			return found
	return null


func _restore_bag_scroll(sc: ScrollContainer, tile: Control) -> void:
	await get_tree().process_frame   # 칸 배치가 끝난 뒤에야 스크롤 길이를 알아요
	if not is_instance_valid(sc) or sc.is_queued_for_deletion():
		return
	sc.scroll_vertical = _bag_scroll
	if is_instance_valid(tile):
		sc.ensure_control_visible(tile)
	_bag_scroll = sc.scroll_vertical


## 가방 한 줄의 칸 수 — 왼쪽 목록 너비에 들어가는 만큼. 예전엔 가로 화면이면 늘 다섯 칸이라, 4:3 창에 'UI 크게' 면
## 다섯째 칸이 잘리고 그 칸을 고르면 목록이 옆으로 밀려 첫째 칸이 잘렸어요 (2026-12-20)
func _bag_columns() -> int:
	if _narrow():
		return 4
	# 화면 너비 - 수첩 바깥·안쪽 여백(28·18 씩)을 자세히 칸과 1.4 : 1 로 나누고(틈 16), 스크롤 막대 자리를 빼요
	var list_w := (get_viewport().get_visible_rect().size.x - 92.0 - 16.0) * 1.4 / 2.4 - 10.0
	return clampi(int((list_w + 6.0) / 90.0), 3, 5)   # 칸 84 + 틈 6


## 고른 아이템을 핫바에서 앞(-1)·뒤(+1)로
func _move_detail(dir: int) -> void:
	if _bag_detail_key == &"" or String(_bag_detail_key).begins_with("flower:"):
		return
	if _state.move_in_hotbar(_bag_detail_key, dir):
		Sfx.play("click")
		if _hud:
			_hud.refresh_inventory()
	_show_tab(1)


func _show_tab(i: int) -> void:
	if _tab == 1 and visible:
		var old_sc := _find_scroll(_content)
		if old_sc:
			_bag_scroll = old_sc.scroll_vertical
	elif i == 1:
		_bag_scroll = 0   # 다른 탭에서 가방으로 오면 맨 위부터 (고른 것은 아래에서 보이게 맞춰요)
	_tab = i
	_key_labels.clear()
	_refresh_hint()
	for j in _tab_buttons.size():
		_style_button(_tab_buttons[j], Color(0.42, 0.55, 0.47) if j == i else Color(0.88, 0.82, 0.7), j == i)
	for c in _content.get_children():
		c.queue_free()
	match i:
		0:
			_build_quests()
		1:
			_build_bag()
		2:
			_build_village()
		3:
			_build_calendar()
		4:
			_build_dex()
		5:
			_build_people()


## 탭 줄 옆 조작 안내 — 키보드와 게임패드 안내를 섞지 않고 마지막에 쓴 장치 것만 (폰 터치는 비움)
## (예전엔 늘 'Q / E · LB / RB 탭 · ↑↓ 스크롤' 로 두 장치가 섞여 보였어요)
func _refresh_hint() -> void:
	_hint_ver = InputHints.version
	if _hint == null:
		return
	if InputHints.is_touch() and not InputHints.pad:
		_hint.text = ""
		return
	var parts: Array[String] = []
	if InputHints.pad:
		parts.append("LB / RB 탭")
		if _tab == 3:
			parts.append("십자키 ← → 계절 · ↑↓ 스크롤")
		elif _tab != 1 and _tab != 5:
			parts.append("십자키 ↑↓ 스크롤")
		parts.append("B 닫기")
	else:
		parts.append("Q / E 탭")
		if _tab == 3:
			parts.append("← → 계절")
		if _tab != 1 and _tab != 5:
			parts.append("↑↓ 스크롤")
		parts.append("%s 닫기" % InputHints.key("notebook"))
	_hint.text = "  " + " · ".join(parts)


func _process(_delta: float) -> void:
	# 수첩을 연 채로 키보드 ↔ 게임패드를 바꾸면 안내도 바로 바꿔요
	if visible and _hint_ver != InputHints.version:
		_refresh_hint()
		for kl in _key_labels:
			if is_instance_valid(kl[0]):
				(kl[0] as Label).text = String((kl[1] as Callable).call())


func _style_button(b: Button, c: Color, active: bool) -> void:
	for s in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = c if s != "hover" else c.lightened(0.08)
		sb.set_corner_radius_all(10)
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		b.add_theme_stylebox_override(s, sb)
	# 못 누르는 버튼(손에 들고 있어요 · 맨 앞의 '< 앞으로')도 읽히게 — 예전엔 회색 바탕에 회색 글자라 안 보였어요 (2026-12-20)
	var off := StyleBoxFlat.new()
	off.bg_color = Color(0.85, 0.82, 0.76, 0.7)
	off.set_corner_radius_all(10)
	off.content_margin_left = 12
	off.content_margin_right = 12
	off.content_margin_top = 4
	off.content_margin_bottom = 4
	b.add_theme_stylebox_override("disabled", off)
	b.add_theme_color_override("font_disabled_color", INK_SOFT)
	var fc := Color(1, 1, 1) if active else INK
	b.add_theme_color_override("font_color", fc)
	b.add_theme_color_override("font_hover_color", fc)
	b.add_theme_color_override("font_pressed_color", fc)


func _label(text: String, size := 15, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _fill(c: Control) -> void:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_content.add_child(c)


# ======================= 할 일 (퀘스트) =======================

func _build_quests() -> void:
	var scroll := ScrollContainer.new()
	_fill(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 10)
	scroll.add_child(col)
	if quests == null:
		return
	# 기한이 있는 주민 주문을 맨 위에 [제안 2026-12-10]
	var has_orders := _build_orders(col)
	var act := quests.active()
	if act.is_empty():
		# 받아 둔 주문이 있으면 '할 일이 없어요' 는 거짓말이라 이야기 쪽만 알려요 (2026-12-13 고침:
		# 예전엔 주문 바로 아래에 '지금은 할 일이 없어요' 가 같이 떴음)
		if not has_orders:
			col.add_child(_label("지금은 할 일이 없어요", 18))
		col.add_child(_label("다음 이야기는 준비 중이에요.", 14, INK_SOFT))
	var touch := InputHints.is_touch()
	for q in act:
		var kind := "튜토리얼" if q.get("kind", "") == "tutorial" else "이야기"
		col.add_child(_label(kind, 13, GREEN_INK))
		col.add_child(_label(String(q.get("title", "")), 22))
		var hint_shown := false
		for st in q.get("steps", []):
			var ok := quests.step_done(st)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			var mark := ColorRect.new()
			mark.custom_minimum_size = Vector2(16, 16)
			mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			mark.color = GREEN_INK if ok else Color(0.95, 0.7, 0.3)
			row.add_child(mark)
			var v := VBoxContainer.new()
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(v)
			var text := String(st.get("text", ""))
			if not ok and int(st.get("count", 1)) > 1:
				text += "  (%d/%d)" % [quests.step_progress(st), int(st.get("count", 1))]
			v.add_child(_label(text, 16, INK_SOFT if ok else INK))
			if not ok and not hint_shown:
				hint_shown = true
				var raw_hint := String(st.get("hint_touch", st.get("hint", ""))) if touch else String(st.get("hint", ""))
				var hl := _label(InputHints.fill(raw_hint), 13, INK_SOFT)
				_key_labels.append([hl, func(): return InputHints.fill(raw_hint)])
				hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				v.add_child(hl)
			col.add_child(row)
		col.add_child(_label(" ", 6))
	if not quests.completed.is_empty():
		col.add_child(_label(" ", 6))
		col.add_child(_label("마친 일", 15, INK_SOFT))
		for id in quests.completed:
			var dq: Dictionary = quests.quests.get(id, {})
			col.add_child(_label("·  " + String(dq.get("title", id)), 14, INK_SOFT))


## 받아 둔 주민 주문 (누구에게 · 무엇을 · 며칠 남았는지) → 하나라도 적었으면 true
func _build_orders(col: VBoxContainer) -> bool:
	if orders == null or _clock == null:
		return false
	var open := orders.open_orders()
	if open.is_empty():
		return false
	col.add_child(_label("주문", 13, GREEN_INK))
	var today := StoryEvents.abs_day(_clock)
	# 기한이 가까운 주문부터 (2026-12-13 — 예전엔 사람 순이라 3일짜리가 14일짜리 아래에 있었음)
	open.sort_custom(func(a: DeliveryOrderData, b: DeliveryOrderData): return orders.days_left(a, today) < orders.days_left(b, today))
	for o: DeliveryOrderData in open:
		var who := _npc_name(String(o.npc_id))
		var left := orders.days_left(o, today)
		var when := "오늘까지" if left <= 0 else "%d일 남음" % (left + 1)
		var have := orders.have(o)
		col.add_child(_label("%s — %s" % [o.title, who], 18))
		var l := _label("%s에게 %s 건네기 (가진 것 %d) · %s · 답례 %s" % [who, orders.want_text(o), have, when, orders.reward_text(o)], 14, INK if have < o.count else GREEN_INK)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(l)
	col.add_child(_label(" ", 6))
	return true


func _npc_name(id: String) -> String:
	for n in get_tree().get_nodes_in_group("npc"):
		if String(n.npc_id) == id:
			return String(n.display_name)
	return id


# ======================= 가방 =======================

func _bag_items() -> Array:
	var out: Array = []
	if _bag_filter in ["all", "seed", "soil"]:
		for key in _state.owned_keys():
			var is_soil := String(key).begins_with(GameState.SOIL_PREFIX)
			# 종자 칸엔 종자만 — 예전엔 비료·잡초 막이 같은 쓰는 것도 섞여 나왔어요 (2026-12-17)
			if _bag_filter == "all" or (_bag_filter == "soil" and is_soil) or (_bag_filter == "seed" and _state.seed_defs.has(key)):
				out.append(key)
	if _bag_filter in ["all", "item"]:
		var iids: Array = _state.sorted_item_ids(_state.items.keys())
		for iid in iids:
			var kind := String(_state.item_def(String(iid)).get("kind", ""))
			if int(_state.items[iid]) <= 0:
				continue
			if kind != "usable":
				out.append(StringName("mat:" + String(iid)))
			elif _bag_filter == "item":
				# 쓰는 것은 '전체' 와 같은 키로 — 예전엔 재료 칸에서 고르면 '손에 들기' 가 없었어요 (2026-12-17)
				out.append(StringName(GameState.ITEM_PREFIX + String(iid)))
		# 조리대에서 만든 음식·음료 — 예전엔 가방 어디에도 안 보여서, 만든 꽃잎차가 몇 개인지 판매대·선물 창에서만 알 수 있었어요 (2026-12-19)
		for r in _state.recipes:
			if int(_state.products.get(String(r.get("id", "")), 0)) > 0:
				out.append(StringName("made:" + String(r["id"])))
	if _bag_filter in ["all", "flower"]:
		var ids: Array = _state.flowers.keys()
		ids.sort_custom(GameState.name_less)
		for id in ids:
			if int(_state.flowers[id]) > 0:
				out.append(StringName("flower:" + String(id)))
	return out


func _narrow() -> bool:
	var v := get_viewport().get_visible_rect().size
	return v.x < v.y


func _build_bag() -> void:
	var row: BoxContainer = VBoxContainer.new() if _narrow() else HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_fill(row)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.4
	left.add_theme_constant_override("separation", 8)
	row.add_child(left)

	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 4)
	left.add_child(filters)
	for f in BAG_FILTERS:
		var b := Button.new()
		b.text = f[1]
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 14)
		_style_button(b, Color(0.55, 0.5, 0.42) if _bag_filter == f[0] else Color(0.9, 0.86, 0.76), _bag_filter == f[0])
		var key: String = f[0]
		b.pressed.connect(func():
			_bag_filter = key
			_show_tab(1))
		filters.add_child(b)
	var water := _label("   물뿌리개 %d/%d" % [_state.water, _state.rules.watering_can_capacity], 14, INK_SOFT)
	filters.add_child(water)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = _bag_columns()
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(grid)

	var items := _bag_items()
	var chosen_tile: Control = null
	if items.is_empty():
		grid.add_child(_label("비어 있어요 — 탐험해서 종자와 흙을 찾아보세요", 14, INK_SOFT))
	if _bag_detail_key == &"" or not items.has(_bag_detail_key):
		_bag_detail_key = items[0] if not items.is_empty() else &""
	for key in items:
		var info := _info(key)
		var b := Button.new()
		b.custom_minimum_size = Vector2(84, 70)
		b.focus_mode = Control.FOCUS_NONE
		b.clip_text = true
		b.text = "%s\n×%d" % [info["short"], info["count"]]
		b.add_theme_font_size_override("font_size", 13)
		var tint: Color = info["tint"]
		var chosen: bool = key == _bag_detail_key
		for s in ["normal", "hover", "pressed"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(tint.r, tint.g, tint.b, 0.95 if chosen else 0.7)
			sb.set_corner_radius_all(6 if info["kind"] == "soil" else 18)
			if key == _state.selected:
				sb.border_color = Color(0.25, 0.4, 0.32)
				sb.set_border_width_all(3)
			elif chosen:
				sb.border_color = Color(1, 1, 1)
				sb.set_border_width_all(2)
			b.add_theme_stylebox_override(s, sb)
		var fc := Color(0.16, 0.18, 0.18) if tint.get_luminance() > 0.45 else Color(1, 1, 1)
		b.add_theme_color_override("font_color", fc)
		b.add_theme_color_override("font_hover_color", fc)
		b.add_theme_color_override("font_pressed_color", fc)
		var k: StringName = key
		b.pressed.connect(func():
			_bag_detail_key = k
			_show_tab(1))
		grid.add_child(b)
		if chosen:
			chosen_tile = b
	# 다시 그려도 스크롤을 제자리에 두고, 고른 칸이 화면 밖이면 보이게 (2026-12-15 고침:
	# 예전엔 고를 때마다 맨 위로 돌아가서 십자키·방향키로 아래 줄을 고르면 고른 칸이 안 보였고,
	# 마우스로 내려서 아래 칸을 누르면 목록이 맨 위로 튀었어요)
	_restore_bag_scroll.call_deferred(scroll, chosen_tile)

	# 오른쪽: 자세히
	var detail := PanelContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var dst := StyleBoxFlat.new()
	dst.bg_color = Color(1, 1, 1, 0.45)
	dst.set_corner_radius_all(12)
	dst.content_margin_left = 14
	dst.content_margin_right = 14
	dst.content_margin_top = 10
	dst.content_margin_bottom = 10
	detail.add_theme_stylebox_override("panel", dst)
	row.add_child(detail)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 6)
	detail.add_child(dv)
	if _bag_detail_key == &"":
		dv.add_child(_label("고른 것이 없어요", 15, INK_SOFT))
		return
	var info2 := _info(_bag_detail_key)
	dv.add_child(_label(info2["name"], 18))
	dv.add_child(_label(info2["kind_text"], 13, INK_SOFT))
	for line in info2["lines"]:
		var l := _label(line, 14)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dv.add_child(l)
	# 꽃·재료는 손에 못 들어요 — 예전엔 재료에도 눌러도 아무 일 없는 「손에 들기」와 '핫바 밖 (0번째)' 가 보였어요 (2026-12-17)
	if _state.owned_keys().has(_bag_detail_key):
		var hold := Button.new()
		hold.focus_mode = Control.FOCUS_NONE
		var holding: bool = _bag_detail_key == _state.selected
		hold.text = "손에 들고 있어요" if holding else "손에 들기"
		hold.disabled = holding
		hold.add_theme_font_size_override("font_size", 15)
		_style_button(hold, Color(0.42, 0.55, 0.47), true)
		var dk := _bag_detail_key
		hold.pressed.connect(func():
			_state.select(dk)
			_show_tab(1))
		dv.add_child(hold)
		# 핫바 칸 순서 바꾸기
		var keys := _state.owned_keys()
		var pos := keys.find(dk)
		var slot_text := "핫바 %d번 칸" % (pos + 1) if pos >= 0 and pos < Hud.SLOTS else "핫바 밖 (%d번째)" % (pos + 1)
		var mv := HBoxContainer.new()
		mv.add_theme_constant_override("separation", 6)
		dv.add_child(mv)
		var b_prev := Button.new()
		b_prev.text = "< 앞으로"
		var b_next := Button.new()
		b_next.text = "뒤로 >"
		for bb in [b_prev, b_next]:
			bb.focus_mode = Control.FOCUS_NONE
			bb.add_theme_font_size_override("font_size", 14)
			_style_button(bb, Color(0.9, 0.86, 0.76), false)
		b_prev.disabled = pos <= 0
		b_next.disabled = pos < 0 or pos >= keys.size() - 1
		b_prev.pressed.connect(func(): _move_detail(-1))
		b_next.pressed.connect(func(): _move_detail(1))
		mv.add_child(b_prev)
		var sl := _label(slot_text, 14, INK)
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mv.add_child(sl)
		mv.add_child(b_next)
	if not InputHints.is_touch():
		var bag_hint := func(): return "LT/RT 종류 · 십자키 고르기 · A 손에 들기 · X/Y 핫바 앞·뒤로" if InputHints.pad else "1~5 종류 · 방향키 고르기 · Enter 손에 들기 · Z/C 핫바 앞·뒤로"
		var hint := _label(bag_hint.call(), 12, INK_SOFT)
		_key_labels.append([hint, bag_hint])
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dv.add_child(hint)


func _elem_name(el: StringName) -> String:
	match el:
		&"water":
			return "물 (수분)"
		&"earth":
			return "대지 (뿌리·균사)"
		&"wind":
			return "바람 (부유)"
		&"fire":
			return "불 (열)"
		&"light":
			return "빛 (발광)"
	return "특성 없음"


## 재료 자세히: 설명 · 얻는 곳 · 만들 수 있는 것 · 파는 값 (2026-12-17 — 예전엔 설명과 값뿐)
func _item_lines(iid: String, def: Dictionary) -> Array:
	var out: Array = [String(def.get("desc", ""))]
	if def.has("from"):
		out.append("얻는 곳: " + String(def["from"]))
	var used := _used_in_text(["m:" + iid] + (["any"] if iid == FlowerPlot.PRIME_ITEM else []))
	if used != "":
		out.append(used)
	var price := int(def.get("price", 0))
	out.append("상점에 팔면 %d 코인" % price if price > 0 else "상점에서는 사지 않아요")
	return out


## 조리법 재료 이름(needs 의 키) 가운데 하나라도 쓰는 것들 ("" = 없음)
func _used_in_text(needs: Array) -> String:
	var names := PackedStringArray()
	for r in _state.recipes:
		if needs.any(func(n): return (r.get("needs", {}) as Dictionary).has(n)):
			names.append(String(r.get("name", "")).split(" (")[0])
	return "조리대에서 만드는 것: " + ", ".join(names) if not names.is_empty() else ""


func _info(key: StringName) -> Dictionary:
	var ks := String(key)
	if ks.begins_with("mat:") or ks.begins_with(GameState.ITEM_PREFIX):
		var iid := ks.trim_prefix("mat:").trim_prefix(GameState.ITEM_PREFIX)
		var def := _state.item_def(iid)
		var cc: Array = def.get("color", [0.7, 0.7, 0.7])
		var kt: String = {"material": "재료", "fish": "물고기", "ore": "광석", "relic": "옛 물건", "usable": "쓰는 것"}.get(String(def.get("kind", "")), "재료")
		var nm0 := _state.item_name(iid)
		return {"kind": "item", "kind_text": kt, "name": nm0, "short": nm0.split(" (")[0], "count": _state.item_count(iid),
			"tint": Color(cc[0], cc[1], cc[2]), "lines": _item_lines(iid, def)}
	if ks.begins_with("made:"):
		var mid := ks.trim_prefix("made:")
		var rc := _state.recipe(mid)
		return {"kind": "item", "kind_text": "만든 것", "name": String(rc.get("name", mid)), "short": String(rc.get("name", mid)),
			"count": int(_state.products.get(mid, 0)), "tint": Color(0.93, 0.8, 0.62),
			"lines": [String(rc.get("desc", "")), "집 안 판매대에서 팔면 %d 코인" % int(rc.get("price", 10)), "마을 의뢰·주문에 건네거나 선물할 수도 있어요."]}
	if String(key).begins_with(GameState.TOOL_PREFIX):
		var tid := String(key).trim_prefix(GameState.TOOL_PREFIX)
		var tn: String = GameState.TOOL_NAMES.get(tid, tid)
		var use: String = {"shovel": "초록 흙을 퍼서 가방에 담아요. 퍼 담은 흙은 원하는 곳에 깔 수 있어요.",
			"hoe": "집 앞 내 밭(울타리 안)의 땅을 갈아요. 갈아 둔 칸에 종자를 심어요.",
			"pickaxe": "회색 돌 언덕의 광석 바위와 큰 잔해를 깨요.",
			"rod": "물가를 보고 던져요. 찌 위에 「!」 가 뜨면 바로 당겨요."}.get(tid, "")
		return {"kind": "tool", "kind_text": "도구", "name": tn, "short": tn, "count": 1,
			"tint": Color(0.62, 0.55, 0.48), "lines": [use]}
	var k := String(key)
	if k.begins_with("flower:"):
		var id := StringName(k.trim_prefix("flower:"))
		var d := _state.get_def(id)
		var nm := d.display_name if d else String(id)
		return {"kind": "flower", "kind_text": "수확한 꽃", "name": nm + "의 꽃", "short": nm.split(" (")[0].replace("기본 꽃 ", "꽃 "),
			"count": int(_state.flowers.get(id, 0)), "tint": (d.tint if d else Color.WHITE).lightened(0.15),
			"lines": [_used_in_text([k.trim_prefix("flower:"), "any"]), "마을 의뢰·주문에 건네거나 선물할 수도 있어요."]}
	if k.begins_with(GameState.SOIL_PREFIX):
		var sid := StringName(k.trim_prefix(GameState.SOIL_PREFIX))
		var sd := _state.get_soil(sid)
		var nm2 := sd.display_name if sd else String(sid)
		var lines2: Array = []
		if sd:
			lines2.append(sd.description)
			lines2.append("생태 특성: " + _elem_name(sd.element))
			var dry := "보통"
			if sd.drain_multiplier < 0.8:
				dry = "잘 안 말라요"
			elif sd.drain_multiplier > 1.15:
				dry = "빨리 말라요"
			lines2.append("수분: " + dry)
			var likes: Array = []
			for id2 in _state.seed_defs:
				var s2: SeedData = _state.seed_defs[id2]
				if s2.preferred_soil == sd.element and sd.element != &"none" and _state.discovered.has(id2):
					likes.append(s2.display_name.split(" (")[0])
			if not likes.is_empty():
				lines2.append("이 흙을 좋아하는 꽃: " + ", ".join(likes))
			lines2.append("쓰는 법: 손에 들고 빈 밭에서 상호작용하면 흙을 바꿔 깔아요.")
		return {"kind": "soil", "kind_text": "흙", "name": nm2, "short": nm2.split(" (")[0], "count": _state.count_of(key),
			"tint": sd.tint if sd else Color.GRAY, "lines": lines2}
	var d2 := _state.get_def(key)
	var nm3 := d2.display_name if d2 else k
	var lines3: Array = []
	if d2:
		lines3.append(d2.description)
		var pref := "어느 흙이든 보통" if d2.preferred_soil == &"none" else _elem_name(d2.preferred_soil) + " 흙을 좋아해요"
		lines3.append("좋아하는 흙: " + pref)
		var total := d2.minutes_to_sprout + d2.minutes_to_bud + d2.minutes_to_bloom
		var days := total / 1440.0
		lines3.append("자라는 데: 물을 잘 주면 약 %s [미정]" % (("%d일" % int(round(days))) if days >= 1.0 else ("%.1f시간" % (total / 60.0))))
		if not d2.plant_seasons.is_empty():
			var now_ok := d2.can_plant_in(_clock.season())
			lines3.append("심는 계절: %s%s [미정]" % [FlowerPlot.season_names_text(d2.plant_seasons), "" if now_ok else " — 지금은 심을 수 없어요"])
		var names: Array = []
		for si in d2.best_seasons():
			names.append(_clock.season_name(si))
		var slow: Array = []
		var stop: Array = []
		for si in d2.season_multipliers.size():
			var sm := d2.season_multiplier(si)
			if sm <= 0.0:
				stop.append(_clock.season_name(si))
			elif sm < 0.9:
				slow.append(_clock.season_name(si))
		var parts: Array = []
		if not names.is_empty():
			parts.append("잘 자라는 철 " + "·".join(names))
		if not slow.is_empty():
			parts.append("%s엔 느려요" % "·".join(slow))
		if not stop.is_empty():
			parts.append("%s엔 안 자라요" % "·".join(stop))
		if not parts.is_empty():
			lines3.append("자람: %s [미정]" % " · ".join(parts))
		lines3.append("수확하면: 꽃 %d · 종자 %d" % [d2.flowers_on_harvest, d2.seeds_on_harvest])
		# 생명체가 태어날 수 있고 아직 안 만났을 때만 — 예전엔 희귀 꽃에도 떠서, 아무것도 안 태어나는 꽃을 기다리게 했어요 (2026-12-19)
		if _state.creature_born_from(d2.id, true) != null:
			lines3.append("특별한 종자 — 무언가 태어날지도 몰라요.")
	# 칸 이름에 '종자' 를 붙여요 — 예전엔 종자와 거둔 꽃이 둘 다 '꽃 A' 로 색까지 거의 같아서 구별이 안 됐어요 (2026-12-19)
	return {"kind": "seed", "kind_text": "종자", "name": nm3, "short": nm3.split(" (")[0].replace("기본 꽃 ", "꽃 ") + " 종자",
		"count": _state.count_of(key), "tint": d2.tint if d2 else Color.WHITE, "lines": lines3}


# ======================= 마을 =======================

func _build_village() -> void:
	var row: BoxContainer = VBoxContainer.new() if _narrow() else HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_fill(row)
	var map := VillageMap.new()
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map.size_flags_stretch_ratio = 2.2
	map.setup(_level, _player, _state)
	row.add_child(map)

	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 6)
	if _narrow():
		row.add_child(side)
	else:
		# 화면 높이가 낮으면('UI 크게' 1.2배 → 보이는 높이 600) 아래 범례가 잘려서 → 오른쪽 설명은 스크롤로 (↑↓·휠) (2026-12-15)
		var side_scroll := ScrollContainer.new()
		side_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		row.add_child(side_scroll)
		side_scroll.add_child(side)
	side.add_child(_label("첫 정착지", 18))
	var er := _state.eco_rules
	var gv := get_tree().get_first_node_in_group("verdance")
	var greens: int = int(gv.call("green_cells")) if gv else 0
	side.add_child(_label("생태계: %s (%d/%d단계)" % [_state.eco_stage_name(), _state.eco_stage + 1, er.stages.size()], 14, GREEN_INK))
	if _state.eco_stage < er.stages.size():
		var dl := _label(er.stages[_state.eco_stage].description, 12, INK_SOFT)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		side.add_child(dl)
	var farm := get_tree().get_first_node_in_group("farm_zone") as FarmZone
	var hab := farm.open_count() if farm else 0
	side.add_child(_label("올해 개화도 %d%% (목표 %d%%) — 내 밭 %d칸 중" % [_state.year_bloom_percent(hab), _clock.rules.year_goal_bloom_percent, hab], 13, INK))
	var pol := get_tree().get_first_node_in_group("pollution")
	if pol and pol.call("is_on"):
		side.add_child(_label("둘레 공기 맑음 %d%% · 물 맑음 %d%%" % [pol.call("clean_percent", false), pol.call("clean_percent", true)], 13, INK))
	var goal := er.next_goal_text(_state.eco_stage, _state.bloomed.size(), _state.creatures.size(), greens)
	if goal != "":
		var gl := _label(goal + " [미정]", 12, INK_SOFT)
		gl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		side.add_child(gl)
	var counts := {}
	for p in get_tree().get_nodes_in_group("flower_plot"):
		var s: String = p.call("status")
		counts[s] = int(counts.get(s, 0)) + 1
	side.add_child(_label(" ", 6))
	# 지도의 화단 칸은 그 흙 색으로 칠해요 (범례 네모는 상태 표시만) — 2026-12-13 안내 추가
	var bed_head := HBoxContainer.new()
	bed_head.add_child(_label("갈아 둔 밭 %d칸" % get_tree().get_nodes_in_group("flower_plot").size(), 15))
	bed_head.add_child(_label("  칸 색 = 그 밭의 흙", 12, INK_SOFT))
	side.add_child(bed_head)
	for entry in VillageMap.LEGEND:
		var n := int(counts.get(entry[0], 0))
		var line := HBoxContainer.new()
		var sw := VillageMap.Swatch.new()
		sw.kind = entry[0]
		sw.custom_minimum_size = Vector2(18, 18)
		line.add_child(sw)
		line.add_child(_label("  %s  %d" % [entry[1], n], 14, INK if n > 0 else INK_SOFT))
		side.add_child(line)
	side.add_child(_label(" ", 6))
	# 지도에 그리는 것과 같은 표시만 (잠자리는 집 안이라 지도엔 '내 집' 으로)
	for entry2 in [["soil_src", "흙 더미"], ["water_src", "물 뜨는 곳"], ["home", "내 집"], ["npc", "마을 사람"], ["block", "건물·막힌 곳"], ["me", "나"]]:
		# 흙 더미는 v3 부터 시작 거주지에 없어요 → 레벨에 있을 때만 범례에
		if entry2[0] == "soil_src" and get_tree().get_nodes_in_group("soil_source").is_empty():
			continue
		# 마을 사람은 지도에 사람마다 옷 색으로 그려요 → 범례도 사람마다 (예전엔 보라 하나라 누가 누군지 몰랐어요)
		if entry2[0] == "npc" and not get_tree().get_nodes_in_group("npc").is_empty():
			# 한 줄에 나란히 (720p 에서 범례가 아래로 넘치지 않게), 사람이 많아지면 줄을 바꿔요
			var line3 := HFlowContainer.new()
			line3.add_theme_constant_override("h_separation", 10)
			for npc in get_tree().get_nodes_in_group("npc"):
				if not (npc is Npc):
					continue
				var cell := HBoxContainer.new()
				var sw3 := VillageMap.Swatch.new()
				sw3.kind = "npc"
				sw3.plain = true
				sw3.body = (npc as Npc).body_color
				sw3.custom_minimum_size = Vector2(18, 18)
				cell.add_child(sw3)
				cell.add_child(_label(" " + (npc as Npc).display_name, 13, INK_SOFT))
				line3.add_child(cell)
			side.add_child(line3)
			continue
		# 게시판·짓기 터는 '물 뜨는 곳' 줄 뒤에 한 줄로 (720p 에서 범례가 넘치지 않게)
		if entry2[0] == "home":
			_village_places_line(side)
		var line2 := HBoxContainer.new()
		var sw2 := VillageMap.Swatch.new()
		sw2.kind = entry2[0]
		sw2.plain = true
		sw2.custom_minimum_size = Vector2(18, 18)
		line2.add_child(sw2)
		line2.add_child(_label("  " + entry2[1], 13, INK_SOFT))
		side.add_child(line2)


## 지도에 그린 마을 장소(의뢰 게시판 · 아직 안 지은 짓기 터) 범례 — 있는 것만 한 줄에
func _village_places_line(side: Control) -> void:
	var items := []
	if not get_tree().get_nodes_in_group("request_board").is_empty():
		items.append(["board", "의뢰 게시판"])
	for bs in get_tree().get_nodes_in_group("build_site"):
		if bs is BuildSite and not (bs as BuildSite).built:
			items.append(["site", "짓기 터"])
			break
	if items.is_empty():
		return
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	for it in items:
		var cell := HBoxContainer.new()
		var sw := VillageMap.Swatch.new()
		sw.kind = it[0]
		sw.plain = true
		sw.custom_minimum_size = Vector2(18, 18)
		cell.add_child(sw)
		cell.add_child(_label("  " + it[1], 13, INK_SOFT))
		flow.add_child(cell)
	side.add_child(flow)


# ======================= 달력 =======================

func _build_calendar() -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	# 작은 창에서 '오늘의 이야기' 줄이 늘어 넘쳐도 내려 볼 수 있게 (넉넉하면 예전처럼 꽉 채워요, 2026-12-16)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_fill(sc)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(col)
	var season := _clock.season() if _cal_season < 0 else _cal_season
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	col.add_child(head)
	head.add_child(_label("%d년차  " % _clock.year, 20))
	for i in _clock.rules.season_names.size():
		var b := Button.new()
		b.text = _clock.season_name(i)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 15)
		var colr: Color = [Color(0.93, 0.7, 0.72), Color(0.55, 0.78, 0.55), Color(0.9, 0.62, 0.38), Color(0.6, 0.72, 0.9)][i % 4]
		_style_button(b, colr if i == season else colr.lerp(PAPER, 0.6), i == season)
		var si := i
		b.pressed.connect(func():
			_cal_season = si
			_show_tab(3))
		head.add_child(b)

	var grid := GridContainer.new()
	grid.columns = 7
	# 폰 세로 화면에선 7칸이 넘쳐 7일·14일이 잘렸어요 → 칸·틈을 줄이고 '오늘 · 날씨' 는 두 줄로 (2026-12-16)
	var narrow := _narrow()
	grid.add_theme_constant_override("h_separation", 4 if narrow else 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(grid)
	var days := _clock.rules.days_per_season
	var today_index := _clock.day_index
	var ev_days: Dictionary = events.event_days(_clock) if events else {}
	var wthr := get_tree().get_first_node_in_group("weather")
	for d in days:
		var idx := season * days + d
		var cell := PanelContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cell.custom_minimum_size = Vector2(44 if narrow else 60, 56)
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 3 if narrow else 6
		sb.content_margin_top = 3
		if idx == today_index:
			sb.bg_color = Color(0.42, 0.55, 0.47)
		elif idx < today_index:
			sb.bg_color = Color(0.86, 0.82, 0.74)
		else:
			sb.bg_color = Color(1, 1, 1, 0.6)
		cell.add_theme_stylebox_override("panel", sb)
		var v := VBoxContainer.new()
		cell.add_child(v)
		var fc := Color(1, 1, 1) if idx == today_index else (INK_SOFT if idx < today_index else INK)
		v.add_child(_label(str(d + 1), 16, fc))
		var note := _day_note(season, d + 1)
		if note != "":
			var nl := _label(note, 11, fc)
			nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(nl)
		if ev_days.has("%d:%d" % [season, d + 1]) and idx >= today_index:
			v.add_child(_label("★ 이야기", 11, Color(1, 0.95, 0.7) if idx == today_index else Color(0.75, 0.45, 0.2)))
		if idx == today_index:
			v.add_child(_label("오늘" + (("\n%s" if narrow else " · %s") % wthr.call("display_name") if wthr else ""), 11, fc))
		grid.add_child(cell)

	var left := _clock.minutes_left()
	# 두 줄은 줄바꿈 — 안 그러면 글 폭(약 790)이 달력 전체 폭이 되어 좁은 창에서 오른쪽이 잘렸어요 (2026-12-15)
	var today_l := _label("오늘 %s  ·  %s  ·  잠들 때까지 %d시간 %d분" % [_clock.date_text(), _clock.time_text(), int(left / 60), left % 60], 14)
	today_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(today_l)
	for t in _today_story_lines():
		var tl := _label(t, 14, Color(0.62, 0.36, 0.14))
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(tl)
	var star_l := _label("★ 이야기 = 무슨 일이 있을 것 같은 날 (아직 안 본 이야기)", 12, Color(0.75, 0.45, 0.2))
	star_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(star_l)
	var tip := _label("하루는 오전 6시에 시작해서 새벽 2시가 되면 그 자리에서 잠들어요. 잠자리에서 일찍 잘 수도 있어요. 잠든 동안에도 꽃은 자라요. 심기·물 주기 같은 행동에도 시간이 들어요.", 12, INK_SOFT)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(tip)


## 달력 아래 '오늘의 이야기' 줄 — 누가(어디서) 언제, 그 시각에 그 사람이 어디 있는지 [제안 2026-12-16]
## 마을 사람은 하루 일과로 자리를 옮겨서, ★ 만 보고는 어디로 가야 할지 알 수 없었어요. 내용은 미리 알려 주지 않아요
func _today_story_lines() -> PackedStringArray:
	var out := PackedStringArray()
	if events == null:
		return out
	for it: Dictionary in events.today_events(_clock, quests):
		var t := _story_line(it["ev"], bool(it["ready"]))
		if t != "":
			out.append(t)
	return out


func _story_line(ev: StoryEventData, ready: bool) -> String:
	var who := ""
	var npc: Node = null
	match ev.trigger:
		"sleep":
			return "★ 오늘 잠들 때 — 저절로 일어나요" if ready else ""
		"npc":
			npc = _npc_node(String(ev.npc_id))
			who = String(npc.display_name) if npc else ""
		"place":
			for p in get_tree().get_nodes_in_group("event_place"):
				if p.place_id == ev.place_id:
					who = String(p.display_name)
					break
	if who == "":
		return ""   # 레벨에 없는 사람·장소
	var line := "★ 오늘 %s · %s" % [who, _hours_text(ev)]
	if not ready:
		var rq := String(ev.requires_quest)
		if quests and quests.quests.has(rq) and not quests.completed.has(rq):
			return line + " — 먼저 할 일: %s" % quests.quests[rq].get("title", rq)
		return line + " — 아직 때가 아닌 것 같아요"
	if npc == null:
		return line + (" — 지금 가 보면 저절로 일어나요" if _clock.minutes >= ev.hour_from * 60 else " — 그때 가 보면 저절로 일어나요")
	var parts := PackedStringArray()
	var from := maxi(_clock.minutes, ev.hour_from * 60)
	for w: Array in npc.call("whereabouts", from, ev.hour_to * 60, quests.completed if quests else []):
		if String(w[1]) == "":
			continue
		var m := int(w[0])
		var at := "지금" if m == _clock.minutes else GameClock.hour_text(int(m / 60)) + (" %d분" % (m % 60) if m % 60 != 0 else "")
		parts.append("%s %s" % [at, w[1]])
	return line + (" — 있는 곳: " + " → ".join(parts) if not parts.is_empty() else " — 말을 걸어 봐요")


func _hours_text(ev: StoryEventData) -> String:
	if ev.hour_from <= _clock.rules.day_start_hour and ev.hour_to >= _clock.rules.day_end_hour:
		return "하루 종일"
	return "%s~%s" % [GameClock.hour_text(ev.hour_from), GameClock.hour_text(ev.hour_to)]


func _npc_node(id: String) -> Node:
	for n in get_tree().get_nodes_in_group("npc"):
		if String(n.npc_id) == id:
			return n
	return null


## 달력 칸 메모 [미정] — 계절 행사·결산은 아직 기획 전
func _day_note(season: int, day: int) -> String:
	var last := _clock.rules.days_per_season
	if day == last and season == _clock.rules.season_names.size() - 1:
		return "1년 결산 [미정]"
	if day == last:
		return "계절 바뀜"
	if day == 1:
		return _clock.season_name(season) + " 시작"
	return ""


# ======================= 사람 (호감도·들은 이야기) [제안 2026-12-08] =======================

func _people() -> Array:
	var out: Array = []
	for n in get_tree().get_nodes_in_group("npc"):
		out.append(n)
	out.sort_custom(func(a, b): return String(a.npc_id) < String(b.npc_id))
	return out


## 고른 사람이 들려준 이야기들 (데이터 순서)
func _heard_stories(id: String) -> Array:
	var out: Array = []
	if friendship == null:
		return out
	var done := friendship.heard(id)
	for st: Dictionary in friendship.stories(id):
		if done.has(String(st.get("id", ""))):
			out.append(st)
	return out


func _build_people() -> void:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_fill(sc)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(col)
	var ppl := _people()
	if ppl.is_empty() or friendship == null:
		col.add_child(_label("아직 아는 사람이 없어요", 15, INK_SOFT))
		return
	_ppl = clampi(_ppl, 0, ppl.size() - 1)
	var head := HFlowContainer.new()
	head.add_theme_constant_override("separation", 6)
	col.add_child(head)
	for i in ppl.size():
		var b := Button.new()
		b.text = "%s %s" % [ppl[i].display_name, friendship.hearts_text(ppl[i].npc_id)]
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 14)
		_style_button(b, Color(0.42, 0.55, 0.47) if i == _ppl else Color(0.88, 0.82, 0.7), i == _ppl)
		var pi := i
		b.pressed.connect(func():
			_ppl = pi
			_ppl_story = 0
			_show_tab(5))
		head.add_child(b)
	var npc: Node = ppl[_ppl]
	var id := String(npc.npc_id)
	var day := StoryEvents.abs_day(_clock)
	col.add_child(_label("%s  %s" % [npc.display_name, friendship.hearts_text(id)], 20))
	col.add_child(_label("호감 %d · 오늘 이야기 %s · 오늘 선물 %s" % [friendship.points(id), "했어요" if friendship.talked_today(id, day) else "아직", "했어요" if friendship.gifted_today(id, day) else "아직"], 13, INK_SOFT))
	if npc.has_method("current_spot_name"):
		var where: String = npc.current_spot_name()
		if where != "":
			# 걸어가는 중이면 '가는 중' 으로 (예전엔 아직 길 위인데도 도착한 자리 이름만 보여서, 그곳에 가 보면 아직 없었어요)
			if npc.has_method("is_walking") and npc.is_walking():
				col.add_child(_label("지금: %s 가는 중" % Josa.attach(where, "으로", "로"), 13, INK_SOFT))
			else:
				col.add_child(_label("지금 있는 곳: %s" % where, 13, INK_SOFT))
	col.add_child(_label(friendship.next_story_hint(id, quests), 13, GREEN_INK))
	var tastes := friendship.known_tastes(id)
	if not tastes.is_empty():
		var by := {"love": [], "like": [], "neutral": [], "dislike": []}
		for k in tastes:
			var nm := _gift_name(String(k))
			(by[String(tastes[k])] as Array).append(nm)
		var parts := PackedStringArray()
		for tier in ["love", "like", "neutral", "dislike"]:
			if not (by[tier] as Array).is_empty():
				parts.append("%s: %s" % [{"love": "아주 좋아함", "like": "좋아함", "neutral": "그럭저럭", "dislike": "별로"}[tier], ", ".join(by[tier])])
		var tl := _label("알게 된 취향 — " + "  ·  ".join(parts), 13, INK)
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(tl)
	else:
		col.add_child(_label("선물을 주면 무엇을 좋아하는지 알게 돼요", 13, INK_SOFT))
	col.add_child(_label(" ", 4))
	col.add_child(_label("들은 이야기", 16))
	var heard := _heard_stories(id)
	if heard.is_empty():
		col.add_child(_label("아직 들은 이야기가 없어요. 친해지면 들려줄 거예요.", 13, INK_SOFT))
	_ppl_story = clampi(_ppl_story, 0, maxi(0, heard.size() - 1))
	for i in heard.size():
		var st: Dictionary = heard[i]
		var b2 := Button.new()
		b2.text = "♥%d · %s — 다시 보기" % [int(st.get("hearts", 0)), st.get("title", "")]
		b2.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b2.focus_mode = Control.FOCUS_NONE
		b2.add_theme_font_size_override("font_size", 14)
		_style_button(b2, Color(0.42, 0.55, 0.47) if i == _ppl_story else Color(0.93, 0.89, 0.8), i == _ppl_story)
		var stc := st
		var title := "%s · %s" % [npc.display_name, st.get("title", "")]
		b2.pressed.connect(func(): _replay_story(stc, title))
		col.add_child(b2)
	var ppl_hint := func(): return ("십자키 ← → 사람 · ↑ ↓ 이야기 고르기 · A 다시 보기" if InputHints.pad
		else "← → 사람 · ↑ ↓ 이야기 고르기 · Enter 다시 보기")
	if not InputHints.is_touch():
		var pl := _label(ppl_hint.call(), 12, INK_SOFT)
		_key_labels.append([pl, ppl_hint])
		col.add_child(pl)


func _gift_name(key: String) -> String:
	var id := key.substr(2)
	match key.substr(0, 2):
		"f:":
			var d := _state.get_def(StringName(id))
			var fname := d.display_name.split(" (")[0] if d else id
			return fname if fname.contains("꽃") else fname + " 꽃"
		"p:":
			return String(_state.recipe(id).get("name", id))
		"m:":
			return _state.item_name(id)
	return key


func _replay_story(st: Dictionary, title: String) -> void:
	var lines: Array = []
	for l in st.get("lines", []):
		lines.append(InputHints.fill(String(l)))
	close_book()
	var dlg := get_tree().get_first_node_in_group("main")
	if dlg:
		dlg.dialogue.show_lines(lines, title)


## '사람' 탭: ←→ 사람, ↑↓ 들은 이야기, Enter/Space/A 다시 보기. 처리했으면 true
func _people_input(event: InputEvent) -> bool:
	var dx := 0
	var dy := 0
	var go := false
	if event is InputEventKey and event.pressed:
		match (event as InputEventKey).physical_keycode:
			KEY_LEFT, KEY_A:
				dx = -1
			KEY_RIGHT, KEY_D:
				dx = 1
			KEY_UP, KEY_W:
				dy = -1
			KEY_DOWN, KEY_S:
				dy = 1
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_F:
				go = true
	elif event is InputEventJoypadButton and event.pressed:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_DPAD_LEFT:
				dx = -1
			JOY_BUTTON_DPAD_RIGHT:
				dx = 1
			JOY_BUTTON_DPAD_UP:
				dy = -1
			JOY_BUTTON_DPAD_DOWN:
				dy = 1
			JOY_BUTTON_A:
				go = true
	var ppl := _people()
	if ppl.is_empty():
		return false
	if dx != 0:
		_ppl = (_ppl + dx + ppl.size()) % ppl.size()
		_ppl_story = 0
		_show_tab(5)
		return true
	var heard := _heard_stories(String(ppl[clampi(_ppl, 0, ppl.size() - 1)].npc_id))
	if dy != 0:
		if not heard.is_empty():
			_ppl_story = clampi(_ppl_story + dy, 0, heard.size() - 1)
			_show_tab(5)
		return true
	if go and not heard.is_empty():
		var npc: Node = ppl[_ppl]
		var st: Dictionary = heard[clampi(_ppl_story, 0, heard.size() - 1)]
		_replay_story(st, "%s · %s" % [npc.display_name, st.get("title", "")])
		return true
	return false


# ======================= 도감 =======================

func _build_dex() -> void:
	var scroll := ScrollContainer.new()
	_fill(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	scroll.add_child(col)
	var seeds_found := 0
	for id in _state.seed_defs:
		if _state.discovered.has(id):
			seeds_found += 1
	col.add_child(_label("개화 기록  %d / %d" % [_state.bloomed.size(), _state.seed_defs.size()], 18))
	col.add_child(_label("종자 발견 %d / %d" % [seeds_found, _state.seed_defs.size()], 13, INK_SOFT))
	# 흙 속성 × 물 성분 조합 (같은 종자라도 다른 꽃) [제안 2026-12-09]
	var top_n := 0
	for vk in _state.bloom_variants:
		if int(_state.bloom_variants[vk]) >= 3:
			top_n += 1
	col.add_child(_label("피운 꽃 조합 %d가지 · 최고 등급 %d가지 — 같은 종자라도 흙과 물에 따라 다른 꽃이 피어요" % [_state.bloom_variants.size(), top_n], 13, INK_SOFT))
	var ids: Array = _state.seed_defs.keys()
	ids.sort_custom(GameState.name_less)
	for id in ids:
		var d: SeedData = _state.seed_defs[id]
		if _state.discovered.has(id):
			var bloomed := _state.bloomed.has(id)
			var hint := ""
			if id == &"special_a" and _state.creature_born_from(id, true) != null:   # 이미 만났으면 단서는 빼요 (2026-12-20)
				hint = "\n관찰 단서: 서쪽 물가의 젖은 이끼 흙을 내 밭에 깔고, 그 물가의 물로 키우면 새로운 생명이 관찰될지도 모른다."
			var vars := PackedStringArray()
			for v in _state.variants_of(id):
				var so := _state.get_soil(v["soil"])
				vars.append("%s × %s (%s)" % [so.display_name.split(" (")[0] if so else String(v["soil"]), _state.water_name(v["water"]), GameState.GRADE_NAMES[clampi(int(v["grade"]), 0, 3)]])
			if not vars.is_empty():
				hint += "\n피운 꽃: " + " · ".join(vars)
			col.add_child(_dex_row(d.display_name, d.description + ("" if bloomed else "  (아직 피워 보지 못했어요)") + hint, d.tint, bloomed))
		else:
			var hint := "아직 발견하지 못한 종자"
			if id == &"special_a":
				hint = "관찰 단서: 북쪽 언덕의 오래된 돌 구조물 주변."
			col.add_child(_dex_row("???", hint, Color(0.8, 0.78, 0.72), false))
	col.add_child(_label(" ", 6))
	var soils_found := 0
	for id in _state.soil_defs:
		if id == &"barren" or _state.discovered.has(StringName(GameState.SOIL_PREFIX + String(id))):
			soils_found += 1
	col.add_child(_label("흙  %d / %d" % [soils_found, _state.soil_defs.size()], 18))
	var sids: Array = _state.soil_defs.keys()
	sids.sort_custom(GameState.name_less)
	for id in sids:
		var sd: SoilData = _state.soil_defs[id]
		var known: bool = id == &"barren" or _state.discovered.has(StringName(GameState.SOIL_PREFIX + String(id)))
		if known:
			col.add_child(_dex_row(sd.display_name, sd.description, sd.tint, true))
		else:
			col.add_child(_dex_row("???", "아직 발견하지 못한 흙", Color(0.8, 0.78, 0.72), false))
	col.add_child(_label(" ", 6))
	var cids: Array = _state.creature_defs.keys()
	cids.sort_custom(GameState.name_less)
	var met := 0
	for cid in cids:
		if _state.creatures.has(cid):
			met += 1
	col.add_child(_label("공생 생명체  %d / %d" % [met, cids.size()], 18))
	for cid in cids:
		var cd: CreatureData = _state.creature_defs[cid]
		var found := _state.creatures.has(cid)
		col.add_child(_dex_row(cd.display_name if found else "???", cd.description if found else cd.dex_hint, cd.tint, found))


func _dex_row(title: String, desc: String, tint: Color, strong: bool) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	# 색 칸에 얇은 테두리 — 흰 꽃(꽃 A) 색이 수첩 종이색과 거의 같아 칸이 안 보이던 것 (2026-12-14)
	var sw := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = tint if strong else tint.lerp(PAPER, 0.5)
	sb.set_border_width_all(1)
	sb.border_color = Color(INK_SOFT, 0.45 if strong else 0.25)
	sw.add_theme_stylebox_override("panel", sb)
	sw.custom_minimum_size = Vector2(28, 28)
	row.add_child(sw)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	v.add_child(_label(title, 15, INK if strong else INK_SOFT))
	var dl := _label(desc, 12, INK_SOFT)
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(dl)
	return row
