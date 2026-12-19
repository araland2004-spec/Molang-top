extends Node
## 저장(웹 버전 localStorage 대신). 홈 화면(바닥·몰랑이)과 숫자 게임이 같이 씀. 웹 빌드에선 브라우저 저장소에 남아요.

const PATH := "user://molang_save.json"
const DAILY_MAX := 1      # 무한 모드 아이템 하루 무료 횟수 (밸런스: 3 → 1)
var ENDLESS_PAID := 5      # 무한 모드 보상 판 하루 횟수 (data/economy.json endless.paid_per_day)
const STAGE_DAILY := 5     # 스테이지는 하루 5번 입장 (무한 모드에서 쓸 아이템을 모으는 곳)

var d := {
	"best": 0, "prog": 0, "seen_hint": false, "guides": [], "jelly": 100, "muted": false,
	"daily": {"day": "", "used": {}}, "bag": {}, "erew": {"day": "", "n": 0}, "stars": {},
	"play_sec": 0.0,
	"home": {"events": [], "name": "몰랑이네"},
	"dex": {},          # 몰랑이 도감: 숫자 단계(문자열) → {"n": 만든 수, "s": 반짝이 수}
}
signal jelly_changed

var next_mode := ""
var next_card = null      # 홈에 가자마자 열 친구 레벨 업 카드 (결과 카드의 「키우기」 줄, grow_pick.gd) — 저장 안 함
var next_items: Array = []   # 스테이지 입장 팝업에서 고른 가방 아이템 (게임 시작 때 꺼내 씀)
var home_popup := ""         # 게임 → 집으로 돌아오며 열 창 ("stage" = 스테이지 입장 팝업)
var home_view := {}      # 홈 → 게임으로 갈 때 카메라 방향·확대 (돌아오면 그대로)
var jelly_seen := -1     # 홈 화면이 마지막으로 보여 준 젤리 수 (돌아왔을 때 「+N」 연출용)
var save_t := 0.0
var data := {}           # mollang_data.json


var DEFAULTS := {}


const Skins := preload("res://scripts/skins.gd")      # 몰랑이 스킨 · 플레이 화면
const Revive := preload("res://scripts/revive.gd")      # 배양관에 젤리를 부어 섬 살리기
const Isles := preload("res://scripts/isles.gd")      # 섬 규칙
const Grow := preload("res://scripts/grow.gd")      # 만들면 바가 차고 → 데려오면 자란다
const Story := preload("res://scripts/story.gd")      # 기록 기계 · 몰랑이 대사 · 각성
var monet: Node      # 광고·결제
var league: Node     # 오늘의 판 · 주간 리그 랭킹


func _ready() -> void:
	DEFAULTS = d.duplicate(true)
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/mollang_data.json"))
	if parsed is Dictionary:
		data = parsed
	_load_growth()
	_load_economy()
	if FileAccess.file_exists(PATH):
		var s = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if s is Dictionary:
			for k in s:
				d[k] = s[k]
	_migrate_stages()
	# 광고·결제 (scripts/monet.gd): Save.monet 으로 써요
	monet = preload("res://scripts/monet.gd").new()
	add_child(monet)
	monet.restore.call_deferred()
	_load_seasons()
	_migrate_gem()
	Grow.migrate()
	Story.migrate()
	Revive.migrate()
	_migrate_econ2()
	league = preload("res://scripts/league.gd").new()
	add_child(league)
	# 판 물리 C++ 확장 상태 한 줄 (웹 확인 스크립트 tools/web_smoke.js 가 이 줄을 찾아요)
	print("판 물리: ", ClassDB.instantiate("MolPhys").version() if ClassDB.class_exists("MolPhys") else "GDScript")


## 겹치던 단계를 빼서 번호가 당겨졌을 때(stageRev): 깬 단계 수·별 기록을 새 번호로 옮김
func _migrate_stages() -> void:
	# 있는 단계 수보다 많이 깬 기록은 「모두 깸」으로
	var n_st: int = data.get("stages", []).size()
	if n_st > 0 and int(d.get("prog", 0)) > n_st:
		d["prog"] = n_st
	var rev: Dictionary = data.get("stageRev", {})
	if rev.is_empty() or int(d.get("stage_rev", 1)) >= int(rev.get("rev", 1)):
		return
	var removed: Array = rev.get("removed", [])
	var prog := int(d.get("prog", 0))
	var cut := 0
	for r in removed:
		if int(r) <= prog:
			cut += 1
	d["prog"] = maxi(0, prog - cut)
	var old: Dictionary = d.get("stars", {})
	var nw := {}
	for k in old:
		var n := int(k) + 1
		if removed.any(func(r): return int(r) == n):      # JSON 숫자는 실수(17.0)라 has(17) 로는 못 찾아요
			continue
		var m := n
		for r in removed:
			if int(r) < n:
				m -= 1
		nw[str(m - 1)] = old[k]
	d["stars"] = nw
	d["run"] = {}
	d["stage_rev"] = int(rev.get("rev", 1))


func _process(delta: float) -> void:
	var dt := minf(delta, 5.0)
	d["play_sec"] = float(d.get("play_sec", 0.0)) + dt
	save_t += delta
	if save_t > 30.0:      # 웹에선 저장할 때마다 브라우저 저장소를 맞춰서, 너무 자주 하면 잠깐씩 끊겨요
		save_t = 0
		save()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		save()


## 처음부터 새로: 기록·젤리·도감을 모두 지우고 맨 처음 상태로 (안내도 처음부터)
func reset_all() -> void:
	var iap = d.get("iap")      # 산 것(광고 제거·시즌 팩)은 처음부터 새로 해도 남겨요
	d = DEFAULTS.duplicate(true)
	if iap is Dictionary:
		d["iap"] = iap
	for k in ["met", "met_old", "awk"]:      # 이야기도 처음부터 (첫 영상은 "cine" 이 없으면 다시 나와요)
		d[k] = []
	d["meet_v"] = 1      # 새로 시작한 저장은 「예전 저장」이 아니에요 (다음에 켤 때 몰랑이가 저절로 오지 않게)
	d["stage_rev"] = int(data.get("stageRev", {}).get("rev", 1))
	Revive.migrate()
	_migrate_econ2()
	jelly_seen = -1
	next_mode = ""
	next_card = null
	home_view = {}
	save()


func save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))


# Persist the receipt and balance together before acknowledging the transaction.
func commit_purchase() -> bool:
	var temp:=PATH+".purchase"
	var f := FileAccess.open(temp, FileAccess.WRITE)
	if not f: return false
	var ok:=f.store_string(JSON.stringify(d))
	f.flush()
	ok=ok and f.get_error()==OK
	f.close()
	return ok and DirAccess.rename_absolute(temp,PATH)==OK


## 진동 (웹 버전 navigator.vibrate 와 같은 길이, ms). 설정에서 끌 수 있어요.
func buzz(ms: int) -> void:
	if bool(d.get("vibe", true)):
		Input.vibrate_handheld(ms)


static func kst_day() -> String:
	var t := int(Time.get_unix_time_from_system()) + 9 * 3600
	return Time.get_date_string_from_unix_time(t)


func daily_left(k: String) -> int:
	var dd: Dictionary = d["daily"]
	if dd.get("day", "") != kst_day():
		return DAILY_MAX
	return maxi(0, DAILY_MAX - int(dd["used"].get(k, 0)))


## 하루 입장 제한을 쓰나 (스위치 data/features.json stage_daily_cap — 꺼져 있으면 횟수 없이 들어가요) [사용자 요청 2026-12-08]
func stage_cap_on() -> bool:
	return feat("stage_daily_cap", false)


## 입장 제한이 없을 때: 「다시 깨기」 젤리는 하루 STAGE_DAILY 번까지만 (쉬운 단계를 되풀이해 젤리를 끝없이 버는 것 막기)
func use_replay_reward() -> bool:
	var sd: Dictionary = d.get("sday", {})
	if sd.get("day", "") != kst_day():
		sd = {"day": kst_day(), "n": 0}
	if int(sd.get("n", 0)) >= STAGE_DAILY:
		return false
	sd["n"] = int(sd.get("n", 0)) + 1
	d["sday"] = sd
	save()
	return true


## 아이템 튜토리얼(scripts/ui/item_tutorial.gd)을 본 아이템. 키가 없으면 빈 목록
func tut_seen(k: String) -> bool:
	var a = d.get("tut_items", [])
	return a is Array and a.has(k)


func tut_mark(k: String) -> void:
	var a = d.get("tut_items", [])
	if not (a is Array):
		a = []
	if not a.has(k):
		a.append(k)
	d["tut_items"] = a
	save()


## 스테이지를 깨서 열린 아이템들 (10·20·30·40·50단계)
func items_unlocked() -> Array:
	var out := []
	for k in ["shake", "hammer", "tilt", "undo", "x2"]:
		if endless_open(k):
			out.append(k)
	return out


## 오늘 남은 스테이지 입장 횟수 (한국 날짜로 매일 다시 5번)
func stage_left() -> int:
	if not stage_cap_on():
		return STAGE_DAILY
	var sd: Dictionary = d.get("sday", {})
	if sd.get("day", "") != kst_day():
		return STAGE_DAILY
	return maxi(0, STAGE_DAILY - int(sd.get("n", 0)))


func use_stage_entry() -> bool:
	if not stage_cap_on():
		return true
	if stage_left() <= 0:
		return false
	var sd: Dictionary = d.get("sday", {})
	if sd.get("day", "") != kst_day():
		sd = {"day": kst_day(), "n": 0}
	sd["n"] = int(sd.get("n", 0)) + 1
	d["sday"] = sd
	save()
	return true


# ───────────────────────── 보석 · 퀘스트 ─────────────────────────
## 보석: 퀘스트를 깨면 받는 재화. 지금은 스테이지 입장 +1(보석 10개)에 써요.
## 퀘스트는 한 줄로 이어져요(앞의 걸 받아야 다음이 열림). 진행은 깬 단계 수(prog) 또는 횟수 기록(cnt)으로 셈.
var STAGE_ENTRY_GEM := 10     # data/economy.json gem.stage_entry
var QUESTS := [
	{"id": "stage5", "t": "스테이지 5단계까지 깨기", "kind": "prog", "need": 5, "gem": 30},
	{"id": "endless1", "t": "무한 모드 1판 하기", "kind": "endless", "need": 1, "gem": 20},
	{"id": "box1", "t": "상점에서 몰랑이 상자 1번 열기", "kind": "box", "need": 1, "gem": 20},
	{"id": "daily1", "t": "오늘의 판 1번 하기", "kind": "daily", "need": 1, "gem": 20},
	{"id": "dex6", "t": "몰랑이 도감 6칸 채우기 (숫자·상자 모두)", "kind": "dex", "need": 6, "gem": 30},
	{"id": "awake1", "t": "도감에서 몰랑이 1마리 각성하기", "kind": "awake", "need": 1, "gem": 50},
	{"id": "daily3", "t": "오늘의 판 3번 하기", "kind": "daily", "need": 3, "gem": 40},
	{"id": "dex10", "t": "몰랑이 도감 10칸 채우기 (숫자·상자 모두)", "kind": "dex", "need": 10, "gem": 60},
	{"id": "stage10", "t": "스테이지 10단계 깨기", "kind": "prog", "need": 10, "gem": 50},
	{"id": "dex13", "t": "몰랑이 도감 13칸 채우기 (숫자·상자 모두)", "kind": "dex", "need": 13, "gem": 100},
	{"id": "awake5", "t": "몰랑이 5마리 각성하기", "kind": "awake", "need": 5, "gem": 80},
	{"id": "lv20", "t": "몰랑이 레벨 합계 20 만들기", "kind": "lvsum", "need": 20, "gem": 100},
	{"id": "farm1", "t": "몰랑이 농장에서 젤리 받기 5번", "kind": "farm", "need": 5, "gem": 60},
	{"id": "lv50", "t": "몰랑이 레벨 합계 50 만들기", "kind": "lvsum", "need": 50, "gem": 150},
	{"id": "rv9", "t": "섬 살리기 9단계까지", "kind": "revive", "need": 9, "gem": 60},
	{"id": "rv20", "t": "섬을 끝까지 살리기", "kind": "revive", "need": 20, "gem": 200},
]


func gem() -> int:
	return int(d.get("gem", 0))


## ── 보석 없애기 [사용자 요청 2026-12-16] 스위치 features.json no_gem ──
## 보석으로 주던 보상은 모두 젤리로(보석 10개 = 섬 1시간치, 최소 100). 이미 가진 보석은 예전 상점 교환 값(섬 2시간치)으로 — economy.json gem_out
func gem_off() -> bool:
	return feat("no_gem")


func gem_jelly(n: int, key := "hours") -> int:
	return int(round(n * maxf(econ_f("gem_out", "held_min" if key == "held_hours" else "min", 10.0), farm_rate() * econ_f("gem_out", key, 0.1))))


## 보석 n개짜리 보상을 화면에 쓰는 글 (이름, 개수)
func rw_name() -> String:
	return "젤리" if gem_off() else "보석"


func rw_n(n: int) -> int:
	return gem_jelly(n) if gem_off() else n


## 가지고 있던 보석을 한 번 젤리로 바꿔요. 바꾼 수는 gem_was, 홈에서 알려 줄 것은 gem_note 에
func _migrate_gem() -> void:
	if not gem_off() or gem() <= 0:
		return
	var n := gem()
	var j := gem_jelly(n, "held_hours")
	d["gem"] = 0
	d["gem_was"] = int(d.get("gem_was", 0)) + n
	d["gem_note"] = {"n": n, "j": j}
	d["jelly"] = int(d["jelly"]) + j
	save()


func add_gem(n: int) -> void:
	if gem_off():
		add_jelly(gem_jelly(n))
		return
	d["gem"] = gem() + n
	save()


## 횟수 기록: endless(무한 모드 끝낸 판) · daily(오늘의 판 한 수) · box(몰랑이 상자 연 수)
func bump(kind: String, n := 1) -> void:
	if dm_on():
		dm_state()      # 오늘의 미션 기준 횟수를 세기 전에 먼저 잡아요 (오늘 첫 판도 미션에 들어가게)
	if not (d.get("cnt") is Dictionary):
		d["cnt"] = {}
	d["cnt"][kind] = int(d["cnt"].get(kind, 0)) + n


## 지금 할 수 없는 퀘스트는 건너뛰어요: 상자가 꺼져 있으면 상자 열기 · 도감 10칸/13칸(상자 몫이 있던 것), 데려오기 방식이면 「1마리」(도감 3칸에 이미 들어 있음)
func quest_off(i: int) -> bool:
	var id := str(QUESTS[i]["id"])
	return (not box_on() and id in ["box1", "dex10", "dex13"]) or (Grow.on() and id == "awake1" and not Revive.on()) or (not Revive.on() and id in ["rv9", "rv20"])


## i 에서 dir 쪽으로 다음 퀘스트 번호 (없으면 -1 또는 QUESTS.size())
func quest_step(i: int, dir: int) -> int:
	i += dir
	while i >= 0 and i < QUESTS.size() and quest_off(i):
		i += dir
	return i


## 스위치에 맞게 퀘스트 글·칸 수 고치기
func _fit_quests() -> void:
	for q in QUESTS:
		if Grow.on() and Revive.on() and q["id"] == "awake1":      # 데려오기 방식에선 비어 있던 자리 → 첫 아이템이 열리는 섬 2단계
			q["t"] = "섬 살리기 2단계까지"; q["kind"] = "revive"; q["need"] = 2
		if Grow.on() and q["id"] == "awake5":
			q["t"] = "몰랑이 5마리 데려오기"
		if econ2() and q["kind"] == "lvsum":      # 레벨이 젤리로 빨리 올라서(상자 친구도 셈) 목표를 높여요
			q["need"] = 60 if q["id"] == "lv20" else 180
			q["t"] = "몰랑이 레벨 합계 %d 만들기" % int(q["need"])
		if q["kind"] == "dex" and not box_on():
			if q["id"] == "dex6": q["need"] = 3
			q["t"] = "몰랑이 도감 %d칸 채우기" % int(q["need"])


func quest_idx() -> int:
	var i := int(d.get("quest", 0))
	return quest_step(i - 1, 1) if i < QUESTS.size() else i


func quest_cur() -> Dictionary:
	var i := quest_idx()
	return QUESTS[i] if i < QUESTS.size() else {}


func quest_val(q: Dictionary) -> int:
	if q.is_empty():
		return 0
	if q["kind"] == "prog":
		return int(d["prog"])
	if q["kind"] == "revive":
		return Revive.step()
	if q["kind"] == "dex":      # [사용자 요청 2026-12-16] 숫자 몰랑이 + 상자 몰랑이 종류 수 (같은 상자 몰랑이가 또 나오면 안 늘어요)
		return dex_count() + boxmol_count()
	if q["kind"] == "awake":
		return mol_awake_count()
	if q["kind"] == "lvsum":
		return mol_lv_sum()
	var c: Dictionary = d.get("cnt", {}) if d.get("cnt") is Dictionary else {}
	return int(c.get(q["kind"], 0))


func quest_ready() -> bool:
	var q := quest_cur()
	return not q.is_empty() and quest_val(q) >= int(q["need"])


## 보상 받기: 보석 더하고 다음 퀘스트로. 받은 퀘스트를 돌려줘요 (없으면 빈 것)
func quest_claim() -> Dictionary:
	if not quest_ready():
		return {}
	var q := quest_cur()
	q = q.duplicate()      # 받은 수(젤리로 바뀐 값)를 같이 돌려줘요
	q["got"] = rw_n(int(q.get("gem", 0)))
	add_gem(int(q.get("gem", 0)))
	if econ2() and q["id"] == "stage5":
		box_give(_bg("quest_stage5"))
	d["quest"] = quest_idx() + 1
	save()
	return q


# ───────────── 오늘의 미션 · 출석 (로드맵 F6, 스위치 daily_mission, 수치 economy.json mission) [자동 결정 2026-12-10 03시] ─────────────
## 미션: 하루(KST) 3개 — 판 미션 2개(겹치지 않게) + 섬 미션 1개(각성 몰랑이가 없으면 판 미션). 진행 = 오늘 처음 본 때부터 센 횟수(cnt) 차이.
## 저장 d["dm"] = {day, ids, base{kind: 그때 cnt}, got[id]} · d["att"] = {last: 받은 날, n: 받은 날 수}. 키가 없으면 새로 만들어요(예전 저장 호환).
const DM_DEF := {
	"per_day": 3, "all_gem": 10, "jelly_hours": 0.5, "farm_hours": 4.0,
	"play": [
		{"id": "endless1", "t": "무한 모드 1판 끝내기", "kind": "endless", "need": 1, "jelly": 40},
		{"id": "endless2", "t": "무한 모드 2판 끝내기", "kind": "endless", "need": 2, "jelly": 70},
		{"id": "daily1", "t": "오늘의 판 하기", "kind": "daily", "need": 1, "jelly": 40},
		{"id": "stage1", "t": "스테이지 1번 깨기", "kind": "stage_win", "need": 1, "jelly": 40},
		{"id": "stage2", "t": "스테이지 2번 깨기", "kind": "stage_win", "need": 2, "jelly": 70},
	],
	"isle": [
		{"id": "farm1", "t": "섬에서 젤리 받기", "kind": "farm", "need": 1, "jelly": 30},
		{"id": "farm2", "t": "섬에서 젤리 2번 받기", "kind": "farm", "need": 2, "jelly": 50},
	],
	"attend": [{"jelly": 50}, {"jelly": 60}, {"gem": 10}, {"jelly": 80}, {"jelly": 100}, {"gem": 10}, {"gem": 30}],
}


func dm_on() -> bool:
	return feat("daily_mission", true)


func dm_cfg(k: String):
	var o = economy.get("mission")
	if o is Dictionary and o.has(k):
		return o[k]
	return DM_DEF[k]


func _dm_find(id: String) -> Dictionary:
	for g in ["play", "isle"]:
		for m in dm_cfg(g):
			if str(m.get("id", "")) == id:
				return m
	return {}


func _cnt(kind: String) -> int:
	var c: Dictionary = d.get("cnt", {}) if d.get("cnt") is Dictionary else {}
	return int(c.get(kind, 0))


## 오늘 「섬에서 젤리 N번 받기」를 할 수 있나: 새 경제 초반엔 젤리 하나가 모이는 데 9시간도 걸려서, 하루에 못 깨면 선물 상자(미션 3개)까지 막혀요
## → 한 번에 4시간 안(economy.json mission farm_hours)에 모일 때만 뽑아요. 아니면 판 미션이 나와요 [자동 결정 2026-12-18]
func _farm_mission_ok(need: int) -> bool:
	var f := farm_rate_f()
	if f <= 0.0:
		return false
	return not econ2() or need / f <= float(dm_cfg("farm_hours"))


## 오늘 미션 상태 (날이 바뀌었거나 없으면 새로 뽑아요 — 같은 날엔 늘 같은 3개)
func dm_state() -> Dictionary:
	var day := kst_day()
	var s = d.get("dm")
	if s is Dictionary and str(s.get("day", "")) == day and s.get("ids") is Array:
		return s
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(day)
	var play: Array = (dm_cfg("play") as Array).duplicate()
	var ids: Array = []
	var kinds := {}
	var n := int(dm_cfg("per_day"))
	var isle: Array = (dm_cfg("isle") as Array).filter(func(x): return _farm_mission_ok(int(x.get("need", 1))))
	var isle_n := 0 if isle.is_empty() else 1
	while ids.size() < n - isle_n and not play.is_empty():
		var m: Dictionary = play.pop_at(rng.randi() % play.size())
		if kinds.has(m["kind"]):
			continue      # 같은 종류(무한 1판·2판)는 하루에 하나만
		kinds[m["kind"]] = true
		ids.append(m["id"])
	if isle_n > 0:
		ids.append(isle[rng.randi() % isle.size()]["id"])
	var base := {}
	for id in ids:
		var m := _dm_find(id)
		base[m["kind"]] = _cnt(m["kind"])
	s = {"day": day, "ids": ids, "base": base, "got": []}
	d["dm"] = s
	save()      # 기준 횟수를 바로 남겨요(앱을 껐다 켜도 오늘 한 것이 그대로)
	return s


## 오늘 미션 목록: [{id, t, kind, need, jelly, val, ready, got}]
func dm_list() -> Array:
	var s := dm_state()
	var out: Array = []
	for id in s["ids"]:
		var m := _dm_find(str(id)).duplicate()
		if m.is_empty():
			continue
		m["val"] = mini(int(m["need"]), maxi(0, _cnt(m["kind"]) - int(s["base"].get(m["kind"], 0))))
		m["got"] = (s["got"] as Array).has(id)
		m["ready"] = not m["got"] and int(m["val"]) >= int(m["need"])
		m["jelly"] = dm_jelly(m)
		out.append(m)
	return out


## 미션 젤리 = max(정한 값, 섬 시간당 × jelly_hours) — 섬이 커져도 늘 쓸모 있게
func dm_jelly(m: Dictionary) -> int:
	return maxi(int(m.get("jelly", 30)), int(round(farm_rate() * float(dm_cfg("jelly_hours")))))


func dm_any_ready() -> bool:
	if not dm_on():
		return false
	for m in dm_list():
		if m["ready"]:
			return true
	return dm_all_ready()


## 3개 다 받으면 보석 보너스 한 번
func dm_all_ready() -> bool:
	var s := dm_state()
	return not bool(s.get("all", false)) and (s["got"] as Array).size() >= (s["ids"] as Array).size() and not (s["ids"] as Array).is_empty()


## 받은 젤리 (못 받으면 0)
func dm_claim(id: String) -> int:
	for m in dm_list():
		if m["id"] == id and m["ready"]:
			(d["dm"]["got"] as Array).append(id)
			var j := int(m["jelly"])
			add_jelly(j)
			save()
			return j
	return 0


func dm_claim_all() -> int:
	if not dm_all_ready():
		return 0
	d["dm"]["all"] = true
	var g := int(dm_cfg("all_gem"))
	var got := rw_n(g)
	add_gem(g)
	box_gift("mission")
	return got


## 출석: 하루 한 번, 받은 날 수로 7칸을 돌아요(빠진 날이 있어도 이어서 — 끊기면 처음부터가 아님) [자동 결정]
func att_n() -> int:
	var a = d.get("att")
	return int(a.get("n", 0)) if a is Dictionary else 0


func att_ready() -> bool:
	if not dm_on():
		return false
	var a = d.get("att")
	return not (a is Dictionary) or str(a.get("last", "")) != kst_day()


## 지금 칸(0~6) — 오늘 받았으면 받은 칸
func att_slot() -> int:
	var n := att_n()
	return (n if att_ready() else n - 1) % (dm_cfg("attend") as Array).size()


## 받은 것 {jelly|gem} (오늘 이미 받았으면 빈 것)
func att_claim() -> Dictionary:
	if not att_ready():
		return {}
	var row: Dictionary = (dm_cfg("attend") as Array)[att_slot()]
	d["att"] = {"last": kst_day(), "n": att_n() + 1}
	if row.has("gem"):
		row = row.duplicate()
		row["got"] = rw_n(int(row["gem"]))
		add_gem(int(row["gem"]))      # add_gem 이 저장해요
	else:
		add_jelly(int(row.get("jelly", 0)))
		save()
	return row


## 홈 퀘스트 빨간 점: 이어지는 퀘스트 · 오늘의 미션 · 출석 중 받을 게 있으면
func quest_dot() -> bool:
	return quest_ready() or dm_any_ready() or att_ready()


## 보석으로 오늘 스테이지 입장 1번 더
func buy_stage_entry() -> bool:
	if gem() < STAGE_ENTRY_GEM:
		return false
	d["gem"] = gem() - STAGE_ENTRY_GEM
	_add_stage_entry()
	return true


func _add_stage_entry() -> void:
	var sd: Dictionary = d.get("sday", {})
	if sd.get("day", "") != kst_day():
		sd = {"day": kst_day(), "n": 0}
	sd["n"] = int(sd.get("n", 0)) - 1
	d["sday"] = sd
	save()


## 광고(보상형)로 오늘 스테이지 입장 1번 더: 하루 monet.AD_STAGE_MAX 번까지
func ad_stage_left() -> int:
	var a: Dictionary = d.get("ad_stage", {})
	var used := int(a.get("n", 0)) if a.get("day", "") == kst_day() else 0
	return maxi(0, int(monet.AD_STAGE_MAX) - used)


func ad_stage_entry() -> bool:
	if ad_stage_left() <= 0:
		return false
	var a: Dictionary = d.get("ad_stage", {})
	if a.get("day", "") != kst_day():
		a = {"day": kst_day(), "n": 0}
	a["n"] = int(a.get("n", 0)) + 1
	d["ad_stage"] = a
	_add_stage_entry()
	return true


func bag_count(k: String) -> int:
	return int(d["bag"].get(k, 0))


## 상점에서 아이템을 살 수 있게 되는 단계(깬 단계 수). 아이템이 판에서 열리는 단계(itemUnlock.endless — 12-08 사용자 결정
## 10·20·30·40·50)와 맞춰요. 예전엔 상점 데이터 at(3·5·7·9·11 → 2·4·6·8·10단계)을 따로 써서, 판에선 아직 안 열린 아이템을
## 「열림」으로 팔고 「8단계에 열림」처럼 틀린 안내를 했어요. itemUnlock 에 없는 상품은 예전처럼 at − 1. [자동 결정 2026-12-09 03시]
func shop_open_at(it: Dictionary) -> int:
	var e = data.get("itemUnlock", {}).get("endless", {})
	if e is Dictionary and e.has(str(it.get("k", ""))):
		return int(e[str(it["k"])])
	return int(it.get("at", 1)) - 1


## 상점에서 이 아이템이 열렸나 · 잠겼을 때 글
func shop_open(it: Dictionary) -> bool:
	return Revive.item_open(str(it["k"])) if Revive.on() and Revive.item_step(str(it["k"])) > 0 else int(d["prog"]) >= shop_open_at(it)


func shop_lock_text(it: Dictionary) -> String:
	if Revive.on() and Revive.item_step(str(it["k"])) > 0:
		return "섬 %d단계에 열림" % Revive.item_step(str(it["k"]))
	return "%d단계에 열림" % shop_open_at(it)


## 무한 모드에서 하루 한 번 무료로 쓰는 아이템이 열렸는지 (단계를 깨면 열림). 안 열렸어도 가방에 있으면 쓸 수 있어요.
func endless_open(k: String) -> bool:
	if Revive.on():
		return Revive.item_open(k)      # 섬 살리기로 열어요 (예전에 스테이지로 연 것은 그대로)
	var e: Dictionary = data.get("itemUnlock", {}).get("endless", {})
	return int(d["prog"]) >= int(e.get(k, 9999))


## 무한 모드 아이템: 하루 무료 먼저(열린 것만), 그다음 가방
func spend_item(k: String, endless: bool) -> void:
	if not endless:
		return
	var dd: Dictionary = d["daily"]
	if dd.get("day", "") != kst_day():
		dd = {"day": kst_day(), "used": {}}
		d["daily"] = dd
	var used := int(dd["used"].get(k, 0))
	if endless_open(k) and used < DAILY_MAX:
		dd["used"][k] = used + 1
	elif bag_count(k) > 0:
		d["bag"][k] = bag_count(k) - 1
	save()


func stage_jelly(i: int, first: bool) -> int:
	if not first:
		return econ_i("stage", "replay", 10)
	var n := i + 1
	if n <= 20:
		return econ_i("stage", "first_5th", 60) if n % 5 == 0 else econ_i("stage", "first", 40)
	return econ_i("stage", "first_5th_after20", 150) if n % 5 == 0 else econ_i("stage", "first_after20", 60)


func endless_paid_left() -> int:
	var e: Dictionary = d["erew"]
	return maxi(0, endless_paid_max() - int(e.get("n", 0))) if e.get("day", "") == kst_day() else endless_paid_max()


func endless_paid_max() -> int:
	return ENDLESS_PAID + int(Skins.ab("paid"))


## 상자에서 이미 있는 몰랑이가 나왔을 때 젤리
func box_dup_jelly() -> int:
	return int(round(box_price() * econ_f("box", "dup_pct", 30.0) / 100.0)) * maxi(1, int(Skins.ab("dup"))) if box_steps() else BOX_DUP_JELLY * maxi(1, int(Skins.ab("dup")))


## 상자 값: 모은 상자 몰랑이 수에 따라 올라요 (economy.json box.steps [[모은 수, 값], …]) — 처음엔 한두 판에 하나, 뒤로 갈수록 천천히. 10개는 9개 값
func box_steps() -> bool:
	return economy.get("box") is Dictionary and economy["box"].get("steps") is Array


func box_price(n := 1) -> int:
	var p := BOX_PRICE
	if box_steps():
		for s in economy["box"]["steps"]:
			if boxmol_count() >= int(s[0]):
				p = int(s[1])
		return p * (9 if n >= 10 else n)
	return BOX10_PRICE if n >= 10 else p * n


## [자동 결정 2026-12-15 02시] sobo = 그 판이 sobosuba 판(무한, 스위치 sobo_board)이었는지. 그 판은 판이 약 2배 길고 점수가 3~4배라
## 제곱 곡선 젤리가 판당 4~5배(던진 수당 약 2배)로 뛰어서, 점수를 economy.json endless.sobo_score_div 로 나눠 셈(1 이면 예전).
## 점수·랭킹·최고 기록은 그대로 — 젤리 계산만.
func endless_jelly(sc: int, sobo := false, bead := false) -> int:
	if econ_i("endless", "flat_div", 0) > 0:      # [2026-12-16 밸런스 다시] 점수에 곧게 비례 + 상한 (예전 식은 잘하는 한 판이 보통 판의 7배까지 벌어졌어요)
		return mini(econ_i("endless", "flat_cap", 260), sc / econ_i("endless", "flat_div", 150))
	if bead:
		# [자동 결정 2026-12-15 · 구슬 고리 물리] 판이 짧고(봇 0.6 약 55~100번) 점수가 1만 안팎이라 젤리를 셀 때만 점수 × bead_score_mul
		sc = int(sc * maxf(0.01, econ_f("endless", "bead_score_mul", 1.0)))
	elif sobo:
		sc = int(sc / maxf(0.01, econ_f("endless", "sobo_score_div", 1.0)))
	var k := sc / 10000
	var m := sc / 100000
	var lin := econ_i("endless", "per10k_lin", 5)
	if bead:      # [자동 결정 2026-12-16 02시] 구슬 판은 판이 짧아 하루 5판 젤리가 1/3 로 줄어서, 1만 점마다 주는 몫을 따로 (키가 없으면 per10k_lin 그대로)
		lin = econ_i("endless", "bead_per10k_lin", lin)
	return econ_i("endless", "per10k", 5) * k * (k + 1) / 2 + lin * k + econ_i("endless", "per100k", 150) * m * (m + 1) / 2


## 무한 모드 「끝까지 한 판」 보너스 (GPT 기획실 #19 F8 승인 2026-12-07 06:32, 스위치 endless_bonus)
## 정상 종료(판이 끝남) + 실제 발사 min_throws 번 이상 + 점수 min_score 이상이면 min(cap, base + ⌊점수 / div⌋).
## 하루 보상 판 한도·판당 1번 정산은 부르는 쪽(game_screen._game_over · erew_rid)이 지켜요. 자발 이탈·새 판·이어 하기 중엔 부르지 않음.
func endless_bonus(sc: int, throws: int) -> int:
	if not feat("endless_bonus", false):
		return 0
	if throws < econ_i("endless", "bonus_min_throws", 20) or sc < econ_i("endless", "bonus_min_score", 1000):
		return 0
	return mini(econ_i("endless", "bonus_cap", 150), econ_i("endless", "bonus_base", 30) + sc / maxi(1, econ_i("endless", "bonus_div", 300)))


func add_jelly(n: int) -> void:
	d["jelly"] = int(d["jelly"]) + n
	save()
	jelly_changed.emit()


## 원래 몰랑팝(웹)의 「저장 백업」 코드에서 진행도·젤리·가방·가이드를 가져옴. 집 꾸미기 기록은 나중에 옮길 때 쓰려고 통째로 보관.
func import_web(json_str: String) -> bool:
	var o = JSON.parse_string(json_str)
	if not (o is Dictionary):
		return false
	var ok := false
	if o.has("mollang.v6"):
		var g = JSON.parse_string(str(o["mollang.v6"]))
		if g is Dictionary:
			d["prog"] = maxi(int(d["prog"]), int(g.get("prog", 0)))
			d["best"] = maxi(int(d["best"]), int(g.get("best", 0)))
			d["seen_hint"] = bool(g.get("seenHint", d["seen_hint"]))
			ok = true
	if o.has("mollang.home"):
		var h = JSON.parse_string(str(o["mollang.home"]))
		if h is Dictionary:
			d["jelly"] = int(h.get("jelly", d["jelly"]))
			d["play_sec"] = maxf(float(d.get("play_sec", 0.0)), float(h.get("playSec", 0.0)))
			if h.get("inv") is Dictionary:
				d["bag"] = h["inv"]
			d["home_web"] = h
			var hm: Dictionary = d["home"]
			for k in ["events", "name"]:
				if h.has(k) and h[k] != null:
					hm[k] = h[k]
			ok = true
	if o.has("mollang.guides"):
		var gs = JSON.parse_string(str(o["mollang.guides"]))
		if gs is Array:
			for k in gs:
				if not d["guides"].has(k):
					d["guides"].append(k)
	if o.has("mollang.daily"):
		var dd = JSON.parse_string(str(o["mollang.daily"]))
		if dd is Dictionary:
			d["daily"] = dd
	if ok:
		save()
	return ok


func home() -> Dictionary:
	if not (d.get("home") is Dictionary):
		d["home"] = {}
	var h: Dictionary = d["home"]
	if not (h.get("events") is Array):
		h["events"] = []
	if not h.has("name"):
		h["name"] = "몰랑이네"
	return h


# ───────────────────────── 몰랑이 도감 ─────────────────────────
## 게임에서 숫자를 처음 만들면 도감에 등록되고 홈 바닥에 그 몰랑이가 나와 돌아다녀요.
## 반짝이: 합칠 때 아주 낮은 확률로 반짝이는 몰랑이가 나와요 (도감에 따로 기록).
const DEX_FROM := 1          # 2 부터
const DEX_TO := 14           # 16384 까지
const SHINY_P := 0.01        # 합칠 때 반짝이가 나올 확률 (100번에 한 번쯤) — 열린 뒤에만
const SHINY_STAGE := 10      # 반짝이가 열리는 고비: 스테이지 10단계를 깨면 [사용자 결정 12-06: 스테이지로만]
const SHINY_TIER := 11       # (예전: 2048 을 처음 만들어도 열렸음 — 이미 열린 저장은 그대로)


func shiny_on() -> bool:
	return bool(d.get("shiny_on", false))


## 고비를 넘었으면 반짝이를 열어요. 이번에 새로 열렸으면 true (화면에서 안내)
func check_shiny_unlock() -> bool:
	if shiny_on():
		return false
	if int(d.get("prog", 0)) >= SHINY_STAGE:
		d["shiny_on"] = true
		d["shiny_news"] = true      # 홈에서 몰랑이가 한 번 설명해 줘요
		save()
		return true
	return false


func dex() -> Dictionary:
	if not (d.get("dex") is Dictionary):
		d["dex"] = {}
	return d["dex"]


func dex_has(t: int) -> bool:
	if Grow.on():      # 데려와야 도감에 찬 걸로
		return mol_lv(t) >= 1
	return int(dex().get(str(t), {}).get("n", 0)) > 0


func dex_count() -> int:
	var c := 0
	for t in range(DEX_FROM, DEX_TO + 1):
		if dex_has(t):
			c += 1
	return c


## 처음 만든 숫자의 보상 젤리 (큰 숫자일수록 많이)
func dex_reward(t: int) -> int:
	var f := econ_i("dex_first", "from", 4)
	return 0 if t < f else (econ_i("dex_first", "mul", 10) * (t - f + 1) * (t - f + 1))


## 만든 숫자 기록. 처음이면 보상 젤리를 돌려줘요 (아니면 0)
func dex_add(t: int, shiny := false) -> int:
	if t < DEX_FROM or t > DEX_TO:
		return 0
	var k := str(t)
	var e: Dictionary = dex().get(k, {"n": 0, "s": 0})
	var first := int(e.get("n", 0)) == 0
	e["n"] = int(e.get("n", 0)) + 1
	if shiny:
		e["s"] = int(e.get("s", 0)) + 1
	dex()[k] = e
	var r := dex_reward(t) if first else 0
	if r > 0:
		d["jelly"] = int(d["jelly"]) + r
		jelly_changed.emit()
	return r


# ───────────────────────── 경제 수치 · 기능 스위치 (로드맵 F1) ─────────────────────────
## 젤리 경제 수치는 data/economy.json, 새 기능 켜기/끄기는 data/features.json 에서 읽어요.
## 파일이 없거나 키가 빠지면 예전 값(코드 기본값) 그대로. [자동 결정 2026-12-07]
var economy := {}               # data/economy.json
var features := {}              # data/features.json


static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var o = JSON.parse_string(FileAccess.get_file_as_string(path))
	return o if o is Dictionary else {}


func _load_economy() -> void:
	features = _read_json("res://data/features.json")
	economy = _read_json("res://data/economy.json") if feat("economy_json", true) else {}
	ENDLESS_PAID = econ_i("endless", "paid_per_day", 5)
	STAGE_ENTRY_GEM = econ_i("gem", "stage_entry", 10)
	BOX_PRICE = econ_i("box", "price", 200)
	BOX10_PRICE = econ_i("box", "price10", 1800)
	# [사용자 요청 2026-12-16] 중복이면 상자 값의 dup_pct% 를 돌려줘요 (키가 없으면 예전 dup_jelly)
	BOX_DUP_JELLY = int(round(BOX_PRICE * econ_f("box", "dup_pct", 0.0) / 100.0)) if econ_f("box", "dup_pct", 0.0) > 0.0 else econ_i("box", "dup_jelly", 40)
	_fit_quests()
	var rw = economy.get("box", {}).get("rarity_w") if economy.get("box") is Dictionary else null
	if rw is Array and rw.size() == 3:
		RARITY_W = [float(rw[0]), float(rw[1]), float(rw[2])]
	var sp = economy.get("shop_items")
	if sp is Dictionary:
		for it in data.get("shop", []):
			if it is Dictionary and sp.has(str(it.get("k", ""))):
				it["p"] = int(sp[str(it["k"])])


## 기능 스위치 (data/features.json). 키가 없으면 def
func feat(k: String, def := false) -> bool:
	return bool(features.get(k, def))


## data/economy.json 의 묶음 sec 안 키 k (정수). 없으면 def
func econ_i(sec: String, k: String, def: int) -> int:
	var o = economy.get(sec)
	return int(o.get(k, def)) if o is Dictionary else def


## data/economy.json 의 묶음 sec 안 키 k (실수). 없으면 def
func econ_f(sec: String, k: String, def: float) -> float:
	var o = economy.get(sec)
	return float(o.get(k, def)) if o is Dictionary else def


## 상점 「재화」 탭: 보석 → 젤리 교환 (로드맵 F4, 스위치 gem_exchange, 수치 economy.json gem_exchange) [자동 결정 2026-12-08]
## 받는 젤리 = max(min, 섬 시간당 × hours) — 섬이 클수록 같은 보석이 더 많은 젤리가 돼요(늘 「섬 몇 시간치」로 쓸모 있게)
const GEM_EXCHANGE_DEF := [{"gem": 10, "hours": 2, "min": 100}, {"gem": 30, "hours": 6, "min": 350}, {"gem": 80, "hours": 16, "min": 1000}]


func gem_exchange_list() -> Array:
	var o = economy.get("gem_exchange")
	return o if o is Array and not (o as Array).is_empty() else GEM_EXCHANGE_DEF


func gem_exchange_jelly(i: int) -> int:
	var e: Dictionary = gem_exchange_list()[i]
	return maxi(int(e.get("min", 0)), int(round(farm_rate() * float(e.get("hours", 0)))))


## 보석을 내고 젤리를 받아요. 받은 젤리 수(보석 모자라면 0)
func gem_exchange(i: int) -> int:
	var L := gem_exchange_list()
	if i < 0 or i >= L.size():
		return 0
	var cost := int(L[i].get("gem", 0))
	if cost <= 0 or gem() < cost:
		return 0
	var j := gem_exchange_jelly(i)
	d["gem"] = gem() - cost
	add_jelly(j)      # 저장까지
	return j


## 상점 「오늘의 무료 선물」 (로드맵 F4, 스위치 shop_free) [자동 결정 2026-12-09 02시]
## 하루(한국 날짜) 한 번 젤리 = max(min, 섬 시간당 × hours). 저장 키 free_day(없으면 "" = 오늘 아직 안 받음)
func free_gift_jelly() -> int:
	return maxi(econ_i("shop_free", "min", 30), int(round(farm_rate() * float(econ_i("shop_free", "hours", 1))))) * maxi(1, int(Skins.ab("gift")))


func free_gift_ready() -> bool:
	return str(d.get("free_day", "")) != kst_day()


## 받은 젤리 수 (오늘 이미 받았으면 0)
func take_free_gift() -> int:
	if not free_gift_ready():
		return 0
	var j := free_gift_jelly()
	d["free_day"] = kst_day()
	add_jelly(j)      # 저장까지
	return j


## 홈 「광고 보상」 아이콘 (scripts/ui/ad_icons.gd, 스위치 ad_icons) [사용자 요청 2026-12-16]
## 하루(한국 날짜) economy.json ad_reward.per_day 번, 한 번에 젤리 = max(min, 섬 시간당 × hours). 저장 키 ad_rw {day, n} (없으면 오늘 0번)
func ad_reward_left() -> int:
	var a = d.get("ad_rw", {})
	var used := int(a.get("n", 0)) if (a is Dictionary and str(a.get("day", "")) == kst_day()) else 0
	return maxi(0, econ_i("ad_reward", "per_day", 3) - used)


func ad_reward_jelly() -> int:
	return maxi(econ_i("ad_reward", "min", 80), int(round(farm_rate() * float(econ_i("ad_reward", "hours", 2)))))


## 결과 화면 「광고 보고 2배」: 하루 per_day 번, 그 판에서 번 만큼 더(최대 max). 저장 키 res_x2 {day, n} [사용자 요청 2026-12-16]
func res_x2_left() -> int:
	var a = d.get("res_x2", {})
	return maxi(0, econ_i("ad_x2", "per_day", 0) - (int(a.get("n", 0)) if a is Dictionary and str(a.get("day", "")) == kst_day() else 0))


func res_x2_jelly(j: int) -> int:
	return mini(j, econ_i("ad_x2", "max", 150))


func res_x2_take(j: int) -> int:
	var left := res_x2_left()
	if left <= 0 or j <= 0:
		return 0
	d["res_x2"] = {"day": kst_day(), "n": econ_i("ad_x2", "per_day", 0) - left + 1}
	add_jelly(res_x2_jelly(j))
	return res_x2_jelly(j)


## 받은 젤리 수 (오늘 다 받았으면 0)
func take_ad_reward() -> int:
	if ad_reward_left() <= 0:
		return 0
	var a = d.get("ad_rw", {})
	if not (a is Dictionary) or str(a.get("day", "")) != kst_day():
		a = {"day": kst_day(), "n": 0}
	a["n"] = int(a.get("n", 0)) + 1
	d["ad_rw"] = a
	var j := ad_reward_jelly()
	add_jelly(j)      # 저장까지
	return j


## 상자 희귀·전설 확률 (%) — 상점 안내 글용
func box_odds() -> Array:
	var sum: float = RARITY_W[0] + RARITY_W[1] + RARITY_W[2]
	return [roundi(RARITY_W[1] / sum * 100.0), roundi(RARITY_W[2] / sum * 100.0)]


# ───────────────────────── 몰랑이 각성 · 레벨 · 농장 ─────────────────────────
## 숫자 몰랑이는 처음엔 능력이 없어요. 그 숫자를 여러 번 만들면(도감 n) 젤리로 각성(Lv1)·레벨 업.
## 몰랑이마다 능력이 달라요(레벨이 오를수록 커짐). 각성한 몰랑이는 시간마다 젤리를 벌어 와요.
## 수치는 data/growth.json 한 곳에서 읽어요 (모두 [미정] 임시값). 아래 const 는 파일이 없거나 키가 빠졌을 때 기본값.
var MOL_LV_MAX := 10
var FARM_CAP_H := 12.0          # 농장 젤리는 12시간치까지 쌓여요
var growth := {}                # data/growth.json
## t: [능력 종류, 레벨당 값, 설명]  — 값 단위: % (shiny 는 %p)
const MOL_ABIL_DEF := {
	1: ["score", 1.0, "최종 점수 +%s%%"],
	2: ["x2", 5.0, "판 시작 때 ×2 별 +1 (%s%% 확률)"],
	3: ["shake", 5.0, "판 시작 때 흔들기 +1 (%s%% 확률)"],
	4: ["shiny", 0.05, "반짝이 확률 +%s%%p"],
	5: ["jelly", 3.0, "무한 모드 젤리 보상 +%s%%"],
	6: ["hammer", 5.0, "판 시작 때 뿅망치 +1 (%s%% 확률)"],
	7: ["undo", 5.0, "판 시작 때 되돌리기 +1 (%s%% 확률)"],
	8: ["farm", 5.0, "몰랑이 농장 젤리 +%s%%"],
	9: ["score", 1.5, "최종 점수 +%s%%"],
	10: ["tilt", 5.0, "판 시작 때 기울이기 +1 (%s%% 확률)"],
	11: ["jelly", 5.0, "무한 모드 젤리 보상 +%s%%"],
	12: ["score", 2.0, "최종 점수 +%s%%"],
	13: ["farm", 10.0, "몰랑이 농장 젤리 +%s%%"],
	14: ["score", 3.0, "최종 점수 +%s%%"],
}
## 다음 레벨에 필요한 「만든 횟수」 기준 (작은 숫자일수록 많이 만들어야 해요)
const MOL_NEED_BASE := {1: 20, 2: 15, 3: 10, 4: 8, 5: 6, 6: 5, 7: 4, 8: 3, 9: 2}
var MOL_ABIL := MOL_ABIL_DEF.duplicate(true)


## data/growth.json 읽기 (예전 값과 같은 기본값 위에 덮어써요)
func _load_growth() -> void:
	var g = JSON.parse_string(FileAccess.get_file_as_string("res://data/growth.json")) if FileAccess.file_exists("res://data/growth.json") else null
	growth = g if g is Dictionary else {}
	MOL_LV_MAX = int(growth.get("lv_max", 10))
	FARM_CAP_H = float(growth.get("farm_cap_h", 12.0))
	MOL_ABIL = MOL_ABIL_DEF.duplicate(true)
	if growth.get("abil") is Dictionary:
		for k in growth["abil"]:
			var a = growth["abil"][k]
			if a is Array and a.size() >= 3:
				MOL_ABIL[int(k)] = [str(a[0]), float(a[1]), str(a[2])]


func _gf(k: String, def: float) -> float:
	return float(growth.get(k, def))


# ── 키우기 경제 [사용자 결정 2026-12-17] 스위치 growth_econ, 값 economy.json growth · box_gift, 재는 법 tools/growth_econ.py ──
## 젤리 = 키우기(친구 레벨 · 섬 살리기 · 새 섬 · 연구) · 상자 = 하루 선물(중복이면 솜털이 가족).
## k = 숫자 단계(int) 또는 상자 몰랑이 id(String).
## 저장(없으면 기본값): boxlv {id: 레벨, 없으면 1} · gbox {n 남은 상자, day, got [오늘 받은 곳], buy 오늘 산 수} · isle_buy [젤리로 연 섬 id] · ge_v 1 = 이전 끝
func econ2() -> bool:
	return feat("growth_econ") and Grow.on() and economy.get("growth") is Dictionary


func _gv(k: String):
	return economy["growth"][k]


func _pick(a: Array, i: int) -> float:
	return float(a[clampi(i, 0, a.size() - 1)])


# 단짝은 도감 ID로 저장한다. 숫자와 상자 친구의 이름이 같아도 서로 섞이지 않는다.
func pals() -> Array:
	var ids = d.get("pals", [])
	return ids if ids is Array else []

func toggle_pal(k) -> bool:
	if friend_lv(k) < 1: return false
	var id := Story.key_of(k)
	var a := pals().duplicate()
	if a.has(id): a.erase(id)
	elif a.size() < 3: a.append(id)
	else: return false
	d["pals"] = a
	save()
	return true

func pal_keys() -> Array:
	var out := []
	for id in pals():
		var tail := str(id).substr(2)
		var k = tail if str(id).begins_with("b:") else int(tail)
		if friend_lv(k) > 0: out.append(k)
	return out

func has_stars(k) -> bool:
	return d.get("pal_stars",[]) is Array and d.get("pal_stars",[]).has(Story.key_of(k))

## 인사 단계: 0 없음 · 1 별빛 · 2 무지개 · 3 은하수 (scripts/ui/star_hi.gd, 스위치 star_steps — 끄면 별빛까지만)
func star_lv(k) -> int:
	if not has_stars(k): return 0
	var sky = d.get("pal_sky", {})
	return 1 + (clampi(int(sky.get(Story.key_of(k), 0)), 0, 2) if sky is Dictionary and feat("star_steps") else 0)

## 다음 인사 값 (0 = 더 없음)
func star_price(k) -> int:
	var lv := star_lv(k)
	if lv == 0: return econ_i("growth","memory_price",3000)
	var a = economy.get("growth", {}).get("memory_steps", []) if feat("star_steps") else []
	return int(a[lv - 1]) if a is Array and lv <= mini(2, a.size()) else 0

## 인사를 배울 수 있는 친구인가: 단짝, 그리고 다 자란(Lv.10) 친구 누구나 (스위치 star_all — 끄면 단짝만)
func star_ok(k) -> bool:
	return Revive.done() and friend_lv(k) >= 1 and (pal_keys().has(k) or (feat("star_steps") and feat("star_all") and friend_lv(k) >= MOL_LV_MAX))

func buy_stars(k) -> bool:
	var price := star_price(k)
	if price <= 0 or not star_ok(k) or int(d["jelly"]) < price:
		return false
	if not has_stars(k):
		if not (d.get("pal_stars") is Array): d["pal_stars"] = []
		d["pal_stars"].append(Story.key_of(k))
	else:
		if not (d.get("pal_sky") is Dictionary): d["pal_sky"] = {}
		d["pal_sky"][Story.key_of(k)] = star_lv(k)
	d["jelly"] = int(d["jelly"]) - price
	save()
	jelly_changed.emit()
	return true

func friend_lv(k) -> int:
	if k is String:
		if int(boxmol().get(k, 0)) <= 0:
			return 0
		var b = d.get("boxlv", {})
		return clampi(int(b.get(k, 1)), 1, MOL_LV_MAX) if b is Dictionary else 1
	return mol_lv(k)


## 다음 레벨에 드는 젤리
func friend_cost(k, lv: int) -> int:
	var c0: float = _pick(_gv("box_cost"), mini(2, int(box_mol(k).get("r", 0)))) if k is String else _pick(_gv("num_cost"), k)
	return maxi(5, int(round(c0 * pow(float(_gv("lv_grow")), lv - 1) / 5.0)) * 5)


## 같은 친구가 또 나와 생긴 솜털이 수
func family(id: String) -> int:
	return clampi(int(boxmol().get(id, 0)) - 1, 0, int(_gv("family_max")))


## 이 친구가 하루에 버는 젤리 (섬 전체 보너스는 빼고)
func friend_day(k, lv: int) -> float:
	if lv <= 0:
		return 0.0
	var b: float = _pick(_gv("box_gain"), mini(2, int(box_mol(k).get("r", 0)))) if k is String else float(_gv("num_base")) + k * float(_gv("num_tier"))
	if k is String:
		b *= 1.0 + family(k) * float(_gv("family_pct")) / 100.0 * maxf(1.0, Skins.ab("dup"))
	return b * lv * (2.0 if lv >= 5 else 1.0) * (2.0 if lv >= 10 else 1.0)


## 상자 친구 레벨 업: "" 이면 가능
func box_lv_block(id: String) -> String:
	if not econ2() or friend_lv(id) <= 0:
		return "아직 못 만났어요"
	if friend_lv(id) >= MOL_LV_MAX:
		return "최고 레벨이에요"
	return "" if int(d["jelly"]) >= friend_cost(id, friend_lv(id)) else "젤리가 모자라요"


func box_lvup(id: String) -> bool:
	if box_lv_block(id) != "":
		return false
	farm_collect_silent()
	var lv := friend_lv(id)
	d["jelly"] = int(d["jelly"]) - friend_cost(id, lv)
	if not (d.get("boxlv") is Dictionary):
		d["boxlv"] = {}
	d["boxlv"][id] = lv + 1
	jelly_changed.emit()
	save()
	return true


## 하루 젤리 글: 10 보다 작으면 소수 한 자리
static func day_text(v: float) -> String:
	if v >= 10.0:
		return str(int(round(v)))
	var s := snappedf(v, 0.1)
	return str(int(s)) if is_equal_approx(s, roundf(s)) else "%.1f" % s


# ── 새 섬 열기 (젤리) ──
func isle_bought(id: String) -> bool:
	var a = d.get("isle_buy", [])
	return not econ2() or (a is Array and a.has(id))


func isle_bought_n() -> int:
	var a = d.get("isle_buy", [])
	return a.size() if a is Array else 0


func isle_cost() -> int:
	return int(_pick(_gv("isle_cost"), isle_bought_n()))


func isle_buy(id: String) -> bool:
	if not econ2() or isle_bought(id) or int(d["jelly"]) < isle_cost() or not Isles.friend_ready(self, id):
		return false
	farm_collect_silent()
	d["jelly"] = int(d["jelly"]) - isle_cost()
	if not (d.get("isle_buy") is Array):
		d["isle_buy"] = []
	d["isle_buy"].append(id)
	if d.get("isle_goal","") == id: d.erase("isle_goal")
	jelly_changed.emit()
	save()
	return true


# ── 선물 상자 ──
func _bg(k: String, def := 0) -> int:
	return econ_i("box_gift", k, def)


func gbox() -> Dictionary:
	var g = d.get("gbox")
	if not (g is Dictionary):
		g = {"n": 0}
		d["gbox"] = g
	if str(g.get("day", "")) != kst_day():      # 남은 상자는 그대로, 오늘 받은 곳만 새로
		g["day"] = kst_day()
		g["got"] = []
		g["buy"] = 0
	return g


func box_stock() -> int:
	return maxi(0, int(gbox().get("n", 0))) if econ2() else 0


func box_give(n: int) -> void:
	gbox()["n"] = box_stock() + n
	save()


## 하루 한 번 받는 선물 (play 첫 판 · mission 미션 3개 · ad 광고). 받은 상자 수(이미 받았으면 0)
func box_gift(from: String) -> int:
	if not econ2() or not box_on() or not box_gift_left(from):
		return 0
	(gbox()["got"] as Array).append(from)
	box_give(_bg(from))
	return _bg(from)


func box_gift_left(from: String) -> bool:
	return econ2() and _bg(from) > 0 and not (gbox()["got"] as Array).has(from)


func box_buy_left() -> int:
	return maxi(0, _bg("buy_per_day") - int(gbox().get("buy", 0))) if econ2() else 0


## 지금 n개를 열 수 있나: 가진 상자가 먼저, 1개는 젤리로도(하루 buy_per_day)
func box_can(n: int) -> bool:
	if not econ2():
		return int(d["jelly"]) >= box_price(n)
	return box_stock() >= n or (n == 1 and box_buy_left() > 0 and int(d["jelly"]) >= box_price(1))


## 중복이 몇 번 이어지면 새 친구 확정인가 (많이 모을수록 길어져요)
func box_pity() -> int:
	var v := econ_i("box", "pity", 0)
	if econ2():
		for r in economy["box_gift"].get("pity", []):
			if boxmol_count() >= int(r[0]):
				v = int(r[1])
	return v


## 예전 저장을 새 경제로 한 번: 이미 열려 있던 섬은 연 걸로 · 하던 사람에겐 상자 선물
func _migrate_econ2() -> void:
	if not econ2() or int(d.get("ge_v", 0)) >= 1:
		return
	d["ge_v"] = 1
	var a := []
	for e in Isles.conf()["list"]:
		var id := str(e.get("id", ""))
		if not bool(e.get("box", false)) and Isles.friend_ready(self, id):
			a.append(id)
	d["isle_buy"] = a
	if int(d.get("prog", 0)) > 0 or boxmol_count() > 0:
		gbox()["n"] = _bg("welcome")
		d["gbox_note"] = _bg("welcome")


func mol_lv(t: int) -> int:
	return int(dex().get(str(t), {}).get("lv", 0))


func mol_need(t: int, lv: int) -> int:
	var nb = growth.get("need_base")
	var base: int = int(nb.get(str(t), growth.get("need_default", 1))) if nb is Dictionary else int(MOL_NEED_BASE.get(t, 1))
	if econ2() and lv >= 1:
		return 0      # 데려온 뒤 레벨은 젤리로만
	if Grow.on():
		# 데려오기(Lv0 → 1) = meet 표, 그다음 레벨은 거기에 base × lv(lv+1)/2 를 더한 만큼 만들면 (젤리 대신 횟수로만 자라서 뒤로 갈수록 넉넉히)
		var mt = growth.get("meet")
		var first := int(mt.get(str(t), growth.get("meet_default", 1))) if mt is Dictionary else base
		return first + base * lv * (lv + 1) / 2
	return base * (lv + 1)


func mol_lv_sum() -> int:
	var sm := 0
	for k in dex():
		sm += int(dex()[k].get("lv", 0))
	if econ2():
		for m in BOX_MOLS:
			sm += friend_lv(str(m["id"]))
	return sm


func mol_cost(t: int, lv: int) -> int:
	if econ2():
		return friend_cost(t, lv) if lv >= 1 else 0
	# [자동 결정 2026-12-15 03시] 각성(Lv0 → 1)만 단계 몫을 growth.json awake_tier 로 — 큰 숫자 각성을 더 비싸게 해서 첫날에 각성이 다 끝나지 않게(로드맵 F7). 키가 없으면 예전 식(cost_tier)
	var tier := _gf("awake_tier", _gf("cost_tier", 0.15)) if lv == 0 else _gf("cost_tier", 0.15)
	return int(round(_gf("cost_base", 80.0) * pow(lv + 1, _gf("cost_pow", 1.5)) * (1.0 + t * tier) / 10.0)) * 10


func mol_abil_text(t: int, lv: int) -> String:
	var a: Array = MOL_ABIL.get(t, ["score", 1.0, "최종 점수 +%s%%"])
	var v := float(a[1]) * lv
	var vs := str(snappedf(v, 0.01)).trim_suffix(".0")
	return str(a[2]) % vs


## "" 이면 레벨 업 가능, 아니면 못 하는 까닭
func mol_block(t: int) -> String:
	var e: Dictionary = dex().get(str(t), {})
	var lv := int(e.get("lv", 0))
	if int(e.get("n", 0)) == 0:
		return "아직 못 만났어요"
	if lv >= MOL_LV_MAX:
		return "최고 레벨이에요"
	if int(e.get("n", 0)) < mol_need(t, lv):
		return "%s 몰랑이를 %d번 더 만들면 돼요" % [str(1 << t), mol_need(t, lv) - int(e.get("n", 0))]
	if lv_jelly() and int(d["jelly"]) < mol_cost(t, lv):
		return "젤리가 모자라요"
	return ""


## 레벨 업에 젤리가 드나 (데려오기만 무료)
func lv_jelly() -> bool:
	return econ2() or not Grow.on()


func mol_lvup(t: int) -> bool:
	if mol_block(t) != "":
		return false
	farm_collect_silent()     # 레벨이 바뀌기 전까지 벌어 둔 건 예전 속도로 정산
	var e: Dictionary = dex()[str(t)]
	var lv := int(e.get("lv", 0))
	if lv_jelly():
		d["jelly"] = int(d["jelly"]) - mol_cost(t, lv)
	e["lv"] = lv + 1
	dex()[str(t)] = e
	if lv == 0:
		Grow.start(t)
		if not d.has("pals") and mol_awake_count() == 1:
			d["pals"] = [Story.key_of(t)]
	jelly_changed.emit()
	save()
	return true


func mol_awake_count() -> int:
	var c := 0
	for k in dex():
		if int(dex()[k].get("lv", 0)) > 0:
			c += 1
	return c


## 능력 합계 (같은 종류끼리 더해요). 단위 %
func mol_bonus(kind: String) -> float:
	var s := 0.0
	for k in dex():
		var lv := int(dex()[k].get("lv", 0))
		if lv <= 0:
			continue
		var a: Array = MOL_ABIL.get(int(k), [])
		if a.size() > 0 and str(a[0]) == kind:
			s += float(a[1]) * lv
	return s


## 시간당 젤리 (소수까지): 새 경제는 초반 값이 작아서 쌓인 젤리는 이걸로 세요
func farm_rate_f() -> float:
	if not econ2():
		return float(farm_rate())
	var r := 0.0
	var many := 0      # 섬에 온 친구 수
	for k in dex():
		r += friend_day(int(k), mol_lv(int(k)))
		many += int(mol_lv(int(k)) > 0)
	for m in BOX_MOLS:
		r += friend_day(str(m["id"]), friend_lv(str(m["id"])))
		many += int(friend_lv(str(m["id"])) > 0)
	var up := mol_bonus("farm") + Skins.ab("farm") + isle_bought_n() * float(_gv("isle_pct"))
	if Revive.on():
		up += Revive.step() * float(_gv("revive_pct"))
	# 첫 친구가 생기면 둥지도 함께 생산한다. 첫 레벨 업의 증가량은 그대로 유지한다.
	# 친구가 하나 올 때마다 둥지도 조금 더 벌어요 (nest_friend, 0 이면 예전처럼 늘 같음) [자동 결정 2026-12-20 04시]
	return r / 24.0 * (1.0 + up / 100.0) + (econ_f("growth","nest_hour",1.0) + nest_friend() * many if r > 0 else 0.0)


## 친구 한 마리가 올 때 둥지가 시간마다 더 버는 젤리
func nest_friend() -> float:
	return econ_f("growth", "nest_friend", 0.0)


## 섬 수입 글자 「시간당 N」. 새 경제 초반엔 시간당이 1보다 작아서(친구 셋 = 하루 2.7) 「시간당 1」로 올려 보이면 9배쯤 부풀어요 → 그땐 「하루 2.7」
## hour_txt = 부르는 쪽이 꾸민 시간당 숫자 글자, mid = 「시간당」과 숫자 사이 말 (「젤리 」 같은)
func farm_rate_label(hour_txt: String, mid: String = "") -> String:
	var f := farm_rate_f()
	if econ2() and f > 0.0 and f < 1.0:
		return "하루 %s%s" % [mid, day_text(f * 24.0)]
	return "시간당 %s%s" % [mid, hour_txt]


## 시간당 젤리: 각성한 몰랑이마다 레벨 × (2 + 숫자 단계)
func farm_rate() -> int:
	if econ2():
		var f := farm_rate_f()
		return maxi(1 if f > 0.0 else 0, int(round(f)))
	var r := 0.0
	for k in dex():
		var lv := int(dex()[k].get("lv", 0))
		if lv > 0:
			r += lv * (_gf("farm_base", 2.0) + int(k) * _gf("farm_tier", 1.0))
	return maxi(1 if r > 0.0 else 0, int(round(r * (1.0 + (mol_bonus("farm") + Skins.ab("farm")) / 100.0))))


## 몰랑이 한 마리(단계 t · 레벨 lv)가 섬에서 버는 시간당 젤리 (farm_rate 와 같은 식, 몰랑이 보너스 빼고) — 도감 상세·각성 카드 글자용
func farm_gain(t: int, lv: int) -> float:
	if econ2():
		return friend_day(t, lv) / 24.0
	return lv * (_gf("farm_base", 2.0) + t * _gf("farm_tier", 1.0))


## 시간당 젤리 글자: 딱 떨어지면 정수, 아니면 소수 한 자리 (2.5)
## 시간당 값이 작아서(0.2 같은) 카드에는 「하루 젤리」로 보여 줘요
func farm_day_text(t: int, lv: int) -> String:
	if econ2():
		return day_text(friend_day(t, lv))
	return str(int(round(farm_gain(t, lv) * 24.0)))


func farm_gain_text(t: int, lv: int) -> String:
	var g := snappedf(farm_gain(t, lv), 0.1)
	return str(int(g)) if is_equal_approx(g, roundf(g)) else "%.1f" % g


func farm_pending() -> int:
	return int(_farm_sum())


## 모인 젤리(소수까지) = 지난번에 1이 못 돼 남은 몫 + 지난 시간만큼
## 새 경제 초반엔 시간당 0.1~1 이라, 받거나 레벨을 올릴 때마다 버리면 하루치가 거의 다 사라져요 → 저장 키 "farm_f"(0~1, 없으면 0)에 남겨요
func _farm_sum() -> float:
	var rate := farm_rate_f()
	if rate <= 0.0:
		return 0.0
	var now := Time.get_unix_time_from_system()
	var t0 := float(d.get("farm_t", now))
	var h := clampf((now - t0) / 3600.0, 0.0, farm_cap_h())
	return rate * h + (clampf(float(d.get("farm_f", 0.0)), 0.0, 1.0) if econ2() else 0.0)


## 모인 젤리를 꺼내고 시계를 다시 (소수는 남겨 둠)
func _farm_take() -> int:
	var v := _farm_sum()
	d["farm_t"] = Time.get_unix_time_from_system()
	if econ2():
		d["farm_f"] = v - floorf(v)
	return int(v)


func farm_collect() -> int:
	var n := _farm_take()
	if n > 0:
		add_jelly(n)
		bump("farm")
	save()
	return n


func farm_collect_silent() -> void:
	var n := _farm_take()
	if n > 0:
		d["jelly"] = int(d["jelly"]) + n


# ───────────────────────── 최고 몰랑이와 시작 (무한 모드) ─────────────────────────
## [사용자 요청 2026-12-16] 내가 만든 가장 큰 숫자 하나를 놓고 무한 모드를 시작해요. 하루 free 번 무료, 그다음은 젤리.
## 그 판은 최고 기록·주간 랭킹에 안 올라요(도감·젤리·미션은 그대로). 수치 economy.json `big_start`, 스위치 `big_start`, 화면 scripts/ui/big_start.gd
## 저장 키 `bigst` {day, n} — 없으면 오늘 0번

func big_start_on() -> bool:
	return feat("big_start", false)


## 데려올 숫자 단계: 도감에서 만든 가장 큰 숫자(max_t 까지). min_t 보다 작으면 0 = 아직 안 열림
func big_start_tier() -> int:
	var top := 0
	for k in dex():
		if int(dex()[k].get("n", 0)) > 0:
			top = maxi(top, int(k))
	top = mini(top, econ_i("big_start", "max_t", 11))
	return top if top >= econ_i("big_start", "min_t", 7) else 0


func big_start_free() -> bool:
	var b = d.get("bigst", {})
	var n := int(b.get("n", 0)) if b is Dictionary and str(b.get("day", "")) == kst_day() else 0
	return n < econ_i("big_start", "free", 1)


## 무료 판을 쓴 뒤 광고로 더 할 수 있는 판 수
func big_start_ads() -> int:
	var b = d.get("bigst", {})
	var n := int(b.get("n", 0)) if b is Dictionary and str(b.get("day", "")) == kst_day() else 0
	return maxi(0, econ_i("big_start", "free", 1) + econ_i("big_start", "ads", 2) - n)


## t = 고른 숫자 단계(0 이면 가장 큰 것)
func big_start_cost(t := 0) -> int:
	if big_start_free() or jelly_box_only():
		return 0
	return int(round(econ_f("big_start", "cost", 100.0) * pow(econ_f("big_start", "grow", 1.4), (t if t > 0 else big_start_tier()) - econ_i("big_start", "min_t", 7)) / 10.0)) * 10


## 값을 치르고 판을 열 준비. 젤리가 모자라면 false
func big_start_pay(t := 0) -> bool:
	var cost := big_start_cost(t)
	if not big_start_on() or big_start_tier() <= 0 or (jelly_box_only() and big_start_ads() <= 0) or t > big_start_tier() or int(d["jelly"]) < cost:
		return false
	d["jelly"] = int(d["jelly"]) - cost
	var b = d.get("bigst", {})
	var n := int(b.get("n", 0)) if b is Dictionary and str(b.get("day", "")) == kst_day() else 0
	d["bigst"] = {"day": kst_day(), "n": n + 1}
	d["run"] = {}      # 하던 무한 판은 여기서 끝(시작 창에서 미리 알려 줘요)
	save()
	jelly_changed.emit()
	return true


# ───────────────────────── 연구 (젤리로 사는 영구 강화) ─────────────────────────
## 로드맵 F5 [사용자 결정 2026-12-16]. 수치 data/economy.json `research`, 스위치 `research`, 화면 scripts/ui/research_page.gd
## 저장 키 `research` {id: 단계} — 없으면 모두 0단계. 스위치를 끄면 효과도 꺼지고 단계는 남아요.

func research_on() -> bool:
	return feat("research", false)


func research_list() -> Array:
	var r = economy.get("research", {})
	return r.get("list", []) if r is Dictionary else []


func research_row(id: String) -> Dictionary:
	for r in research_list():
		if str(r.get("id", "")) == id:
			return r
	return {}


func research_lv(id: String) -> int:
	var s = d.get("research", {})
	return clampi(int(s.get(id, 0)), 0, int(research_row(id).get("max", 0))) if s is Dictionary else 0


func research_need_awake() -> int:
	return econ_i("research", "unlock_awake", 5)


func research_open() -> bool:
	return mol_awake_count() >= research_need_awake()


func research_cost(id: String) -> int:
	var r := research_row(id)
	return int(round(float(r.get("cost", 1000)) * pow(float(r.get("grow", 2.0)), research_lv(id)) / 10.0)) * 10


## ── 젤리는 상자에만 [사용자 결정 2026-12-16] 스위치 jelly_box_only ──
## 연구 = 몰랑이 레벨 합 · 아이템과 최고 몰랑이 추가 판 = 광고 · 말랑 젤리 스킨 = 레벨 합
func jelly_box_only() -> bool:
	return feat("jelly_box_only")


## 연구를 레벨 합으로 올리나 (새 경제에선 젤리로)
func research_by_lv() -> bool:
	return jelly_box_only() and not econ2()


## 다음 연구 단계에 필요한 몰랑이 레벨 합
func research_need(id: String) -> int:
	var a = research_row(id).get("lvsum", [])
	var lv := research_lv(id)
	return int(a[mini(lv, a.size() - 1)]) if a is Array and not a.is_empty() else 10 * (lv + 1)


## 상점 아이템: 광고를 보고 하루에 종류마다 1개. 저장 키 item_ad {day, got}
func item_ad_ok(k: String) -> bool:
	var a = d.get("item_ad", {})
	return not (a is Dictionary and str(a.get("day", "")) == kst_day() and (a.get("got", []) as Array).has(k))


func item_ad_take(k: String) -> bool:
	if not item_ad_ok(k):
		return false
	var a = d.get("item_ad", {})
	if not (a is Dictionary) or str(a.get("day", "")) != kst_day():
		a = {"day": kst_day(), "got": []}
	(a["got"] as Array).append(k)
	d["item_ad"] = a
	d["bag"][k] = bag_count(k) + 1
	save()
	return true


## 지금 단계(또는 lv 단계)의 효과 값. 스위치가 꺼져 있으면 0
func research_val(id: String, lv := -1) -> float:
	if not research_on():
		return 0.0
	return float(research_row(id).get("step", 0.0)) * (research_lv(id) if lv < 0 else lv)


## "" 이면 살 수 있음, 아니면 못 사는 까닭
func research_block(id: String) -> String:
	if not research_on() or research_row(id).is_empty():
		return "아직 없는 연구예요"
	if not research_open():
		return "몰랑이 %d마리를 %s 열려요" % [research_need_awake(), "데려오면" if Grow.on() else "각성하면"]
	if research_lv(id) >= int(research_row(id).get("max", 0)):
		return "다 올렸어요"
	if research_by_lv():
		return "" if mol_lv_sum() >= research_need(id) else "몰랑이 레벨을 모두 더해 %d이 되면 올려요" % research_need(id)
	if int(d["jelly"]) < research_cost(id):
		return "젤리가 모자라요"
	return ""


func research_buy(id: String) -> bool:
	if research_block(id) != "":
		return false
	var cost := 0 if research_by_lv() else research_cost(id)
	farm_collect_silent()      # 모으는 시간이 늘기 전까지 번 것은 예전 상한으로 정산 (비운 시간에 거슬러 더 주지 않게)
	d["jelly"] = int(d["jelly"]) - cost
	if not (d.get("research") is Dictionary):
		d["research"] = {}
	d["research"][id] = research_lv(id) + 1
	save()
	jelly_changed.emit()
	return true


## 섬이 젤리를 모아 두는 시간: growth.json farm_cap_h + 연구
func farm_cap_h() -> float:
	return FARM_CAP_H + research_val("cap") + Skins.ab("cap")


# ───────────────────────── 판 스킨 (보석으로 사요) ─────────────────────────
const SKINS := {"jelly": {"n": "말랑 젤리 스킨", "gem": 300, "d": "판 위 몰랑이가 반짝반짝 광택 젤리로 바뀌어요"}}


func skin_owned(k: String) -> bool:
	return k == "basic" or d.get("skins", []).has(k)


func skin_cost(k: String) -> int:
	return int(Skins.row("mol", k).get("jelly", 0)) if gem_off() else int(SKINS[k]["gem"])


func skin_can(k: String) -> bool:
	return (int(d["jelly"]) if gem_off() else gem()) >= skin_cost(k)


func skin_on() -> String:
	var k := str(d.get("skin", "basic"))
	return k if skin_owned(k) else "basic"


func skin_buy(k: String) -> bool:
	if gem_off():
		return Skins.buy_jelly(k)
	if skin_owned(k) or gem() < int(SKINS[k]["gem"]):
		return false
	d["gem"] = gem() - int(SKINS[k]["gem"])
	var arr: Array = d.get("skins", [])
	arr.append(k)
	d["skins"] = arr
	d["skin"] = k
	save()
	return true


# ───────────────────────── 상자 몰랑이 ─────────────────────────
## 상점에서 젤리로 상자를 사서 열면 나오는 몰랑이 (숫자 몰랑이와 따로 모아요). 모양은 코드로 그려요(에셋 없음).
## r: 0 보통 · 1 희귀 · 2 전설. col 몸 색 · ear 귀(cat·bunny·bear·none) · hat 머리(crown·leaf·flower·ribbon·horn·santa·star·none) · pat 무늬(spots·stripe·stars·none)
var BOX_PRICE := 200        # data/economy.json box.price
var BOX10_PRICE := 1800     # box.price10
var BOX_DUP_JELLY := 40        # 이미 있는 몰랑이가 나오면 돌려받는 젤리
## 상자 몰랑이 등급 [사용자 요청 2026-12-08]: 일반 · 희귀 · 에픽 · 이벤트 (예전 보통 · 희귀 · 전설). 이벤트는 보통 상자에선 안 나와요(무게 0)
const RARITY := ["일반", "희귀", "에픽", "이벤트"]
const RARITY_COL := ["#9fbcb6", "#8fc8ff", "#ffc171", "#ff8fd0"]
var RARITY_W := [70.0, 25.0, 5.0]      # box.rarity_w
## [사용자 요청 2026-12-09] 동물이 없던 상자 몰랑이 16종 → 수중생물 ("sea": true, "a" = 생물). id·등급·그림 부품은 그대로(저장 호환) — 새 아트가 오면 모양을 바꿔요. 물속 섬(data/islands.json "box") 이 열리면 거기서 지내요 (scripts/isles.gd)
static var BOX_MOLS := [
	{"id": "cat", "n": "고양이 몰랑", "r": 0, "col": "#fff1d6", "ear": "cat", "hat": "none", "pat": "none"},
	{"id": "bunny", "n": "토끼 몰랑", "r": 0, "col": "#ffd0dc", "ear": "bunny", "hat": "none", "pat": "none"},
	{"id": "bear", "n": "곰돌 몰랑", "r": 0, "col": "#c9946a", "ear": "bear", "hat": "none", "pat": "none"},
	{"id": "sprout", "n": "거북이 몰랑", "sea": true, "a": "거북이", "r": 0, "col": "#b8f0c8", "ear": "none", "hat": "leaf", "pat": "none"},
	{"id": "flower", "n": "불가사리 몰랑", "sea": true, "a": "불가사리", "r": 0, "col": "#ffe3f0", "ear": "none", "hat": "flower", "pat": "none"},
	{"id": "ribbon", "n": "열대어 몰랑", "sea": true, "a": "열대어", "r": 0, "col": "#e2d6ff", "ear": "none", "hat": "ribbon", "pat": "none"},
	{"id": "cloud", "n": "해파리 몰랑", "sea": true, "a": "해파리", "r": 0, "col": "#ffffff", "ear": "none", "hat": "none", "pat": "none"},
	{"id": "dot", "n": "복어 몰랑", "sea": true, "a": "복어", "r": 0, "col": "#fff08a", "ear": "none", "hat": "none", "pat": "spots"},
	{"id": "king", "n": "소라게 몰랑", "sea": true, "a": "소라게", "r": 1, "col": "#ffe9a8", "ear": "none", "hat": "crown", "pat": "none"},
	{"id": "tiger", "n": "줄무늬 고양이", "r": 1, "col": "#ffb26b", "ear": "cat", "hat": "none", "pat": "stripe"},
	{"id": "night", "n": "가오리 몰랑", "sea": true, "a": "가오리", "r": 1, "col": "#3b4a8a", "ear": "none", "hat": "star", "pat": "stars"},
	{"id": "berry", "n": "문어 몰랑", "sea": true, "a": "문어", "r": 1, "col": "#ff6b7a", "ear": "none", "hat": "leaf", "pat": "spots"},
	{"id": "devil", "n": "해마 몰랑", "sea": true, "a": "해마", "r": 1, "col": "#b98cff", "ear": "none", "hat": "horn", "pat": "none"},
	{"id": "santa", "n": "산타 물범 몰랑", "sea": true, "a": "물범", "r": 3, "col": "#fff6f0", "ear": "none", "hat": "santa", "pat": "none"},
	{"id": "rainbow", "n": "무지개 몰랑", "r": 2, "col": "rainbow", "ear": "bunny", "hat": "star", "pat": "none"},
	{"id": "gold", "n": "황금 금붕어 몰랑", "sea": true, "a": "금붕어", "r": 2, "col": "#ffd84a", "ear": "none", "hat": "crown", "pat": "none"},
	{"id": "ghost", "n": "벨루가 몰랑", "sea": true, "a": "벨루가", "r": 2, "col": "#e8f4ff", "ear": "none", "hat": "none", "pat": "none"},
	{"id": "dragon", "n": "용 몰랑", "r": 2, "col": "#5fd38a", "ear": "none", "hat": "horn", "pat": "spots"},
	# [사용자 요청 2026-12-08] 숫자 몰랑이 도감에 섞여 있던 특별한 그림들을 상자 몰랑이로 옮겼어요 (256 황금 그림은 원래 있던 「황금 몰랑」)
	{"id": "opal", "n": "진주조개 몰랑", "sea": true, "a": "진주조개", "r": 2, "col": "#eadcff", "ear": "none", "hat": "none", "pat": "none", "img": "chr_opal"},
	{"id": "starlight", "n": "돌고래 몰랑", "sea": true, "a": "돌고래", "r": 1, "col": "#b8a6ff", "ear": "none", "hat": "star", "pat": "stars"},
	{"id": "crystal", "n": "펭귄 몰랑", "sea": true, "a": "펭귄", "r": 2, "col": "#cfeaff", "ear": "none", "hat": "none", "pat": "spots"},
	{"id": "holo", "n": "고래 몰랑", "sea": true, "a": "고래", "r": 2, "col": "rainbow", "ear": "none", "hat": "none", "pat": "stars"},
]


## 숫자 몰랑이 종 (data/species.json: 동물 · 사는 섬 · 2단계 귀·꼬리) [사용자 결정 2026-12-09]
static var _species: Array = []
static func species(t: int) -> Dictionary:
	if _species.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/species.json"))
		if j is Dictionary:
			_species = j.get("list", [])
	for e in _species:
		if int(e.get("t", 0)) == t:
			return e
	return {}


## 1차 각성(Lv1)을 하면 그 숫자 몰랑이가 어떤 동물로 자랄지 알 수 있어요 [사용자 요청 2026-12-09] — 스위치 species_reveal
func species_known(t: int) -> bool:
	return feat("species_reveal", true) and mol_lv(t) >= 1 and not species(t).is_empty()


## 알면 「8 고양이」, 모르면 「8」
func mol_label(t: int) -> String:
	var n := preload("res://scripts/game_core.gd").num_text(t)
	return ("%s %s" % [n, str(species(t).get("animal", ""))]) if species_known(t) else n


static func box_mol(id: String) -> Dictionary:
	for m in BOX_MOLS:
		if m["id"] == id:
			return m
	return {}


# ── 시즌 새 친구 (data/seasons.json, 스위치 seasons) [사용자 결정 2026-12-16] ──
var season := {}      # 지금 시즌 (가장 최근에 시작한 것), 없으면 {}


## 시작한 시즌의 친구들을 상자 목록에 더해요. 아직 시작 안 한 시즌은 안 보여요
func _load_seasons() -> void:
	season = {}
	if not feat("seasons"):
		return
	for s in _read_json("res://data/seasons.json").get("list", []):
		if str(s.get("from", "9999")) > kst_day():
			continue
		season = s
		for m in s.get("mols", []):
			if box_mol(str(m["id"])).is_empty():
				var row: Dictionary = m.duplicate()
				row["season"] = str(s["id"])
				BOX_MOLS.append(row)


func season_got() -> int:
	return season.get("mols", []).filter(func(m): return int(boxmol().get(m["id"], 0)) > 0).size()


func boxmol() -> Dictionary:
	if not (d.get("boxmol") is Dictionary):
		d["boxmol"] = {}
	return d["boxmol"]


func boxmol_count() -> int:
	var c := 0
	for m in BOX_MOLS:
		if int(boxmol().get(m["id"], 0)) > 0:
			c += 1
	return c


## 상자를 여는가 (스위치 box_on) — 첫 시험에선 「데려오기」 바만 보려고 꺼 둬요. 모은 상자 몰랑이·기록은 그대로 [사용자 결정 2026-12-16]
func box_on() -> bool:
	return feat("box_on", true)


## 다음 상자가 새 몰랑이 확정인가: 첫 3마리는 중복 없이 · 중복이 두 번 이어지면 다음은 새 몰랑이 (이미 다 모았으면 아님) [사용자 결정 2026-12-16]
func box_hint() -> String:
	if boxmol_count() >= BOX_MOLS.size(): return "모두 만났어요 · 솜털이 가족 모으기"
	if box_sure(): return "다음 상자는 새 친구 확정!"
	return "최대 %d개 안에 새 친구 확정" % maxi(1,box_pity()-int(d.get("box_dup",0))+1)

func box_sure() -> bool:
	if boxmol_count() >= BOX_MOLS.size():
		return false
	return boxmol_count() < econ_i("box", "first_new", 0) or (box_pity() > 0 and int(d.get("box_dup", 0)) >= box_pity())


## 상자 n개 열기: 젤리를 내고 몰랑이를 뽑아요. [{id, new}] (젤리가 모자라면 빈 배열)
func box_open(n: int) -> Array:
	var price := box_price(n)
	var back := box_dup_jelly()      # 돌려주는 값은 낸 값 기준 (여는 사이 값이 올라도 그대로)
	if not box_can(n):
		return []
	if econ2():
		farm_collect_silent()      # 친구·솜털이가 늘기 전까지 번 것은 예전 속도로
		if box_stock() >= n:      # 가진 선물 상자부터
			gbox()["n"] = box_stock() - n
			price = 0
		else:
			gbox()["buy"] = int(gbox().get("buy", 0)) + 1
	d["jelly"] = int(d["jelly"]) - price
	var out: Array = []
	for i in n:
		var rr := 0
		var v: float = randf() * (RARITY_W[0] + RARITY_W[1] + RARITY_W[2])
		if v > RARITY_W[0] + RARITY_W[1]:
			rr = 2
		elif v > RARITY_W[0]:
			rr = 1
		if n >= 10 and i == n - 1 and not out.any(func(o): return int(box_mol(o["id"])["r"]) >= 1):
			rr = 1      # 10개 묶음은 희귀 이상 하나는 꼭
		var pool: Array = BOX_MOLS.filter(func(m): return int(m["r"]) == rr)
		var full := false
		if econ2():      # 솜털이 가족이 다 찬 친구는 빼요 (모두 다 찼으면 젤리로)
			var room: Array = BOX_MOLS.filter(func(x): return int(boxmol().get(x["id"], 0)) <= int(_gv("family_max")))
			full = room.is_empty()
			if not full:
				pool = room.filter(func(x): return int(x["r"]) == rr)
				if pool.is_empty(): pool = room
		if box_sure():      # 아직 없는 몰랑이 중에서 (그 등급을 다 모았으면 다른 등급에서)
			var miss := func(x): return int(boxmol().get(x["id"], 0)) == 0
			var left: Array = pool.filter(miss)
			pool = left if not left.is_empty() else BOX_MOLS.filter(miss)
		for x in pool.duplicate():      # 지금 시즌 친구는 같은 등급 안에서 더 잘 나와요
			if str(x.get("season", "")) == str(season.get("id", "-")):
				for k in int(_read_json("res://data/seasons.json").get("boost", 1)) - 1:
					pool.append(x)
		var m: Dictionary = pool[randi() % pool.size()]
		var fresh := int(boxmol().get(m["id"], 0)) == 0
		boxmol()[m["id"]] = int(boxmol().get(m["id"], 0)) + 1
		if econ2():
			back = _bg("full_jelly") if full else 0
		if not fresh:
			d["jelly"] = int(d["jelly"]) + back
		if fresh:
			Grow.start(str(m["id"]))      # 아기로 와서 자라요
		d["box_dup"] = 0 if fresh else int(d.get("box_dup", 0)) + 1
		out.append({"id": m["id"], "new": fresh, "back": 0 if fresh else back, "fam": family(str(m["id"])) if econ2() and not full else 0})
	bump("box", n)
	save()
	jelly_changed.emit()
	return out


# ───────────────────────── 프로필 그림 ─────────────────────────
## "t:5" = 숫자 몰랑이(32) · "b:cat" = 상자 몰랑이. 모은 것만 고를 수 있어요.
func avatar() -> String:
	return str(home().get("avatar", "t:1"))


func avatar_owned(a: String) -> bool:
	if a.begins_with("t:"):
		var t := a.substr(2).to_int()
		return t == 1 or dex_has(t)
	if a.begins_with("b:"):
		return int(boxmol().get(a.substr(2), 0)) > 0
	return false
