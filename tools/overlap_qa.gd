extends SceneTree
## 무한 판 겹침·튐·끊김 재기 (2026-12-18 디렉터 요청 「애들이 겹치거나 버벅거리는 거」)
## godot --headless --path . --script res://tools/overlap_qa.gd -- <씨앗> <판 수> <던지는 간격 프레임> [최대 프레임] [스위치 덮어쓰기 JSON] [bead 값 덮어쓰기 JSON]
## 간격 40 = 보통 사람 · 12 = 빠르게 · 5 = 막 던지기. 겹침 = 화면에 그리는 모양끼리 겹친 넓이가 작은 쪽의 4% 넘는 짝
## 출력: OV|종류|겹친 짝·화면 %|0.25초 넘게 간 횟수|가장 오래(초)  ·  JUMP = 가운데가 한 화면에 갑자기 5 넘게 튄 횟수(막 합쳐진 첫 네 화면은 뺌)  ·  MS = sim_step 시간
var _st := false
func _process(_d: float) -> bool:
	if not _st:
		_st = true; _run()
	return false

func outline(core, b) -> PackedVector2Array:
	var gin := 0.0
	if not b.entering:
		gin = minf(minf(core.draw_gap, 1.0) if (b.row or b.lane) else core.draw_gap, b.r * b.s * 0.2) - b.bead
	else: gin = -b.bead
	return core._inset(core.blob_points(b), gin)

func area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size(): a += p[i].cross(p[(i + 1) % p.size()])
	return absf(a) * 0.5

## 그려지는 모양의 넓이 가운데
func centroid(p: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO; var ar := 0.0
	for i in p.size():
		var q := p[i].cross(p[(i + 1) % p.size()])
		ar += q; c += (p[i] + p[(i + 1) % p.size()]) * q
	return c / (3.0 * ar) if absf(ar) > 1.0 else p[0]

func throw_one(core, skill: float) -> void:
	var best = null; var bs := -1e9; var ba := 0.0; var bp := 0.5
	if randf() < skill:
		for q in core.queue:
			for b in core.blobs:
				if b.row or b.lane or b.t != q.t: continue
				var d := Vector2(b.cx - q.cx, b.cy - q.cy)
				if d.y < 10: continue
				var sc: float = b.t * 10 - d.length() * 0.02
				if sc > bs: bs = sc; best = q; ba = atan2(d.x, d.y); bp = clampf(0.25 + d.length() / 700.0, 0.25, 0.8)
	if best == null:
		best = core.queue[randi() % core.queue.size()]; ba = randf_range(-0.7, 0.7); bp = randf_range(0.3, 1.0)
	if OS.get_environment("VISIBLE_ONLY") == "1":
		if not core.grab(best.cx): return  # 화면에 들어온 숫자만 실제 입력처럼 선택
	else:
		core.sel = best
	core.aim = ba; core.pull = bp; core.release(true)

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var sd := int(a[0]); var runs := int(a[1]); var gap := int(a[2]); var maxf_ := int(a[3]) if a.size() > 3 else 6000
	var sv = root.get_node("/root/Save")
	if sv.features.is_empty(): sv._load_economy()
	if a.size() > 4 and a[4] != "-":
		var fo = JSON.parse_string(a[4])
		for k in fo: sv.features[k] = fo[k]
	var over = JSON.parse_string(a[5]) if a.size() > 5 else {}
	var items := OS.get_environment("ITEMS") == "1"
	var shots := OS.get_environment("SHOT") != ""
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/mollang_data.json"))
	var pj = JSON.parse_string(FileAccess.get_file_as_string("res://data/physics.json"))
	var ms: Array = []; var frames := 0; var st := {}; var jump := 0; var bad := 0; var thrown := 0; var score := 0; var wide := 0.0; var wn := 0; var big_n := 0
	var ex: Array = []
	var jl: Array = []
	for r in runs:
		seed(sd + r)
		var core = load("res://scripts/game_core.gd").new()
		root.add_child(core); core.set_process(false)
		core.stages = data["stages"]; core.mode = "endless"; core.prog = 10
		core.new_game()
		core.draw_gap = float(pj["draw_gap"])
		for k in over: core.bead_phys.set(k, over[k])
		var run := {}      # 짝 → 이어진 프레임
		var last := {}
		var f := 0
		while not core.over and f < maxf_:
			f += 1; frames += 1
			if f % gap == 0 and not core.queue.is_empty() and core.can_throw(): throw_one(core, 0.6 if gap >= 25 else 0.15)
			if items and f % 400 == 200: core.daily_left = {"shake": 9, "undo": 9, "tilt": 9, "hammer": 9, "x2": 9}; core.do_shake() if f % 800 < 400 else core.do_tilt(); core.tilt_btn = 1 if core.tilt_t > 0 else 0
			var t0 := Time.get_ticks_usec()
			core.sim_step(1.0 / 60.0)
			if core.blobs.size() > 14: ms.append((Time.get_ticks_usec() - t0) / 1000.0)
			var pos := {}
			for b in core.blobs:
				if not is_finite(b.cx): bad += 1; continue
				pos[b.id] = [centroid(outline(core, b)), Vector2.ZERO]
				if last.has(b.id):
					var v: Vector2 = pos[b.id][0] - last[b.id][0]
					pos[b.id][1] = v
					if not b.row and b.age > 0.15 and not (b.age > 1.99 and b.age < 2.07) and (v - last[b.id][1]).length() > 5.0:
						jump += 1
						if jl.size() < 25: jl.append("t%d s%.2f age%.1f v%.1f→%.1f fly%s r%d%s" % [b.t, b.s, b.age, last[b.id][1].length(), v.length(), b.fly, r, " " + str(b.get_meta("why", "")) if b.has_meta("why") and core.tick - int(b.get_meta("wt", 0)) < 6 else ""])
				if b.rest or (not b.row and not b.fly and b.age > 3.0 and b.spd < 20):
					wide += (b.x1 - b.x0 + 2 * b.bead) / maxf(1.0, b.y1 - b.y0 + 2 * b.bead); wn += 1
			last = pos
			if f % 2: continue
			var P := []
			for b in core.blobs:
				var p := outline(core, b)
				if b.x0 < 0.0 or b.x1 > core.W:      # 화면 밖에서 겹친 건 안 보여요
					var cl := Geometry2D.intersect_polygons(p, PackedVector2Array([Vector2(0, -50), Vector2(core.W, -50), Vector2(core.W, core.H), Vector2(0, core.H)]))
					if cl.is_empty(): continue
					p = cl[0]
				var bx := Rect2(p[0], Vector2.ZERO)
				for v in p: bx = bx.expand(v)
				P.append([b, p, bx])
			var now := {}
			for i in P.size():
				for j in range(i + 1, P.size()):
					if not P[i][2].intersects(P[j][2]): continue
					var s := 0.0
					for q in Geometry2D.intersect_polygons(P[i][1], P[j][1]): s += area(q)
					if s < 2.0 or s < 0.04 * minf(area(P[i][1]), area(P[j][1])): continue
					var A = P[i][0]; var B = P[j][0]
					var kind := "판-판" if not A.row and not B.row else ("줄-줄" if A.row and B.row else "판-줄")
					if kind != "줄-줄" and (A.t == B.t and not A.rock): kind += "(합쳐질 짝)"
					var key := "%d_%d" % [A.id, B.id]
					now[key] = run.get(key, 0) + 2
					if not st.has(kind): st[kind] = [0, 0, 0, 0.0]
					st[kind][0] += 1
					st[kind][3] = maxf(st[kind][3], s / minf(area(P[i][1]), area(P[j][1])))
					if now[key] == 16: st[kind][1] += 1
					st[kind][2] = maxi(st[kind][2], now[key])
					if now[key] in [16, 60] and ex.size() < 14: ex.append("%s 판%d f%d t%d(s%.2f age%.1f fly%s)·t%d(s%.2f age%.1f fly%s) %.0f%%" % [kind, r, f, A.t, A.s, A.age, A.fly, B.t, B.s, B.age, B.fly, 100 * s / minf(area(P[i][1]), area(P[j][1]))])
			run = now
		thrown += core.thrown; score += core.score
		core.queue_free()
	ms.sort()
	for k in st: print("OV|%s|%.2f%%|%d번|%.2f초|최대 %.0f%%" % [k, 200.0 * st[k][0] / frames, st[k][1], st[k][2] / 60.0, 100 * st[k][3]])
	print("JUMP|%d (1000화면당 %.2f)  NaN %d" % [jump, 1000.0 * jump / frames, bad])
	if ms.size(): print("MS|가운데 %.2f · 느린1%% %.2f · 최대 %.1f  (숫자 15개 이상, %d화면)" % [ms[ms.size() / 2], ms[int(ms.size() * 0.99)], ms[-1], ms.size()])
	print("RUN|화면 %d 던짐 %d 점수 %d 쉴때폭/높이 %.2f" % [frames, thrown, score, wide / maxi(1, wn)])
	for e in ex: print("  EX ", e)
	for e in jl: print("  J ", e)
	quit()
