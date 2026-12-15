class_name GuideCard
## 판 안내 창(스테이지 새 장애물 · 돌덩이 · 무한 모드 처음) — 새 젤리 유리 모양 + 그 판을 그대로 줄여 그린 그림
## [자동 결정 2026-12-16 05시] 스위치 `guide_card2` (끄면 예전 글 + 크림 줄 창). 기준: 피그마 06 「05.5 · 도움말」(그림 → 글 → 민트 버튼)
## 글은 data/mollang_data.json guides. 기둥·칸막이·워프·반원 자리는 game_core 의 지금 판 값을 읽어서 단계와 늘 같아요.

const PopArt = preload("res://scripts/ui/social_art.gd")
const Core = preload("res://scripts/game_core.gd")
const PIC_H := 300.0

## 그림 위 길(점선 화살표)과 숫자 몰랑이 — 판 좌표(폭 360). [x, y, 숫자 단계, 반지름]
const SCENES := {
	"wall": {"mols": [[70, 415, 4, 30], [128, 432, 2, 22], [292, 415, 4, 30]], "paths": [[[180, 110], [110, 190], [75, 340]], [[180, 110], [250, 190], [288, 340]]]},
	"funnel": {"mols": [[180, 150, 3, 26], [150, 432, 4, 30]], "paths": [[[180, 190], [180, 375]]]},
	"warp": {"mols": [[180, 110, 2, 24], [290, 415, 2, 24]], "paths": [[[160, 140], [90, 240], [72, 350]], [[290, 290], [290, 375]]]},
	"ramp": {"mols": [[48, 205, 3, 26], [300, 425, 3, 26]], "paths": [[[85, 220], [235, 268], [290, 385]]]},
	"island": {"mols": [[160, 292, 3, 24], [205, 298, 3, 24], [60, 430, 4, 30]], "paths": [[[180, 110], [180, 245]]]},
	"steps": {"mols": [[60, 266, 3, 24], [300, 326, 2, 22], [60, 432, 4, 30]], "paths": [[[100, 250], [180, 290], [255, 320]], [[255, 345], [180, 400], [100, 425]]]},
	"low": {"mols": [[110, 430, 4, 32], [180, 435, 3, 26], [245, 428, 4, 32]], "paths": []},
	"move": {"mols": [[60, 430, 4, 30], [180, 432, 3, 26], [300, 430, 4, 30]], "paths": []},
}


static func on() -> bool:
	return Save.feat("guide_card2")


static func build(gs, g: Dictionary, k: String, ok_cb: Callable) -> void:
	var p := PanelContainer.new()
	p.name = "GuideCard"
	PopArt.frame(p, Vector2(40, 36), 60)
	p.custom_minimum_size = Vector2(636, 0)
	gs.guide.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	p.add_child(v)
	var rib := _line(str(g.get("rib", "")), 24, Mol.MINT)
	v.add_child(rib)
	var tt := _line(str(g.get("title", "")), 42, Color.WHITE)
	v.add_child(tt)
	var pic := Pic.new()
	pic.key = k
	pic.core = gs.core
	pic.custom_minimum_size = Vector2(548, PIC_H if SCENES.has(k) else 150.0)
	if SCENES.has(k) or k in ["rock", "endless"]:
		v.add_child(pic)
	else:
		pic.free()
	var tx := _line(str(g.get("text", "")), 24, Color("#e6e0ff"), "m")
	tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tx.custom_minimum_size.x = 548
	v.add_child(tx)
	for s in g.get("steps", []):
		v.add_child(_step(str(s)))
	var ok := Mol.btn("해 볼게요!", "glow", 32)
	PopArt.S.skin(ok, true)
	ok.name = "GuideOk"
	ok.custom_minimum_size = Vector2(548, 100)
	ok.pressed.connect(ok_cb)
	v.add_child(ok)
	p.resized.connect(_fit.bind(gs.guide, p))
	if not gs.guide.resized.is_connected(_fit_child):
		gs.guide.resized.connect(_fit_child.bind(gs.guide))
	_fit.call_deferred(gs.guide, p)


static func _fit_child(guide: Control) -> void:
	for c in guide.get_children():
		if c is PanelContainer and not c.is_queued_for_deletion():
			_fit(guide, c)


## 가운데에 놓고, 가로 화면처럼 낮으면 창을 통째로 줄여요
static func _fit(guide: Control, p: Control) -> void:
	if not is_instance_valid(p) or not is_instance_valid(guide):
		return
	var want := p.get_combined_minimum_size()
	if p.size != want:
		p.size = want
	var f := minf(1.0, minf((guide.size.y - 32.0) / want.y, (guide.size.x - 32.0) / want.x))
	p.scale = Vector2.ONE * f
	p.position = (guide.size - want * f) / 2.0


static func _line(t: String, sz: int, col: Color, f := "b") -> Label:
	var l := Mol.lbl(Mol.keep(t), sz, col, f)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## 유리 줄: 「① …」이면 앞 번호를 민트 동그라미로, 아니면 민트 점
static func _step(t: String) -> PanelContainer:
	var n := "①②③④⑤".find(t.substr(0, 1))
	if n >= 0:
		t = t.substr(1).strip_edges()
	var p := PanelContainer.new()
	PopArt.frame(p, Vector2(24, 14), 32)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	p.add_child(h)
	var dot := Control.new()
	dot.custom_minimum_size = Vector2(38, 38)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.draw.connect(func():
		var c := dot.size / 2
		if n < 0:
			dot.draw_circle(c, 7, Mol.MINT, true, -1, true)
			return
		dot.draw_circle(c, 18, Mol.MINT, true, -1, true)
		var f := Mol.font("num")
		dot.draw_string(f, Vector2(0, c.y + 8), str(n + 1), HORIZONTAL_ALIGNMENT_CENTER, dot.size.x, 22, Color("#062934")))
	h.add_child(dot)
	var l := Mol.lbl(Mol.keep(t), 22, Color.WHITE, "b")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 440
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	return p


class Pic extends Control:
	var key := ""
	var core

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_dt: float) -> void:
		if key == "move" and is_visible_in_tree():
			queue_redraw()

	func _draw() -> void:
		match key:
			"rock": _rock()
			"endless": _merge()
			_: _board()

	func _mol(c: Vector2, r: float, t: int) -> void:
		draw_circle(c, r, Color("#1c1440"), true, -1, true)
		draw_circle(c, r - 2.5, Core.tier_color(t), true, -1, true)
		var sz := int(r * 0.85)
		draw_string(core.num_font, Vector2(c.x - r, c.y + sz * 0.36), Core.num_text(t), HORIZONTAL_ALIGNMENT_CENTER, r * 2, sz, Color("#15171c"))

	func _head(to: Vector2, dir: Vector2, col: Color, s := 13.0) -> void:
		var n := dir.orthogonal()
		draw_colored_polygon(PackedVector2Array([to + dir * s, to - dir * s * 0.4 + n * s * 0.8, to - dir * s * 0.4 - n * s * 0.8]), col)

	## 벽에 붙은 반원 (다 눌리면 끝)
	func _dome(x: float, y: float, side: float) -> void:
		var e := PackedVector2Array()
		for i in 25:
			var a := lerpf(-PI / 2, PI / 2, i / 24.0)
			e.append(Vector2(x + side * cos(a) * 28, y + sin(a) * 40))
		draw_colored_polygon(e, Color("#9d84ff"))
		draw_polyline(e, Color("#f0eaff"), 3, true)

	func _merge() -> void:
		var y := size.y / 2
		var cx := size.x / 2
		_mol(Vector2(cx - 190, y), 52, 1)
		_mol(Vector2(cx - 40, y), 52, 1)
		_mol(Vector2(cx + 180, y), 64, 2)
		draw_line(Vector2(cx - 127, y), Vector2(cx - 103, y), Color.WHITE, 7, true)
		draw_line(Vector2(cx - 115, y - 12), Vector2(cx - 115, y + 12), Color.WHITE, 7, true)
		draw_line(Vector2(cx + 38, y), Vector2(cx + 78, y), Mol.MINT, 8, true)
		_head(Vector2(cx + 82, y), Vector2.RIGHT, Mol.MINT, 18)

	## 빨간 칸 셋 → 돌덩이
	func _rock() -> void:
		var y := size.y / 2
		var cx := size.x / 2
		for i in 3:
			draw_circle(Vector2(cx - 180 + i * 62, y), 24, Color("#ff6b61"), true, -1, true)
			for s in [-1.0, 1.0]:
				draw_line(Vector2(cx - 180 + i * 62 - 8, y - 8 * s), Vector2(cx - 180 + i * 62 + 8, y + 8 * s), Color.WHITE, 5, true)
		draw_line(Vector2(cx + 0, y), Vector2(cx + 42, y), Mol.MINT, 8, true)
		_head(Vector2(cx + 46, y), Vector2.RIGHT, Mol.MINT, 18)
		var c := Vector2(cx + 150, y)
		draw_circle(c, 62, Color("#1c1440"), true, -1, true)
		draw_circle(c, 59, Color("#85858d"), true, -1, true)
		for d in [[-0.3, 0.0, 0.16], [0.22, 0.32, 0.13], [0.24, -0.36, 0.11]]:
			draw_circle(c + Vector2(d[0], d[1]) * 59, 59 * d[2], Color("#63636b"), true, -1, true)

	func _board() -> void:
		var w: float = core.W
		var h: float = core.H
		var k: float = size.y / (h + 12.0)
		var o := Vector2((size.x - w * k) / 2, 6 * k)
		draw_set_transform(o, 0, Vector2.ONE * k)
		var cf: float = core.chamfer
		var pts := PackedVector2Array([Vector2(12, 0), Vector2(w - 12, 0), Vector2(w, 12), Vector2(w, h - cf), Vector2(w - cf, h), Vector2(cf, h), Vector2(0, h - cf), Vector2(0, 12)])
		draw_colored_polygon(pts, Color("#130f45"))
		# 끝나는 반원 (움직이는 단계는 위아래로)
		var sy: float = core.sensor_y
		var mv = core.stage_opt("sensorMove") if core.mode == "stage" else null
		if key == "move" and mv:
			sy = lerpf(float(mv[0]), float(mv[1]), 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 1.8))
		_dome(0.0, sy, 1.0)
		_dome(w, sy, -1.0)
		pts.append(pts[0])
		draw_polyline(pts, Color("#b5aeec"), 3, true)
		for b in core.bars:
			var a := Vector2(b[0], b[1])
			var e := Vector2(b[2], b[3])
			draw_line(a, e, Color("#d9d2ff"), b[4], true)
			for q in [a, e]:
				draw_circle(q, b[4] / 2, Color("#d9d2ff"), true, -1, true)
		for pg in core.pegs:
			draw_circle(Vector2(pg[0], pg[1]), pg[2], Color("#d9d2ff"), true, -1, true)
		for wp in core.warps:
			for q in [[Vector2(wp[0], wp[1]), Color("#a58cff")], [Vector2(wp[2], wp[3]), Color("#5fd6c4")]]:
				draw_circle(q[0], wp[4], Color("#05040f"), true, -1, true)
				draw_arc(q[0], wp[4], 0, TAU, 32, q[1], 5, true)
				draw_arc(q[0], wp[4] * 0.55, 0.6, 4.8, 24, q[1], 4, true)
		var sc: Dictionary = SCENES[key]
		for m in sc["mols"]:
			_mol(Vector2(m[0], m[1]), m[3], m[2])
		for path in sc["paths"]:
			var cu := Curve2D.new()
			for i in path.size():
				var q := Vector2(path[i][0], path[i][1])
				var t := Vector2.ZERO
				if i > 0 and i < path.size() - 1:
					t = (Vector2(path[i + 1][0], path[i + 1][1]) - Vector2(path[i - 1][0], path[i - 1][1])) * 0.22
				cu.add_point(q, -t, t)
			var l := cu.get_baked_length()
			var d := 0.0
			while d < l - 12:
				draw_circle(cu.sample_baked(d), 4.2, Mol.MINT, true, -1, true)
				d += 15.0
			var to := cu.sample_baked(l)
			_head(to, (to - cu.sample_baked(l - 8)).normalized(), Mol.MINT)
		if key in ["low", "move"]:
			for x in [62.0, w - 62.0]:
				draw_line(Vector2(x, sy - 34), Vector2(x, sy + 22), Mol.MINT, 6, true)
				_head(Vector2(x, sy + 26), Vector2.DOWN, Mol.MINT, 15)
				if key == "move":
					_head(Vector2(x, sy - 38), Vector2.UP, Mol.MINT, 15)
