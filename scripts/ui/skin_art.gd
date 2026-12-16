extends RefCounted
## 몰랑이 스킨 · 플레이 화면 그림 (scripts/skins.gd 의 모양 쪽). 판(game_core · glass_board · play_hud)과 상점 미리보기가 같이 써요.

const PATTERN := ["honey", "cat", "galaxy"]
## 화면: sky 판 바깥 위→아래 · top/bot 판 안 위→아래 · line 판 테두리
const BOARD := {
	"": {"sky": ["#111039", "#282368", "#462c98"], "top": "#0d0c38", "bot": "#29206c", "line": "#b5aeec"},
	"sakura": {"sky": ["#2a0f35", "#6a2960", "#c45f92"], "top": "#240d31", "bot": "#5f2350", "line": "#ffc7df"},
	"aqua": {"sky": ["#04183a", "#0a4670", "#14899b"], "top": "#041a38", "bot": "#0b4d67", "line": "#9cecff"},
	"aurora": {"sky": ["#06122a", "#143b55", "#4a4c9a"], "top": "#050f22", "bot": "#14304f", "line": "#b9ffe6"},
}
static var _tex := {}


static func pattern(id: String) -> Texture2D:
	if not PATTERN.has(id):
		return null
	if not _tex.has(id):
		_tex[id] = load("res://assets/ui/skins/%s.png" % id)
	return _tex[id]


static func board(id: String) -> Dictionary:
	return BOARD.get(id, BOARD[""])


## 야옹 귀: 몸보다 먼저 그려서 몸 뒤에서 솟아요 (그리기만 — 부딪힘과는 상관없어요)
static func ears(n: CanvasItem, c: Vector2, r: float, ang: float, col: Color) -> void:
	for s in [-1.0, 1.0]:
		for k in 2:
			var w := 0.30 if k == 0 else 0.17
			var tip := 1.30 if k == 0 else 1.16
			var dir := Vector2(s * 0.58, -0.815)
			var side := Vector2(-dir.y, dir.x)
			var pts := PackedVector2Array([c + ((dir * 0.72 - side * w) * r).rotated(ang), c + ((dir * tip - side * 0.04) * r).rotated(ang),
				c + ((dir * tip + side * 0.04) * r).rotated(ang), c + ((dir * 0.72 + side * w) * r).rotated(ang)])
			n.draw_colored_polygon(pts, col.darkened(0.12) if k == 0 else Color(1, 0.66, 0.76, col.a))


## 상점 미리보기용 둥근 몰랑이 하나
static func mol(n: CanvasItem, c: Vector2, r: float, t: int, id: String, Core: GDScript) -> void:
	var col: Color = Core.tier_color(t)
	if id == "cat":
		ears(n, c, r, 0.0, col)
	var pts := PackedVector2Array(); var uv := PackedVector2Array()
	for i in 48:
		var v := Vector2.from_angle(i * TAU / 48.0)
		v *= 1.0 + 0.03 * cos(4.0 * v.angle())
		pts.append(c + v * r); uv.append(Vector2(0.5, 0.5) + v * 0.485)
	n.draw_colored_polygon(pts, col)
	if id == "jelly":
		var uj := PackedVector2Array()
		for p in uv: uj.append(Vector2(p.x, 0.6 + (p.y - 0.5) * 0.88))
		var jk := "jelly%d" % t
		if not _tex.has(jk): _tex[jk] = load("res://assets/ui/hd/skin_t%d.png" % t)      # 잡아 두지 않으면 그리기 전에 풀려서 하얗게 나와요
		n.draw_colored_polygon(pts, Color.WHITE, uj, _tex[jk])
	else:
		var p := pattern(id)
		if p:
			n.draw_colored_polygon(pts, Color.WHITE, uv, p)
		n.draw_colored_polygon(pts, Color.WHITE, uv, Core._surface_light())
	pts.append(pts[0])
	n.draw_polyline(pts, col.darkened(0.22), maxf(1.2, r * 0.03), true)
	var f := preload("res://assets/fonts/Jua-Regular.ttf")
	var fs := int(r * 0.72)
	var tx := str(Core.num_text(t))
	var sz := f.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	n.draw_string(f, c + Vector2(-sz.x / 2, f.get_ascent(fs) - sz.y / 2), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Core.INK if id != "jelly" else Color.WHITE)


## 판 안 장식 (판 좌표 w×h). 숫자보다 뒤에, 옅게. 판이 바뀔 때만 다시 그려서 끊김이 없어요
static func decor(n: CanvasItem, id: String, w: float, h: float, cut := 84.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	match id:
		"sakura":
			for q in [[0.10, 0.30, 24], [0.90, 0.22, 30], [0.86, 0.66, 22], [0.13, 0.72, 28], [0.55, 0.93, 24], [0.46, 0.45, 18]]:
				_flower(n, Vector2(q[0] * w, q[1] * h), q[2], rng.randf() * TAU, 0.34)
			for i in 34:
				var c := Vector2(rng.randf_range(0.04, 0.96) * w, rng.randf_range(0.04, 0.84) * h)
				_petal(n, c, rng.randf_range(5, 9), rng.randf() * TAU, Color(1, 0.72, 0.85, rng.randf_range(0.18, 0.42)))
		"aqua":
			for i in 4:
				var x := w * (0.12 + i * 0.24)
				n.draw_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + w * 0.09, 0), Vector2(x - w * 0.02, h * 0.72), Vector2(x - w * 0.18, h * 0.72)]) if i > 0 else PackedVector2Array([Vector2(x, 0), Vector2(x + w * 0.09, 0), Vector2(x, h * 0.6), Vector2(0, h * 0.6)]),
					PackedColorArray([Color(0.6, 1, 1, 0.13), Color(0.6, 1, 1, 0.13), Color(0.6, 1, 1, 0), Color(0.6, 1, 1, 0)]))
			for q in [[0.27, 0.17, "#1fa58c"], [0.35, 0.24, "#157f86"], [0.66, 0.21, "#157f86"], [0.74, 0.14, "#1fa58c"], [0.50, 0.11, "#1c9a94"]]:
				_weed(n, Vector2(q[0] * w, h - 2), q[1] * h, Color(Color(str(q[2])), 0.6))
			for i in 24:
				var c := Vector2(rng.randf_range(0.06, 0.94) * w, rng.randf_range(0.05, 0.8) * h)
				var r := rng.randf_range(3, 12)
				n.draw_circle(c, r, Color(0.7, 0.97, 1, 0.07), true, -1, true)
				n.draw_arc(c, r, 0, TAU, 28, Color(0.75, 0.98, 1, 0.38), 1.2, true)
				n.draw_circle(c + Vector2(-r, -r) * 0.36, r * 0.18, Color(1, 1, 1, 0.6), true, -1, true)
		"aurora":
			for i in 46:
				n.draw_circle(Vector2(rng.randf_range(0.03, 0.97) * w, rng.randf_range(0.03, 0.75) * h), rng.randf_range(0.6, 1.9), Color(1, 1, 1, rng.randf_range(0.3, 0.8)), true, -1, true)
			for b in [[0.20, "#4dffc0", 0.0, 0.34], [0.31, "#56b8ff", 1.7, 0.26], [0.42, "#c07bff", 3.1, 0.28]]:
				var col := Color(str(b[1]))
				for i in 40:
					var x0 := w * i / 40.0; var x1 := w * (i + 1) / 40.0
					var y0: float = h * (b[0] + 0.045 * sin(x0 / w * 6.0 + b[2])); var y1: float = h * (b[0] + 0.045 * sin(x1 / w * 6.0 + b[2]))
					var a: float = b[3]
					n.draw_polygon(PackedVector2Array([Vector2(x0, y0 - h * 0.17), Vector2(x1, y1 - h * 0.17), Vector2(x1, y1), Vector2(x0, y0)]),
						PackedColorArray([Color(col, 0), Color(col, 0), Color(col, a), Color(col, a)]))
					n.draw_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y1), Vector2(x1, y1 + h * 0.03), Vector2(x0, y0 + h * 0.03)]),
						PackedColorArray([Color(col, a), Color(col, a), Color(col, 0), Color(col, 0)]))
			_hill(n, w, h, 0.86, 0.03, 1.1, Color(0.62, 0.78, 0.98, 0.26), cut)
			_hill(n, w, h, 0.92, 0.022, 3.4, Color(0.86, 0.94, 1, 0.34), cut)


static func _petal(n: CanvasItem, c: Vector2, r: float, a: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for v in [[0, 1], [0.55, 0.45], [0.62, -0.25], [0.32, -0.9], [0, -0.68], [-0.32, -0.9], [-0.62, -0.25], [-0.55, 0.45]]:
		pts.append(c + (Vector2(v[0], v[1]) * r).rotated(a))
	n.draw_colored_polygon(pts, col)


static func _flower(n: CanvasItem, c: Vector2, r: float, a: float, al: float) -> void:
	for i in 5:
		var ang := a + i * TAU / 5
		_petal(n, c + Vector2(0, -r * 0.55).rotated(ang), r * 0.55, ang, Color(1, 0.76, 0.88, al))
	n.draw_circle(c, r * 0.14, Color(1, 0.9, 0.6, al + 0.25), true, -1, true)


static func _weed(n: CanvasItem, foot: Vector2, l: float, col: Color) -> void:
	var left := PackedVector2Array(); var right := PackedVector2Array()
	for i in 17:
		var k := i / 16.0
		var x := sin(k * 7.0 + foot.x) * 7.0 * k
		var hw := 6.0 * (1.0 - k) + 0.6
		left.append(foot + Vector2(x - hw, -l * k)); right.append(foot + Vector2(x + hw, -l * k))
	right.reverse()
	left.append_array(right)
	n.draw_colored_polygon(left, col)


## 언덕: 판 아래 모서리가 잘려 있어서(팔각형) 가운데 폭만
static func _hill(n: CanvasItem, w: float, h: float, y: float, amp: float, ph: float, col: Color, cut: float) -> void:
	var pts := PackedVector2Array()
	for i in 33:
		var x := w * i / 32.0
		var yy := h * (y + amp * sin(x / w * 7.0 + ph))
		# 아래 양쪽 빗변 밖으로 나가지 않게
		var lim := h - maxf(0.0, cut - minf(x, w - x))
		pts.append(Vector2(x, minf(yy, lim - 0.5)))
	for i in 33:
		var x := w * (32 - i) / 32.0
		pts.append(Vector2(x, h - maxf(0.0, cut - minf(x, w - x))))
	var tri := Geometry2D.triangulate_polygon(pts)
	if not tri.is_empty():
		n.draw_colored_polygon(pts, col)
