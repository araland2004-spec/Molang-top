extends SceneTree
## 며칠치 키우기를 「진짜 저장 코드」로 살아 보기 (docs/밸런스-기준.md 2026-12-20 04시). growth_econ.py 는 식을 옮겨 적은 계산기라, 게임과 맞는지 여기서 봐요.
##   gcc -shared -fPIC -O2 -o /tmp/clock_shift.so tools/clock_shift.c -ldl
##   HOME=/tmp/econ_home LD_PRELOAD=/tmp/clock_shift.so godot --headless --path . --script res://tools/econ_play.gd -- <실력 0.30|0.60|0.90> <날 수> <씨앗> [경제·스위치 덮어쓰기 JSON, 예: '{"growth":{"nest_friend":0},"features":{"star_all":false}}']
## ★ 저장을 처음부터 새로 해요 → HOME 을 꼭 다른 폴더로 (시계 라이브러리가 없으면 멈춰요).
## 판 점수·만든 숫자는 봇 표본(tools/balance_runs_*.txt)에서 뽑고, 보상·섬·상자·미션·추천은 scripts/ 의 함수를 그대로 불러요.
const PROF := {"0.30": [2, 1, 2, 1, 1], "0.60": [4, 2, 3, 3, 1], "0.90": [8, 3, 5, 3, 1]}      # 하루 무한 판 · 스테이지 · 들어오는 횟수 · 젤리 광고 · 상자 광고
var S
var sh := 0
var inc := {}
var runs := {}
var days_run := {}
var done := false

func _process(_d: float) -> bool:
	if not done:
		done = true
		_run()
		quit()
	return false

func _shift(sec: float) -> void:
	sh += int(sec)
	OS.set_environment("CLOCK_SHIFT", str(sh))

## 젤리가 는 만큼을 이름표로
func _gain(k: String, f: Callable) -> void:
	var a := int(S.d["jelly"])
	f.call()
	inc[k] = int(inc.get(k, 0)) + int(S.d["jelly"]) - a

func _load_runs() -> void:
	var key := ""
	for f in ["balance_runs_20261220.txt", "balance_runs_20261220_lift.txt"]:
		key = ""
		for l in FileAccess.get_file_as_string("res://tools/" + f).split("\n"):
			var p: PackedStringArray = l.split("|")
			if p[0] == "SET":
				key = "/" + p[2] + ("" if p[3] == "-" else "i") if p[2] != "0" else ""
			elif p[0] == "RUN":
				var m := {}
				for a in p[5].split(","):
					m[int(a.get_slice(":", 0))] = int(a.get_slice(":", 1))
				runs.get_or_add(p[1] + key, []).append([int(p[2]), int(p[3]), m])
			elif p[0] == "DAY":
				days_run.get_or_add(p[1], []).append(int(p[4].trim_prefix("score ")))

func _deck(sk: String, first: bool) -> Array:
	var rv: int = S.Revive.step()
	for k in (["/20i"] if first and rv >= 17 else []) + (["/20"] if rv >= 15 else ["/10"] if rv >= 5 else []):
		if runs.has(sk + k):
			return runs[sk + k]
	return runs[sk]

func _made(m: Dictionary) -> void:
	for t in m:
		for i in m[t]:
			S.dex_add(t)

## game_screen._game_over 의 무한 판 정산과 같은 순서
func _endless(sk: String, first: bool) -> void:
	var r: Array = _deck(sk, first).pick_random()
	_shift(r[0] * 2.7 + 20)
	_gain("도감", _made.bind(r[2]))
	var sc := int(r[1] * (1.0 + S.mol_bonus("score") / 100.0))
	S.bump("endless")
	if S.endless_paid_left() > 0:
		var j: int = int(S.endless_jelly(sc, false, true) * (1.0 + S.mol_bonus("jelly") / 100.0)) + S.endless_bonus(sc, r[0])
		var e: Dictionary = S.d["erew"]
		if e.get("day", "") != S.kst_day():
			e = {"day": S.kst_day(), "n": 0}
		e["n"] = int(e["n"]) + 1
		S.d["erew"] = e
		_gain("판", func(): S.add_jelly(j))
		if ads > 1:
			_gain("광고", func(): S.res_x2_take(j))
	S.box_gift("play")

var ads := 0
func _claims() -> void:
	while S.quest_ready():
		_gain("퀘스트", S.quest_claim)
	for m in S.dm_list():
		if m["ready"]:
			_gain("미션", S.dm_claim.bind(m["id"]))
	if S.dm_all_ready():
		_gain("미션", S.dm_claim_all)

func _grow_all() -> void:
	for t in S.Grow.waiting():
		if S.mol_cost(t, 0) == 0:
			S.mol_lvup(t)
	for k in _friends():
		_gain("퀘스트", S.Grow.reveal.bind(k))
		if S.Story.awake_ready(k):
			S.Story.awaken(k)

func _hi(n: int) -> bool:
	return S.Revive.done() and _friends().all(func(k): return S.star_lv(k) >= n)

func _friends() -> Array:
	return load("res://scripts/ui/grow_pick.gd")._friends().filter(func(k): return S.friend_lv(k) > 0)

var ups := 0
## 젤리 쓰기: 게임의 추천(결과 카드 줄)을 따르고, 더 싼 연구·상자·열 수 있는 섬이 있으면 그것부터
func _spend() -> void:
	var GP = load("res://scripts/ui/grow_pick.gd")
	for guard in 2000:
		_grow_all()
		while S.box_stock() > 0 and not S.box_open(1).is_empty():
			pass
		for e in S.Isles.conf()["list"]:
			var id := str(e["id"])
			if not bool(e.get("box", false)) and not S.isle_bought(id) and S.Isles.friend_ready(S, id):
				S.isle_buy(id)
		var p: Dictionary = GP.pick_all()
		var c: float = float(p.get("cost", 1e12)) if p.get("ok", false) else 1e12
		var rs := ""
		for r in S.research_list():
			if S.research_block(r["id"]) == "" and S.research_cost(r["id"]) / 1.5 < c:
				c = S.research_cost(r["id"]) / 1.5
				rs = r["id"]
		if S.box_buy_left() > 0 and S.box_can(1) and S.box_price(1) / 3.0 < c and S.boxmol_count() < S.BOX_MOLS.size():
			S.box_open(1)
			continue
		if rs != "":
			S.research_buy(rs)
			continue
		if not p.get("ok", false):
			return
		if p.has("star"):
			if not S.buy_stars(p["who"]): return
		elif p.has("step"):
			while not S.Revive.pour().get("up", true):
				if S.Revive.chunk() <= 0: break
		elif p["k"] is String:
			S.box_lvup(p["k"]); ups += 1
		else:
			S.mol_lvup(p["k"]); ups += 1

func _run() -> void:
	S = root.get_node("Save")
	var a := OS.get_cmdline_user_args()
	var sk: String = a[0]
	var t0 := Time.get_unix_time_from_system()
	_shift(86400)
	if Time.get_unix_time_from_system() - t0 < 80000 or OS.get_environment("HOME") == "/root":
		print("시계 라이브러리(LD_PRELOAD)와 다른 HOME 이 필요해요")
		return
	seed(int(a[2]))
	S._load_economy()
	if a.size() > 3:
		var o: Dictionary = JSON.parse_string(a[3])
		for sec in o:
			for k in o[sec]:
				if sec == "features": S.features[k] = o[sec][k]
				else: S.economy[sec][k] = o[sec][k]
	S.reset_all()
	S.d["onb"] = "done"
	_load_runs()
	var P: Array = PROF[sk]
	ads = P[3]
	_shift(86400 - fmod(Time.get_unix_time_from_system() + 9 * 3600, 86400.0) + 9 * 3600)      # 한국 시간 아침 9시부터
	var mile := {}
	for day in range(1, int(a[1]) + 1):
		inc = {}; ups = 0
		var start := Time.get_unix_time_from_system()
		S.dm_state()
		_gain("미션", S.att_claim)
		_gain("선물", S.take_free_gift)
		for i in P[4]: S.box_gift("ad")
		for ses in P[2]:
			_gain("섬", S.farm_collect)
			_spend()
			for g in P[0]:
				if g % P[2] == ses: _endless(sk, g == 0)
			if ses < ads: _gain("광고", S.take_ad_reward)
			if ses == 0:
				for s in (6 if day == 1 else P[1]):      # 첫날은 처음 안내로 6단계까지
					if int(S.d["prog"]) < S.data.get("stages", []).size():
						var n := int(S.d["prog"])
						S.d["prog"] = n + 1
						_shift(90)
						_gain("판", func(): S.add_jelly(S.stage_jelly(n, true)))
						S.bump("stage_win")
			if ses == P[2] - 1 and S.league.start_daily():
				_shift(420)
				var r: String = str(S.league.rule()["id"])
				_gain("오늘의판", S.league.finish_daily.bind(days_run[r].pick_random()))
			_claims()
			_spend()
			if ses < P[2] - 1: _shift(14.0 * 3600 / P[2])
		var T := 0
		for k in inc: T += inc[k]
		var mx := [0, 0]
		for k in _friends():
			mx[0] += 1
			if S.friend_lv(k) >= 10: mx[1] += 1
		print("DAY|%d|%d|섬 %d%%|%s|레벨 업 %d|친구 %d(다 큼 %d) 상자 %d|섬 %d단계|시간당 %.1f|남음 %d" % [day, T, 100 * int(inc.get("섬", 0)) / maxi(1, T), JSON.stringify(inc), ups, mx[0], mx[1], S.boxmol_count(), S.Revive.step(), S.farm_rate_f(), S.d["jelly"]])
		for q in [["살리기10", S.Revive.step() >= 10], ["살리기 끝", S.Revive.done()], ["상자 전부", S.boxmol_count() >= S.BOX_MOLS.size()], ["레벨 끝", mx[0] >= 35 and mx[0] == mx[1]], ["가족 끝", S.BOX_MOLS.all(func(m): return int(S.boxmol().get(m["id"], 0)) > int(S._gv("family_max")))],
				["별빛 다", _hi(1)], ["무지개 다", _hi(2)], ["은하수 다", _hi(3)]]:
			if q[1] and not mile.has(q[0]): mile[q[0]] = day
		_shift(86400 - (Time.get_unix_time_from_system() - start))
	print("MILE|%s|%s" % [sk, JSON.stringify(mile)])
