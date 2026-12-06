extends SceneTree
## 밸런스 봇 (docs/밸런스-기준.md): 무한 모드를 실력이 다른 봇으로 끝까지 플레이
## godot --headless --path . --script res://tools/balance_bot.gd -- <실력 0~1> <판 수> <씨앗>
## 출력: RUN|실력|던진 수|점수|최고 단계|단계:만든 횟수,…  (실력 0.3 = 가볍게 · 0.6 = 보통 · 0.9 = 잘하는 사람)
## 인자: <skill 0~1> <판 수> <seed>
var made := {}

func _aim(core, skill: float) -> void:
	var best = null
	var bs := -1e9
	var baim := 0.0
	var bp := 0.5
	if randf() < skill:
		for q in core.queue:
			for b in core.blobs:
				if b.row or b.lane or b.t != q.t:
					continue
				var d := Vector2(b.cx - q.cx, b.cy - q.cy)
				if d.y < 10:
					continue
				var sc: float = b.t * 10 - d.length() * 0.02
				if sc > bs:
					bs = sc; best = q; baim = atan2(d.x, d.y); bp = clampf(0.25 + d.length() / 700.0, 0.25, 0.8)
	if best == null:
		best = core.queue[randi() % core.queue.size()]
		baim = randf_range(-0.5, 0.5)
		bp = randf_range(0.3, 0.7)
	# 사람 손떨림
	baim += randf_range(-0.08, 0.08) * (1.5 - skill)
	core.sel = best; core.aim = baim; core.pull = bp
	core.release(true)

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var skill := float(a[0]) if a.size() > 0 else 0.8
	var runs := int(a[1]) if a.size() > 1 else 3
	seed(int(a[2]) if a.size() > 2 else 1)
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/mollang_data.json"))
	for r in runs:
		var core = load("res://scripts/game_core.gd").new()
		root.add_child(core)
		core.stages = data["stages"]
		core.mode = "endless"
		core.prog = 10
		made = {}
		core.made.connect(func(t, _s): made[t] = int(made.get(t, 0)) + 1)
		core.new_game()
		for f in 60: core.sim_step(1.0 / 60.0)
		var guard := 0
		while not core.over and guard < 900:
			guard += 1
			for f in 40:
				core.sim_step(1.0 / 60.0)
			if core.over or core.queue.is_empty() or not core.can_throw(): continue
			_aim(core, skill)
		var ks := made.keys(); ks.sort()
		var ms := []
		for k in ks: ms.append("%d:%d" % [k, made[k]])
		print("RUN|%.2f|%d|%d|%d|%s" % [skill, core.thrown, core.score, core.max_tier, ",".join(ms)])
		core.queue_free()
	quit()
