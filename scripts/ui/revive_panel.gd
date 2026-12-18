extends Control
## 「섬 살리기」 창: 아래에만 떠서 위로 섬이 보여요. 누르면(꾹 누르면 계속) 배양관에 젤리를 부어요 (스위치 revive) [사용자 결정 2026-12-17]
## 단계가 오르면 섬에서 이끼·버섯 불·덩굴이 자라고(main.revive_show) 보상이 떠요.

const UI := preload("res://scripts/ui/jelly.gd")
const Store := preload("res://scripts/ui/store_art.gd")
const Card := preload("res://scripts/ui/revive_card.gd")
const JellyShort := preload("res://scripts/ui/jelly_short.gd")
const W := 640.0
const H := 384.0
const WAIT_UP := 1.5      # 단계가 오른 뒤 섬이 바뀌는 걸 보는 시간(초)

var main
var box: Control
var head: Label
var look: Label
var num: Label
var bar: ProgressBar
var rw_pic: Control
var rw: Label
var btn: Button
var btn_l: Label
var _hold := -1.0      # 누르고 있은 시간 (-1 = 안 누름)
var _wait := 0.0       # 섬이 바뀌는 동안 못 부어요
var _busy_drop := 0


static func open(m) -> void:
	var menus = m.menus
	menus.close_sheet()
	Snd.sfx("ui_open")
	var p = load("res://scripts/ui/revive_panel.gd").new()
	p.main = m
	p.name = "RevivePanel"
	menus.ui.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.offset_left = -2000
	p.offset_right = 2000
	p.mouse_filter = Control.MOUSE_FILTER_STOP      # 섬을 누르면 닫혀요
	menus.sheet = p
	m.hud_blocks.append(p)
	p._build()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
		main.menus.close_sheet()


func _exit_tree() -> void:
	if main and is_instance_valid(main):
		main.revive_fill(Save.Revive.level())


func _build() -> void:
	box = Control.new()
	UI.place(self, box, 0, 0, W, H)
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	Store.plate(box, false, 46.0)
	head = UI.label(box, "", 90, 14, W - 180, 54, 38)
	look = UI.label(box, "", 30, 68, W - 60, 42, 28, Color("#b9ffe9"))
	bar = Card.make_bar()
	UI.place(box, bar, 46, 122, W - 92, 40)
	num = UI.label(box, "", 46, 120, W - 92, 43, 27)
	num.add_theme_color_override("font_outline_color", Color("#c7d5e4"))
	num.add_theme_constant_override("outline_size", 8)
	rw = UI.label(box, "", 150, 176, W - 190, 70, 28, Color("#ffe9a3"))
	rw.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn = UI.hit(box, "젤리 붓기", 60, 262, W - 120, 100, Callable(self, "_noop"))
	btn.name = "PourButton"
	btn.set_meta("coach", "pour")
	Store.plate(btn, true, 50.0)
	var jp := TextureRect.new()
	jp.texture = main._jelly_icon()
	jp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	jp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	UI.place(btn, jp, 64, 12, 80, 76)
	btn_l = UI.label(btn, "", 140, 0, W - 120 - 190, 100, 38, UI.DARK)
	btn.button_down.connect(func():
		_hold = 0.0
		_pour())
	btn.button_up.connect(func(): _hold = -1.0)
	var x := UI.hit(box, "닫기", W - 78, 8, 68, 68, main.menus.close_sheet)
	UI.label(x, "✕", 0, 0, 68, 68, 34, Color("#d8ccff"))
	resized.connect(_fit)
	_fit()
	_paint()
	main.revive_fill(Save.Revive.level())
	box.position.y += 60
	box.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(box, "position:y", box.position.y - 60, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(box, "modulate:a", 1.0, 0.16)


func _noop() -> void:
	pass


func _fit() -> void:
	var dock: float = 184.0 * main._dock_scale() + 34.0      # 아래 탭 바로 위
	var k: float = minf(1.0, minf((size.x - 4000.0 - 24.0) / W, (size.y - dock) * 0.46 / H))
	box.scale = Vector2.ONE * maxf(0.3, k)
	box.position = Vector2((size.x - W * box.scale.x) * 0.5, size.y - dock - H * box.scale.y)


func _paint() -> void:
	var R = Save.Revive
	var n: int = R.steps().size()
	UI.set_label(head, "섬 살리기  %d / %d" % [R.step(), n], 38)
	if rw_pic:
		rw_pic.queue_free()
		rw_pic = null
	if R.done():
		UI.set_label(look, "섬이 완전히 살아났어요!", 28)
		bar.value = 1.0
		UI.set_label(num, "다 채웠어요", 27)
		UI.set_label(rw, "무한 모드 원이 끝까지 올라갔어요", 28)
		UI.set_label(btn_l, "다 살렸어요", 38)
		btn.disabled = true
		btn.modulate = Color(0.75, 0.75, 0.85)
		return
	var r: Dictionary = R.steps()[R.step()]
	var lk: String = main.revive_look(R.step())      # 이번 단계를 채우면 생기는 것 (없으면 data 의 글)
	UI.set_label(look, lk if lk != "" else str(r.get("look", "")), 28)
	bar.value = float(R.poured()) / maxf(1.0, R.cost())
	UI.set_label(num, "젤리 %s / %s" % [main._comma(R.poured()), main._comma(R.cost())], 27)
	var k := str(r.get("item", ""))
	if k != "" and not (R._e().get("keep", []) as Array).has(k):
		rw_pic = UI.art(box, k, 62, 172, 78, 78)
		UI.set_label(rw, "%s 열림!" % Card.Games[k], 32)
	elif k != "":
		rw_pic = UI.art(box, k, 62, 172, 78, 78)
		UI.set_label(rw, "%s +3개" % Card.Games[k], 32)
	else:
		var up := Lift.new()
		rw_pic = UI.place(box, up, 62, 172, 78, 78)
		UI.set_label(rw, "무한 모드 원이 조금 올라가요" + ("\n섬 젤리 +%d%%" % int(Save._gv("revive_pct")) if Save.econ2() else ""), 28)
	var c: int = R.chunk()
	UI.set_label(btn_l, "젤리 붓기  %s" % main._comma(c if c > 0 else ceili(R.cost() / 5.0)), 38)


## 원이 올라가는 그림 (점선 자리 → 위로 화살표 → 원)
class Lift extends Control:
	func _draw() -> void:
		var r := size.x * 0.2
		var c := Vector2(size.x * 0.36, size.y * 0.3)
		for i in 10:
			draw_arc(c + Vector2(0, size.y * 0.42), r, TAU * i / 10.0, TAU * (i + 0.5) / 10.0, 5, Color(1, 1, 1, 0.5), 3.0, true)
		draw_circle(c, r, Color("#ff8fb8"), true, -1, true)
		draw_arc(c, r, 0, TAU, 32, Color.WHITE, 3.0, true)
		var x := size.x * 0.76
		draw_line(Vector2(x, size.y * 0.82), Vector2(x, size.y * 0.24), Color("#ffe9a3"), 7.0, true)
		draw_polyline(PackedVector2Array([Vector2(x - 13, size.y * 0.4), Vector2(x, size.y * 0.2), Vector2(x + 13, size.y * 0.4)]), Color("#ffe9a3"), 7.0, true)


func _process(dt: float) -> void:
	if _wait > 0.0:
		_wait -= dt
		if _wait <= 0.0:
			_paint()
			main.revive_fill(Save.Revive.level())
			btn.modulate = Color.WHITE
		return
	if _hold >= 0.0:
		_hold += dt
		if _hold > 0.42:      # 꾹 누르면 계속 부어요
			_hold -= 0.2
			_pour()


func _pour() -> void:
	if _wait > 0.0 or Save.Revive.done():
		return
	var R = Save.Revive
	var o: Dictionary = R.pour()
	if int(o["n"]) <= 0:
		_hold = -1.0
		Snd.sfx("ui_error")
		var left: int = R.cost() - R.poured()
		if JellyShort.on():
			JellyShort.open(main, left, "섬 살리기", main.open_revive)
		else:
			main.toast_top("젤리가 %d개 모자라요" % left)
		return
	Save.jelly_seen = int(Save.d["jelly"])
	main.jelly_btn.text = main._cur_text(int(Save.d["jelly"]))
	if main.island_home:
		main.island_home.refresh()
	Save.buzz(12)
	_drops()
	var up: bool = o["up"]
	var need: int = int(o["row"]["cost"]) if up else R.cost()
	var have: int = need if up else R.poured()
	main.sfx_tone("pour", 420 + 380.0 * have / need, 620 + 420.0 * have / need, 0.1, 0.08)
	UI.set_label(num, "젤리 %s / %s" % [main._comma(have), main._comma(need)], 27)
	bar.create_tween().tween_property(bar, "value", float(have) / need, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	main.revive_fill(float(have) / need)
	if not up:
		var c: int = R.chunk()
		if c > 0:
			UI.set_label(btn_l, "젤리 붓기  %s" % main._comma(c), 38)
		return
	_hold = -1.0
	_wait = WAIT_UP
	btn.modulate = Color(0.7, 0.72, 0.85)
	var row: Dictionary = o["row"]
	var k := str(row.get("item", ""))
	var msg := "무한 모드 원이 올라갔어요!"
	if k != "":
		if (R._e().get("keep", []) as Array).has(k):      # 예전에 스테이지로 이미 연 아이템이면 대신 가방에
			Save.d["bag"][k] = Save.bag_count(k) + 3
			Save.save()
			msg = "%s 3개를 받았어요!" % Card.Games[k]
		else:
			msg = "%s 열렸어요! 무한 모드에서 써 봐요" % Mol.josa(Card.Games[k], "이", "가")
	UI.set_label(head, "섬 살리기  %d / %d" % [R.step(), R.steps().size()], 38)
	UI.set_label(rw, msg, 28)
	rw.pivot_offset = rw.size * 0.5
	rw.scale = Vector2.ONE * 1.15
	rw.create_tween().tween_property(rw, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	main.sfx_tone("ui_reward", 660, 1320, 0.16, 0.12)
	Save.buzz(40)
	_wait = 99.0      # 카메라가 새 물체를 보여 주고 돌아올 때까지
	await main.revive_show()
	_wait = 0.25


## 젤리 방울이 배양관으로 날아가요
func _drops() -> void:
	var inv := get_global_transform_with_canvas().affine_inverse()
	var to: Vector2 = inv * main.get_viewport().get_canvas_transform().affine_inverse() * main.revive_spot()
	var from: Vector2 = inv * (btn.get_global_transform_with_canvas() * Vector2(100, 30))
	for i in 3:
		if _busy_drop > 12:
			return
		var d := TextureRect.new()
		d.texture = main._jelly_icon()
		d.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		d.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var sz := 40.0 - i * 6.0
		UI.place(self, d, from.x - sz / 2, from.y - sz / 2, sz, sz)
		d.visible = false
		_busy_drop += 1
		var mid := (from + to) * 0.5 + Vector2(randf_range(-60, 60), -150)
		var tw := d.create_tween()
		tw.tween_interval(i * 0.05)
		tw.tween_callback(d.show)
		tw.tween_method(func(t: float):
			d.position = from.lerp(mid, t).lerp(mid.lerp(to, t), t) - d.size * 0.5, 0.0, 1.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_callback(func():
			_busy_drop -= 1
			d.queue_free())
