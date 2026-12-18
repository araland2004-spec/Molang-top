extends Button
## 홈 섬 위 「젤리 모으기」 막대 (로드맵 F2-1, 스위치 data/features.json `farm_bar`)
## 쌓인 젤리 · 시간당 수입 · 가득 찰 때까지 남은 시간을 보여 주고, 누르면 받아요.
## 받으면 젤리 몇 알이 날아가 위 젤리 칩에 쏙 들어가요(+ ui_reward 소리).
## [자동 결정 2026-12-07 04시] 각성한 몰랑이가 없으면(시간당 0) 막대를 숨겨요 — 예전 농장 버튼과 같은 조건.
## 쓰는 법(main.gd): var fb = FarmBar.new(); fb.setup(main, jelly_chip); 1초마다 fb.refresh()

const MOL := preload("res://scripts/ui/mol.gd")
const GC := preload("res://scripts/game_core.gd")

var main: Node          # main.gd (토스트·소리·흔들기)
var target: Control     # 젤리가 날아갈 곳(위 젤리 칩)
var title_lbl: Label
var sub_lbl: Label
var get_lbl: Label
var bar: TextureProgressBar
var icon_rect: TextureRect
var _busy := false


func setup(m: Node, jelly_chip: Control) -> void:
	main = m
	target = jelly_chip
	focus_mode = Control.FOCUS_NONE
	text = ""
	var st := MOL.tex9("kit:tw_btn_mint", 50, 44, 50, 50, Vector2(26, 12))
	st.content_margin_bottom = 20
	for k in ["normal", "hover", "focus", "pressed", "hover_pressed", "disabled"]:
		add_theme_stylebox_override(k, st)
	custom_minimum_size = Vector2(560, 124)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	MOL.press(self, "soft")

	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 26
	row.offset_right = -22
	row.offset_top = 10
	row.offset_bottom = -20
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)

	icon_rect = TextureRect.new()
	icon_rect.texture = MOL.art("cur_jelly", 56)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.custom_minimum_size = Vector2(56, 56)
	icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon_rect)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	title_lbl = MOL.lbl("", 25, MOL.MINT_TEXT, "b")
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(title_lbl)
	sub_lbl = MOL.lbl("", 19, MOL.MINT_TEXT, "m")
	sub_lbl.modulate.a = 0.85
	sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(sub_lbl)
	bar = MOL.bar("mint", 0.0, 22)
	col.add_child(bar)

	get_lbl = MOL.lbl("받기", 24, MOL.CREAM, "b")
	get_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	get_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	get_lbl.custom_minimum_size = Vector2(96, 60)
	get_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var gsb := MOL.sb(MOL.MINT_TEXT, Color(0, 0, 0, 0), 30, Vector2(14, 6), 0)
	get_lbl.add_theme_stylebox_override("normal", gsb)
	get_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(get_lbl)

	pressed.connect(_collect)
	refresh()


static func _hm(sec: float) -> String:
	var m := int(ceil(sec / 60.0))
	if m < 60:
		return "%d분" % maxi(m, 1)
	var h := m / 60
	m = m % 60
	return ("%d시간" % h) if m == 0 else ("%d시간 %d분" % [h, m])


static func _n(v: int) -> String:
	return GC.big_text(v)


## 1초마다 불러요. 보일지 말지는 main 이 정해요(홈일 때만) — 여기선 글·막대만
func refresh() -> void:
	var rate: int = Save.farm_rate()
	if rate <= 0:
		return
	if not Save.d.has("farm_t"):
		Save.d["farm_t"] = Time.get_unix_time_from_system()
	var p: int = Save.farm_pending()
	var cap_h: float = Save.farm_cap_h()
	var cap := int(Save.farm_rate_f() * cap_h)      # 받는 양(farm_pending)과 같은 식 — 올림한 시간당으로 세면 초반에 상한이 부풀어 보여요
	var now := Time.get_unix_time_from_system()
	var el := clampf(now - float(Save.d.get("farm_t", now)), 0.0, cap_h * 3600.0)
	var left := cap_h * 3600.0 - el
	var full := left <= 0.5
	title_lbl.text = "젤리 모으기  %s / %s" % [_n(p), _n(cap)]
	if full:
		sub_lbl.text = "가득 찼어요! 받아야 다시 모여요"
	else:
		sub_lbl.text = "%s · 가득까지 %s" % [Save.farm_rate_label(_n(rate)), _hm(left)]
	bar.value = clampf(el / (cap_h * 3600.0), 0.0, 1.0) * 1000.0
	get_lbl.modulate.a = 1.0 if p > 0 else 0.45
	if full and not _busy:
		_pulse()


func _pulse() -> void:
	if get_lbl.has_meta("tw"):
		return
	get_lbl.set_meta("tw", true)
	get_lbl.pivot_offset = get_lbl.size / 2
	var tw := get_lbl.create_tween()
	tw.tween_property(get_lbl, "scale", Vector2.ONE * 1.12, 0.25)
	tw.tween_property(get_lbl, "scale", Vector2.ONE, 0.25)
	tw.finished.connect(func(): get_lbl.remove_meta("tw"))


func _collect() -> void:
	if _busy:
		return
	var n: int = Save.farm_collect()
	if n <= 0:
		if main and main.has_method("_toast"):
			main._toast("아직 모인 젤리가 없어요 · %s개" % Save.farm_rate_label(_n(Save.farm_rate())))
		refresh()
		return
	give_fx(n)


## 받은 젤리 연출(소리·진동·토스트·날아가는 알). 오프라인 보상 창(offline_popup.gd)도 이걸 불러요
func give_fx(n: int) -> void:
	_busy = true
	if main and main.has_method("sfx_tone"):
		main.sfx_tone("ui_reward", 660, 1320, 0.12, 0.12)
	Save.buzz(30)
	if main and main.has_method("_toast"):
		main._toast("몰랑이들이 젤리 %s개를 벌어 왔어요!" % _n(n))
	_fly(n)
	refresh()


## 젤리 알이 막대 아이콘에서 위 젤리 칩으로 날아가요 (끝나면 칩 숫자가 올라가요)
func _fly(n: int) -> void:
	var layer: Control = get_parent()
	while layer and layer.get_parent() is Control:
		layer = layer.get_parent()
	if layer == null or not is_instance_valid(target):
		_busy = false
		return
	var from := icon_rect.get_global_rect().get_center() - layer.get_global_rect().position
	var to := target.get_global_rect().position - layer.get_global_rect().position + Vector2(36, target.size.y / 2)
	if main and is_instance_valid(main.island_home):
		var home = main.island_home
		if is_instance_valid(home.jelly_icon):
			to = home.jelly_icon.get_global_rect().get_center() - layer.global_position
		if home.v2 and is_instance_valid(home.v2.bubble):
			from = home.v2.bubble.get_global_rect().get_center() - layer.global_position
	var cnt := clampi(3 + int(log(float(n)) / log(10.0)) * 2, 3, 9)
	for i in cnt:
		var j := TextureRect.new()
		j.texture = icon_rect.texture
		j.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		j.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		j.size = Vector2(44, 44)
		j.pivot_offset = j.size / 2
		j.mouse_filter = Control.MOUSE_FILTER_IGNORE
		j.position = from - j.size / 2
		layer.add_child(j)
		var mid := from.lerp(to, 0.45) + Vector2(randf_range(-120, 120), randf_range(-60, 40))
		var d := 0.06 * i
		var tw := j.create_tween()
		tw.tween_interval(d)
		tw.tween_method(func(t: float):
			if not is_instance_valid(j):
				return
			var a := from.lerp(mid, t)
			var b := mid.lerp(to, t)
			j.position = a.lerp(b, t) - j.size / 2
			j.scale = Vector2.ONE * lerpf(1.1, 0.6, t), 0.0, 1.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_callback(j.queue_free)
	var done := create_tween()
	done.tween_interval(0.55 + 0.06 * cnt)
	done.tween_callback(func():
		_busy = false
		if main and "hud_t" in main:
			main.hud_t = 0.0)
