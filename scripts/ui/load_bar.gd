extends Control
## 공용 로딩 막대 [사용자 요청 2026-12-09] — 디렉터가 준 로딩바 시트에서 오린 그림(assets/ui/loadbar/)
## track.png 바깥 유리 틀(1018×146, 안쪽 길 x 34~985 · y 31~99) · fill.png 파랑→초록 채움(853×94) · glow.png 끝 반짝 · tip.png 팁 상자
## 모든 로딩 막대가 이걸 써요(로딩 화면 · 웹 첫 화면은 export_presets.cfg 의 같은 그림). 늘 부모 가운데에 놓여요.
## 쓰는 법: var lb := LoadBar.new(); parent.add_child(lb); lb.setup(폭); lb.set_ratio(0.75)

const D := "res://assets/ui/loadbar/"
const TW := 1018.0
const TH := 146.0
const CH := Rect2(34, 31, 951, 68)     # 안쪽 길 (그림 픽셀)
const TIPS := ["몰랑이들과 함께 퍼즐을 맞춰 보세요!", "같은 숫자 몰랑이를 던져서 합쳐요", "데려오면 어떤 동물로 자랄지 알 수 있어요", "섬의 몰랑이들이 젤리를 모아 와요", "오늘의 판은 하루에 한 번!"]

var k := 1.0
var inner := Control.new()      # 그림 픽셀 좌표로 그리고 통째로 줄여요
var fill: TextureProgressBar
var glow: TextureRect
var pct: Label
var title: Label
var tip_l: Label
var _w := 340.0
var _t := 0.0


func setup(width: float, show_title := true, show_tip := true, title_text := "로딩 중") -> void:
	_w = width
	k = width / TW
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(width, TH * k)
	size = custom_minimum_size
	inner.mouse_filter = MOUSE_FILTER_IGNORE
	inner.scale = Vector2.ONE * k
	inner.size = Vector2(TW, TH)
	add_child(inner)
	var tr := NinePatchRect.new()
	tr.texture = load(D + "track.png")
	tr.patch_margin_left = 80
	tr.patch_margin_right = 80
	tr.size = Vector2(TW, TH)
	tr.mouse_filter = MOUSE_FILTER_IGNORE
	inner.add_child(tr)
	fill = TextureProgressBar.new()
	fill.texture_progress = load(D + "fill.png")
	fill.nine_patch_stretch = true
	fill.stretch_margin_left = 70
	fill.stretch_margin_right = 70
	fill.min_value = 0
	fill.max_value = 1000
	fill.position = CH.position + Vector2(0, -2)
	fill.size = CH.size + Vector2(0, 4)
	fill.mouse_filter = MOUSE_FILTER_IGNORE
	inner.add_child(fill)
	glow = TextureRect.new()
	glow.texture = load(D + "glow.png")
	glow.size = Vector2(150, 150)
	glow.mouse_filter = MOUSE_FILTER_IGNORE
	inner.add_child(glow)
	var font: Font = load("res://assets/fonts/Jua-Regular.ttf")
	pct = Label.new()
	pct.add_theme_font_override("font", font)
	pct.add_theme_font_size_override("font_size", 64)
	pct.add_theme_color_override("font_color", Color("#c9fff0"))
	pct.add_theme_color_override("font_outline_color", Color("#0c5c5a"))
	pct.add_theme_constant_override("outline_size", 14)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pct.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pct.position = CH.position + Vector2(0, -6)
	pct.size = CH.size + Vector2(0, 12)
	pct.mouse_filter = MOUSE_FILTER_IGNORE
	inner.add_child(pct)
	if show_title:
		title = Label.new()
		title.text = title_text
		title.add_theme_font_override("font", font)
		title.add_theme_font_size_override("font_size", 84)
		title.add_theme_color_override("font_color", Color.WHITE)      # 시안: 흰 글자 + 은은한 어두운 테두리 (풀밭 위에서도 읽히게)
		title.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.22, 0.55))
		title.add_theme_constant_override("outline_size", 20)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.position = Vector2(0, -130)
		title.size = Vector2(TW, 120)
		title.mouse_filter = MOUSE_FILTER_IGNORE
		inner.add_child(title)
	if show_tip:
		var tp := NinePatchRect.new()
		tp.texture = load(D + "tip.png")
		tp.patch_margin_left = 60
		tp.patch_margin_right = 60
		tp.patch_margin_top = 40
		tp.patch_margin_bottom = 40
		tp.size = Vector2(TW - 120, 130)
		tp.position = Vector2(60, TH + 24)
		tp.self_modulate = Color(0.52, 0.48, 0.8, 0.95)      # [자동 결정 2026-12-16 06시] 폴드처럼 밝은 풀밭 위에 오면 흰 글이 안 읽혀서 상자만 짙게 (예전: modulate 흰색 0.85 — 글자까지 옅어짐)
		tp.mouse_filter = MOUSE_FILTER_IGNORE
		inner.add_child(tp)
		tip_l = Label.new()
		tip_l.text = "TIP: " + TIPS[randi() % TIPS.size()]
		tip_l.add_theme_font_override("font", font)
		tip_l.add_theme_font_size_override("font_size", 44)
		tip_l.add_theme_color_override("font_color", Color.WHITE)
		tip_l.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.22, 0.85))
		tip_l.add_theme_constant_override("outline_size", 12)
		tip_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tip_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tip_l.size = tp.size
		tip_l.mouse_filter = MOUSE_FILTER_IGNORE
		tp.add_child(tip_l)
	set_ratio(0.0)
	set_process(show_title)


## 부모 폭 가운데에 (y 는 그대로) — 부모 크기가 바뀌어도 다시 가운데
func center_in(parent_w: float, y: float) -> void:
	position = Vector2(roundf((parent_w - _w) * 0.5), y)


func set_ratio(r: float) -> void:
	r = clampf(r, 0.0, 1.0)
	fill.value = r * 1000.0
	var fw := CH.size.x * r
	fill.visible = fw > 24
	glow.visible = fw > 60
	glow.position = Vector2(CH.position.x + fw - 92, CH.position.y - 58)
	pct.text = "%d%%" % roundi(r * 100.0)


func _process(dt: float) -> void:
	_t += dt
	if title:
		var n := int(_t * 2.5) % 4
		title.text = title.text.trim_suffix("...").trim_suffix("..").trim_suffix(".") + ".".repeat(n)
	if glow and glow.visible:
		glow.modulate.a = 0.7 + 0.3 * sin(_t * 5.0)
