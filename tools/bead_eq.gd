extends "res://tools/balance_bot.gd"
## 구슬 물리 GDScript ↔ C++ 나란히 비교 (MT-261216-01): godot --headless --path . --script res://tools/bead_eq.gd -- <판 수> <씨앗>. 매 프레임 모든 점이 같으면 SAME
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var runs := int(a[0]); var s0 := int(a[1])
	var sv = root.get_node("/root/Save")
	if sv.features.is_empty(): sv._load_economy()
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/mollang_data.json"))
	for r in runs:
		var tr := []
		for mode in 2:
			seed(s0 + r)
			var core = load("res://scripts/game_core.gd").new()
			root.add_child(core)
			core.use_native = mode == 1
			core.stages = data["stages"]; core.mode = "endless"; core.prog = 10
			core.new_game()
			var hs := []; var us := []; var g := 0
			while not core.over and g < 400:
				g += 1
				for f in 45:
					var t0 := Time.get_ticks_usec()
					core.sim_step(1.0 / 60.0)
					us.append(Time.get_ticks_usec() - t0)
					var h := hash([core.score, core.gauge, core.blobs.size()])
					for b in core.blobs: h = hash([h, b.t, b.x, b.y, b.vx, b.vy, b.cx, b.cy, b.touch, b.rest])
					hs.append(h)
					if core.over: break
				if g == 30: core.shake_left = 9; core.do_shake()
				if g == 45: core.tilt_left = 9; core.do_tilt()
				if core.over or core.queue.is_empty() or not core.can_throw(): continue
				_aim(core, 0.2 + 0.2 * (r % 4))
				if g % 7 == 0 and core.queue.size():      # 위로 던지기
					core.sel = core.queue[randi() % core.queue.size()]; core.aim = randf_range(2.2, 4.0); core.pull = randf_range(0.5, 1.0); core.release(true)
			var sum := 0
			for u in us: sum += u
			us.sort()
			tr.append(hs)
			print("EQ|seed %d|%s|frames %d|throws %d|score %d|avg %.2f p95 %.2f max %.2f ms" % [s0 + r, "C++" if core.nat else "GD", hs.size(), core.thrown, core.score, sum / 1000.0 / us.size(), us[int(us.size() * .95)] / 1000.0, us[-1] / 1000.0])
			core.queue_free()
		var d := -1
		for i in mini(tr[0].size(), tr[1].size()):
			if tr[0][i] != tr[1][i]: d = i; break
		print("SAME" if d < 0 and tr[0].size() == tr[1].size() else "DIFF at frame %d" % d)
	quit()
