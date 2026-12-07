extends RefCounted
## 몰랑 둥지판 화면 (로드맵 F3, 스위치 data/features.json `nest`). 규칙·저장은 scripts/nest.gd.
## 홈 섬 왼쪽 위 「둥지」 버튼(nest_button) → 창(open): 4×3 칸에 몰랑 알, 끌어서 겹치면 합치기,
## 누르고 다른 칸을 눌러도 옮겨져요(한 손·작은 화면용). 아래 「젤리 N 받기」.
## [자동 결정 2026-12-08 03시] 알 그림은 코드로 그린 알 + 숫자 몰랑이 색 + 숫자(로드맵 F3-4 에서 다듬기)
## [자동 결정 2026-12-08 05시] 로드맵 F3-4 (스위치 `nest_fx`, 끄면 03시 알 그림 그대로): 단계별 무늬(점 → 띠 → 왕관 별),
##   그림자·숨쉬듯 말랑, 알을 고르면 같은 단계 짝 칸이 반짝, 합칠 때 꾹 눌렸다 통 튀는 연출 + 조각 + 「빈칸 +1」(egg_mul 이 2 보다 크면 「+N/시간」)

const NEST := preload("res://scripts/nest.gd")
const MOL := preload("res://scripts/ui/mol.gd")
const GC := preload("res://scripts/game_core.gd")


static func now() -> float:
	return Time.get_unix_time_from_system()


static func rate_text(r: float) -> String:
	if r < 10.0:
		return ("%.1f" % r).trim_suffix(".0")
	return GC.big_text(int(round(r)))


static func _hm(sec: float) -> String:
	var s := int(ceil(sec))
	if s < 60:
		return "%d초" % maxi(s, 1)
	var m := int(ceil(sec / 60.0))
	if m < 60:
		return "%d분" % m
	return "%d시간 %d분" % [m / 60, m % 60]


## 홈 섬 왼쪽 위의 둥지 버튼 (island_home.gd 가 붙여요)
static func nest_button(main: Node) -> Button:
	var b := NestButton.new()
	b.main = main
	return b


static func open(main: Node, menus: Node) -> void:
	NEST.tick(Save, now())
	var v: VBoxContainer = menus._sheet("몰랑 둥지", 680)
	var info: Label = menus._wrap("", 20, MOL.TEXT_SUB)
	v.add_child(info)
	var g := Grid.new()
	g.main = main
	var w := minf(560.0, menus.ui.get_viewport_rect().size.x - 110)
	var c := NEST.conf(Save)
	var cell := floorf(w / int(c["cols"]))
	g.custom_minimum_size = Vector2(cell * int(c["cols"]), cell * int(c["rows"]))
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(g)
	var stat: Label = menus._wrap("", 22, MOL.TEXT)
	v.add_child(stat)
	var get_b: Button = menus._jbtn("받기", "gold", 28)
	get_b.custom_minimum_size.y = 92
	v.add_child(get_b)
	var paint := func():
		if not is_instance_valid(stat):
			return
		var t := now()
		var p := NEST.pending(Save, t)
		var n: Dictionary = Save.d["nest"]
		var cc := NEST.conf(Save)
		var eggs: int = n["cells"].size() - NEST.empties(n).size()
		var nx := NEST.next_egg_sec(Save, t)
		var nx_t := ("칸이 꽉 찼어요 · 합치면 다시 알이 와요" if nx < 0.0 else "다음 알 %s 뒤" % _hm(nx))
		stat.text = "시간당 젤리 %s · 알 %d/%d\n%s" % [rate_text(NEST.rate(n, cc)), eggs, n["cells"].size(), nx_t]
		info.text = "같은 알을 끌어서 겹치면 합쳐져요\n가장 큰 알 %s · 판에서 더 큰 숫자를 만들면 커져요" % GC.num_text(NEST.max_tier(Save))
		var cap := int(NEST.rate(n, cc) * float(cc["cap_h"]))
		get_b.text = ("젤리 %s 받기" % GC.big_text(p)) if p > 0 else ("모으는 중 · %d시간치까지 쌓여요" % int(cc["cap_h"]))
		if p > 0 and p >= cap and cap > 0:
			get_b.text = "젤리 %s 받기 · 가득!" % GC.big_text(p)
		get_b.modulate.a = 1.0 if p > 0 else 0.7
		g.queue_redraw()
	g.changed.connect(paint)
	var last := {"t": -10.0}
	get_b.pressed.connect(func():
		var got := NEST.collect(Save, now())
		if got <= 0:
			# [12-08 04시] 받은 직전 1.5초 안에 한 번 더 눌림(두 번 들어온 터치) → 「받았어요」 알림을 덮지 않게 조용히
			if Time.get_ticks_msec() / 1000.0 - float(last["t"]) < 1.5:
				return
			if main.has_method("_toast"):
				main._toast("아직 모인 젤리가 없어요 · 알을 키우면 더 많이 모여요")
			return
		last["t"] = Time.get_ticks_msec() / 1000.0
		Save.add_jelly(got)
		Save.bump("nest_collect")
		Save.save()
		if main.has_method("sfx_tone"):
			main.sfx_tone("ui_reward", 660, 1320, 0.12, 0.12)
		Save.buzz(30)
		if main.has_method("_toast"):
			main._toast("둥지에서 젤리 %s개를 받았어요!" % GC.big_text(got))
		if main.has_method("refresh_ui"):
			main.refresh_ui()
		paint.call())
	# 1초마다 시계·알 생기기
	var tm := Timer.new()
	tm.wait_time = 1.0
	tm.autostart = true
	g.add_child(tm)
	tm.timeout.connect(func():
		var made := NEST.tick(Save, now())
		if not made.is_empty():
			g.pop_cells(made)
			Save.save()
		paint.call())
	paint.call()
	Save.save()      # 처음 연 둥지(처음 알)도 바로 저장


## 칸 판: 그리기 + 끌기/누르기
class Grid extends Control:
	signal changed
	var main: Node
	var sel := -1          # 누른 알(끌기 시작 또는 눌러서 고른 칸)
	var drag_pos := Vector2.INF
	var down_at := Vector2.INF
	var dragging := false
	var pops := {}         # 칸 → 남은 통통 시간
	var font: Font
	var _t := 0.0
	var fx := true         # 스위치 nest_fx (끄면 03시 그림)
	var bits := []         # 합칠 때 튀는 조각 {p, v, col, life}
	var floats := []       # 「+N/시간」 떠오르는 글 {p, txt, life}

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		font = MOL.font("num")
		fx = Save.feat("nest_fx", true)
		set_process(true)

	func _process(dt: float) -> void:
		_t += dt
		var any := false
		for k in pops.keys():
			pops[k] = float(pops[k]) - dt
			if float(pops[k]) <= 0.0:
				pops.erase(k)
			any = true
		if fx:
			for b in bits:
				b["life"] = float(b["life"]) - dt
				b["v"] = Vector2(b["v"]) + Vector2(0, 900.0 * dt)
				b["p"] = Vector2(b["p"]) + Vector2(b["v"]) * dt
			bits = bits.filter(func(b): return float(b["life"]) > 0.0)
			for f in floats:
				f["life"] = float(f["life"]) - dt
				f["p"] = Vector2(f["p"]) + Vector2(0, -60.0 * dt)
			floats = floats.filter(func(f): return float(f["life"]) > 0.0)
			# 숨쉬듯 말랑: 판이 보일 때만 계속 다시 그려요(칸 12개라 가벼움)
			if is_visible_in_tree():
				queue_redraw()
			return
		if any or sel >= 0:
			queue_redraw()

	func _burst(i: int, t: int) -> void:
		if not fx:
			return
		var r := cell_rect(i)
		var c := r.get_center()
		var col: Color = GC.tier_color(t)
		for j in 10:
			var a := TAU * j / 10.0 + randf_range(-0.2, 0.2)
			var sp := randf_range(180.0, 320.0) * (r.size.x / 130.0)
			bits.append({"p": c, "v": Vector2(cos(a), sin(a) - 0.6) * sp,
				"col": col.lightened(0.25) if j % 2 == 0 else Color(1, 1, 1, 0.95), "life": 0.55, "r": r.size.x * randf_range(0.035, 0.06)})
		# 알 두 개 → 한 개: 시간당 젤리는 그대로(egg_mul 2), 빈칸이 하나 생겨 새 알이 와요 → 그걸 알려 줘요
		var cc := NEST.conf(Save)
		var gain := NEST.egg_rate(cc, t) - 2.0 * NEST.egg_rate(cc, t - 1)
		var txt := "빈칸 +1"
		if gain > 0.01:
			txt = "+%s/시간" % (("%.1f" % gain).trim_suffix(".0") if gain < 10.0 else GC.big_text(int(round(gain))))
		floats.append({"p": c + Vector2(0, -r.size.y * 0.05), "txt": txt, "life": 1.1})

	func pop_cells(cells: Array) -> void:
		for c in cells:
			pops[int(c)] = 0.35
		queue_redraw()

	func _cfg() -> Dictionary:
		return NEST.conf(Save)

	func cell_size() -> float:
		var c := _cfg()
		return minf(size.x / int(c["cols"]), size.y / int(c["rows"]))

	func cell_rect(i: int) -> Rect2:
		var c := _cfg()
		var cs := cell_size()
		var cols := int(c["cols"])
		var ox := (size.x - cs * cols) / 2.0
		return Rect2(ox + (i % cols) * cs, (i / cols) * cs, cs, cs)

	func cell_at(p: Vector2) -> int:
		var n: Dictionary = Save.d.get("nest", {})
		var cl: Array = n.get("cells", [])
		for i in cl.size():
			if cell_rect(i).has_point(p):
				return i
		return -1

	func _gui_input(ev: InputEvent) -> void:
		# 폰 터치도 왼쪽 클릭으로 같이 들어와요 → 왼쪽 버튼·움직임만 (휠·오른쪽 클릭 무시)
		if ev is InputEventMouseButton:
			if ev.button_index != MOUSE_BUTTON_LEFT:
				return
			accept_event()
			var i := cell_at(ev.position)
			var cl: Array = Save.d["nest"]["cells"]
			if ev.pressed:
				down_at = ev.position
				dragging = false
				if sel >= 0 and i >= 0 and i != sel:
					return      # 고른 알이 있으면 뗄 때 옮겨요
				if i >= 0 and int(cl[i]) > 0:
					sel = i
					drag_pos = ev.position
				else:
					sel = -1
				queue_redraw()
			else:
				if down_at == Vector2.INF:
					return      # 두 번 들어온 떼기
				var moved := dragging
				down_at = Vector2.INF
				dragging = false
				drag_pos = Vector2.INF
				if sel < 0:
					queue_redraw()
					return
				if i < 0 or (i == sel and not moved):
					# 같은 칸을 짧게 누름: 고른 채로 둬요(다음에 다른 칸을 누르면 옮김). 끌다가 판 밖이면 취소
					if moved:
						sel = -1
					queue_redraw()
					return
				if i == sel:
					sel = -1
					queue_redraw()
					return
				_drop(sel, i)
		elif ev is InputEventMouseMotion:
			if down_at == Vector2.INF or sel < 0:
				return
			if not dragging and ev.position.distance_to(down_at) > 14.0:
				dragging = true
			if dragging:
				drag_pos = ev.position
				queue_redraw()
			accept_event()

	func _drop(a: int, b: int) -> void:
		var r := NEST.drop(Save, a, b, Time.get_unix_time_from_system())
		sel = -1
		match r:
			"merge":
				pops[b] = 0.4
				var t := int(Save.d["nest"]["cells"][b])
				_burst(b, t)
				if main and main.has_method("sfx_tone"):
					main.sfx_tone("pl_merge_s", 520 + t * 40, 780 + t * 40, 0.09, 0.1)
				Save.buzz(15)
				Save.bump("nest_merge")
			"max":
				if main and main.has_method("_toast"):
					main._toast("지금은 %s 알이 가장 커요 · 판에서 %s 를 만들면 더 키울 수 있어요" % [GC.num_text(NEST.max_tier(Save)), GC.num_text(NEST.max_tier(Save) + 1)])
			"move", "swap":
				pops[b] = 0.2
		Save.save()
		changed.emit()
		queue_redraw()

	func _draw() -> void:
		if fx:
			_draw_fx()
			return
		var n: Dictionary = Save.d.get("nest", {})
		var cl: Array = n.get("cells", [])
		var cs := cell_size()
		for i in cl.size():
			var r := cell_rect(i).grow(-5)
			var slot := MOL.sb(Color(1, 1, 1, 0.10), Color(1, 1, 1, 0.18), int(cs * 0.22), Vector2.ZERO, 2)
			if i == sel:
				slot = MOL.sb(Color(1, 0.86, 0.45, 0.22), MOL.STAR, int(cs * 0.22), Vector2.ZERO, 4)
			draw_style_box(slot, r)
			var t := int(cl[i])
			if t <= 0 or (i == sel and dragging):
				continue
			var k := 1.0
			if pops.has(i):
				k = 1.0 + 0.25 * sin(clampf(float(pops[i]) / 0.4, 0.0, 1.0) * PI)
			egg(r.get_center(), cs * 0.36 * k, t)
		if sel >= 0 and dragging and drag_pos != Vector2.INF and sel < cl.size() and int(cl[sel]) > 0:
			egg(drag_pos, cs * 0.42, int(cl[sel]))

	## [12-08 05시] 다듬은 그림 (스위치 nest_fx)
	func _draw_fx() -> void:
		var n: Dictionary = Save.d.get("nest", {})
		var cl: Array = n.get("cells", [])
		var cs := cell_size()
		var st := int(cl[sel]) if sel >= 0 and sel < cl.size() else 0
		var top := NEST.max_tier(Save)
		var pulse := 0.5 + 0.5 * sin(_t * 6.0)
		for i in cl.size():
			var r := cell_rect(i).grow(-5)
			var t := int(cl[i])
			var slot := MOL.sb(Color(1, 1, 1, 0.10), Color(1, 1, 1, 0.18), int(cs * 0.22), Vector2.ZERO, 2)
			if i == sel:
				slot = MOL.sb(Color(1, 0.86, 0.45, 0.22), MOL.STAR, int(cs * 0.22), Vector2.ZERO, 4)
			elif st > 0 and t == st and st < top:
				# 같은 단계 짝: 반짝이는 테두리 (여기에 놓으면 합쳐져요)
				slot = MOL.sb(Color(1, 0.86, 0.45, 0.10 + 0.12 * pulse), Color(MOL.STAR, 0.55 + 0.45 * pulse), int(cs * 0.22), Vector2.ZERO, 3)
			draw_style_box(slot, r)
			if t <= 0 or (i == sel and dragging):
				continue
			var c := r.get_center()
			var R := cs * 0.36
			# 숨쉬기: 칸마다 박자를 조금씩 다르게
			var br := sin(_t * 2.2 + i * 0.9) * 0.025
			var kx := 1.0 + br
			var ky := 1.0 - br
			if pops.has(i):
				# 꾹 눌렸다(넓적) → 통 튀어 오름(길쭉) → 제자리
				var u := 1.0 - clampf(float(pops[i]) / 0.4, 0.0, 1.0)
				var sq := sin(u * PI * 2.0) * (1.0 - u)
				kx += 0.30 * sq
				ky -= 0.30 * sq
				c.y -= sin(u * PI) * R * 0.25
			egg2(c, R, t, kx, ky, true)
		if sel >= 0 and dragging and drag_pos != Vector2.INF and sel < cl.size() and int(cl[sel]) > 0:
			egg2(drag_pos + Vector2(0, -cs * 0.08), cs * 0.42, int(cl[sel]), 1.0, 1.0, true)
		for b in bits:
			var a := clampf(float(b["life"]) / 0.55, 0.0, 1.0)
			var col: Color = b["col"]
			draw_circle(b["p"], float(b["r"]) * (0.5 + 0.5 * a), Color(col, a))
		for f in floats:
			var a := clampf(float(f["life"]) / 0.5, 0.0, 1.0)
			var fs := maxi(20, int(cs * 0.2))
			var txt: String = f["txt"]
			var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			var p: Vector2 = Vector2(f["p"]) - Vector2(tw.x / 2.0, 0)
			draw_string_outline(font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0.16, 0.10, 0.30, a))
			draw_string(font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(MOL.STAR, a))

	## 다듬은 알: 그림자 + 단계별 무늬(3~ 점, 6~ 지그재그 띠, 9~ 왕관 별) + 숫자. kx·ky 는 말랑 늘임
	func egg2(c: Vector2, R: float, t: int, kx: float, ky: float, shadow: bool) -> void:
		var col: Color = GC.tier_color(t)
		if shadow:
			var sh := PackedVector2Array()
			for j in 20:
				var a := TAU * j / 20.0
				sh.append(c + Vector2(cos(a) * R * 0.70 * kx, R * 0.86 + sin(a) * R * 0.14))
			draw_colored_polygon(sh, Color(0.05, 0.03, 0.15, 0.30))
		var pts := PackedVector2Array()
		for j in 40:
			var a := TAU * j / 40.0
			var y := sin(a)
			var rx := R * (0.80 if y < 0 else 0.92) * kx
			var ry := R * (1.08 if y < 0 else 0.86) * ky
			# 아래를 바닥에 붙여서 늘어나도 떠 보이지 않게
			pts.append(c + Vector2(cos(a) * rx, y * ry + R * 0.06 + R * 0.86 * (1.0 - ky)))
		draw_colored_polygon(pts, col)
		var cy := c.y + R * 0.86 * (1.0 - ky)
		var lite := col.lightened(0.35)
		var dark := col.darkened(0.18)
		# 아래쪽 그늘
		var low := PackedVector2Array()
		for j in 21:
			var a := PI * j / 20.0
			low.append(Vector2(c.x + cos(a) * R * 0.86 * kx, cy + R * 0.06 + sin(a) * R * 0.80 * ky))
		low.append(Vector2(c.x - R * 0.86 * kx, cy + R * 0.36))
		draw_colored_polygon(low, Color(dark, 0.35))
		if t >= 3:
			# 점무늬
			for d in [Vector2(0.42, -0.30), Vector2(0.18, -0.70), Vector2(-0.50, 0.30), Vector2(0.55, 0.42)]:
				draw_circle(Vector2(c.x + d.x * R * kx, cy + d.y * R * ky), R * 0.09, Color(lite, 0.75))
		if t >= 6:
			# 지그재그 띠 (깨질 듯한 금)
			var zz := PackedVector2Array()
			for j in 9:
				var x := -0.78 + 1.56 * j / 8.0
				zz.append(Vector2(c.x + x * R * kx, cy + R * (-0.12 if j % 2 == 0 else 0.02) * ky))
			draw_polyline(zz, Color(1, 1, 1, 0.55), maxf(2.0, R * 0.07), true)
		if t >= 9:
			# 머리 위 작은 별 세 개
			for j in 3:
				var sx := (j - 1) * R * 0.34
				var sy := -R * 1.10 * ky - (R * 0.08 if j == 1 else 0.0)
				_star(Vector2(c.x + sx, cy + sy), R * (0.16 if j == 1 else 0.11))
		var ol := pts.duplicate()
		ol.append(pts[0])
		draw_polyline(ol, Color(0.16, 0.12, 0.22, 0.85), maxf(2.0, R * 0.06), true)
		draw_circle(Vector2(c.x - R * 0.32 * kx, cy - R * 0.42 * ky), R * 0.16, Color(1, 1, 1, 0.6))
		draw_circle(Vector2(c.x - R * 0.12 * kx, cy - R * 0.62 * ky), R * 0.07, Color(1, 1, 1, 0.5))
		var txt := GC.num_text(t)
		var fs := int(R * (0.78 if txt.length() <= 2 else (0.62 if txt.length() == 3 else 0.5)))
		fs = maxi(fs, 18)
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var p := Vector2(c.x - tw.x / 2.0, cy + R * 0.30)
		draw_string_outline(font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(3, fs / 5), Color(1, 1, 1, 0.85))
		draw_string(font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#382430"))

	func _star(c: Vector2, r: float) -> void:
		var pts := PackedVector2Array()
		for j in 10:
			var a := -PI / 2.0 + TAU * j / 10.0
			var rr := r if j % 2 == 0 else r * 0.45
			pts.append(c + Vector2(cos(a), sin(a)) * rr)
		draw_colored_polygon(pts, MOL.STAR)
		var ol := pts.duplicate()
		ol.append(pts[0])
		draw_polyline(ol, Color(0.35, 0.22, 0.05, 0.8), maxf(1.5, r * 0.18), true)

	## 알: 아래가 넓은 달걀 모양 + 숫자 몰랑이 색 + 숫자
	func egg(c: Vector2, R: float, t: int) -> void:
		var col: Color = GC.tier_color(t)
		var pts := PackedVector2Array()
		for j in 36:
			var a := TAU * j / 36.0
			var y := sin(a)
			var rx := R * (0.80 if y < 0 else 0.92)
			var ry := R * (1.08 if y < 0 else 0.86)
			pts.append(c + Vector2(cos(a) * rx, y * ry + R * 0.06))
		draw_colored_polygon(pts, col)
		var ol := pts.duplicate()
		ol.append(pts[0])
		draw_polyline(ol, Color(0.16, 0.12, 0.22, 0.85), maxf(2.0, R * 0.06), true)
		# 반짝임
		draw_circle(c + Vector2(-R * 0.32, -R * 0.42), R * 0.16, Color(1, 1, 1, 0.55))
		draw_circle(c + Vector2(-R * 0.12, -R * 0.62), R * 0.07, Color(1, 1, 1, 0.45))
		# 숫자
		var txt := GC.num_text(t)
		var fs := int(R * (0.78 if txt.length() <= 2 else (0.62 if txt.length() == 3 else 0.5)))
		fs = maxi(fs, 18)
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var p := c + Vector2(-tw.x / 2.0, R * 0.30)
		draw_string_outline(font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(3, fs / 5), Color(1, 1, 1, 0.8))
		draw_string(font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#382430"))


## 홈 섬 왼쪽 위 버튼: 알 그림 + 「둥지」 + 받을 젤리가 있으면 작은 점
class NestButton extends Button:
	const TIP_LINES := [
		"여기는 몰랑 둥지예요!\n30분마다 빈칸에 알이 하나씩 와요",
		"같은 알을 끌어서 겹치면\n한 단계 큰 알이 돼요!",
		"알이 클수록 젤리를 더 모아요.\n가끔 들러서 받아 가요!",
	]
	var main: Node
	var _acc := 0.0
	var ready_dot := false
	var font: Font

	func _ready() -> void:
		focus_mode = Control.FOCUS_NONE
		flat = true
		text = ""
		font = MOL.font("b")
		mouse_filter = Control.MOUSE_FILTER_STOP
		MOL.press(self, "icon")
		pressed.connect(func():
			if main and main.menus:
				var nb = load("res://scripts/ui/nest_board.gd")
				# [자동 결정 2026-12-08 04시] 처음 열 때만 말풍선 두 줄 → 다 읽으면 둥지 창 (저장 nest_tip, 없으면 처음)
				if not bool(Save.d.get("nest_tip", false)) and main.menus.has_method("say"):
					Save.d["nest_tip"] = true
					Save.save()
					main.menus.say(TIP_LINES, func(): nb.open(main, main.menus))
				else:
					nb.open(main, main.menus))
		_refresh()

	func _process(dt: float) -> void:
		_acc += dt
		if _acc >= 1.0:
			_acc = 0.0
			_refresh()

	func _refresh() -> void:
		if not is_visible_in_tree() or str(Save.d.get("onb", "")) != "done":
			return      # 처음 안내가 끝나기 전엔 둥지를 만들지 않아요
		var t := Time.get_unix_time_from_system()
		# 빨간 점: 합칠 짝이 있거나, 젤리가 2시간치 넘게 모였을 때
		var p := NEST.pending(Save, t)
		var two_h := maxi(1, int(NEST.rate(Save.d["nest"], NEST.conf(Save)) * 2.0))
		var d := NEST.has_pair(Save, t) or p >= two_h
		if d != ready_dot:
			ready_dot = d
			queue_redraw()

	func _draw() -> void:
		var s := size
		var bg := MOL.sb(Color(0.12, 0.10, 0.30, 0.78), Color(0.72, 0.64, 1.0, 0.7), int(s.x * 0.28), Vector2.ZERO, 3)
		draw_style_box(bg, Rect2(Vector2.ZERO, s))
		# 알 두 개 (작은 2 · 큰 4)
		var R := s.x * 0.2
		var c := Vector2(s.x * 0.5, s.y * 0.40)
		_egg(c + Vector2(-R * 0.75, R * 0.25), R * 0.75, GC.tier_color(1))
		_egg(c + Vector2(R * 0.55, 0), R, GC.tier_color(2))
		var txt := "둥지"
		var fs := 25
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var p := Vector2((s.x - tw.x) / 2.0, s.y - 14)
		draw_string_outline(font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0.08, 0.06, 0.2, 0.9))
		draw_string(font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		if ready_dot:
			draw_circle(Vector2(s.x - 14, 14), 11, Color("#ff506c"))
			draw_arc(Vector2(s.x - 14, 14), 11, 0, TAU, 20, Color.WHITE, 2.5, true)

	func _egg(c: Vector2, R: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for j in 28:
			var a := TAU * j / 28.0
			var y := sin(a)
			pts.append(c + Vector2(cos(a) * R * (0.8 if y < 0 else 0.92), y * R * (1.08 if y < 0 else 0.86)))
		draw_colored_polygon(pts, col)
		var ol := pts.duplicate()
		ol.append(pts[0])
		draw_polyline(ol, Color(0.16, 0.12, 0.22, 0.85), 2.5, true)
		draw_circle(c + Vector2(-R * 0.3, -R * 0.4), R * 0.16, Color(1, 1, 1, 0.55))
