extends RefCounted
## B안. 불투명 쿨그레이 카드와 민트 선택 상태.
const INK := Color("#192942")
const SUB := Color("#405676")
const ICE := Color("#dde3e8")
const SELECT := Color("#a7e6dc")
const SHEET := Color("#edf2f7")
const TRACK := Color("#c4d0df")
const TEAL := Color("#00685e")
const NIGHT := Color("#253552")
const EDGE := Color("#637994")

static func surface(radius: int, pad := Vector2.ZERO, fill := ICE) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = fill
	st.set_corner_radius_all(radius)
	st.corner_detail = 12
	st.set_border_width_all(2)
	st.border_color = Color("#f7fbff")
	st.border_width_bottom = 3
	st.shadow_color = Color("#08162c", 0.28)
	st.shadow_size = 6
	st.shadow_offset = Vector2(0, 4)
	for side in 4:
		st.set_content_margin(side, pad.x if side in [SIDE_LEFT,SIDE_RIGHT] else pad.y)
	return st

static func mount(parent: Control, radius: int, fill := ICE) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel",surface(radius,Vector2.ZERO,fill))
	parent.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return p

## 기존 밝은 본문색을 새 표면에 맞춘다. 경고·강조의 구분과 알파는 보존한다.
static func ink(c: Color) -> Color:
	if c.get_luminance() < 0.46: return c
	var fg := INK
	if c.g - c.r > 0.12: fg = TEAL
	elif c.r - c.b > 0.18: fg = Color("#884313")
	elif c.r - c.g > 0.15: fg = Color("#a32b53")
	elif c.b - c.r > 0.07: fg = SUB
	return Color(fg,c.a)
