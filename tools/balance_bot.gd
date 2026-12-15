extends SceneTree
## 밸런스 봇 (docs/밸런스-기준.md): 무한 모드를 실력이 다른 봇으로 끝까지 플레이
## godot --headless --path . --script res://tools/balance_bot.gd -- <실력 0~1> <판 수> <씨앗>
## 출력: RUN|실력|던진 수|점수|최고 단계|단계:만든 횟수,…  (실력 0.3 = 가볍게 · 0.6 = 보통 · 0.9 = 잘하는 사람)
## 인자: <skill 0~1> <판 수> <seed> [스위치 덮어쓰기 JSON, 예: '{"soft_phys":false}']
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

# [12-11 04시] _initialize 에선 아직 자동 로드(Save)가 트리에 없어 스위치를 못 읽어요 → 첫 프레임에 돌려요.
var _started := false
func _process(_dt: float) -> bool:
	if not _started:
		_started = true
		_run()
	return false

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var skill := float(a[0]) if a.size() > 0 else 0.8
	var runs := int(a[1]) if a.size() > 1 else 3
	seed(int(a[2]) if a.size() > 2 else 1)
	# [12-11 04시] --script 로 돌면 스위치(features.json)가 비어 늘 기본값이었어요 → 먼저 읽어요.
	# 4번째 인자 = 스위치 덮어쓰기 JSON (예: '{"soft_phys":false}') — 게임 파일은 안 바꿔요.
	var sv = root.get_node_or_null("/root/Save")
	if sv and sv.features.is_empty():
		sv._load_economy()
	if sv and a.size() > 3 and a[3] != "-":
		var fo = JSON.parse_string(a[3])
		if fo is Dictionary:
			for k in fo:
				sv.features[k] = fo[k]
			print("FEAT|%s" % JSON.stringify(fo))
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
		# [12-16 02시] 구슬 물리는 판 시간이 time_scale 배로 느려서, 던지는 사이도 그만큼 길게(같은 판 시간 40프레임)
		var gap := int(40.0 / core.bead_phys.time_scale) if core.bead_phys else 40
		var guard := 0
		while not core.over and guard < 900:
			guard += 1
			for f in gap:
				core.sim_step(1.0 / 60.0)
			if core.over or core.queue.is_empty() or not core.can_throw(): continue
			_aim(core, skill)
		var ks := made.keys(); ks.sort()
		var ms := []
		for k in ks: ms.append("%d:%d" % [k, made[k]])
		print("RUN|%.2f|%d|%d|%d|%s" % [skill, core.thrown, core.score, core.max_tier, ",".join(ms)])
		core.queue_free()
	quit()
