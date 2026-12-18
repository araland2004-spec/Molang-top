class_name ListPanel
extends CanvasLayer
## 간단한 목록 창 (상점에서 사기 · 조리대에서 만들기 · 판매대에서 팔기 공용).
## open(title, sub, rows) — rows: [{"text", "sub", "button", "enabled", "do": Callable}]
## 버튼을 누르면 do 를 부르고, refresh 가 있으면 목록을 다시 그려요.

signal closed

const PAPER := Color(0.97, 0.94, 0.86)
const INK := Color(0.25, 0.22, 0.18)
const INK_SOFT := Color(0.5, 0.46, 0.4)
const GREEN := Color(0.42, 0.62, 0.4)

var _root: Control
var _box: VBoxContainer
var _title: Label
var _sub: Label
var _rows: VBoxContainer
## 줄이 많으면(가게에 팔 것·늘린 물건이 많을 때) 화면 밖으로 넘치지 않게 스크롤 (2026-12-10 고침)
var _scroll: ScrollContainer
var _builder: Callable
var _panel: PanelContainer


var _close_btn: Button


func _ready() -> void:
	layer = 9
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e):
		# 바깥을 왼쪽·오른쪽 버튼으로 누르면 닫혀요. 휠(굴리기)은 닫지 않아요 — 목록을 굴리다 바깥으로 벗어나도 창이 안 닫히게 (2026-12-14 QA)
		if e is InputEventMouseButton and e.pressed and (e.button_index == MOUSE_BUTTON_LEFT or e.button_index == MOUSE_BUTTON_RIGHT):
			close())
	_root.add_child(dim)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var sb := StyleBoxFlat.new()
	sb.bg_color = PAPER
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", sb)
	_root.add_child(panel)
	_panel = panel
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	_box.custom_minimum_size = Vector2(380, 0)
	panel.add_child(_box)
	_title = _label("", 22, INK)
	_box.add_child(_title)
	_sub = _label("", 14, INK_SOFT)
	_box.add_child(_sub)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 8)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true   # 게임패드·키보드로 아래 줄에 가면 따라 내려가요
	_box.add_child(_scroll)
	_scroll.add_child(_rows)
	_rows.minimum_size_changed.connect(_fit_scroll)
	get_viewport().size_changed.connect(_fit_scroll)
	var close_btn := _button("닫기 (Esc)", true)
	_close_btn = close_btn
	close_btn.pressed.connect(close)
	_box.add_child(close_btn)
	_root.visible = false


func is_open() -> bool:
	return _root.visible


var _hint_ver := -1


## 닫기 키 안내를 지금 입력 장치에 맞춰요 (키보드 Esc · 게임패드 B · 폰은 글자만)
func _write_close_text() -> void:
	_hint_ver = InputHints.version
	_close_btn.text = "닫기" if (DisplayServer.is_touchscreen_available() and not InputHints.pad) else "닫기 (%s)" % InputHints.key("cancel")


func _process(_delta: float) -> void:
	# 창이 열린 채 키보드 ↔ 게임패드를 바꾸면 '닫기 (Esc)' ↔ '닫기 (B)' 도 바로 (예전엔 다시 그릴 때까지 남음, 2026-12-15)
	if _root.visible and _hint_ver != InputHints.version:
		_write_close_text()


## builder: () -> {"title", "sub", "rows"} — 버튼을 누를 때마다 다시 불러서 그려요
func open(builder: Callable) -> void:
	_builder = builder
	_root.visible = true
	# 방금 다른 창의 줄을 눌러 열린 창이면 연타 막이를 이어 가요 — 예전엔 말 걸기 창의 '가게' 를 더블클릭(A 연타)하면
	# 막 열린 상점의 첫 줄까지 눌려 원하지 않은 종자를 샀어요 (2026-12-19)
	if Time.get_ticks_msec() - _last_ms >= REPEAT_GUARD_MS:
		_last_row = ""
	_fresh = true   # 새로 연 창은 맨 위부터
	_redraw()
	_fresh = false


func close() -> void:
	if not _root.visible:
		return
	_root.visible = false
	closed.emit()


## 마지막으로 누른 줄과 그 시각 — 줄이 사라져 다른 줄이 그 자리에 왔을 때 바로 이어진 누름(연타·더블클릭)을 막으려고
var _last_row := ""
var _last_ms := -REPEAT_GUARD_MS
var _fresh := false   # 막 여는 중 (앞 창의 스크롤 자리를 물려받지 않게)
const REPEAT_GUARD_MS := 400


## 어느 줄인지 알아보는 이름: 개수처럼 누를 때마다 바뀌는 숫자는 빼요
static func _row_id(text: String) -> String:
	var out := ""
	for ch in text:
		if not ch in "0123456789":
			out += ch
	return out


## 줄 버튼을 눌렀어요. 방금 다른 줄을 누른 직후면 넘어가요 — 예전엔 '모두 팔기' 를 두 번 누르면(더블클릭도)
## 첫 줄이 사라진 자리에 올라온 다음 재료까지 통째로 팔렸어요 (2026-12-18)
func _press_row(id: String, cb: Callable) -> void:
	var now := Time.get_ticks_msec()
	if _last_row != "" and id != _last_row and now - _last_ms < REPEAT_GUARD_MS:
		return
	_last_row = id
	_last_ms = now
	Sfx.play("click")
	if cb.is_valid():
		cb.call()
	if is_open():   # 고른 일이 창을 닫았으면 다시 그리지 않아요
		_redraw()


func _redraw() -> void:
	# 다시 그린 뒤에도 같은 줄에 포커스가 남게 (게임패드·키보드로 연달아 사기)
	var keep := -1
	var keep_id := ""
	# 닫기 키 안내를 지금 입력 장치에 맞춰요 (키보드 Esc · 게임패드 B · 폰은 글자만)
	_write_close_text()
	var fo := get_viewport().gui_get_focus_owner()
	var old_buttons: Array = []
	for row in _rows.get_children():
		for c in row.get_children():
			if c is Button:
				old_buttons.append(c)
	if fo:
		keep = old_buttons.find(fo)
		if keep >= 0:
			keep_id = String(fo.get_meta("row_id", ""))
	var new_buttons: Array[Button] = []
	if _fresh:
		_scroll_want = 0
	elif not _restoring_scroll:
		_scroll_want = _scroll.scroll_vertical if _rows.get_child_count() > 0 and _last_row != "" else 0
	var data: Dictionary = _builder.call()
	_title.text = String(data.get("title", ""))
	_sub.text = String(data.get("sub", ""))
	_sub.visible = _sub.text != ""
	for c in _rows.get_children():
		_rows.remove_child(c)   # 바로 빼야 높이 계산에 옛 줄이 안 섞여요
		c.queue_free()
	var rows: Array = data.get("rows", [])
	if rows.is_empty():
		_rows.add_child(_label(String(data.get("empty", "아무것도 없어요")), 15, INK_SOFT))
	for r in rows:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tl := _label(String(r.get("text", "")), 17, INK)
		tl.set_meta("row_text", true)
		v.add_child(tl)
		if String(r.get("sub", "")) != "":
			var sl := _label(String(r["sub"]), 13, INK_SOFT)
			sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(sl)
		h.add_child(v)
		if r.has("button"):
			var b := _button(String(r["button"]), false)
			b.custom_minimum_size = Vector2(110, 42)
			b.disabled = not bool(r.get("enabled", true))
			var cb: Callable = r.get("do", Callable())
			var rid := _row_id(String(r.get("text", "")))
			b.set_meta("row_id", rid)
			b.pressed.connect(func(): _press_row(rid, cb))
			h.add_child(b)
			new_buttons.append(b)
		_rows.add_child(h)
	_fit_width(rows)
	_scroll.follow_focus = false   # 아직 자리가 안 잡힌 새 버튼을 따라 목록이 튀지 않게 (_restore_scroll 이 다시 켜요)
	_focus_after_redraw(new_buttons, keep, keep_id)
	_fit_scroll.call_deferred()
	_restore_scroll()


## 누르기 전에 보던 자리 (줄을 다시 만드는 동안 스크롤이 0 으로 돌아가서 기억해 둬요)
var _scroll_want := 0
var _restoring_scroll := false
var _scroll_gen := 0


## 다시 그려도 보던 자리 그대로 — 예전엔 아래쪽 줄을 한 번 누를 때마다 목록이 맨 위로 튀어서, 마우스로 이어 누르면
## 그 자리에 온 다른 줄(종자 사기 등)이 눌리고, 게임패드로는 고른 줄이 화면 밖에 있었어요 (2026-12-18)
func _restore_scroll() -> void:
	_restoring_scroll = true
	_scroll_gen += 1
	var gen := _scroll_gen
	# 줄 배치가 끝나야 스크롤 길이를 알아요 (줄 바꿈한 글은 한 번 더 걸려요). 자리를 되돌린 다음 프레임에야
	# 줄들이 실제로 옮겨져서, 고른 줄이 보이는지는 맨 나중에 봐요
	for i in 3:
		await get_tree().process_frame
		if gen != _scroll_gen or not is_inside_tree():
			return   # 그사이 또 다시 그렸으면 나중 것이 이어서 해요
		if i < 2:
			_scroll.scroll_vertical = _scroll_want
	var fo := get_viewport().gui_get_focus_owner()
	if fo and _rows.is_ancestor_of(fo):
		_scroll.ensure_control_visible(fo)
	_scroll.follow_focus = true
	_restoring_scroll = false


## 창이 화면 너비를 넘지 않게: 글이 길면(폰 세로 화면 등) 줄을 바꿔요 (2026-12-10 고침 —
## 예전엔 긴 줄 글이 창을 넓혀서 폰 세로 화면에서 창 양옆이 잘리고 '건네기' 버튼이 화면 끝에 걸렸어요)
func _fit_width(rows: Array) -> void:
	var maxw := get_viewport().get_visible_rect().size.x - 24.0 - 44.0   # 화면 가장자리 12 · 창 안쪽 여백 22씩
	var font := _title.get_theme_font("font")
	var need := 0.0
	if font:
		need = maxf(font.get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x,
			font.get_string_size(_sub.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x)
		for r in rows:
			var w := font.get_string_size(String(r.get("text", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			if r.has("button"):
				w += 12.0 + 110.0
			need = maxf(need, w)
	var wrap := need > maxw
	var mode := TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	_title.autowrap_mode = mode
	_sub.autowrap_mode = mode
	for row in _rows.get_children():
		for v in row.get_children():
			for l in v.get_children():
				if l is Label and l.has_meta("row_text"):
					l.autowrap_mode = mode
	_box.custom_minimum_size.x = maxw if wrap else minf(380.0, maxw)
	_recenter.call_deferred()


## 줄어든 창도 화면 가운데에 (PanelContainer 는 내용이 줄어도 스스로 작아지지 않아요)
func _recenter() -> void:
	if _panel == null:
		return
	var sz := _panel.get_combined_minimum_size()
	_panel.offset_left = -sz.x * 0.5
	_panel.offset_right = sz.x * 0.5
	_panel.offset_top = -sz.y * 0.5
	_panel.offset_bottom = sz.y * 0.5


## 줄 높이만큼 보여 주되, 화면에 제목·닫기 버튼이 늘 보이게 높이를 제한해요
func _fit_scroll() -> void:
	if _scroll == null or not is_inside_tree():
		return
	var vh := get_viewport().get_visible_rect().size.y
	var limit := maxf(160.0, vh - 250.0)
	var need := _rows.get_combined_minimum_size().y
	var h := minf(need, limit)
	if absf(_scroll.custom_minimum_size.y - h) > 0.5:
		_scroll.custom_minimum_size.y = h
	_recenter.call_deferred()


## 게임패드·키보드용 포커스: 누르던 그 줄(이제 못 누르더라도) → 예전 자리 → 누를 수 있는 첫 버튼 → 닫기.
## 예전엔 종자를 연달아 사다 코인이 모자라지면 포커스가 맨 윗줄로 튀어, 다음 누름에 다른 종자를 사고
## 코인이 다 떨어지면 '모두 팔기' 로 넘어가 아끼던 재료까지 팔렸어요 (조리대·게시판도 같음, 2026-12-18)
func _focus_after_redraw(buttons: Array[Button], keep: int, keep_id := "") -> void:
	if keep_id != "":
		for b in buttons:
			if String(b.get_meta("row_id", "")) == keep_id:
				b.grab_focus()
				return
	if keep >= 0 and keep < buttons.size() and not buttons[keep].disabled:
		buttons[keep].grab_focus()
		return
	for b in buttons:
		if not b.disabled:
			b.grab_focus()
			return
	if _close_btn:
		_close_btn.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not _root.visible:
		return
	if event.is_action_pressed("pause_menu") or event.is_action_pressed("notebook") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _label(t: String, size: int, c: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	return l


func _button(t: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_ALL   # 게임패드·키보드로 고르기 (십자키·A)
	b.custom_minimum_size = Vector2(0, 44)
	b.add_theme_font_size_override("font_size", 16)
	var base := GREEN if primary else Color(0.88, 0.82, 0.7)
	for s in ["normal", "hover", "pressed", "disabled"]:
		var st := StyleBoxFlat.new()
		st.set_corner_radius_all(12)
		st.content_margin_left = 12
		st.content_margin_right = 12
		st.bg_color = base.lightened(0.1) if s == "hover" else (base.darkened(0.1) if s == "pressed" else (Color(0.85, 0.83, 0.8) if s == "disabled" else base))
		b.add_theme_stylebox_override(s, st)
	var fst := StyleBoxFlat.new()
	fst.set_corner_radius_all(12)
	fst.draw_center = false
	fst.border_color = Color(0.2, 0.36, 0.3)
	fst.set_border_width_all(3)
	# 테두리는 버튼 안쪽으로 — 바깥으로 2px 넓히면 목록 오른쪽 끝에서 잘려 한쪽이 안 보였어요 (2026-12-18)
	b.add_theme_stylebox_override("focus", fst)
	var fc := Color(1, 1, 1) if primary else INK
	b.add_theme_color_override("font_color", fc)
	b.add_theme_color_override("font_hover_color", fc)
	b.add_theme_color_override("font_focus_color", fc)
	b.add_theme_color_override("font_pressed_color", fc)
	b.add_theme_color_override("font_disabled_color", INK_SOFT)
	return b
