class_name Hud
extends CanvasLayer
## 게임 중 화면 UI:
##   왼쪽 위: 날짜·시간·남은 시간 / 물뿌리개
##   오른쪽 위: 수첩 버튼
##   아래 가운데: 핫바 8칸 (손에 든 종자·흙) + 상호작용 안내
##   오른쪽 아래: 상호작용 버튼 (폰)
##   알림, 대상 위 ▼, 잠들기 화면 전환
## 기획: docs/기획_인벤토리_마을맵_랜드맵_v0.1.md

const HAZE_SHADER := preload("res://assets/shaders/haze_overlay.gdshader")

signal interact_pressed
signal notebook_pressed

const SLOTS := 8
const TOAST_MAX_WIDTH := 680.0   # 알림 상자 가장 넓은 폭 (넘으면 줄 바꿈) — 1280 화면에서 왼쪽 물뿌리개 칸·오른쪽 할 일 상자와 안 겹치게

var _state: GameState
var _clock: GameClock
var _player: Player
var _rig: CameraRig
var _date: Label
var _time: Label
var _water: Label
var _water_panel: PanelContainer
var _hotbar: HBoxContainer
var _prompt_panel: PanelContainer
var _prompt: Label
var _prompt_bar: ProgressBar
var _last_selected: StringName = &""
var _last_quest_key := ""
var _button: Button
var _toast: Label
var _toast_panel: PanelContainer
var _toast_t := 0.0
## 플레이어가 한 일이 아닌 소식(꽃이 핌·시듦·생명체 탄생…)의 차례 [글, 초, 종류, 아직 맞는지] — 지금 알림이 끝난 뒤에 보여 줘요
var _news: Array = []
var _news_now: Array = []   # 지금 보이는 소식 (아니면 비어 있음)
var _news_seen := 0.0       # 그 소식이 보인 시간
const NEWS_MIN_SECONDS := 1.5   # 이보다 짧게 보이고 덮이면 나중에 다시
var _marker: Control
var _marker_pos := Vector3.ZERO
var _marker_on := false
var _fade: ColorRect
var _dark := 0   # 지금 어두워져 있는 화면 전환 수 (sleep_transition)
var _quest_panel: PanelContainer
var _top_left: VBoxContainer   # 왼쪽 위 날짜·물뿌리개·코인 묶음 (알림 폭을 정할 때 피해 가요)
var _coin_panel: PanelContainer
var _coins: Label
var _hp_panel: PanelContainer
var _hp: Label
var _hurt_t := 0.0
var _hurt_rect: ColorRect
var _haze_rect: ColorRect   # 오염된 공기 속에서 뿌연 화면 [제안 2026-12-09]
var _quest_title: Label
var _quest_step: Label
var _quest_hint: Label
var _touch := false


func setup(state: GameState, clock: GameClock, player: Player, rig: CameraRig) -> void:
	_state = state
	_clock = clock
	_player = player
	_rig = rig
	add_to_group("hud")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_touch = InputHints.is_touch()

	var joystick := TouchJoystick.new()
	joystick.player = player
	joystick.camera_rig = rig
	add_child(joystick)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# 왼쪽 위: 날짜·시간
	var top := VBoxContainer.new()
	_top_left = top
	top.position = Vector2(14, 10)
	top.add_theme_constant_override("separation", 2)
	root.add_child(top)
	_date = _shadow_label(18)
	top.add_child(_date)
	_time = _shadow_label(15)
	top.add_child(_time)
	_water_panel = PanelContainer.new()
	_water = Label.new()
	_water.add_theme_font_size_override("font_size", 14)
	_water.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0))
	_water_panel.add_child(_water)
	var water_row := HBoxContainer.new()
	water_row.add_theme_constant_override("separation", 6)
	water_row.add_child(_water_panel)
	_coin_panel = PanelContainer.new()
	_coin_panel.add_theme_stylebox_override("panel", _box(Color(0.42, 0.33, 0.12, 0.78), 10))
	_coins = Label.new()
	_coins.add_theme_font_size_override("font_size", 14)
	_coins.add_theme_color_override("font_color", Color(1.0, 0.94, 0.7))
	_coin_panel.add_child(_coins)
	water_row.add_child(_coin_panel)
	# 기운 (부드러운 전투 [제안 2026-12-08]) — 다 차 있으면 숨겨요
	_hp_panel = PanelContainer.new()
	_hp_panel.add_theme_stylebox_override("panel", _box(Color(0.45, 0.2, 0.2, 0.78), 10))
	_hp = Label.new()
	_hp.add_theme_font_size_override("font_size", 14)
	_hp.add_theme_color_override("font_color", Color(1.0, 0.88, 0.85))
	_hp_panel.add_child(_hp)
	_hp_panel.visible = false
	water_row.add_child(_hp_panel)
	top.add_child(water_row)

	# 오른쪽 위: 수첩
	var nb := Button.new()
	_nb_button = nb
	nb.text = "수첩" if _touch else "수첩 (%s)" % InputHints.key("notebook")
	nb.focus_mode = Control.FOCUS_NONE
	nb.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	nb.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	nb.offset_right = -12
	nb.offset_top = 10
	nb.add_theme_font_size_override("font_size", 15)
	nb.add_theme_stylebox_override("normal", _box(Color(0.98, 0.95, 0.86, 0.88), 10))
	nb.add_theme_stylebox_override("hover", _box(Color(1, 1, 0.94, 0.96), 10))
	nb.add_theme_stylebox_override("pressed", _box(Color(0.92, 0.86, 0.7, 0.96), 10))
	nb.add_theme_color_override("font_color", Color(0.3, 0.27, 0.22))
	nb.add_theme_color_override("font_hover_color", Color(0.3, 0.27, 0.22))
	nb.pressed.connect(func(): notebook_pressed.emit())
	root.add_child(nb)

	# 오른쪽 위 아래: 지금 할 일
	_quest_panel = PanelContainer.new()
	_quest_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_quest_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_quest_panel.offset_right = -12
	# 폰 세로 화면에선 왼쪽 위 날짜·코인과 겹치지 않게 그 아래로 내려요
	_quest_panel.offset_top = 96 if _touch else 52
	_quest_panel.custom_minimum_size = Vector2(250, 0)
	_quest_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quest_panel.add_theme_stylebox_override("panel", _box(Color(0.1, 0.13, 0.12, 0.6), 12))
	_quest_panel.visible = false
	root.add_child(_quest_panel)
	var qv := VBoxContainer.new()
	qv.add_theme_constant_override("separation", 2)
	_quest_panel.add_child(qv)
	_quest_title = Label.new()
	_quest_title.add_theme_font_size_override("font_size", 12)
	_quest_title.add_theme_color_override("font_color", Color(0.75, 0.9, 0.78))
	qv.add_child(_quest_title)
	_quest_step = Label.new()
	_quest_step.add_theme_font_size_override("font_size", 15)
	_quest_step.add_theme_color_override("font_color", Color(1, 1, 1))
	_quest_step.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_step.custom_minimum_size = Vector2(240, 0)
	qv.add_child(_quest_step)
	_quest_hint = Label.new()
	_quest_hint.add_theme_font_size_override("font_size", 12)
	_quest_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.78))
	_quest_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_hint.custom_minimum_size = Vector2(240, 0)
	qv.add_child(_quest_hint)

	# 아래 가운데: 핫바
	_hotbar = HBoxContainer.new()
	_hotbar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hotbar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hotbar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hotbar.offset_bottom = -14
	_hotbar.alignment = BoxContainer.ALIGNMENT_CENTER
	_hotbar.add_theme_constant_override("separation", 5)
	root.add_child(_hotbar)

	# 그 위: 상호작용 안내
	_prompt_panel = PanelContainer.new()
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	# 폰(터치)에선 오른쪽 아래 상호작용 버튼(아래에서 86~174px)과 겹치지 않게 그 위로 — 예전엔 긴 안내 끝이 버튼에 가려졌음
	_prompt_panel.offset_bottom = -182 if _touch else -84
	_prompt_panel.add_theme_stylebox_override("panel", _box(Color(0.1, 0.12, 0.12, 0.62), 14))
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.visible = false
	root.add_child(_prompt_panel)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 4)
	_prompt_panel.add_child(pv)
	_prompt = Label.new()
	_prompt.add_theme_font_size_override("font_size", 18)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(_prompt)
	_prompt_bar = ProgressBar.new()
	_prompt_bar.show_percentage = false
	_prompt_bar.custom_minimum_size = Vector2(0, 6)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.18)
	bg.set_corner_radius_all(3)
	var fg := StyleBoxFlat.new()
	fg.bg_color = Color(0.6, 0.85, 0.55)
	fg.set_corner_radius_all(3)
	_prompt_bar.add_theme_stylebox_override("background", bg)
	_prompt_bar.add_theme_stylebox_override("fill", fg)
	_prompt_bar.max_value = 1.0
	_prompt_bar.visible = false
	pv.add_child(_prompt_bar)

	# 오른쪽 아래: 상호작용 버튼 (폰)
	_button = Button.new()
	_button.text = "●"
	_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_button.custom_minimum_size = Vector2(88, 88)
	_button.offset_right = -18
	_button.offset_bottom = -86
	_button.add_theme_font_size_override("font_size", 22)
	_button.add_theme_stylebox_override("normal", _box(Color(1, 0.97, 0.88, 0.85), 44))
	_button.add_theme_stylebox_override("hover", _box(Color(1, 1, 0.94, 0.95), 44))
	_button.add_theme_stylebox_override("pressed", _box(Color(0.95, 0.88, 0.7, 0.95), 44))
	_button.add_theme_stylebox_override("disabled", _box(Color(1, 1, 1, 0.25), 44))
	_button.add_theme_color_override("font_color", Color(0.25, 0.3, 0.28))
	_button.focus_mode = Control.FOCUS_NONE
	_button.visible = false
	_button.pressed.connect(func(): interact_pressed.emit())
	root.add_child(_button)

	# 알림 (밝은 모래 위에서도 읽히게 어두운 바탕)
	_toast_panel = PanelContainer.new()
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	# 폰 세로 화면에선 위쪽에 물뿌리개·코인·할 일 상자가 몰려 있어 겹치지 않게 그 아래로
	_toast_panel.offset_top = 190 if _touch else 60
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override("panel", _box(Color(0.12, 0.14, 0.14, 0.72), 14))
	_toast_panel.modulate.a = 0.0
	root.add_child(_toast_panel)
	_toast = Label.new()
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 18)
	_toast.add_theme_color_override("font_color", Color(1, 1, 1))
	_toast_panel.add_child(_toast)

	# 대상 위 표시 (아래를 가리키는 세모 — 폰트에 ▼ 글자가 없어서 직접 그려요)
	_marker = MarkerArrow.new()
	_marker.size = Vector2(22, 16)
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.visible = false
	root.add_child(_marker)

	# 오염된 공기 속 뿌연 화면 (세상 바로 위, 글자·버튼 아래)
	_haze_rect = ColorRect.new()
	_haze_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_haze_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hm := ShaderMaterial.new()
	hm.shader = HAZE_SHADER
	_haze_rect.material = hm
	_haze_rect.visible = false
	root.add_child(_haze_rect)
	root.move_child(_haze_rect, 0)

	# 잠들기 화면 전환
	_fade = ColorRect.new()
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.color = Color(0.05, 0.06, 0.1, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_fade)

	_clock.minute_changed.connect(func(_m): _refresh_clock())
	_clock.day_started.connect(func(_d): _refresh_clock())
	# 날씨는 날짜보다 나중에 정해져요 — 예전엔 아침 이야기 글상자가 떠서 시간이 멈춰 있는 동안
	# 날짜 옆에 어제 날씨가 남아 있었어요 (이어하기 때도, 2026-12-18)
	var wthr := get_tree().get_first_node_in_group("weather")
	if wthr:
		wthr.connect("changed", _refresh_clock)
	_refresh_clock()


func _shadow_label(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1, 1, 1))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	# 밝은 땅·집 안 옅은 벽 위에서 흰 글자가 묻히던 것 → 어두운 테두리 (2026-12-12 QA)
	l.add_theme_color_override("font_outline_color", Color(0.24, 0.2, 0.17, 0.75))
	l.add_theme_constant_override("outline_size", 5)
	return l


func _box(c: Color, radius: int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.set_corner_radius_all(radius)
	b.content_margin_left = 12
	b.content_margin_right = 12
	b.content_margin_top = 5
	b.content_margin_bottom = 5
	return b


func _refresh_clock() -> void:
	var w := get_tree().get_first_node_in_group("weather") if is_inside_tree() else null
	_date.text = _clock.date_text() + ("  · %s" % w.call("display_name") if w else "")
	var left := _clock.minutes_left()
	var warn := "  · 곧 잠들 시간" if left <= 120 else ""
	_time.text = _clock.time_text() + warn
	_time.add_theme_color_override("font_color", Color(1, 0.85, 0.7) if left <= 120 else Color(1, 1, 1, 0.92))


func refresh_inventory() -> void:
	_water.text = "물뿌리개 %d/%d · %s" % [_state.water, _state.rules.watering_can_capacity, _state.water_name(_state.water_comp)]
	_water_panel.add_theme_stylebox_override("panel", _box(Color(0.12, 0.3, 0.38, 0.75) if _state.water > 0 else Color(0.45, 0.2, 0.15, 0.8), 10))
	_coins.text = "%d 코인" % _state.coins
	for c in _hotbar.get_children():
		c.queue_free()
	var keys := _state.owned_keys()
	var vp := get_viewport().get_visible_rect().size
	var narrow := vp.x < vp.y
	# 손에 든 것이 8칸 밖이면(가진 것이 많을 때) 맨 오른쪽에 한 칸 더 — 예전엔 R·십자키로 9번째부터 고르면
	# 무엇을 들었는지 화면 어디에도 안 보였어요 (2026-12-17). 숫자 1~8 이 가리키는 칸은 그대로예요
	var held := keys.find(_state.selected)
	var slot_ids: Array = range(SLOTS)
	if held >= SLOTS:
		slot_ids.append(held)
	for i: int in slot_ids:
		var slot := Button.new()
		slot.focus_mode = Control.FOCUS_NONE
		slot.custom_minimum_size = Vector2(42 if held >= SLOTS else 48, 50) if narrow else Vector2(66, 58)
		slot.clip_text = true
		slot.add_theme_font_size_override("font_size", 12)
		if i < keys.size():
			var key: StringName = keys[i]
			var info := item_info(key)
			var sel := key == _state.selected
			slot.text = String(info["short"]) if info.get("tool", false) else "%s\n×%d" % [info["short"], _state.count_of(key)]
			var tint: Color = info["tint"]
			var fc := Color(0.16, 0.18, 0.18) if tint.get_luminance() > 0.45 else Color(1, 1, 1)
			slot.add_theme_stylebox_override("normal", _slot(tint, sel, info["soil"]))
			slot.add_theme_stylebox_override("hover", _slot(tint, true, info["soil"]))
			slot.add_theme_stylebox_override("pressed", _slot(tint, true, info["soil"]))
			slot.add_theme_color_override("font_color", fc)
			slot.add_theme_color_override("font_hover_color", fc)
			slot.add_theme_color_override("font_pressed_color", fc)
			slot.pressed.connect(func():
				_state.select(key)
				Sfx.play("select"))
			slot.pivot_offset = slot.custom_minimum_size * 0.5
			if sel and key != _last_selected:
				slot.scale = Vector2(1.18, 1.18)
				var tw := slot.create_tween()
				tw.tween_property(slot, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			slot.text = ""
			slot.disabled = true
			slot.add_theme_stylebox_override("disabled", _slot(Color(1, 1, 1), false, false, 0.18))
		if not _touch and i < SLOTS:
			var num := Label.new()
			num.text = str(i + 1)
			num.add_theme_font_size_override("font_size", 10)
			num.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
			num.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
			num.add_theme_constant_override("shadow_offset_y", 1)
			num.position = Vector2(5, 1)
			slot.add_child(num)
		_hotbar.add_child(slot)
	_last_selected = _state.selected


## 아이템 표시 정보 (핫바·수첩 공용)
func item_info(key: StringName) -> Dictionary:
	var k := String(key)
	if k.begins_with(GameState.ITEM_PREFIX):
		var iid := k.trim_prefix(GameState.ITEM_PREFIX)
		var cc: Array = _state.item_def(iid).get("color", [0.7, 0.7, 0.7])
		var nm := _state.item_name(iid)
		return {"name": nm, "short": _last_word(nm.split(" (")[0]), "tint": Color(cc[0], cc[1], cc[2]), "soil": true}
	if k.begins_with(GameState.TOOL_PREFIX):
		var tn: String = GameState.TOOL_NAMES.get(k.trim_prefix(GameState.TOOL_PREFIX), k)
		return {"name": tn, "short": tn, "tint": Color(0.62, 0.55, 0.48), "soil": true, "tool": true}
	if k.begins_with(GameState.SOIL_PREFIX):
		var sd := _state.get_soil(StringName(k.trim_prefix(GameState.SOIL_PREFIX)))
		var nm := sd.display_name.split(" (")[0] if sd else k
		return {"name": sd.display_name if sd else k, "short": nm, "tint": sd.tint if sd else Color.GRAY, "soil": true}
	var d := _state.get_def(key)
	var nm2 := d.display_name.split(" (")[0] if d else k
	return {"name": d.display_name if d else k, "short": nm2.replace("기본 꽃 ", "꽃 "), "tint": d.tint if d else Color.WHITE, "soil": false}


## 핫바 칸에 넣을 짧은 이름: 마지막 낱말 ('이끼 비료' → '비료'). 한 글자면 앞 낱말까지 —
## 예전엔 '벌레 쫓는 물' 이 '물' 로만 보여 물뿌리개의 물과 헷갈렸어요 (2026-12-17)
static func _last_word(nm: String) -> String:
	var w := nm.split(" ")
	return w[-2] + " " + w[-1] if w.size() > 1 and w[-1].length() < 2 else w[-1]


func _slot(tint: Color, selected: bool, square: bool, alpha := -1.0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	var a := alpha if alpha >= 0.0 else (0.95 if selected else 0.62)
	b.bg_color = Color(tint.r, tint.g, tint.b, a)
	b.set_corner_radius_all(6 if square else 16)
	b.content_margin_left = 4
	b.content_margin_right = 4
	b.content_margin_top = 4
	b.content_margin_bottom = 4
	if selected:
		b.border_color = Color(1, 1, 1, 0.98)
		b.set_border_width_all(3)
		b.expand_margin_top = 4
	return b


var _nb_button: Button
var _last_quests: QuestManager
var _hint_ver := 0
var _prompt_raw := ""
var _prompt_enabled := false


func set_prompt(text: String, enabled: bool, progress := -1.0) -> void:
	var on := text != ""
	_prompt_bar.visible = on and progress >= 0.0
	if progress >= 0.0:
		_prompt_bar.value = progress
	_prompt_panel.visible = on
	_marker_on = false   # 대상이 있으면 바로 뒤에 set_marker() 가 켜요 — 예전엔 낚시·맑게 하기 때 마지막 대상 위에 세모가 남았어요 (2026-12-18)
	_button.visible = on and _touch
	_button.disabled = not enabled
	_prompt_raw = text
	_prompt_enabled = enabled
	if on:
		_write_prompt()


## 상호작용 안내 글 = 지금 입력 장치의 버튼 이름 + 할 일
func _write_prompt() -> void:
	var key := "" if _touch else ("[%s] " % InputHints.key("interact") if _prompt_enabled else "")
	_fit_prompt(key + _prompt_raw)
	_prompt.add_theme_color_override("font_color", Color(1, 1, 1) if _prompt_enabled else Color(1, 1, 1, 0.65))


var _prompt_room := -1.0


## 안내가 화면보다 길면 줄을 바꿔요 — 예전엔 폰 세로 화면(너비 450)에서 '자라는 중 45% · 흙이 잘 맞아요 · 제철 · …' 처럼
## 긴 안내의 앞뒤가 화면 밖으로 잘렸어요 (2026-12-20). 매 프레임 불려서 글·화면 너비가 그대로면 넘어가요
func _fit_prompt(text: String) -> void:
	var room := get_viewport().get_visible_rect().size.x - 24.0 - 24.0   # 화면 가장자리 12 · 상자 안쪽 여백 12 씩
	if text == _prompt.text and room == _prompt_room:
		return
	_prompt.text = text
	_prompt_room = room
	var font := _prompt.get_theme_font("font")
	var wrap := font != null and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x > room
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	_prompt.custom_minimum_size.x = room if wrap else 0.0


## 지금 할 일 표시 (퀘스트가 바뀔 때마다)
func refresh_quest(q: QuestManager) -> void:
	_last_quests = q
	var cur := q.current()
	if cur.is_empty():
		_quest_panel.visible = false
		return
	# 단계는 순서 없이 끝나요 → 체크리스트로 보여 줘요
	var steps: Array = cur.get("steps", [])
	var done := 0
	var lines := PackedStringArray()
	for st in steps:
		var ok := q.step_done(st)
		if ok:
			done += 1
		var t := String(st.get("text", ""))
		if int(st.get("count", 1)) > 1 and not ok:
			t += " %d/%d" % [q.step_progress(st), int(st.get("count", 1))]
		lines.append(("[v] " if ok else "[  ] ") + t)
	var key := "%s/%d/%d" % [cur.get("id", ""), done, q.completed.size()]
	if _last_quest_key != "" and key != _last_quest_key:
		# 단계를 마쳤어요: 살짝 반짝
		Sfx.play("step_done")
		_quest_panel.modulate = Color(0.75, 1.0, 0.75)
		var tw := _quest_panel.create_tween()
		tw.tween_property(_quest_panel, "modulate", Color(1, 1, 1), 0.8)
	_last_quest_key = key
	_quest_panel.visible = true
	var more := q.active().size() - 1
	_quest_title.text = "%s · %s%s" % ["튜토리얼" if cur.get("kind", "") == "tutorial" else "이야기", cur.get("title", ""), ("  (+%d)" % more) if more > 0 else ""]
	_quest_step.text = "\n".join(lines)
	var st2 := q.current_step()
	var hint := InputHints.fill(String(st2.get("hint_touch", st2.get("hint", ""))) if _touch else String(st2.get("hint", "")))
	_quest_hint.text = hint
	_quest_hint.visible = hint != ""


func set_hud_visible(on: bool) -> void:
	for c in get_children():
		if c is Control:
			(c as Control).visible = on


## 수첩이나 일시정지 메뉴가 화면을 덮고 있는지 (main.gd set_pause 가 정해요) — 그동안 알림 시간을 멈춰요
var covered := false


func is_touch() -> bool:
	return _touch


func set_marker(world_pos: Vector3) -> void:
	_marker_pos = world_pos
	_marker_on = true


## 저절로 일어난 소식: 다른 알림이 떠 있으면 끝날 때까지 기다렸다가 보여 줘요.
## 예전엔 깬 직후 핀 꽃의 알림이 아침 알림(날짜·비·밤사이 소식)을 덮고, 새 꽃 기록은 바로 뒤의 물 주기 알림에 덮였어요 (2026-12-17)
## topic: 같은 종류 소식이 이미 기다리면 새것으로 바꿔요 · still_true: 보여 줄 차례에 아직 맞는 말인지(false 면 그냥 넘어가요) —
## 예전엔 쉬지 않고 밭일을 하면 소식이 하루 넘게 밀려서, 이미 끝낸 일을 '새 할 일' 이라 하거나 집에 들어온 뒤에
## '공기가 탁해서 걸음이 무거워요' 가 떴어요 (2026-12-20)
func toast_news(text: String, seconds := 3.0, topic := "", still_true := Callable()) -> void:
	if topic != "":
		_news = _news.filter(func(n): return n[2] != topic)
	if _toast_t <= 0.0 and _news.is_empty():
		toast(text, seconds)
		_news_now = [text, seconds, topic, still_true]
	elif not _news.any(func(n): return n[0] == text) and not (_toast_t > 0.0 and not _news_now.is_empty() and _news_now[0] == text):
		_news.append([text, seconds, topic, still_true])


## 안 봐도 되는 소식: 다른 알림이 떠 있으면 그냥 넘어가요
func toast_if_idle(text: String, seconds := 3.0) -> void:
	if _toast_t <= 0.0 and _news.is_empty():
		toast(text, seconds)


func toast(text: String, seconds := 3.0) -> void:
	if not _news_now.is_empty() and _toast_t > 0.0 and _news_seen < NEWS_MIN_SECONDS:
		_news.push_front(_news_now)
	_news_now = []
	_news_seen = 0.0
	_toast.text = text
	_toast_t = seconds
	# 긴 알림(아침 알림에 비·푸른 땅·완성 소식이 겹칠 때 등)은 줄을 바꿔요 — 예전엔 한 줄로
	# 화면 너비를 넘어 물뿌리개 칸·할 일 상자를 덮고, 폰 세로 화면에선 양옆이 잘렸어요
	var maxw := _toast_room() - 24.0
	var font := _toast.get_theme_font("font")
	var w := 0.0
	for line in text.split("\n"):
		if font:
			w = maxf(w, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x)
	if w > maxw:
		_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_toast.custom_minimum_size.x = maxw
	else:
		_toast.autowrap_mode = TextServer.AUTOWRAP_OFF
		_toast.custom_minimum_size.x = 0.0
	_fit_toast()
	_fit_toast.call_deferred()   # 줄 바꿈한 글의 높이는 한 프레임 뒤에 정확해져요


## 알림 상자가 쓸 수 있는 가장 넓은 폭. PC 화면에선 왼쪽 위 물뿌리개·코인 칸과 오른쪽 할 일 상자 사이에 들어가게 해요 —
## 예전엔 늘 680 이라 설정 '글자·UI 크기: 크게'(1.2배)에서 1280x720 화면이면 알림이 코인 칸과 할 일 상자를 덮었어요 (2026-12-13)
func _toast_room() -> float:
	var vw := get_viewport().get_visible_rect().size.x
	var room := minf(TOAST_MAX_WIDTH, vw - 32.0)
	if _touch or _top_left == null or _quest_panel == null:
		return room   # 폰 세로 화면은 할 일 상자가 알림보다 아래에 있어요
	var cx := vw * 0.5
	var left := _top_left.get_global_rect().end.x + 10.0
	var right := (_quest_panel.get_global_rect().position.x if _quest_panel.visible else vw - 12.0) - 10.0
	var fit := 2.0 * minf(cx - left, right - cx)
	# 너무 좁아지면(아주 작은 창) 겹치더라도 읽히는 폭은 지켜요
	return clampf(fit, minf(360.0, room), room)


## 알림 상자를 글에 맞춰 가운데 위에 다시 놓아요 (줄었다 늘었다 해도 한쪽으로 밀리지 않게)
func _fit_toast() -> void:
	var sz := _toast_panel.get_combined_minimum_size()
	if _touch:
		# 폰: 할 일 상자 바로 아래 — 예전엔 늘 190 이라 안내가 세 줄이면 마지막 줄을 덮었어요 (2026-12-18)
		_toast_panel.offset_top = maxf(190.0, _quest_panel.get_global_rect().end.y + 8.0) if _quest_panel and _quest_panel.visible else 190.0
	_toast_panel.offset_left = -sz.x * 0.5
	_toast_panel.offset_right = sz.x * 0.5
	_toast_panel.offset_bottom = _toast_panel.offset_top + sz.y


## 기운 표시 (꽉 차면 숨김)
func set_hp(hp: int, max_hp: int) -> void:
	if _hp == null:
		return
	# 빈 칸은 '·' — UI 폰트에 ○ 글자가 없어 폰 웹에선 네모로 보였어요 (2026-12-14)
	_hp.text = "기운 " + "●".repeat(maxi(0, hp)) + "·".repeat(maxi(0, max_hp - hp))
	_hp_panel.visible = hp < max_hp


## 맞았을 때 화면 가장자리가 잠깐 붉어져요
func hurt_flash() -> void:
	if _hurt_rect == null:
		_hurt_rect = ColorRect.new()
		_hurt_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_hurt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hurt_rect.color = Color(0.6, 0.1, 0.08, 0.0)
		_fade.get_parent().add_child(_hurt_rect)
	_hurt_t = 0.35


## 잠들기 화면 전환: 어두워짐 → mid 콜백 → 밝아짐
## 오염된 공기 속 뿌연 정도 (0 = 맑음 ~ 1 = 아주 뿌옇게). 색은 PollutionRules 의 haze_color
func set_haze(amount: float, col: Color) -> void:
	if _haze_rect == null:
		return
	_haze_rect.visible = amount > 0.01
	var m := _haze_rect.material as ShaderMaterial
	m.set_shader_parameter("amount", clampf(amount, 0.0, 1.0))
	m.set_shader_parameter("haze_color", col)


func sleep_transition(mid: Callable) -> Tween:
	_dark += 1
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_fade, "color:a", 1.0, 0.8)
	tw.tween_callback(mid)
	tw.tween_interval(0.6)
	tw.tween_callback(func(): _dark -= 1)
	tw.tween_property(_fade, "color:a", 0.0, 0.9)
	return tw


## 화면이 어두워지는 중·어두운 동안인지 (문 드나들기·잠·쓰러짐). 이때 누른 상호작용·수첩·메뉴는 main.gd 가 무시해요
func is_dark() -> bool:
	return _dark > 0


func _process(delta: float) -> void:
	# 입력 장치가 바뀌면(키보드 ↔ 게임패드) 키 안내 글을 다시 써요
	if _hint_ver != InputHints.version:
		_hint_ver = InputHints.version
		if _nb_button and not _touch:
			_nb_button.text = "수첩 (%s)" % InputHints.key("notebook")
		if _last_quests:
			refresh_quest(_last_quests)
		# 글상자·수첩이 열려 게임이 멈춘 동안엔 상호작용 안내가 다시 안 그려져서, 예전 장치 키([Space])가
		# 남아 있었어요 → 장치가 바뀌면 바로 다시 써요 (2026-12-15)
		if _prompt_panel.visible and _prompt_raw != "":
			_write_prompt()
	if _hurt_t > 0.0:
		_hurt_t = maxf(0.0, _hurt_t - delta)
		_hurt_rect.color.a = _hurt_t * 0.6
	# 글상자(새해 돌아보기·아침 이야기 등)가 열려 있는 동안은 알림 시간을 멈춰요 — 예전엔 글상자 뒤에 가려진 채
	# 시간이 흘러, 아침 알림(날짜·비·밤사이 시든 꽃·짓기 완성)을 읽기도 전에 사라졌어요 (2026-12-12)
	var dlg := get_tree().get_first_node_in_group("dialogue_box")
	# 수첩·일시정지 메뉴도 알림을 가려요 — 예전엔 그 뒤에서 시간이 흘러, 다른 창을 보느라 저절로 멈췄다 돌아오거나
	# 아침에 바로 수첩을 열면 아침 소식이 이미 사라져 있었어요 (2026-12-18)
	var hold := (dlg != null and bool(dlg.call("is_open"))) or covered
	if _toast_t > 0.0 and not hold:
		_toast_t -= delta
		_toast_panel.modulate.a = clampf(_toast_t / 0.5, 0.0, 1.0)
		_news_seen += delta
	elif _toast_t > 0.0 and covered:
		_toast_panel.modulate.a = 1.0   # 메뉴를 연 채 생긴 알림(저장 실패)은 그대로 보이게
	elif not hold and not _news.is_empty():
		var n: Array = _news.pop_front()
		while (n[3] as Callable).is_valid() and not bool((n[3] as Callable).call()):
			if _news.is_empty():
				return _update_marker()
			n = _news.pop_front()
		toast(String(n[0]), float(n[1]))
		_news_now = n
	_update_marker()


## 대상 위 세모를 화면 자리에 맞춰요
func _update_marker() -> void:
	var cam := get_viewport().get_camera_3d()
	if _marker_on and cam and not get_tree().paused:
		var p := _marker_pos + Vector3(0, 1.1 + sin(Time.get_ticks_msec() / 250.0) * 0.08, 0)
		if cam.is_position_behind(p):
			_marker.visible = false
		else:
			_marker.visible = true
			_marker.position = cam.unproject_position(p) - _marker.size * 0.5
	else:
		_marker.visible = false


class MarkerArrow:
	extends Control
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var pts := PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w * 0.5, h)])
		draw_colored_polygon(PackedVector2Array([Vector2(1, 2), Vector2(w + 1, 2), Vector2(w * 0.5 + 1, h + 2)]), Color(0, 0, 0, 0.35))
		draw_colored_polygon(pts, Color(1, 0.95, 0.7))
