extends RefCounted
## 각성·레벨 업 축하 카드 (피그마 09 「08 · 레벨 업!」 145:169, 스위치 data/features.json `lvup_card`)
## 도감 상세에서 각성하기 / 레벨 업을 누르면 예전엔 화면 아래 알림 한 줄만 떴어요.
## 이제 그 몰랑이를 가운데 크게 + 뒤로 도는 빛살 · 떨어지는 색종이 + 「Lv.1 → Lv.2」 알약 + 새 능력 줄 + 확인.
## 확인·X 는 모두 그 몰랑이의 도감 상세로 돌아가요(다음 레벨 업을 바로 이어서 할 수 있게).
## 그림은 새 에셋 없이 코드로(빛살·색종이) + 기존 MolIcon. 저장 키 없음. [자동 결정 2026-12-09 05시]
## 쓰는 법(home_menus.open_dex_detail): if LvupCard.on(): LvupCard.open(main, t, 이전_레벨, func(): 돌아갈_창())

const MOL := preload("res://scripts/ui/mol.gd")
const MolIcon := preload("res://scripts/ui/mol_icon.gd")
const GC := preload("res://scripts/game_core.gd")


static func on() -> bool:
	return Save.feat("lvup_card", true)


## 뒤로 천천히 도는 금빛 빛살 + 바닥 빛 고리
class Rays extends Control:
	var t := 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(d: float) -> void:
		t += d
		queue_redraw()
	func _draw() -> void:
		var c := size / 2
		var r := minf(size.x, size.y) * 0.62
		var n := 14
		for i in n:
			var a := t * 0.35 + TAU * i / n
			var w := TAU / n * 0.32
			var pts := PackedVector2Array([c, c + Vector2.from_angle(a - w) * r, c + Vector2.from_angle(a + w) * r])
			draw_colored_polygon(pts, Color(1.0, 0.8, 0.32, 0.26 if i % 2 == 0 else 0.13))
		for k in 5:      # 가운데 부드러운 빛
			draw_circle(c, r * (0.55 - k * 0.09), Color(1.0, 0.9, 0.55, 0.06))
		# 바닥 빛 고리 (피그마: 몰랑이 아래 금빛 타원)
		var base := Rect2(c.x - r * 0.62, c.y + r * 0.42, r * 1.24, r * 0.26)
		draw_set_transform(Vector2(c.x, base.get_center().y), 0, Vector2(1.0, 0.21))
		draw_arc(Vector2.ZERO, r * 0.62, 0, TAU, 48, Color(1.0, 0.78, 0.36, 0.85), 10.0, true)
		draw_circle(Vector2.ZERO, r * 0.58, Color(1.0, 0.85, 0.5, 0.22))
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


## 위에서 팔랑팔랑 떨어지는 색종이 (카드를 연 뒤 약 2.4초, 그 뒤 반짝이만)
class Confetti extends Control:
	var bits: Array = []
	var t := 0.0
	const COLS := [Color("#FF8FB8"), Color("#7EF0C8"), Color("#FFD36B"), Color("#8FC7FF"), Color("#C9A8FF")]
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 26:
			bits.append({"x": rng.randf(), "y": -rng.randf() * 0.6, "v": rng.randf_range(0.22, 0.42),
				"rot": rng.randf() * TAU, "spin": rng.randf_range(-4.0, 4.0), "c": COLS[i % COLS.size()],
				"w": rng.randf_range(10, 16), "sway": rng.randf() * TAU})
	func _process(d: float) -> void:
		t += d
		for b in bits:
			b["y"] += b["v"] * d
			b["rot"] += b["spin"] * d
		queue_redraw()
	func _draw() -> void:
		for b in bits:
			var y: float = b["y"]
			if y < -0.05 or y > 1.05:
				continue
			var p := Vector2((b["x"] + sin(t * 2.0 + b["sway"]) * 0.03) * size.x, y * size.y)
			var a := clampf((1.05 - y) * 4.0, 0.0, 1.0)
			var w: float = b["w"]
			draw_set_transform(p, b["rot"], Vector2(1.0, absf(cos(t * 3.0 + b["sway"])) * 0.7 + 0.3))
			draw_rect(Rect2(-w / 2, -w * 0.3, w, w * 0.6), Color(b["c"], a))
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		for k in 6:      # 반짝이 별 (늘)
			var q := Vector2(size.x * (0.12 + 0.15 * k), size.y * (0.2 + 0.5 * fmod(k * 0.37, 1.0)))
			var s := 6.0 + 4.0 * (0.5 + 0.5 * sin(t * 3.0 + k * 1.7))
			var col := Color(1, 0.95, 0.7, 0.85)
			draw_line(q - Vector2(s, 0), q + Vector2(s, 0), col, 2.5, true)
			draw_line(q - Vector2(0, s), q + Vector2(0, s), col, 2.5, true)


## t: 숫자 몰랑이 단계 · lv0: 올리기 전 레벨(0 = 각성 전) · back: 확인·X 를 누르면 부를 것
static func open(main: Node, t: int, lv0: int, back := Callable()) -> void:
	var menus = main.get("menus")
	if menus == null:
		return
	var lv1 := lv0 + 1
	var t_open := Time.get_ticks_msec()
	# 두 번 터치 막기: 각성하기 버튼과 확인이 같은 자리라, 열자마자 들어온 두 번째 터치로 카드가 바로 닫히던 것 (0.45초 동안 무시)
	var leave := func():
		if Time.get_ticks_msec() - t_open < 450:
			return
		if back.is_valid():
			back.call()
		else:
			menus.close_sheet()
	var v: VBoxContainer = menus._sheet("각성!" if lv0 == 0 else "레벨 업!", 636)
	if back.is_valid():      # X 도 「확인」처럼 도감 상세로 (jelly_short 와 같은 방식)
		for x in v.get_child(0).get_children():
			if x is BaseButton and x.pressed.is_connected(menus.close_sheet):
				x.pressed.disconnect(menus.close_sheet)
				x.pressed.connect(leave)

	# 가운데 몰랑이 + 빛살 + 색종이 (한 칸에 겹쳐서)
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(0, 300)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.clip_contents = true
	v.add_child(stage)
	var rays := Rays.new()
	rays.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage.add_child(rays)
	var icon := MolIcon.new()
	icon.custom_minimum_size = Vector2(190, 190)
	icon.size = Vector2(190, 190)
	icon.set_who("t:%d" % t, int(Save.dex().get(str(t), {}).get("s", 0)) > 0)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.set_anchors_preset(Control.PRESET_CENTER)
	icon.offset_left = -95
	icon.offset_right = 95
	icon.offset_top = -110
	icon.offset_bottom = 80
	stage.add_child(icon)
	var conf := Confetti.new()
	conf.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage.add_child(conf)
	# 통 하고 커지는 등장
	icon.scale = Vector2.ONE * 0.4
	(func():
		if not is_instance_valid(icon):
			return
		icon.pivot_offset = icon.size / 2
		var tw := icon.create_tween()
		tw.tween_property(icon, "scale", Vector2.ONE * 1.12, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(icon, "scale", Vector2.ONE, 0.16)
		tw.tween_callback(func(): if is_instance_valid(icon): MOL.bob(icon, 5.0, 1.6))).call_deferred()

	# 「Lv.1 → Lv.2」 알약 (피그마: 어두운 유리 알약, 새 레벨은 민트 크게)
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", MOL.glass("toolbar", Vector2(36, 12)))
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(pill)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 22)
	pill.add_child(hb)
	hb.add_child(MOL.lbl("각성 전" if lv0 == 0 else "Lv.%d" % lv0, 30, MOL.CREAM, "b"))
	hb.add_child(MOL.lbl("→", 34, MOL.CREAM, "b"))
	hb.add_child(MOL.lbl("Lv.%d" % lv1, 40, MOL.MINT, "b"))

	if lv0 == 0 and Save.feat("species_reveal", true) and not Save.species(t).is_empty():
		# [사용자 요청 2026-12-09] 1차 각성 = 어떤 동물로 자랄지 알게 되는 순간
		var rv := MOL.lbl("%s 몰랑이는 %s 자라요!" % [GC.num_text(t), MOL.josa(str(Save.species(t).get("animal", "")), "으로", "로")], 30, MOL.MINT, "b")
		rv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(rv)
	var name_s := GC.num_text(t)
	var ab := MOL.lbl("숫자 몰랑이 %s · %s" % [name_s, Save.mol_abil_text(t, lv1)], 22, MOL.TEXT, "m")
	ab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ab.custom_minimum_size.x = 540
	v.add_child(ab)
	var inc := MOL.lbl("섬 젤리 시간당 +%s" % Save.farm_gain_text(t, lv1), 22, MOL.AMBER, "b")
	v.add_child(inc)

	var ok: Button = menus._jbtn("확인", "mint", 30)
	ok.custom_minimum_size.y = 96
	ok.pressed.connect(leave)
	v.add_child(ok)
