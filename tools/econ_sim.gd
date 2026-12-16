extends SceneTree
## 경제 시뮬레이터 (로드맵 F1, docs/밸런스-기준.md) — 헤드리스로 「하루 판 N번 + 방치」 플레이어를 며칠 돌려 젤리 곡선을 봐요.
## godot --headless --path . --script res://tools/econ_sim.gd -- [실력 0.6] [날 수 7] [하루 무한 판 5] [하루 접속 3] [runs.txt] [씨앗 1] [실험 JSON]
##   실험 JSON (F8 비교 실험, 게임 파일은 안 바꿈): {"growth": {growth.json 키 덮어쓰기}, "economy": {economy.json 절 덮어쓰기},
##     "features": {features.json 스위치 덮어쓰기}, "puzzle": {"per_throw": 던진 수당 추가, "cap": 판당 상한} (옛 실험 B),
##     "x2": true = 오프라인 보상 하루 1번 보석 2배(보석 수입은 모형에 없음 — 쓴 보석만 셈), "plan": "full"|"endless_only"|"some"}
##     "gems": true = 보석 장부(출석·미션·7일 연속 보석을 세고 2배는 잔액이 있을 때만), "gx": N = 잔액이 N 넘으면 보석 교환 맨 아래 칸으로 젤리 (12-10 04시), "gem0": 시작 보석
##     stage_clear_chance: 스테이지 판당 성공률 가정(0~1). 생략 시 실력별 0.70·0.85·0.95.
##     plan: full = 매일 스테이지 5·오늘의 판 1·무한 N / endless_only = 무한만 / some = 스테이지·오늘의 판은 이틀에 한 번
##   2026-12-07 GPT 검수(#19 06:25) 반영: 판 보상·만든 횟수는 판이 끝난 시각에 지급, 판 표본 RNG 와 상자 RNG 분리,
##   상자 중복 환급도 날별 합에 넣고 따로 표시(비중 분모 = 모든 번 젤리), 30·90일 기준 시각, END 에 최종 상태, 실제 플레이 10·30·60분 기준 줄(P|)
##   runs.txt = tools/balance_bot.gd 출력(RUN| 줄)을 저장한 파일. 없으면 아래 PROFILE(2026-12-07 측정)을 써요.
## 수식은 게임과 똑같이 scripts/save.gd 함수(stage_jelly·endless_jelly·dex_reward·mol_need·mol_cost·farm_rate·mol_bonus)를
## data/economy.json · data/growth.json 값으로 불러 써요. 저장 파일은 건드리지 않아요(Save 를 따로 만들어 d 만 바꿈, save() 안 부름).
##
## 플레이어 모형 [자동 결정 2026-12-07 03시 — 바꾸려면 아래 상수]
## - 하루 16시간 깨어 있고, 접속 C번을 고르게(첫 접속 = 설치 시각). 접속마다: 섬 젤리 받기 → 그날 할 판 나눠 하기 → 젤리 쓰기 → 섬 받기
## - 그날 할 판: 스테이지 입장 하루 5번(안 깬 단계부터, 실패하면 같은 단계 재시도, 다 깨면 다시 하기) · 오늘의 판 1번 · 무한 N판(보상은 하루 5판까지)
## - 판 하나 = PROFILE 에서 무작위 한 판(던진 수·점수·단계별 만든 횟수). 판 시간 = 던진 수 × THROW_SEC. 스테이지 판은 만든 횟수 × STAGE_MADE(STAGE_MAX_T 단계까지), 시간 STAGE_MIN 분
## - 젤리 쓰기(판이 끝날 때마다 + 접속 끝): ⓪ 처음 상자 BOX_FIRST 개는 먼저 ① 레벨 업 할 수 있는 몰랑이 중 가장 싼 것부터 계속 ② 레벨 업이 젤리 말고 다른 이유로 막혔고 젤리 ≥ 상자 값이면 상자 1개(중복이면 젤리 돌려받음)
## - 「섬 비중」= 섬 농장(방치 수입). (둥지판은 12-08 디렉터 결정으로 지움)

const WAKE_H := 16.0          # 하루 깨어 있는 시간
const THROW_SEC := 2.5        # 사람 기준 던지기 한 번 (밸런스-기준 판 길이 계산과 같음)
const STAGE_MIN := 3.0        # 스테이지 한 판 분
const STAGE_MADE := 0.3       # 스테이지 판에서 만드는 횟수 = 무한 한 판의 30%
const DAILY_RUNS := "res://tools/balance_runs_20261216_daily.txt"      # 오늘의 판 표본(규칙별, 마지막 칸 = 규칙). 실험 JSON "daily_runs": "-" 면 예전 표본
const DAILY_MIN := 6.0        # 오늘의 판 한 판 분
const STAGE_MAX_T := 7        # 스테이지 판에서 만드는 가장 큰 단계(1~10단계 목표가 128 까지)
const BOX_FIRST := 2          # 처음 상자 2개는 살 수 있으면 레벨 업보다 먼저(퀘스트 「상자 열기」·첫날 목표)
## 스테이지 11~50 단계별 봇 클리어 (tools/stage_bot.gd 8판, 2026-12-09 02시 — 41·42·46 은 던지기 고친 뒤, 44 는 2판 0/2 라 1/8 로 봄)
## [2026-12-09 04시] 12-08 낮에 스테이지가 50단계로 늘고 하루 입장 제한이 꺼졌는데 시뮬레이터는 10단계까지만 셌어요 → 단계 수를 데이터에서 읽고,
## 11단계부터는 이 표(실력 0.6 기준) × 실력 배율, 1~10 은 예전 가정(0.70·0.85·0.95).
## [2026-12-14 04시] 12-12 저녁 sobosuba 물리·크기 2배 뒤 표로 바꿈: 12-13 04시 4판씩(×2) + 8판 다시 잰 단계는 합쳐서 /8
##   (35·39·40·50 = 12-13 04시 8판, 22·28·37·47 = 12-14 02시 8판). 예전 표(12-09 mochi 전): STAGE_BOT8_1209
const STAGE_BOT8 := {11: 6, 12: 8, 13: 8, 14: 8, 15: 8, 16: 8, 17: 8, 18: 8, 19: 6, 20: 8, 21: 4, 22: 6, 23: 8, 24: 8, 25: 6, 26: 0, 27: 8, 28: 6, 29: 6, 30: 8,
	31: 6, 32: 6, 33: 8, 34: 8, 35: 6, 36: 8, 37: 5, 38: 6, 39: 7, 40: 7, 41: 6, 42: 6, 43: 6, 44: 8, 45: 6, 46: 6, 47: 7, 48: 8, 49: 6, 50: 3}
const STAGE_BOT8_1209 := {11: 5, 12: 6, 13: 8, 14: 8, 15: 8, 16: 8, 17: 8, 18: 8, 19: 6, 20: 5, 21: 1, 22: 2, 23: 8, 24: 4, 25: 8, 26: 0, 27: 6, 28: 6, 29: 7, 30: 5,
	31: 5, 32: 3, 33: 3, 34: 6, 35: 2, 36: 7, 37: 2, 38: 2, 39: 4, 40: 4, 41: 6, 42: 3, 43: 6, 44: 1, 45: 7, 46: 5, 47: 7, 48: 8, 49: 4, 50: 3}
const STAGE_MIN_CHANCE := 0.15  # 봇이 0/8 인 단계(대기줄에서 128)도 사람은 가끔 깸 — 시뮬레이터가 영원히 막히지 않게 바닥값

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
var sobo := false     # [12-15 02시] "sobo": true = 표본이 sobosuba 판(무한) 판 → 젤리에 economy endless.sobo_score_div 적용 (오늘의 판도 같은 표본이라 같이 나눔 — 근사)
var bead := false     # [12-16 02시] "bead": true = 표본이 구슬 고리 물리(무한, phys_bead) 판 → 젤리에 endless.bead_score_mul. 오늘의 판은 예전 물리라 PROFILE 표본으로
var S                 # scripts/save.gd 인스턴스 (트리에 안 붙임 → _ready·저장 없음)
var t_h := 0.0        # 설치 뒤 지난 시간
var play_min := 0.0   # 실제로 판을 한 분
var farm_t := 0.0     # 섬 젤리 마지막으로 받은 시각(시간)
var earn := {"stage": 0, "endless": 0, "bonus": 0, "daily": 0, "dex": 0, "farm": 0, "box_dup": 0, "free": 0, "mission": 0, "gem_ex": 0}
var spent := {"lvup": 0, "box": 0, "research": 0}
var boxes := 0
var day_earn := {}    # 날 → {합, 섬}
var marks := [1.0 / 6.0, 0.5, 1.0, 24.0, 72.0, 168.0, 720.0, 2160.0]
var play_marks := [10.0, 30.0, 60.0]   # 실제 플레이 분 기준 (판이 끝난 시점에 확인)
var play_marks_done := {}
var rng_run := RandomNumberGenerator.new()   # 판 표본 고르기
var rng_stage := RandomNumberGenerator.new() # 성공 판정과 판 표본 추출을 분리
var rng_box := RandomNumberGenerator.new()   # 상자 뽑기 (지출이 달라도 판 순서가 같게)
var x2 := false
var plan := "full"
var gem_spent := 0
## 보석 장부 (12-10 04시): "gems": true 면 보석 수입(출석·미션 다 함·오늘의 판 7일 연속)을 세고 2배 받기는 잔액이 있을 때만,
## "gx": N 이면 잔액이 N 을 넘을 때 상점 보석 교환 맨 아래 칸(economy.json gem_exchange 마지막)으로 젤리를 바꿔요. 퀘스트 사슬·리그 보석은 안 셈(보수적).
var gems := false
var gx := -1
var gem_bal := 0
var gem_in := {"attend": 0, "mission": 0, "streak": 0}
var gem_ex_spent := 0
var daily_plays := 0
var x2_day := -1
var last_away_h := 0.0
var daily_real := false
var marks_done := {}
var att_days := 0


## 오늘의 판 표본 파일에서 그 실력 줄만
func _daily_runs(path: String, skill: float) -> Array:
	var out: Array = []
	if not FileAccess.file_exists(path):
		return out
	for ln in FileAccess.get_file_as_string(path).split("\n"):
		var f := ln.strip_edges().split("|")
		if f.size() < 6 or f[0] != "RUN" or absf(float(f[1]) - skill) > 0.16:
			continue
		var m := {}
		for kv in f[5].split(","):
			var p := kv.split(":")
			if p.size() == 2:
				m[int(p[0])] = int(p[1])
		out.append([float(f[1]), int(f[2]), int(f[3]), int(f[4]), m])
	return out


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var skill := float(a[0]) if a.size() > 0 else 0.6
	var days := int(a[1]) if a.size() > 1 else 7
	var games := int(a[2]) if a.size() > 2 else 5
	var checkins := maxi(1, int(a[3]) if a.size() > 3 else 3)
	if a.size() > 4 and a[4] != "-" and FileAccess.file_exists(a[4]):
		_load_runs(a[4])
	var sd := int(a[5]) if a.size() > 5 else 1
	seed(sd)
	rng_run.seed = sd * 7919 + 1
	rng_box.seed = sd * 104729 + 3
	rng_stage.seed = sd * 65537 + 7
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
		# [2026-12-16 04시] 아래 값은 save.gd 가 읽을 때 변수로 옮겨 둬서, 덮어써도 실험에 안 먹던 것(paid_per_day 5 와 8 이 똑같이 나옴) → 다시 옮겨요
		S.ENDLESS_PAID = S.econ_i("endless", "paid_per_day", 5)
		S.BOX_PRICE = S.econ_i("box", "price", 200)
		S.BOX10_PRICE = S.econ_i("box", "price10", 1800)
		S.BOX_DUP_JELLY = S.econ_i("box", "dup_jelly", 40)
	if exp_json.get("features") is Dictionary:
		for k in exp_json["features"]:
			S.features[k] = exp_json["features"][k]
	puzzle = exp_json.get("puzzle", {}) if exp_json.get("puzzle") is Dictionary else {}
	x2 = bool(exp_json.get("x2", false))
	gems = bool(exp_json.get("gems", false))
	gx = int(exp_json.get("gx", -1))
	gem_bal = int(exp_json.get("gem0", 0))
	plan = str(exp_json.get("plan", "full"))
	sobo = bool(exp_json.get("sobo", false))
	# [2026-12-15 04시] 03시 비교에서 sobo 표본 파일을 쓰면서 실험 JSON 에 "sobo": true 를 빠뜨려 ÷1.75 가 안 들어간 채 잼 →
	# 표본 파일 이름에 sobo 가 있고 "sobo" 를 안 적었으면 켜요(끄려면 "sobo": false 를 적기).
	if not exp_json.has("sobo") and a.size() > 4 and "sobo" in str(a[4]):
		sobo = true
		print("NOTE|표본 파일이 sobo 판이라 sobo 나누기를 켰어요 (끄려면 실험 JSON 에 \"sobo\": false)")
	bead = bool(exp_json.get("bead", a.size() > 4 and "bead" in str(a[4])))      # 표본 파일 이름에 bead 가 있으면 켜요
	var daily_pool: Array = pool
	if bead:
		sobo = false
		daily_pool = PROFILE.filter(func(q): return absf(float(q[0]) - skill) < 0.16)
		# [2026-12-16 04시] 오늘의 판은 지금 물리(liquid·1.0배 크기)로 다시 잰 표본을 써요 — 12-07 PROFILE(최고 5.7만 점)은 지금 판(약 400번 · 15만 점)보다 훨씬 작아 젤리를 적게 셌어요
		var dr := _daily_runs(str(exp_json.get("daily_runs", DAILY_RUNS)), skill)
		if not dr.is_empty():
			daily_pool = dr
			daily_real = true
		print("NOTE|구슬 물리 표본: 무한 젤리 = 점수 × bead_score_mul, 오늘의 판 표본 %d개 (%s)" % [daily_pool.size(), "12-16 다시 잰 것" if daily_real else "예전 판"])
	if not exp_json.is_empty():
		print("EXP|%s" % JSON.stringify(exp_json))
	S.d["dex"] = {}
	S.d["boxmol"] = {}
	print("SIM|실력 %.1f|%d일|하루 무한 %d판|하루 접속 %d번|판 표본 %d개|시작 젤리 %d|plan %s|보석 2배 %s|보너스 %s|씨앗 %d" % [skill, days, games, checkins, pool.size(), int(S.d["jelly"]), plan, "하루 1번" if x2 else "안 씀", "켬" if S.feat("endless_bonus", false) else "끔", sd])
	print("열|시각|플레이 분|젤리|번 젤리 합(판+보너스·스테·오늘·도감·섬·둥지)|쓴 젤리(레벨·상자)|각성|레벨 합|섬 시간당|상자|둥지 시간당·알")
	var assumed_clear_chance := 0.70 if skill < 0.45 else (0.85 if skill < 0.75 else 0.95)
	var stage_clear_chance := clampf(float(exp_json.get("stage_clear_chance", assumed_clear_chance)), 0.0, 1.0)
	print("STAGE_MODEL|판당 성공률 가정 %.0f%%" % (stage_clear_chance * 100.0))
	var n_stages := 10
	var md = JSON.parse_string(FileAccess.get_file_as_string("res://data/mollang_data.json"))
	if md is Dictionary and md.get("stages") is Array:
		n_stages = (md["stages"] as Array).size()
	if exp_json.has("stage_count"):
		n_stages = int(exp_json["stage_count"])
	var skill_mul := 0.8 if skill < 0.45 else (1.0 if skill < 0.75 else 1.15)
	var stage_per_day := int(exp_json.get("stage_per_day", S.STAGE_DAILY))
	print("STAGE_MODEL2|단계 %d|하루 스테이지 판 %d|11단계부터 봇 표 × %.2f|오늘의 무료 선물 %s" % [n_stages, stage_per_day, skill_mul, "켬" if S.feat("shop_free", true) else "끔"])
	var prog := 0
	var stage_attempts := 0
	var stage_clears := 0
	var gap := WAKE_H / checkins
	for day in days:
		day_earn[day] = {"all": 0, "farm": 0, "box_dup": 0}
		var play_side := plan == "full" or (plan == "some" and day % 2 == 0)
		var stage_left: int = stage_per_day if play_side else 0
		var daily_left := 1 if play_side else 0
		var endless_left := games
		var paid_left: int = S.ENDLESS_PAID
		for c in checkins:
			_advance(day * 24.0 + c * gap)
			_collect(day, true)
			if c == 0 and S.feat("shop_free", true):      # 상점 「오늘의 무료 선물」 하루 한 번 (12-09 02시)
				_add("free", S.free_gift_jelly(), day)
			if c == 0 and play_side and S.dm_on():      # 출석 (F6, 12-10 03시): 받은 날 수로 7칸, 젤리 칸만 셈(보석은 따로)
				var att: Array = S.dm_cfg("attend")
				_add("mission", int((att[att_days % att.size()] as Dictionary).get("jelly", 0)), day)
				_gem("attend", int((att[att_days % att.size()] as Dictionary).get("gem", 0)))
				att_days += 1
			# 이번 접속에 할 판 (남은 걸 남은 접속 수로 나눔, 첫 접속에 스테이지·오늘의 판 먼저)
			var left_c := checkins - c
			var n_st := stage_left if c == 0 else 0
			var n_dy := daily_left if c == 0 else 0
			var n_en := int(ceil(float(endless_left) / left_c))
			for i in n_st:
				# 판을 먼저 하고(시간), 끝난 시각에 보상·만든 횟수
				_play(STAGE_MIN, day)
				stage_attempts += 1
				var ch := stage_clear_chance
				if prog >= 10 and prog < n_stages and not exp_json.has("stage_clear_chance"):
					ch = clampf(float(STAGE_BOT8.get(prog + 1, 4)) / 8.0 * skill_mul, STAGE_MIN_CHANCE, 0.98)
				if rng_stage.randf() < ch or ch == 1.0:
					stage_clears += 1
					var first := prog < n_stages
					var j: int = S.stage_jelly(prog if first else 9, first)
					if first:
						prog += 1
					_add("stage", j, day)
				_made(pool, STAGE_MADE, day)
				_spend()      # 판이 끝날 때마다 젤리 쓰기 (12-07 GPT 검수: 첫 30분 실제 플레이 기준)
				_check_play_marks()
			stage_left -= n_st
			for i in n_dy:
				var r: Array = daily_pool[rng_run.randi() % daily_pool.size()]
				_play(int(r[1]) * THROW_SEC / 60.0 if daily_real else DAILY_MIN, day)
				_add("daily", S.econ_i("daily", "base", 30) + S.endless_jelly(int(r[2]), sobo), day)
				daily_plays += 1
				if daily_plays % 7 == 0:
					_gem("streak", S.econ_i("daily", "streak_gem", 30))
				_made_run(r, 1.0, day)
				_spend()      # 판이 끝날 때마다 젤리 쓰기 (12-07 GPT 검수: 첫 30분 실제 플레이 기준)
				_check_play_marks()
			daily_left -= n_dy
			for i in n_en:
				var r: Array = pool[rng_run.randi() % pool.size()]
				_play(int(r[1]) * THROW_SEC / 60.0, day)
				if paid_left > 0:
					paid_left -= 1
					var raw_score := int(r[2])
					var score_bonus := int(raw_score * S.mol_bonus("score") / 100.0)
					var final_score := raw_score + maxi(0, score_bonus)
					_add("endless", int(S.endless_jelly(final_score, sobo, bead) * (1.0 + S.mol_bonus("jelly") / 100.0)), day)
					# 게임과 같은 「끝까지 한 판」 보너스 (봇 판은 모두 정상 종료)
					_add("bonus", S.endless_bonus(final_score, int(r[1])), day)
					if not puzzle.is_empty():      # 옛 실험 B: 던진 수 비례 추가(상한)
						_add("bonus", mini(int(puzzle.get("cap", 0)), int(round(float(puzzle.get("per_throw", 0.0)) * int(r[1])))), day)
				_made_run(r, 1.0, day)
				_spend()      # 판이 끝날 때마다 젤리 쓰기 (12-07 GPT 검수: 첫 30분 실제 플레이 기준)
				_check_play_marks()
			endless_left -= n_en
			_spend()
			_collect(day)
		if play_side and S.dm_on():      # 오늘의 미션 3개 (F6, 12-10 03시): 하루 판을 다 하면 모두 깸 — 미션 젤리를 그날 끝에
			S.d.erase("dm")
			for m in S.dm_list():
				_add("mission", int(m["jelly"]), day)
			_gem("mission", int(S.dm_cfg("all_gem")))
			_spend()
	_advance(days * 24.0)
	var tot := 0
	for k in earn: tot += int(earn[k])
	for day in day_earn:
		var de: Dictionary = day_earn[day]
		# 섬 비중 분모 = 그날 번 젤리 − 상자 중복 환급 (환급은 쓴 젤리가 돌아온 것이라 수입에서 뺌)
		print("DAY|%d일째|번 젤리 %d|섬 %d (%d%%)|상자 환급 %d" % [day + 1, de["all"], de["farm"], roundi(100.0 * de["farm"] / maxf(1.0, de["all"] - de["box_dup"])), de["box_dup"]])
	var lvs := 0
	for k in S.dex(): lvs += int(S.dex()[k].get("lv", 0))
	print("STAGE_RESULT|시도 %d|성공 %d|진행 %d" % [stage_attempts, stage_clears, prog])
	print("END|번 젤리 %d|판 %d · 보너스 %d · 스테이지 %d · 오늘의 판 %d · 도감 %d · 섬 %d · 상자 환급 %d · 무료 선물 %d · 미션·출석 %d|레벨 업 %d · 상자 %d개 %d|남은 젤리 %d|플레이 %.0f분" % [
		tot, earn["endless"], earn["bonus"], earn["stage"], earn["daily"], earn["dex"], earn["farm"], earn["box_dup"], earn["free"], earn["mission"], spent["lvup"], boxes, spent["box"], int(S.d["jelly"]), play_min])
	if gems:
		print("GEM|들어온 보석 %d (출석 %d · 미션 %d · 7일 연속 %d)|2배에 씀 %d|교환에 씀 %d · 젤리 %d|남은 보석 %d" % [gem_in["attend"] + gem_in["mission"] + gem_in["streak"], gem_in["attend"], gem_in["mission"], gem_in["streak"], gem_spent, gem_ex_spent, earn["gem_ex"], gem_bal])
	print("RESEARCH_SUM|쓴 젤리 %d|%s" % [spent["research"], JSON.stringify(S.d.get("research", {}))])
	print("FINAL|%d일|잔액 %d|각성 %d|레벨 합 %d|섬 시간당 %d|상자 %d개|보석 2배에 쓴 보석 %d|누적 섬 비중 %d%%" % [days, int(S.d["jelly"]), S.mol_awake_count(), lvs, S.farm_rate(), boxes, gem_spent, roundi(100.0 * earn["farm"] / maxf(1.0, tot - earn["box_dup"]))])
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


func _row(tag: String, kind := "T") -> void:
	var lv := 0
	for k in S.dex(): lv += int(S.dex()[k].get("lv", 0))
	var tot := 0
	for k in earn: tot += int(earn[k])
	print("%s|%s|%.0f|%d|%d (%d·%d·%d·%d·%d)|%d·%d|%d|%d|%d|%d" % [kind, tag, play_min, int(S.d["jelly"]), tot, earn["endless"] + earn["bonus"], earn["stage"], earn["daily"], earn["dex"], earn["farm"],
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
	if src == "box_dup": day_earn[day]["box_dup"] += n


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
	_made_run(pool[rng_run.randi() % pool.size()], mul, day, STAGE_MAX_T)


## 실제 플레이 10·30·60분이 지난 판이 끝날 때 한 줄 (판 보상은 끝난 뒤라 앞당겨 보이지 않음)
func _check_play_marks() -> void:
	for pm in play_marks:
		if not play_marks_done.has(pm) and play_min >= pm:
			play_marks_done[pm] = true
			_row("플레이%d분(실제 %.0f분·경과 %s)" % [pm, play_min, _hname(t_h)], "P")


## 섬(농장) 젤리 받기: 시간당 × 지난 시간(상한 farm_cap_h)
func _collect(day: int, arrive := false) -> void:
	var away := t_h - farm_t
	var h := clampf(away, 0.0, S.farm_cap_h())
	farm_t = t_h
	var n := int(S.farm_rate() * h)
	# 보석 2배 (게임: 30분 넘게 비우고 돌아왔을 때 하루 1번, 보석 = 10 + n/100, 최대 40)
	var x2c := mini(S.econ_i("offline", "x2_gem_max", 40), S.econ_i("offline", "x2_gem_base", 10) + n / maxi(1, S.econ_i("offline", "x2_gem_per", 100)))
	if x2 and arrive and x2_day != day and away * 60.0 >= float(S.econ_i("offline", "min_away_min", 30)) and n > 0 and (not gems or gem_bal >= x2c):
		x2_day = day
		gem_spent += x2c
		if gems: gem_bal -= x2c
		n *= 2
	_add("farm", n, day)
	# 남는 보석을 젤리로 (상점 재화 탭 맨 아래 칸)
	if gems and gx >= 0:
		var ex: Array = S.economy.get("gem_exchange", [])
		if not ex.is_empty():
			var row: Dictionary = ex[ex.size() - 1]
			while gem_bal - gx >= int(row["gem"]):
				gem_bal -= int(row["gem"])
				gem_ex_spent += int(row["gem"])
				_add("gem_ex", maxi(int(row["min"]), int(S.farm_rate() * float(row["hours"]))), day)


func _gem(src: String, n: int) -> void:
	if not gems or n <= 0: return
	gem_in[src] = int(gem_in[src]) + n
	gem_bal += n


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
		# 연구(F5, 12-16): 몰랑이 레벨 업보다 싸면 먼저 사요. 실험 JSON "features": {"research": false} 면 안 삼
		var rid := ""
		for r in S.research_list():
			var why: String = S.research_block(str(r["id"]))
			if why == "젤리가 모자라요":
				other_block = false
			elif why == "" and S.research_cost(str(r["id"])) < bc:
				bc = S.research_cost(str(r["id"])); rid = str(r["id"])
		if rid != "":
			_collect_at_rate()
			S.d["jelly"] = int(S.d["jelly"]) - bc
			spent["research"] += bc
			if not S.d.has("research"): S.d["research"] = {}
			S.d["research"][rid] = S.research_lv(rid) + 1
			if S.research_lv(rid) in [1, int(S.research_row(rid)["max"])]:
				print("RESEARCH|%s %d단계|%.1f일|플레이 %.0f분" % [rid, S.research_lv(rid), t_h / 24.0, play_min])
			continue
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
	var h := clampf(t_h - farm_t, 0.0, S.farm_cap_h())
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
	var v: float = rng_box.randf() * (float(w[0]) + float(w[1]) + float(w[2]))
	var rr: int = 2 if v > float(w[0]) + float(w[1]) else (1 if v > float(w[0]) else 0)
	var pool: Array = S.BOX_MOLS.filter(func(m): return int(m["r"]) == rr)
	var m: Dictionary = pool[rng_box.randi() % pool.size()]
	if int(S.boxmol().get(m["id"], 0)) > 0:
		_add("box_dup", S.BOX_DUP_JELLY, mini(int(t_h / 24.0), day_earn.size() - 1))
	S.boxmol()[m["id"]] = int(S.boxmol().get(m["id"], 0)) + 1
