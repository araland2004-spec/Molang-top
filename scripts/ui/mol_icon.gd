extends Control
## 몰랑이 그림 (2D): 도감 칸 · 상자 결과 카드 · 프로필 사진에 같이 써요.
## who = "t:5"(숫자 몰랑이 32) 또는 "b:cat"(상자 몰랑이). 에셋 없이 동그라미·삼각형으로 그려요.

const GameCore := preload("res://scripts/game_core.gd")
const SaveS := preload("res://scripts/save.gd")

var who := "t:1"
var shiny := false
var silhouette := false     # 아직 못 모은 것: 어두운 그림자만
var show_num := true
var font: Font
var _clock := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if font == null:
		font = load("res://assets/fonts/Poppins-Light.ttf")
	set_process(_animated())


func set_who(w: String, sh := false, sil := false) -> void:
	who = w
	shiny = sh
	silhouette = sil
	set_process(_animated())
	queue_redraw()


## 무지개 몰랑이·희귀 이상 상자 몰랑이(오팔 빛)만 움직여요
func _animated() -> bool:
	var lk := _look()
	return lk.get("col", "") == "rainbow" or int(lk.get("r", 0)) >= 1


func _process(dt: float) -> void:
	_clock += dt
	queue_redraw()


func _look() -> Dictionary:
	if who.begins_with("b:"):
		return SaveS.box_mol(who.substr(2))
	return {}


func _ellipse(c: Vector2, rx: float, ry: float, n := 28) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func _star(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2 + i * PI / 5
		var rr := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	return pts



func _draw() -> void:
	# 숫자 몰랑이(도감·프로필·랭킹 등 UI)는 피그마 04 그림 그대로: HD 젤리 캐릭터 [사용자 결정 2026-12-06 낮 · 「피그마에 있는 대로」]
	# (게임 판 안의 몰랑이는 game_core 가 따로 그려요 — 단색 그대로)
	if who.begins_with("t:") and not silhouette:
		var tn := who.substr(2).to_int()
		var s := minf(size.x, size.y)
		var c0 := size / 2
		if shiny:
			draw_circle(c0 + Vector2(0, s * 0.06), s * 0.46, Color(1, 0.86, 0.35, 0.4))
		draw_hd(self, c0, s, tn, font, show_num)
		if shiny:
			draw_colored_polygon(_star(c0 + Vector2(s * 0.32, -s * 0.3), s * 0.09), Color("#ffe27a"))
		return
	var lk := _look()
	var m2 := mol2d_tex("b_" + who.substr(2)) if who.begins_with("b:") and not silhouette else null
	if m2:      # 3D 털 색이 있는 상자 몰랑이 6종 (고양이·토끼·곰돌·줄무늬 고양이·무지개·산타 물범)
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var k4 := minf(size.x, size.y) * 1.0
		draw_texture_rect(m2, Rect2(size / 2 - Vector2(k4, k4) / 2, Vector2(k4, k4)), false)
		if shiny:
			draw_colored_polygon(_star(size / 2 + Vector2(k4 * 0.32, -k4 * 0.3), k4 * 0.09), Color("#ffe27a"))
		return
	if lk.has("img") and not silhouette:
		# 그림이 있는 상자 몰랑이 (예: 오팔 몰랑 — 예전 숫자 도감 그림)
		var tex := _hd_tex(str(lk["img"]))
		var k := minf(size.x, size.y) * 0.96
		draw_texture_rect(tex, Rect2(size / 2 - Vector2(k, k) / 2, Vector2(k, k)), false)
		return
	var R := minf(size.x, size.y) * 0.34
	var c := size / 2 + Vector2(0, R * 0.18)
	var dark := Color(0.1, 0.14, 0.16, 0.92)
	var col: Color
	if who.begins_with("t:"):
		col = GameCore.tier_color(who.substr(2).to_int())
	elif lk.get("col", "") == "rainbow":
		col = Color.from_hsv(fmod(_clock * 0.25, 1.0), 0.45, 1.0)
	else:
		col = Color(str(lk.get("col", "#ffffff")))
	if silhouette:
		col = dark
	var edge := Color(0.16, 0.14, 0.2, 0.9) if not silhouette else Color(0.494, 0.941, 0.784, 0.25)
	var ear := str(lk.get("ear", "none"))
	var hat := str(lk.get("hat", "none"))
	var pat := str(lk.get("pat", "none"))
	# 귀 (몸 뒤)
	match ear:
		"cat":
			for sx in [-1, 1]:
				var p := PackedVector2Array([c + Vector2(sx * R * 0.85, -R * 0.35), c + Vector2(sx * R * 0.7, -R * 1.18), c + Vector2(sx * R * 0.2, -R * 0.75)])
				draw_colored_polygon(p, col)
				draw_polyline(PackedVector2Array([p[0], p[1], p[2]]), edge, 2.0, true)
		"bunny":
			for sx in [-1, 1]:
				var e := _ellipse(c + Vector2(sx * R * 0.38, -R * 1.15), R * 0.2, R * 0.55)
				draw_colored_polygon(e, col)
				e.append(e[0])
				draw_polyline(e, edge, 2.0, true)
				if not silhouette:
					draw_colored_polygon(_ellipse(c + Vector2(sx * R * 0.38, -R * 1.12), R * 0.09, R * 0.36), Color("#ffb3c6"))
		"bear":
			for sx in [-1, 1]:
				draw_circle(c + Vector2(sx * R * 0.68, -R * 0.68), R * 0.28, col)
				draw_arc(c + Vector2(sx * R * 0.68, -R * 0.68), R * 0.28, 0, TAU, 20, edge, 2.0, true)
	# 꼭지 (시안의 말랑 꼭지: 장식 없는 몰랑이만)
	if ear == "none" and hat == "none":
		var tp := _ellipse(c + Vector2(R * 0.1, -R * 0.92), R * 0.17, R * 0.21)
		draw_colored_polygon(tp, col)
		tp.append(tp[0])
		draw_polyline(tp, edge, 2.0, true)
	# 몸
	if shiny and not silhouette:
		draw_colored_polygon(_ellipse(c, R * 1.12, R * 0.98), Color("#ffd84a"))
	var body := _ellipse(c, R, R * 0.86)
	draw_colored_polygon(body, col)
	if not silhouette and lk.get("id", "") == "ghost":
		draw_colored_polygon(_ellipse(c + Vector2(0, R * 0.2), R * 0.95, R * 0.6), Color(0.8, 0.9, 1.0, 0.35))
	var num_mol := who.begins_with("t:")
	if not silhouette and not num_mol and lk.get("id", "") != "ghost":
		draw_colored_polygon(_ellipse(c + Vector2(0, -R * 0.1), R * 0.8, R * 0.66), col.lightened(0.16))
	var bl := body.duplicate()
	bl.append(body[0])
	draw_polyline(bl, edge, 2.4, true)
	var rare := int(lk.get("r", 0)) if not num_mol else -1
	if not silhouette and rare >= 1:
		# 오팔 빛 테두리: 몸 둘레를 무지갯빛이 천천히 돌아요 (전설은 더 굵고 진하게 + 반짝)
		var cols := PackedColorArray()
		var ring := _ellipse(c, R * 0.9, R * 0.77, 28)
		ring.append(ring[0])
		for i in ring.size():
			cols.append(Color.from_hsv(fmod(float(i) / 28.0 + _clock * (0.12 if rare == 1 else 0.25), 1.0), 0.5 if rare == 1 else 0.75, 1.0, 0.45 if rare == 1 else 0.7))
		draw_polyline_colors(ring, cols, R * (0.1 if rare == 1 else 0.15), true)
		if rare >= 2:
			for k in 2:
				var a := _clock * 1.3 + k * PI
				var tw := 0.5 + 0.5 * sin(_clock * 5.0 + k * 2.0)
				draw_colored_polygon(_star(c + Vector2(cos(a) * R * 1.05, sin(a) * R * 0.92), R * (0.08 + 0.06 * tw)), Color(1, 1, 0.9, 0.6 + 0.4 * tw))
	if not silhouette and not num_mol:
		draw_colored_polygon(_ellipse(c + Vector2(-R * 0.4, -R * 0.42), R * 0.22, R * 0.12), Color(1, 1, 1, 0.6))
		draw_circle(c + Vector2(-R * 0.1, -R * 0.62), R * 0.05, Color(1, 1, 1, 0.5))
	if silhouette:
		var fs := int(R * 0.8)
		var w := font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, c + Vector2(-w / 2, fs * 0.35), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.494, 0.941, 0.784, 0.45))
		return
	# 무늬
	match pat:
		"spots":
			for d in [Vector2(-0.55, 0.3), Vector2(0.6, 0.15), Vector2(0.15, 0.55), Vector2(-0.2, -0.55)]:
				draw_circle(c + d * R, R * 0.11, col.darkened(0.3))
		"stripe":
			for k in [-0.35, 0.0, 0.35]:
				draw_line(c + Vector2(k * R, -R * 0.85), c + Vector2(k * R * 1.2, -R * 0.5), col.darkened(0.35), R * 0.1, true)
		"stars":
			for d in [Vector2(-0.6, -0.3), Vector2(0.55, -0.45), Vector2(0.45, 0.5), Vector2(-0.35, 0.55)]:
				draw_colored_polygon(_star(c + d * R, R * 0.12), Color("#ffe27a"))
	# 눈·볼
	draw_circle(c + Vector2(-R * 0.32, -R * 0.08), R * 0.09, Color("#2a2533"))
	draw_circle(c + Vector2(R * 0.32, -R * 0.08), R * 0.09, Color("#2a2533"))
	draw_colored_polygon(_ellipse(c + Vector2(-R * 0.55, R * 0.12), R * 0.12, R * 0.07), Color("#f7a7b8"))
	draw_colored_polygon(_ellipse(c + Vector2(R * 0.55, R * 0.12), R * 0.12, R * 0.07), Color("#f7a7b8"))
	# 머리 장식
	var top := c + Vector2(0, -R * 0.86)
	match hat:
		"crown":
			var p := PackedVector2Array([top + Vector2(-R * 0.4, R * 0.08), top + Vector2(-R * 0.45, -R * 0.38), top + Vector2(-R * 0.18, -R * 0.12),
				top + Vector2(0, -R * 0.45), top + Vector2(R * 0.18, -R * 0.12), top + Vector2(R * 0.45, -R * 0.38), top + Vector2(R * 0.4, R * 0.08)])
			draw_colored_polygon(p, Color("#ffcf3a"))
			draw_circle(top + Vector2(0, -R * 0.08), R * 0.06, Color("#ff5a7a"))
		"leaf":
			draw_line(top + Vector2(0, R * 0.05), top + Vector2(0, -R * 0.2), Color("#3f8f4f"), R * 0.06)
			draw_colored_polygon(_ellipse(top + Vector2(R * 0.2, -R * 0.28), R * 0.24, R * 0.12), Color("#5fcf6a"))
		"flower":
			for k in 5:
				var a := TAU * k / 5.0
				draw_circle(top + Vector2(R * 0.35, -R * 0.05) + Vector2(cos(a), sin(a)) * R * 0.13, R * 0.1, Color("#ff9dc0"))
			draw_circle(top + Vector2(R * 0.35, -R * 0.05), R * 0.08, Color("#ffe27a"))
		"ribbon":
			var o := top + Vector2(R * 0.3, -R * 0.02)
			draw_colored_polygon(PackedVector2Array([o, o + Vector2(-R * 0.3, -R * 0.18), o + Vector2(-R * 0.3, R * 0.18)]), Color("#ff6f9c"))
			draw_colored_polygon(PackedVector2Array([o, o + Vector2(R * 0.3, -R * 0.18), o + Vector2(R * 0.3, R * 0.18)]), Color("#ff6f9c"))
			draw_circle(o, R * 0.07, Color("#ff4f86"))
		"horn":
			for sx in [-1, 1]:
				draw_colored_polygon(PackedVector2Array([top + Vector2(sx * R * 0.5, R * 0.15), top + Vector2(sx * R * 0.62, -R * 0.4), top + Vector2(sx * R * 0.22, R * 0.05)]), Color("#5a3a8a"))
		"santa":
			draw_colored_polygon(PackedVector2Array([top + Vector2(-R * 0.55, R * 0.12), top + Vector2(R * 0.55, R * 0.12), top + Vector2(R * 0.5, -R * 0.55)]), Color("#e8404a"))
			draw_colored_polygon(_ellipse(top + Vector2(0, R * 0.12), R * 0.6, R * 0.1), Color.WHITE)
			draw_circle(top + Vector2(R * 0.52, -R * 0.55), R * 0.12, Color.WHITE)
		"star":
			draw_colored_polygon(_star(top + Vector2(0, -R * 0.15), R * 0.28), Color("#ffe27a"))
	# 숫자 몰랑이: 배에 숫자
	if show_num and who.begins_with("t:"):
		var txt := GameCore.num_text(who.substr(2).to_int())
		var fs2 := int(R * (0.42 if txt.length() <= 3 else 0.3))
		var w2 := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
		draw_string_outline(font, c + Vector2(-w2 / 2, R * 0.58), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, maxi(4, fs2 / 6), Color(1, 1, 1, 0.9))
		draw_string(font, c + Vector2(-w2 / 2, R * 0.58), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color("#2a2533"))


## 피그마 04 도감 그림: 숫자 단계 → HD 캐릭터 (2 새싹 노랑 · 4 분홍 · 8 하늘 · 16 오팔 · 32 분홍 · 64 잎 초록 · 128~1024 특별 그림 · 2048 보라)
## [사용자 요청 2026-12-08] 16 오팔·128~1024 특별 그림은 상자 몰랑이로 옮기고, 숫자 몰랑이는 모두 평범한 젤리 몰랑이로
const HD_CHR := {1: "chr_sun", 2: "chr_peach", 3: "chr_sky", 5: "chr_peach", 6: "chr_leaf", 11: "chr_lilac"}
static var _hd := {}
static func _hd_tex(n: String) -> Texture2D:
	if not _hd.has(n):
		_hd[n] = load("res://assets/ui/hd/%s.png" % n)
	return _hd[n]


## [사용자 요청 2026-12-15] 3D 털 몰랑이를 정면에서 보고 다시 그린 2D 캐릭터 (assets/mollang2d, 만들기 tools/make_mol2d.py)
## key = "t5"(숫자 몰랑이 32) 또는 "b_cat"(상자 몰랑이). 그림이 없거나 스위치 data/features.json `mol2d` 가 꺼지면 null → 예전 그림
static var _m2d := {}
static func mol2d_tex(key: String) -> Texture2D:
	if not Save.feat("mol2d", true):
		return null
	if not _m2d.has(key):
		var path := "res://assets/mollang2d/%s.png" % key
		_m2d[key] = load(path) if ResourceLoader.exists(path) else null
	return _m2d[key]


## c 를 가운데로 한 변 s 칸 안에 HD 숫자 몰랑이를 그려요. 128~1024 그림은 숫자가 그림에 들어 있어요.
static func draw_hd(ci: CanvasItem, c: Vector2, s: float, t: int, fnt: Font, num := true) -> void:
	if false and t >= 7 and t <= 10:      # (예전 128~1024 특별 그림 — 상자 몰랑이로 옮김)
		var tx := _hd_tex("dex_t%d" % t)
		var w := s * 1.0
		var h := w * tx.get_height() / tx.get_width()
		ci.draw_texture_rect(tx, Rect2(c - Vector2(w, h) / 2, Vector2(w, h)), false)
		return
	var ny := s * 0.3
	var m2 := mol2d_tex("t%d" % t)
	if m2:
		var k3 := s * 1.1
		if ci.texture_filter != CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
			ci.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS      # 320px 그림을 작게 그려도 매끈하게
		ci.draw_texture_rect(m2, Rect2(c - Vector2(k3, k3) / 2, Vector2(k3, k3)), false)
		if num and fnt:      # 숫자는 얼굴을 가리지 않게 발밑 작은 알약에
			var tx2 := GameCore.num_text(t)
			var fs3 := int(s * (0.15 if tx2.length() <= 3 else 0.12))
			var w3 := fnt.get_string_size(tx2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs3).x
			var pr := Rect2(c + Vector2(-w3 / 2 - fs3 * 0.45, s * 0.36), Vector2(w3 + fs3 * 0.9, fs3 * 1.25))
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(1, 1, 1, 0.92)
			sb.border_color = Color("#382430")
			sb.set_border_width_all(maxi(1, int(fs3 * 0.08)))
			sb.set_corner_radius_all(int(pr.size.y / 2))
			ci.draw_style_box(sb, pr)
			ci.draw_string(fnt, Vector2(pr.position.x + fs3 * 0.45, pr.position.y + fs3 * 0.98), tx2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs3, Color("#382430"))
		return
	elif HD_CHR.has(t):
		var k := s * 0.98
		ci.draw_texture_rect(_hd_tex(str(HD_CHR[t])), Rect2(c - Vector2(k, k) / 2, Vector2(k, k)), false)
	else:
		# 4096~: 색 젤리 껍질 + 얼굴
		var k2 := s * 0.92
		ci.draw_texture_rect(_hd_tex("skin_t%d" % clampi(t, 1, 14)), Rect2(c - Vector2(k2, k2) / 2, Vector2(k2, k2)), false)
		var fc := c + Vector2(0, s * 0.08)
		for sx in [-1, 1]:
			ci.draw_circle(fc + Vector2(sx * s * 0.13, 0), s * 0.03, Color("#3a2a26"))
			ci.draw_circle(fc + Vector2(sx * s * 0.22, s * 0.05), s * 0.045, Color(1, 0.55, 0.65, 0.55))
	if num and fnt:
		var txt := GameCore.num_text(t)
		var fs := int(s * (0.2 if txt.length() <= 2 else (0.17 if txt.length() <= 3 else 0.14)))
		var w2 := fnt.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p := c + Vector2(-w2 / 2, ny + fs * 0.35)
		ci.draw_string_outline(fnt, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(3, fs / 5), Color(1, 1, 1, 0.75))
		ci.draw_string(fnt, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#382430"))


## 평범한 단색 몰랑이 (꼭지 + 몸 + 눈·볼, 광택 없음): 도감 칸처럼 다른 곳에서도 같은 모양으로 그릴 때
static func draw_plain(ci: CanvasItem, c: Vector2, R: float, col: Color, face := true) -> void:
	var edge := Color(0.16, 0.14, 0.2, 0.9) if face else Color(0, 0, 0, 0)
	var wd := maxf(2.0, R * 0.04)
	var tp := PackedVector2Array()
	var bd := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		tp.append(c + Vector2(R * 0.1 + cos(a) * R * 0.17, -R * 0.92 + sin(a) * R * 0.21))
		bd.append(c + Vector2(cos(a) * R, sin(a) * R * 0.86))
	ci.draw_colored_polygon(tp, col)
	if face:
		var tl := tp.duplicate(); tl.append(tp[0])
		ci.draw_polyline(tl, edge, wd, true)
	ci.draw_colored_polygon(bd, col)
	if not face:
		return
	var bl := bd.duplicate(); bl.append(bd[0])
	ci.draw_polyline(bl, edge, wd * 1.2, true)
	ci.draw_circle(c + Vector2(-R * 0.32, -R * 0.3), R * 0.09, Color("#2a2533"))
	ci.draw_circle(c + Vector2(R * 0.32, -R * 0.3), R * 0.09, Color("#2a2533"))
	for sx in [-1, 1]:
		var ck := PackedVector2Array()
		for i in 16:
			var a := TAU * i / 16.0
			ck.append(c + Vector2(sx * R * 0.55 + cos(a) * R * 0.12, -R * 0.12 + sin(a) * R * 0.07))
		ci.draw_colored_polygon(ck, Color("#f7a7b8"))
