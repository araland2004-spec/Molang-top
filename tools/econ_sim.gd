extends SceneTree
## 경제 시뮬레이터 (로드맵 F1, docs/밸런스-기준.md) — 헤드리스로 「하루 판 N번 + 방치」 플레이어를 며칠 돌려 젤리 곡선을 봐요.
## godot --headless --path . --script res://tools/econ_sim.gd -- [실력 0.6] [날 수 7] [하루 무한 판 5] [하루 접속 3] [runs.txt] [씨앗 1] [실험 JSON]
##   실험 JSON (F8 비교 실험, 게임 기본값은 안 바꿈): {"growth": {growth.json 키 덮어쓰기}, "economy": {economy.json 절 덮어쓰기},
##     "puzzle": {"per_throw": 판 한 번에 던진 수당 추가 젤리, "cap": 판당 상한}}  예: '{"growth":{"farm_tier":0.5}}' 
##   runs.txt = tools/balance_bot.gd 출력(RUN| 줄)을 저장한 파일. 없으면 아래 PROFILE(2026-12-07 측정)을 써요.
## 수식은 게임과 똑같이 scripts/save.gd 함수(stage_jelly·endless_jelly·dex_reward·mol_need·mol_cost·farm_rate·mol_bonus)를
## data/economy.json · data/growth.json 값으로 불러 써요. 저장 파일은 건드리지 않아요(Save 를 따로 만들어 d 만 바꿈, save() 안 부름).
##
## 플레이어 모형 [자동 결정 2026-12-07 03시 — 바꾸려면 아래 상수]
## - 하루 16시간 깨어 있고, 접속 C번을 고르게(첫 접속 = 설치 시각). 접속마다: 섬 젤리 받기 → 그날 할 판 나눠 하기 → 젤리 쓰기 → 섬 받기
## - 그날 할 판: 스테이지 입장 하루 5번(안 깬 단계부터, 봇 측정상 1~10 모두 1판에 깸, 다 깨면 다시 하기) · 오늘의 판 1번 · 무한 N판(보상은 하루 5판까지)
## - 판 하나 = PROFILE 에서 무작위 한 판(던진 수·점수·단계별 만든 횟수). 판 시간 = 던진 수 × THROW_SEC. 스테이지 판은 만든 횟수 × STAGE_MADE(STAGE_MAX_T 단계까지), 시간 STAGE_MIN 분
## - 젤리 쓰기: ⓪ 처음 상자 BOX_FIRST 개는 먼저 ① 레벨 업 할 수 있는 몰랑이 중 가장 싼 것부터 계속 ② 레벨 업이 젤리 말고 다른 이유로 막혔고 젤리 ≥ 상자 값이면 상자 1개(중복이면 젤리 돌려받음)
## - 둥지판(F3)·연구(F5)·오늘의 미션(F6)은 아직 없어서 0 — 생기면 여기에 더해요

const WAKE_H := 16.0          # 하루 깨어 있는 시간
const THROW_SEC := 2.5        # 사람 기준 던지기 한 번 (밸런스-기준 판 길이 계산과 같음)
const STAGE_MIN := 3.0        # 스테이지 한 판 분
const STAGE_MADE := 0.3       # 스테이지 판에서 만드는 횟수 = 무한 한 판의 30%
const DAILY_MIN := 6.0        # 오늘의 판 한 판 분
const STAGE_MAX_T := 7        # 스테이지 판에서 만드는 가장 큰 단계(1~10단계 목표가 128 까지)
const BOX_FIRST := 2          # 처음 상자 2개는 살 수 있으면 레벨 업보다 먼저(퀘스트 「상자 열기」·첫날 목표)

## balance_bot 실측 (2026-12-07 03시, main 666f266, 실력 0.3 ×4 · 0.6 ×2 · 0.9 ×4): [실력, 던진 수, 점수, 최고 단계, {단계: 만든 횟수}]
var PROFILE := [
	[0.60, 230, 57198, 11, {1: 22, 2: 41, 3: 55, 4: 54, 5: 44, 6: 36, 7: 22, 8: 11, 9: 5, 10: 2, 11: 1}],
	[0.60, 164, 21250, 10, {1: 19, 2: 30, 3: 35, 4: 35, 5: 37, 6: 24, 7: 13, 8: 6, 9: 2, 10: 1}],
	[0.30, 232, 57050, 11, {1: 16, 2: 37, 3: 51, 4: 49, 5: 46, 6: 38, 7: 22, 8: 12, 9: 5, 10: 2, 11: 1}],
	[0.30, 198, 27483, 10, {1: 23, 2: 37, 3: 48, 4: 47, 5: 34, 6: 26, 7: 13, 8: 7, 9: 2, 10: 1}],
	[0.30, 183, 30362, 10, {1: 19, 2: 27, 3: 37, 4: 40, 5: 36, 6: 28, 7: 16, 8: 8, 9: 4, 10: 1}],
	[0.30, 75, 2634, 8, {1: 4, 2: 11, 3: 16, 4: 13, 5: 8, 6: 7, 7: 3, 8: 1}],
	[0.90, 117, 22715, 10, {1: 12, 2: 22, 3: 26, 4: 28, 5: 21, 6: 14, 7: 8, 8: 5, 9: 2, 10: 1}],
	[0.90, 197, 36204, 10, {1: 24, 2: 40, 3: 43, 4: 45, 5: 39, 6: 34, 7: 18, 8: 9, 9: 4, 10: 1}],
	[0.90, 200, 41987, 10, {1: 22, 2: 39, 3: 48, 4: 53, 5: 42, 6: 32, 7: 20, 8: 11, 9: 5, 10: 2}],
	[0.90, 244, 48429, 11, {1: 32, 2: 41, 3: 52, 4: 53, 5: 48, 6: 33, 7: 22, 8: 14, 9: 6, 10: 3, 11: 1}],
]

var puzzle := {}      # F8 실험 B: 판 보상 더하기 {per_throw, cap}
var S                 # scripts/save.gd 인스턴스 (트리에 안 붙임 → _ready·저장 없음)
var t_h := 0.0        # 설치 뒤 지난 시간
var play_min := 0.0   # 실제로 판을 한 분
var farm_t := 0.0     # 섬 젤리 마지막으로 받은 시각(시간)
var earn := {"stage": 0, "endless": 0, "daily": 0, "dex": 0, "farm": 0, "box_dup": 0}
var spent := {"lvup": 0, "box": 0}
var boxes := 0
var day_earn := {}    # 날 → {합, 섬}
var marks := [1.0 / 6.0, 0.5, 1.0, 24.0, 72.0, 168.0]
var marks_done := {}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var skill := float(a[0]) if a.size() > 0 else 0.6
	var days := int(a[1]) if a.size() > 1 else 7
	var games := int(a[2]) if a.size() > 2 else 5
	var checkins := maxi(1, int(a[3]) if a.size() > 3 else 3)
	if a.size() > 4 and a[4] != "-" and FileAccess.file_exists(a[4]):
		_load_runs(a[4])
	seed(int(a[5]) if a.size() > 5 else 1)
	var exp_json: Dictionary = {}
	if a.size() > 6 and a[6] != "-":
		var pj = JSON.parse_string(a[6])
		if pj is Dictionary:
			exp_json = pj
	var pool := PROFILE.filter(func(p): return absf(float(p[0]) - skill) < 0.11)
	if pool.is_empty():
		pool = PROFILE
	S = load("res://scripts/save.gd").new()
	S._load_growth()
	S._load_economy()
	# F8 비교 실험: 게임 파일은 그대로, 이 시뮬레이터 안에서만 덮어써요
	if exp_json.get("growth") is Dictionary:
		for k in exp_json["growth"]:
			S.growth[k] = exp_json["growth"][k]
		S.MOL_LV_MAX = int(S.growth.get("lv_max", S.MOL_LV_MAX))
		S.FARM_CAP_H = float(S.growth.get("farm_cap_h", S.FARM_CAP_H))
	if exp_json.get("economy") is Dictionary:
		for sec in exp_json["economy"]:
			var cur = S.economy.get(sec, {})
			if cur is Dictionary and exp_json["economy"][sec] is Dictionary:
				for k in exp_json["economy"][sec]:
					cur[k] = exp_json["economy"][sec][k]
				S.economy[sec] = cur
	puzzle = exp_json.get("puzzle", {}) if exp_json.get("puzzle") is Dictionary else {}
	if not exp_json.is_empty():
		print("EXP|%s" % JSON.stringify(exp_json))
	S.d["dex"] = {}
	S.d["boxmol"] = {}
	print("SIM|실력 %.1f|%d일|하루 무한 %d판|하루 접속 %d번|판 표본 %d개|시작 젤리 %d" % [skill, days, games, checkins, pool.size(), int(S.d["jelly"])])
	print("열|시각|플레이 분|젤리|번 젤리 합(판·스테·오늘·도감·섬)|쓴 젤리(레벨·상자)|각성|레벨 합|섬 시간당|상자")
	var prog := 0
	var gap := WAKE_H / checkins
	for day in days:
		day_earn[day] = {"all": 0, "farm": 0}
		var stage_left := 5
		var daily_left := 1
		var endless_left := games
		var paid_left: int = S.ENDLESS_PAID
		for c in checkins:
			_advance(day * 24.0 + c * gap)
			_collect(day)
			# 이번 접속에 할 판 (남은 걸 남은 접속 수로 나눔, 첫 접속에 스테이지·오늘의 판 먼저)
			var left_c := checkins - c
			var n_st := stage_left if c == 0 else 0
			var n_dy := daily_left if c == 0 else 0
			var n_en := int(ceil(float(endless_left) / left_c))
			for i in n_st:
				var first := prog < 10
				var j: int = S.stage_jelly(prog if first else 9, first)
				if first: prog += 1
				_add("stage", j, day)
				_made(pool, STAGE_MADE, day)
				_play(STAGE_MIN, day)
			stage_left -= n_st
			for i in n_dy:
				var r: Array = pool[randi() % pool.size()]
				_add("daily", S.econ_i("daily", "base", 30) + S.endless_jelly(int(r[2])), day)
				_made_run(r, 1.0, day)
				_play(DAILY_MIN, day)
			daily_left -= n_dy
			for i in n_en:
				var r: Array = pool[randi() % pool.size()]
				if paid_left > 0:
					paid_left -= 1
					_add("endless", int(S.endless_jelly(int(r[2])) * (1.0 + S.mol_bonus("jelly") / 100.0)), day)
					if not puzzle.is_empty():      # 실험 B: 던진 수 비례 추가(상한) — 하루 보상 판 안에서만
						_add("endless", mini(int(puzzle.get("cap", 0)), int(round(float(puzzle.get("per_throw", 0.0)) * int(r[1])))), day)
				_made_run(r, 1.0, day)
				_play(int(r[1]) * THROW_SEC / 60.0, day)
			endless_left -= n_en
			_spend()
			_collect(day)
	_advance(days * 24.0)
	var tot := 0
	for k in earn: tot += int(earn[k])
	for day in day_earn:
		var de: Dictionary = day_earn[day]
		print("DAY|%d일째|번 젤리 %d|섬 %d (%d%%)" % [day + 1, de["all"], de["farm"], roundi(100.0 * de["farm"] / maxf(1.0, de["all"]))])
	print("END|번 젤리 %d|판 %d · 스테이지 %d · 오늘의 판 %d · 도감 %d · 섬 %d · 상자 중복 %d|레벨 업 %d · 상자 %d개 %d|남은 젤리 %d|플레이 %.0f분" % [
		tot, earn["endless"], earn["stage"], earn["daily"], earn["dex"], earn["farm"], earn["box_dup"], spent["lvup"], boxes, spent["box"], int(S.d["jelly"]), play_min])
	S.free()
	quit()


func _load_runs(path: String) -> void:
	var out := []
	for line in FileAccess.get_file_as_string(path).split("\n"):
		var p := line.strip_edges().split("|")
		if p.size() < 6 or p[0] != "RUN":
			continue
		var m := {}
		for kv in p[5].split(","):
			var q := kv.split(":")
			if q.size() == 2: m[int(q[0])] = int(q[1])
		out.append([float(p[1]), int(p[2]), int(p[3]), int(p[4]), m])
	if not out.is_empty():
		PROFILE = out


## 시간을 앞으로 (중간에 지나는 기준 시각마다 한 줄)
func _advance(to_h: float) -> void:
	for m in marks:
		if not marks_done.has(m) and to_h >= m and t_h < m + 0.0001:
			t_h = m
			_row("%s" % _hname(m))
			marks_done[m] = true
	t_h = maxf(t_h, to_h)


func _hname(h: float) -> String:
	if h < 1.0: return "%d분" % roundi(h * 60)
	if h < 24.0: return "%d시간" % roundi(h)
	return "%d일" % roundi(h / 24.0)


func _row(tag: String) -> void:
	var lv := 0
	for k in S.dex(): lv += int(S.dex()[k].get("lv", 0))
	var tot := 0
	for k in earn: tot += int(earn[k])
	print("T|%s|%.0f|%d|%d (%d·%d·%d·%d·%d)|%d·%d|%d|%d|%d|%d" % [tag, play_min, int(S.d["jelly"]), tot, earn["endless"], earn["stage"], earn["daily"], earn["dex"], earn["farm"],
		spent["lvup"], spent["box"], S.mol_awake_count(), lv, S.farm_rate(), boxes])


func _play(minutes: float, _day: int) -> void:
	play_min += minutes
	_advance(t_h + minutes / 60.0)


func _add(src: String, n: int, day: int) -> void:
	if n <= 0: return
	earn[src] = int(earn[src]) + n
	S.d["jelly"] = int(S.d["jelly"]) + n
	day_earn[day]["all"] += n
	if src == "farm": day_earn[day]["farm"] += n


func _made_run(r: Array, mul: float, day: int, max_t := 99) -> void:
	var m: Dictionary = r[4]
	for t in m:
		if int(t) > max_t: continue
		var n := int(round(int(m[t]) * mul))
		if n <= 0: continue
		var k := str(t)
		var e: Dictionary = S.dex().get(k, {"n": 0, "s": 0})
		if int(e.get("n", 0)) == 0 and int(t) >= S.DEX_FROM and int(t) <= S.DEX_TO:
			_add("dex", S.dex_reward(int(t)), day)
		e["n"] = int(e.get("n", 0)) + n
		S.dex()[k] = e


func _made(pool: Array, mul: float, day: int) -> void:
	_made_run(pool[randi() % pool.size()], mul, day, STAGE_MAX_T)


## 섬(농장) 젤리 받기: 시간당 × 지난 시간(상한 farm_cap_h)
func _collect(day: int) -> void:
	var h := clampf(t_h - farm_t, 0.0, S.FARM_CAP_H)
	farm_t = t_h
	_add("farm", int(S.farm_rate() * h), day)


func _spend() -> void:
	while boxes < BOX_FIRST and int(S.d["jelly"]) >= S.BOX_PRICE:
		S.d["jelly"] = int(S.d["jelly"]) - S.BOX_PRICE
		spent["box"] += S.BOX_PRICE
		boxes += 1
		_box_one()
	while true:
		var best := -1
		var bc := 1 << 30
		var other_block := true
		for k in S.dex():
			var t := int(k)
			var why: String = S.mol_block(t)
			var lv: int = S.mol_lv(t)
			if why == "" or why == "젤리가 모자라요":
				other_block = other_block and why != "젤리가 모자라요"
			if why == "":
				var c: int = S.mol_cost(t, lv)
				if c < bc: bc = c; best = t
		if best >= 0:
			_collect_at_rate()
			var e: Dictionary = S.dex()[str(best)]
			S.d["jelly"] = int(S.d["jelly"]) - bc
			spent["lvup"] += bc
			e["lv"] = int(e.get("lv", 0)) + 1
			continue
		if other_block and int(S.d["jelly"]) >= S.BOX_PRICE:
			S.d["jelly"] = int(S.d["jelly"]) - S.BOX_PRICE
			spent["box"] += S.BOX_PRICE
			boxes += 1
			_box_one()
			continue
		break


## 레벨이 바뀌기 전에 섬 젤리 정산 (게임의 farm_collect_silent 와 같음)
func _collect_at_rate() -> void:
	var h := clampf(t_h - farm_t, 0.0, S.FARM_CAP_H)
	farm_t = t_h
	var n := int(S.farm_rate() * h)
	if n > 0:
		earn["farm"] += n
		S.d["jelly"] = int(S.d["jelly"]) + n
		var day := int(t_h / 24.0)
		if day_earn.has(day):
			day_earn[day]["all"] += n
			day_earn[day]["farm"] += n


func _box_one() -> void:
	var w: Array = S.RARITY_W
	var v: float = randf() * (float(w[0]) + float(w[1]) + float(w[2]))
	var rr: int = 2 if v > float(w[0]) + float(w[1]) else (1 if v > float(w[0]) else 0)
	var pool: Array = S.BOX_MOLS.filter(func(m): return int(m["r"]) == rr)
	var m: Dictionary = pool[randi() % pool.size()]
	if int(S.boxmol().get(m["id"], 0)) > 0:
		earn["box_dup"] += S.BOX_DUP_JELLY
		S.d["jelly"] = int(S.d["jelly"]) + S.BOX_DUP_JELLY
	S.boxmol()[m["id"]] = int(S.boxmol().get(m["id"], 0)) + 1
