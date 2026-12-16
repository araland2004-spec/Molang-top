extends Button
## 홈 「다음 아이템까지」 큰 칸 (스위치 revive) [사용자 결정 2026-12-17 「퀘스트 부분을 크게 — 아이템 해금까지 얼마나 남았는지」]
## 왼쪽 = 다음에 열리는 아이템 그림, 오른쪽 = 「뿅망치 열기까지」 + 부은 젤리 막대. 누르면 배양관에 젤리 붓는 창.

const UI := preload("res://scripts/ui/jelly.gd")
const Store := preload("res://scripts/ui/store_art.gd")
const Games := {"shake": "흔들기", "undo": "되돌리기", "hammer": "뿅망치", "tilt": "기울이기", "x2": "×2 별"}

var main
var ic: Control
var title: Label
var num: Label
var bar: ProgressBar
var go: Label
var _s := 1.0
var _key := "-"


static func on() -> bool:
	return Save.Revive.on()


static func height(s: float) -> float:
	return 112.0 * s


static func attach(v2: Control, m, x: float, y: float, w: float, s: float) -> Button:
	var b := new()
	b.name = "ReviveCard"
	b.main = m
	b._s = s
	var h := height(s)
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	UI.place(v2, b, x, y, w, h)
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.pivot_offset = b.size * 0.5
	Store.plate(b, false, 34.0 * s)
	b.button_down.connect(func(): b.scale = Vector2.ONE * 0.975)
	b.button_up.connect(func(): b.scale = Vector2.ONE)
	b.pressed.connect(func(): m.open_revive())
	var tx := 112.0 * s
	var tw := w - tx - 24.0 * s
	b.title = UI.label(b, "", tx, 10 * s, tw, 44 * s, int(31 * s))
	b.title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.bar = make_bar()
	UI.place(b, b.bar, tx, 62 * s, tw, 32 * s)
	b.num = UI.label(b, "", tx, 60 * s, tw, 35 * s, int(24 * s))
	b.num.add_theme_color_override("font_outline_color", Color("#1a1245"))
	b.num.add_theme_constant_override("outline_size", int(7 * s))
	b.set_meta("coach", "revive")      # 처음 안내 화살표 (first_coach.gd)
	b.refresh()
	return b


static func make_bar() -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.max_value = 1.0
	p.step = 0.0
	p.add_theme_stylebox_override("background", Mol.sb(Color("#1a1245"), Color("#b79df0"), 18, Vector2.ZERO, 2))
	p.add_theme_stylebox_override("fill", Mol.sb(Color("#10c9ac"), Color("#baffef"), 18, Vector2.ZERO, 1))
	return p


func refresh() -> void:
	var g: Dictionary = Save.Revive.goal()
	visible = not g.is_empty()
	if not visible:
		return
	var key := "%s:%d" % [g["item"], g["have"]]
	if key == _key:
		return
	_key = key
	if ic:
		ic.queue_free()
	var k := str(g["item"])
	ic = UI.art(self, k if k != "" else "jelly_4", 14 * _s, 12 * _s, 88 * _s, 88 * _s)
	var t := ("%s 열기까지" % Games[k]) if k != "" else "섬 끝까지 살리기"
	UI.set_label(title, t, int(31 * _s))
	UI.set_label(num, "젤리 %s / %s" % [main._comma(int(g["have"])), main._comma(int(g["need"]))], int(24 * _s))
	bar.value = float(g["have"]) / maxf(1.0, float(g["need"]))
	accessibility_name = "%s 젤리 %d / %d · 섬 살리기" % [t, int(g["have"]), int(g["need"])]
