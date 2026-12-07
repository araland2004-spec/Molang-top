extends RefCounted
## 몰랑 둥지판 — 규칙·저장 (로드맵 F3, 스위치 data/features.json `nest`, 수치 data/economy.json `nest`)
## 화면은 scripts/ui/nest_board.gd. 경제 시뮬레이터(tools/econ_sim.gd)도 이 파일을 그대로 써요.
##
## 규칙 [자동 결정 2026-12-08 03시]
## - 칸 cols×rows(4×3). spawn_min 분마다 빈칸에 몰랑 알(1단계 = 「2」)이 하나씩 생겨요. 칸이 다 차면 시계가 멈춰요(쌓아 두지 않음).
## - 같은 단계 알을 끌어 겹치면 한 단계 위 알 하나 (2+2 → 4). 빈칸에 놓으면 옮기기, 다른 단계면 자리 바꾸기.
## - 알마다 시간당 젤리 = egg_rate × egg_mul^(단계−1). 모인 젤리는 「받기」로 받고, cap_h 시간치까지만 쌓여요(앱을 꺼도).
## - 둥지에서 만들 수 있는 가장 큰 알 = 판에서 만들어 본 가장 큰 숫자(도감) — 판을 잘할수록 둥지가 강해져요(지침 1-2 ④).
##
## 저장 Save.d["nest"] = {"cells": [단계…(0 = 빈칸)], "spawn_t": 마지막 알 시각, "jelly_t": 마지막 정산 시각, "acc": 쌓인 젤리(소수)}
## 키가 없으면 처음 열 때 만들어요(예전 저장 그대로 동작). JSON 을 거치면 숫자가 float 가 돼서 읽을 때 int() 해요.
## s = scripts/save.gd 인스턴스(게임에선 Save, 시뮬레이터에선 따로 만든 것). now = 유닉스 초(시뮬레이터는 가짜 시계).

const DEF := {
	"cols": 4, "rows": 3,
	"spawn_min": 30.0,
	"start_eggs": 4,
	"egg_rate": 0.15,
	"egg_mul": 2.0,
	"cap_h": 6.0,
	"max_tier_min": 3,
	"max_tier_cap": 14,
}


static func conf(s) -> Dictionary:
	var c := DEF.duplicate()
	var o = s.economy.get("nest") if s.economy is Dictionary else null
	if o is Dictionary:
		for k in o:
			if c.has(k):
				c[k] = o[k]
	return c


static func size_of(c: Dictionary) -> int:
	return maxi(1, int(c["cols"])) * maxi(1, int(c["rows"]))


## 둥지 저장을 꺼내요(없으면 처음 알 start_eggs 개와 함께 만들어요)
static func state(s, now: float) -> Dictionary:
	var c := conf(s)
	var n = s.d.get("nest")
	var sz := size_of(c)
	if not (n is Dictionary) or not (n.get("cells") is Array):
		var cells := []
		cells.resize(sz)
		cells.fill(0)
		for i in mini(int(c["start_eggs"]), sz):
			cells[i] = 1
		n = {"cells": cells, "spawn_t": now, "jelly_t": now, "acc": 0.0}
		s.d["nest"] = n
	var cl: Array = n["cells"]
	for i in cl.size():
		cl[i] = maxi(0, int(cl[i]))
	while cl.size() < sz:      # 칸이 늘면(나중 업그레이드) 빈칸을 더해요 — 줄이진 않아요
		cl.append(0)
	for k in ["spawn_t", "jelly_t"]:
		var v := float(n.get(k, now))
		n[k] = v if v <= now else now      # 시계가 뒤로 갔으면 지금으로
	n["acc"] = maxf(0.0, float(n.get("acc", 0.0)))
	return n


## 둥지에서 만들 수 있는 가장 큰 알 단계 = 도감에서 만들어 본 가장 큰 숫자 (최소 max_tier_min, 최대 max_tier_cap)
static func max_tier(s) -> int:
	var c := conf(s)
	var best := 0
	var dx = s.d.get("dex", {})
	if dx is Dictionary:
		for k in dx:
			var e = dx[k]
			if e is Dictionary and int(e.get("n", 0)) > 0:
				best = maxi(best, int(k))
	return clampi(best, int(c["max_tier_min"]), int(c["max_tier_cap"]))


static func egg_rate(c: Dictionary, t: int) -> float:
	if t <= 0:
		return 0.0
	return float(c["egg_rate"]) * pow(float(c["egg_mul"]), t - 1)


## 시간당 젤리(소수)
static func rate(n: Dictionary, c: Dictionary) -> float:
	var r := 0.0
	for t in n["cells"]:
		r += egg_rate(c, int(t))
	return r


static func empties(n: Dictionary) -> Array:
	var out := []
	var cl: Array = n["cells"]
	for i in cl.size():
		if int(cl[i]) == 0:
			out.append(i)
	return out


## 젤리 정산: 지난 시간 × 시간당 (쌓인 양은 cap_h 시간치까지)
static func settle(n: Dictionary, c: Dictionary, now: float) -> void:
	var cap_h := float(c["cap_h"])
	var dt := clampf(now - float(n["jelly_t"]), 0.0, cap_h * 3600.0)
	var r := rate(n, c)
	var cap := r * cap_h
	var acc := float(n["acc"])
	if acc < cap:
		acc = minf(acc + r * dt / 3600.0, cap)
	n["acc"] = acc
	n["jelly_t"] = now


## 알 생기기(한꺼번에, 젤리 정산 없이): 지난 시간만큼(빈칸 수까지). 칸이 다 차면 시계가 멈춰요. 생긴 알 칸 번호들을 돌려줘요
## (12-08 04시부터 게임·시뮬레이터는 tick() 이 알마다 끊어 정산해요 — 이건 예전 방식으로 남겨 둔 것)
static func spawn(n: Dictionary, c: Dictionary, now: float, rng: RandomNumberGenerator = null) -> Array:
	var per := maxf(1.0, float(c["spawn_min"]) * 60.0)
	var em := empties(n)
	if em.is_empty():
		n["spawn_t"] = now
		return []
	var k := mini(int(floor((now - float(n["spawn_t"])) / per)), em.size())
	var made := []
	for i in k:
		var j := (rng.randi() if rng else randi()) % em.size()
		var cell: int = em[j]
		em.remove_at(j)
		n["cells"][cell] = 1
		made.append(cell)
	n["spawn_t"] = float(n["spawn_t"]) + k * per
	if em.is_empty():
		n["spawn_t"] = now
	return made


## 둥지 시간 흘리기(알 생기기 + 젤리 정산). 화면을 열 때·1초마다·받기 전에 불러요
## [12-08 04시 고침] 앱을 꺼 둔 동안 생긴 알도 생긴 시각부터 젤리를 모아요(예전: 다음에 열 때까지 0).
## 알이 생기는 시각마다 끊어서 정산 → 그 알을 놓기 → 다음 알 … → 마지막에 지금까지 정산.
static func tick(s, now: float, rng: RandomNumberGenerator = null) -> Array:
	var c := conf(s)
	var n := state(s, now)
	var per := maxf(1.0, float(c["spawn_min"]) * 60.0)
	var made := []
	var guard := 0
	while guard < 1000:
		guard += 1
		var em := empties(n)
		if em.is_empty():
			break
		var t_next := float(n["spawn_t"]) + per
		if t_next > now:
			break
		settle(n, c, maxf(t_next, float(n["jelly_t"])))      # 이 알이 오기 전까지는 예전 알들로
		var j := (rng.randi() if rng else randi()) % em.size()
		n["cells"][em[j]] = 1
		made.append(em[j])
		n["spawn_t"] = t_next
	settle(n, c, now)
	if empties(n).is_empty():
		n["spawn_t"] = now      # 칸이 다 차면 시계가 멈춰요
	return made


## 다음 알까지 남은 초 (칸이 다 차 있으면 -1)
static func next_egg_sec(s, now: float) -> float:
	var c := conf(s)
	var n := state(s, now)
	if empties(n).is_empty():
		return -1.0
	return maxf(0.0, float(n["spawn_t"]) + float(c["spawn_min"]) * 60.0 - now)


static func pending(s, now: float) -> int:
	tick(s, now)
	return int(floor(float(s.d["nest"]["acc"])))


## 받을 젤리를 꺼내요(젤리를 더하는 건 부르는 쪽 — 게임은 Save.add_jelly). 소수 부분은 남겨 둬요
static func collect(s, now: float) -> int:
	tick(s, now)
	var n: Dictionary = s.d["nest"]
	var v := int(floor(float(n["acc"])))
	n["acc"] = float(n["acc"]) - v
	return v


## 알 a 를 칸 b 로 끌어 놓기 → "merge"(합침) · "move"(빈칸으로) · "swap"(자리 바꿈) · "max"(이미 가장 큰 알) · "none"
static func drop(s, a: int, b: int, now: float) -> String:
	tick(s, now)      # 바뀌기 전 알로 정산
	var n: Dictionary = s.d["nest"]
	var cl: Array = n["cells"]
	if a == b or a < 0 or b < 0 or a >= cl.size() or b >= cl.size():
		return "none"
	var ta := int(cl[a])
	var tb := int(cl[b])
	if ta <= 0:
		return "none"
	if tb == 0:
		cl[b] = ta
		cl[a] = 0
		return "move"
	if ta == tb:
		if ta >= max_tier(s):
			return "max"
		var was_full := empties(n).is_empty()
		cl[b] = ta + 1
		cl[a] = 0
		if was_full:
			n["spawn_t"] = now      # 칸이 비면 그때부터 다음 알 시계가 돌아요
		return "merge"
	cl[a] = tb
	cl[b] = ta
	return "swap"


## 합칠 수 있는 짝이 있나 (안내·빨간 점용)
static func has_pair(s, now: float) -> bool:
	var n := state(s, now)
	var mt := max_tier(s)
	var seen := {}
	for t in n["cells"]:
		var ti := int(t)
		if ti <= 0 or ti >= mt:
			continue
		if seen.has(ti):
			return true
		seen[ti] = true
	return false


## 시뮬레이터용: 합칠 수 있는 짝을 작은 단계부터 모두 합쳐요(사람이 다 합친다고 가정). 합친 횟수
static func auto_merge(s, now: float) -> int:
	var cnt := 0
	var guard := 0
	while guard < 200:
		guard += 1
		var n: Dictionary = s.d["nest"]
		var cl: Array = n["cells"]
		var mt := max_tier(s)
		var where := {}
		var done := false
		for i in cl.size():
			var t := int(cl[i])
			if t <= 0 or t >= mt:
				continue
			if where.has(t):
				drop(s, i, where[t], now)
				cnt += 1
				done = true
				break
			where[t] = i
		if not done:
			break
	return cnt
