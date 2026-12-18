extends SceneTree
## 별도 테스트 저장 경로에서 실행하세요. XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 --script tools/throw_input_qa.gd
func _initialize() -> void:
	call_deferred("_run")

func button(g, pos: Vector2, down: bool, cancel := false) -> void:
	var e := InputEventMouseButton.new()
	e.position = pos
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.canceled = cancel
	g._gui_input(e)

func _run() -> void:
	await process_frame
	var sv = root.get_node("Save")
	var bak = sv.d.duplicate(true)
	sv.d["onb"] = "done"
	sv.d["seen_hint"] = true
	sv.d["prog"] = 10
	if not sv.d["guides"].has("endless"): sv.d["guides"].append("endless")
	sv.next_mode = "endless"
	var g = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	var c = g.core
	var failed := 0
	var flights := {}
	for test in ["flick","menu","cancel","tap","return","soft","medium","hard","burst"]:
		seed(817)
		g.start_endless(false)
		for i in 70: g._process(1.0/60)
		var count := 24 if test == "burst" else 1
		var times := []
		for j in count:
			for wait_frame in 120:
				if c.over or c.queue.any(func(o): return o.cx >= 4 and o.cx <= c.W - 4): break
				g._process(1.0/60)
			if c.queue.is_empty(): break
			if c.over: break
			var q = c.queue[c.queue.size()/2]
			var p: Vector2 = g.board_area.get_transform() * (Vector2(q.cx,q.cy) * g.board_scale)
			button(g,p,true)
			var d := Vector2(0, {"tap":5,"soft":27,"medium":87}.get(test,162))
			if test == "burst": d = Vector2(sin(j * 1.7)*95, 30+(j*53)%135)
			var end: Vector2 = p + d * g.board_scale / g.board_zoom
			if test != "flick":
				var m := InputEventMouseMotion.new()
				m.position = end
				g._gui_input(m)
				for i in 3: g._process(1.0/60)
			if test == "menu":
				g.menu.show()
				g._process(1.0 / 60)
				g.menu.hide()
			button(g,p if test == "return" else end,false,test == "cancel")
			var frames := 0
			for i in (9 if count > 1 else 240):
				var t := Time.get_ticks_usec()
				g._process(1.0/60)
				times.append(Time.get_ticks_usec()-t)
				if q.fly: frames += 1
				for b in c.blobs:
					if not is_finite(b.cx) or not is_finite(b.cy): failed += 1
				if count == 1 and not q.fly: break
			if count == 1:
				flights[test] = frames
				print(test," shots=",c.thrown," flight=",frames)
		times.sort()
		if count > 1 and not times.is_empty(): print("burst shots=",c.thrown," p99_us=",times[int(times.size()*0.99)]," score=",c.score)
		if c.thrown != (0 if test in ["cancel","return","tap","menu"] else count): failed += 1
	if not (flights.get("soft",0) > flights.get("medium",0) and flights.get("medium",0) > flights.get("hard",0)):
		failed += 1
	g.queue_free()
	await process_frame
	sv.d = bak
	sv.save()
	print("FAILURES=",failed)
	quit(int(failed > 0))
