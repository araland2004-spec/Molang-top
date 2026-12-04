extends Control
## 시작 로딩 화면: 스플래시 그림 + 금색 진행바. 홈(main.tscn)을 실제로 불러오는 진행률을 보여줘요.

const NEXT := "res://scenes/main.tscn"
const TIPS := ["몰랑이들을 깨우는 중", "섬에 구름 띄우는 중", "젤리 말랑하게 만드는 중", "숫자 몰랑이 줄 세우는 중"]

var bar: TextureProgressBar
var pct: Label
var shown := 0.0
var t := 0.0
var done: PackedScene


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#8FCDEB")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var sp := TextureRect.new()
	sp.texture = load("res://assets/launch/splash.png")
	sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	sp.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(sp)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	box.offset_left = -300
	box.offset_right = 300
	box.offset_top = -210
	box.offset_bottom = -90
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	bar = TextureProgressBar.new()
	bar.texture_under = load("res://assets/launch/gold_track.png")
	bar.texture_progress = load("res://assets/launch/gold_fill.png")
	bar.nine_patch_stretch = true
	bar.stretch_margin_left = 40
	bar.stretch_margin_right = 40
	bar.max_value = 100
	bar.custom_minimum_size = Vector2(600, 67)
	box.add_child(bar)
	pct = Mol.lbl("", 26, Color("#FFF5E5"), "b")
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pct.add_theme_color_override("font_outline_color", Color("#12363C"))
	pct.add_theme_constant_override("outline_size", 8)
	box.add_child(pct)
	ResourceLoader.load_threaded_request(NEXT)


func _process(delta: float) -> void:
	t += delta
	var prog: Array = []
	var st := ResourceLoader.load_threaded_get_status(NEXT, prog)
	var real := 100.0 * (float(prog[0]) if prog.size() > 0 else 0.0)
	if st == ResourceLoader.THREAD_LOAD_LOADED:
		real = 100.0
		if done == null:
			done = ResourceLoader.load_threaded_get(NEXT)
	elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		set_process(false)
		get_tree().change_scene_to_file(NEXT)
		return
	# 실제 진행률을 따라가되 너무 빨리 끝나도 0.9초는 보여줘요
	var cap := minf(real, 30.0 + t * 90.0)
	shown = move_toward(shown, cap, delta * 140.0)
	bar.value = shown
	bar.visible = shown > 1.0
	pct.text = "%s... %d%%" % [TIPS[int(t / 0.9) % TIPS.size()], int(shown)]
	if done and shown >= 99.5 and t > 0.9:
		set_process(false)
		get_tree().change_scene_to_packed(done)
