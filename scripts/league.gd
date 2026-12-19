extends Node
## 오늘의 판 · 주간 리그 랭킹 (Save.league 로 써요)
##
## 오늘의 판: 하루 한 번만 기록되는 판. 모두 같은 순서로 몰랑이가 나오고(날짜 씨앗), 날마다 규칙이 하나씩 바뀌어요.
## 주간 리그: 무한 모드 이번 주 최고 점수로 비슷한 사람 30명 안에서 순위를 겨뤄요. 월요일 0시(한국)에 끝나고
##   위쪽은 다음 리그로 올라가고(승급), 아래쪽은 내려가요(강등). 순위만큼 보석을 받아요.
##
## 서버: Supabase (무료 요금제로 충분). SUPA_URL·SUPA_KEY 를 채우면 진짜 랭킹, 비어 있으면 「연습 리그」
##   (이 기기에서만 도는 연습 상대와 겨뤄요 — 화면에 「연습」이라고 표시). 테이블 만드는 SQL: docs/랭킹-서버.md

const SUPA_URL := ""        # 예: https://abcdefgh.supabase.co
const SUPA_KEY := ""        # Project Settings → API → anon public key (공개돼도 괜찮은 키)

const TIERS := ["브론즈", "실버", "골드", "플래티넘", "다이아", "몰랑"]
const TIER_COL := ["#d39a6a", "#c9d3dc", "#ffd166", "#7ee0d0", "#8fc8ff", "#ff9dbb"]
const GROUP := 30

## 오늘의 판 규칙: 날짜마다 차례로
const RULES := [
	{"id": "basic", "n": "기본", "d": "모두 같은 순서로 몰랑이가 나와요 · 아이템 각 1개"},
	{"id": "noitem", "n": "맨손", "d": "아이템 없이 실력만으로!"},
	{"id": "throws", "n": "150번 던지기", "d": "던지기 150번 안에 최고 점수"},
	{"id": "big", "n": "큰 몰랑이 날", "d": "큰 숫자가 자주 나와요 · 아이템 각 1개"},
	{"id": "shake", "n": "흔들흔들", "d": "흔들기만 3개 · 다른 아이템은 없어요"},
]

const BOT_NAMES := ["말랑콩", "젤리곰", "모찌모찌", "콩떡이", "푸딩", "뭉게", "솜사탕", "토실이", "쫀득이", "꼬물이",
	"방울이", "몽실", "치즈볼", "호떡", "두부", "보들이", "구름빵", "찹쌀", "말캉", "탱글이", "포동", "누룽지",
	"감자칩", "망고", "라떼", "꿀떡", "만두", "콩순", "도토리", "별사탕", "새싹", "버터"]

signal updated      # 리그·오늘의 판 목록을 새로 받았을 때

var board: Array = []        # 이번 주 리그: [{name, score, me, bot}] 점수 순
var friend_board: Array = [] # 친구 랭킹 (이번 주 무한 모드 최고): 같은 모양 + avatar
var _profile_pushed := false
var daily_board: Array = []  # 오늘의 판: 같은 모양
var loading := false
var last_error := ""
var _access := ""
var _exp := 0.0


func _ready() -> void:
	ensure_week()
	# 친구 초대 링크(?f=코드)로 들어왔으면 기억해 두고, 서버에 연결되면 친구로 추가해요
	if OS.has_feature("web"):
		var f = JavaScriptBridge.eval("new URLSearchParams(location.search).get('f')||''")
		if f != null and str(f) != "":
			Save.d["pending_friend"] = str(f).to_upper().left(8)


func online() -> bool:
	return SUPA_URL != "" and SUPA_KEY != ""


## 랭킹은 오늘의 판(하루 한 판)만 [사용자 결정 2026-12-17] — 주간 리그는 쉬어요(기록은 남음)
static func daily_only() -> bool:
	return Save.feat("rank_daily_only", false)


## 홈 프로필 줄에 쓰는 짧은 글: 리그 이름 대신 오늘의 판
func badge() -> String:
	if not daily_only():
		return tier_name() + " 리그"
	if not played_today():
		return "오늘의 판 도전 전"
	if daily_board.is_empty() and not online():
		_bot_daily()
	for i in daily_board.size():
		if daily_board[i]["me"]:
			return "오늘 %d등" % (i + 1)
	return "오늘의 판 완료"


func st() -> Dictionary:
	if not (Save.d.get("league") is Dictionary):
		Save.d["league"] = {"week": week_key(), "tier": 0, "best": 0}
	return Save.d["league"]


func nick() -> String:
	return str(Save.home().get("name", "몰랑이네"))


# ───────────────────────── 날짜 (한국 시간) ─────────────────────────

static func _kst() -> int:
	return int(Time.get_unix_time_from_system()) + 9 * 3600


## 몇 번째 주인지 (월요일 시작). 1970-01-01 은 목요일이라 +3
static func week_no() -> int:
	return int(floor((_kst() / 86400.0 + 3.0) / 7.0))


static func week_key() -> String:
	return "W%d" % week_no()


static func week_left_sec() -> int:
	var next := (week_no() + 1) * 7 * 86400 - 3 * 86400
	return maxi(0, next - _kst())


static func week_progress() -> float:
	return clampf(1.0 - week_left_sec() / (7.0 * 86400.0), 0.0, 1.0)


static func left_text(sec: int) -> String:
	if sec >= 86400:
		return "%d일 %d시간" % [sec / 86400, (sec % 86400) / 3600]
	return "%d시간 %d분" % [sec / 3600, (sec % 3600) / 60]


# ───────────────────────── 주간 리그 ─────────────────────────

func tier() -> int:
	return clampi(int(st().get("tier", 0)), 0, TIERS.size() - 1)


func tier_name(t := -1) -> String:
	return TIERS[tier() if t < 0 else t]


## 몇 등까지 승급 · 몇 등부터 강등 (맨 위·맨 아래 리그는 한쪽 없음)
func zones(size: int) -> Vector2i:
	var up := 0 if tier() >= TIERS.size() - 1 else (ceili(size * 0.2) if size >= 10 else (1 if size >= 3 else 0))
	var down := 0 if tier() == 0 else (floori(size * 0.17) if size >= 10 else 0)
	return Vector2i(up, down)


## 새 주가 됐으면 지난주를 정산: 순위로 승급·강등 + 보석. 결과는 st()["result"] 에 (홈에서 한 번 보여 줌)
func ensure_week() -> void:
	if daily_only():
		return
	var s := st()
	var wk := week_key()
	if str(s.get("week", "")) == wk:
		return
	var old := str(s.get("week", ""))
	var best := int(s.get("best", 0))
	if old != "" and best > 0:
		var rank := 0
		var size := GROUP
		if online() and s.has("rank_week") and str(s["rank_week"]) == old:
			rank = int(s.get("rank", 0))
			size = int(s.get("rank_size", GROUP))
		else:
			var b := _bot_board(old, tier(), best, 1.0)
			for i in b.size():
				if b[i]["me"]:
					rank = i + 1
			size = b.size()
		if rank > 0:
			var z := zones(size)
			var t0 := tier()
			var gem := 5
			var moved := "stay"
			if rank <= z.x:
				s["tier"] = t0 + 1
				moved = "up"
				gem = 20
			elif z.y > 0 and rank > size - z.y:
				s["tier"] = t0 - 1
				moved = "down"
				gem = 0
			if rank == 1:
				gem = 50
			elif rank <= 3:
				gem = maxi(gem, 30)
			var lj: int = Save.rw_n(gem)
			Save.add_gem(gem)
			# 타이틀 조건용 기록 (scripts/titles.gd)
			if rank == 1:
				Save.bump("league_win")
			if rank <= 3:
				Save.bump("league_top3")
			if moved == "up":
				Save.bump("league_up")
			s["result"] = {"rank": rank, "size": size, "from": t0, "to": int(s["tier"]), "moved": moved, "gem": gem, "best": best}
			if Save.gem_off(): s["result"]["jelly"] = lj
	if old != "" and str(s.get("fw_week", "")) == old:
		Save.bump("friend_win")
	s["week"] = wk
	s["best"] = 0
	Save.save()


## 무한 모드 판이 끝날 때: 이번 주 최고면 올려요
func submit_week(score: int) -> void:
	if daily_only():
		return
	ensure_week()
	var s := st()
	if score <= int(s.get("best", 0)):
		return
	s["best"] = score
	Save.save()
	if online():
		_push_week(score)


func my_best() -> int:
	ensure_week()
	return int(st().get("best", 0))


## 리그 목록 새로 고침 (서버면 받아 오고, 아니면 연습 상대로)
func refresh_week() -> void:
	ensure_week()
	if online():
		await _fetch_week()
	else:
		board = _bot_board(week_key(), tier(), my_best(), week_progress())
		_cache_rank()
	updated.emit()


func _cache_rank() -> void:
	var s := st()
	for i in board.size():
		if board[i]["me"]:
			s["rank"] = i + 1
			s["rank_size"] = board.size()
			s["rank_week"] = week_key()


func my_rank() -> int:
	for i in board.size():
		if board[i]["me"]:
			return i + 1
	return 0


## 연습 상대: 주·리그마다 늘 같은 이름·실력. 주가 지날수록 점수가 차오르는 것처럼 보여요
func _bot_board(wk: String, t: int, my: int, prog: float) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash(wk + ":" + str(t))
	var base := maxf(30000.0, float(Save.d.get("best", 0)) * 0.55) * (1.0 + 0.45 * t)
	var names := BOT_NAMES.duplicate()
	for i in names.size():
		var j := r.randi() % names.size()
		var tmp = names[i]
		names[i] = names[j]
		names[j] = tmp
	var out: Array = []
	for i in GROUP - 1:
		var skill := r.randf_range(0.2, 1.9) * base
		var active := clampf(prog * r.randf_range(0.9, 3.0), 0.0, 1.0)     # 이번 주에 얼마나 했나
		var sc := roundi(skill * active / 10.0) * 10
		out.append({"name": names[i % names.size()], "score": sc, "me": false, "bot": true})
	out.append({"name": nick(), "score": my, "me": true, "bot": false})
	out.sort_custom(func(a, b): return int(a["score"]) > int(b["score"]) or (int(a["score"]) == int(b["score"]) and a["me"]))
	return out


# ───────────────────────── 오늘의 판 ─────────────────────────

func dst() -> Dictionary:
	if not (Save.d.get("daily_ch") is Dictionary):
		Save.d["daily_ch"] = {"day": "", "played": false, "score": 0, "streak": 0, "best": 0}
	return Save.d["daily_ch"]


static func day_no() -> int:
	return int(floor(_kst() / 86400.0))


func rule() -> Dictionary:
	var r: Dictionary = RULES[day_no() % RULES.size()]
	if str(r["id"]) == "throws" and Save.feat("daily_short", true):
		var n := rule_throws("throws")
		return {"id": "throws", "n": "%d번 승부" % n, "d": "짧고 굵게! 아이템 없이 최고 점수"}
	return r


## 오늘의 판에서 던질 수 있는 횟수 (economy.json daily). 규칙과 상관없이 모두 150번이 되어서(사용자 결정 2026-12-20)
## 예전 「150번 던지기」 날이 「맨손」 날과 똑같아짐 → 그날만 더 짧게 throws_short 번 (스위치 daily_short) [자동 결정 2026-12-20 02시]
static func rule_throws(id: String) -> int:
	var sv: Node = (Engine.get_main_loop() as SceneTree).root.get_node("Save")
	if id == "throws" and sv.feat("daily_short", true):
		return sv.econ_i("daily", "throws_short", 100)
	return sv.econ_i("daily", "throws", 150)


## 오늘의 판에서 쓸 수 있는 아이템 (규칙대로, 가방·하루 횟수와 상관없이 모두 같게)
func rule_items() -> Dictionary:
	match str(rule()["id"]):
		"noitem", "throws":
			return {}
		"shake":
			return {"shake": 3}
	return {"shake": 1, "undo": 1, "hammer": 1, "tilt": 1, "x2": 1}


func played_today() -> bool:
	var d := dst()
	return str(d.get("day", "")) == Save.kst_day() and bool(d.get("played", false))


func today_score() -> int:
	return int(dst().get("score", 0)) if str(dst().get("day", "")) == Save.kst_day() else 0


func streak() -> int:
	var d := dst()
	var last := str(d.get("last", ""))
	# 어제나 오늘 했으면 이어지는 중
	var y := Time.get_date_string_from_unix_time(_kst() - 86400)
	return int(d.get("streak", 0)) if (last == Save.kst_day() or last == y) else 0


## 들어갈 때 바로 한 번 쓴 걸로 (나갔다 다시 하기 막기)
func start_daily() -> bool:
	if played_today():
		return false
	var d := dst()
	var y := Time.get_date_string_from_unix_time(_kst() - 86400)
	d["streak"] = (int(d.get("streak", 0)) + 1) if str(d.get("last", "")) == y else 1
	d["last"] = Save.kst_day()
	d["day"] = Save.kst_day()
	d["played"] = true
	d["score"] = 0
	Save.bump("daily")
	Save.save()
	return true


## 판 도중 점수를 바로 남겨 둬요 (보상은 끝날 때만). 판 중간에 앱·탭을 닫으면 finish_daily 가 불리지 않아
## 오늘 기록이 0점으로 남고 다시 들어갈 수도 없었어요. 저장은 Save 가 30초마다·창을 떠날 때 해요.
func note_daily(score: int) -> void:
	var d := dst()
	if str(d.get("day", "")) == Save.kst_day() and score > int(d.get("score", 0)):
		d["score"] = score
		d["best"] = maxi(int(d.get("best", 0)), score)
		_note_rule_best(score)


## 규칙마다 내 최고 (던지기 제한이 생긴 2026-12-20 뒤부터). 연습 상대 점수를 여기에 맞춰요 —
## 예전 best 는 제한 없이 500번 던지던 점수라 그대로 쓰면 늘 꼴찌였어요
func _note_rule_best(score: int) -> void:
	var d := dst()
	if not (d.get("best_r") is Dictionary):
		d["best_r"] = {}
	var id := str(rule()["id"])
	d["best_r"][id] = maxi(int(d["best_r"].get(id, 0)), score)


## 판이 끝나면: 점수 기록 + 보상(젤리 · 7일 연속마다 보석 30). 받은 것 설명을 돌려줘요
func finish_daily(score: int) -> String:
	var d := dst()
	daily_board = []      # 내 점수가 들어간 목록으로 다시
	d["score"] = maxi(int(d.get("score", 0)), score)
	d["best"] = maxi(int(d.get("best", 0)), score)
	_note_rule_best(score)
	var j := Save.econ_i("daily", "base", 30) + Save.endless_jelly(score)      # data/economy.json daily
	Save.add_jelly(j)
	var txt := "젤리 +%d" % j
	if streak() > 0 and streak() % 7 == 0:
		var sg := Save.econ_i("daily", "streak_gem", 30)
		var sj: int = Save.rw_n(sg)
		Save.add_gem(sg)
		txt += " · %d일 연속 %s +%d" % [streak(), Save.rw_name(), sj]
	Save.save()
	if online():
		_push_daily(int(d["score"]))
	return txt


func refresh_daily() -> void:
	if online():
		await _fetch_daily()
	else:
		_bot_daily()
	updated.emit()


## 연습 상대 목록 (서버가 없을 때)
func _bot_daily() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Save.kst_day() + "daily")
	var base := maxf(25000.0, float(dst().get("best", 0)) * 0.8 if daily_only() else float(Save.d.get("best", 0)) * 0.5)      # 오늘의 판은 오늘의 판 최고 기록에 맞춰요
	if Save.feat("daily_bot_rule", true):      # 규칙마다 나오는 점수가 달라서(큰 몰랑이 날은 약 3배) 규칙별 기준 + 규칙별 내 최고 [자동 결정 2026-12-20 02시]
		var id := str(rule()["id"])
		var bots = Save.economy.get("daily", {}).get("bots", {})
		var mine = dst().get("best_r", {})
		base = maxf(float(bots.get(id, 25000)) if bots is Dictionary else 25000.0, (float(mine.get(id, 0)) if mine is Dictionary else 0.0) * 0.8)
	var hr := clampf((_kst() % 86400) / 86400.0, 0.05, 1.0)
	daily_board = []
	var names := BOT_NAMES.duplicate()
	for i in names.size():
		var j := r.randi() % names.size()
		var tmp = names[i]
		names[i] = names[j]
		names[j] = tmp
	for i in 19:
		if r.randf() > hr * 1.3:
			continue        # 아직 안 한 사람
		daily_board.append({"name": names[i], "score": roundi(r.randf_range(0.2, 1.8) * base / 10.0) * 10, "me": false, "bot": true})
	if played_today():
		daily_board.append({"name": nick(), "score": today_score(), "me": true, "bot": false})
	daily_board.sort_custom(func(a, b): return int(a["score"]) > int(b["score"]))


# ───────────────────────── 서버 (Supabase REST) ─────────────────────────

func _http(method: int, url: String, headers: PackedStringArray, body := "") -> Array:
	var h := HTTPRequest.new()
	h.timeout = 8.0
	add_child(h)
	if h.request(url, headers, method, body) != OK:
		h.queue_free()
		return [0, null]
	var r: Array = await h.request_completed
	h.queue_free()
	var txt := (r[3] as PackedByteArray).get_string_from_utf8()
	return [int(r[1]), JSON.parse_string(txt) if txt != "" else null]


## 익명 로그인: 처음 한 번 가입(계정 없이), 그 뒤엔 refresh token 으로 이어서. 내 줄만 고칠 수 있게 (서버 규칙)
func _auth() -> bool:
	if _access != "" and Time.get_unix_time_from_system() < _exp - 60:
		return true
	var s := st()
	var hd := PackedStringArray(["apikey: " + SUPA_KEY, "Content-Type: application/json"])
	var res: Array
	if str(s.get("rt", "")) != "":
		res = await _http(HTTPClient.METHOD_POST, SUPA_URL + "/auth/v1/token?grant_type=refresh_token", hd, JSON.stringify({"refresh_token": s["rt"]}))
		if int(res[0]) != 200:
			s["rt"] = ""
	if str(s.get("rt", "")) == "":
		res = await _http(HTTPClient.METHOD_POST, SUPA_URL + "/auth/v1/signup", hd, "{}")
	if int(res[0]) == 200 and res[1] is Dictionary and res[1].has("access_token"):
		_access = str(res[1]["access_token"])
		_exp = Time.get_unix_time_from_system() + float(res[1].get("expires_in", 3600))
		s["rt"] = str(res[1].get("refresh_token", ""))
		s["uid"] = str(res[1].get("user", {}).get("id", s.get("uid", "")))
		Save.save()
		last_error = ""
		if not _profile_pushed:
			_profile_pushed = true
			push_profile()
		return true
	last_error = "서버에 연결하지 못했어요"
	return false


func _hd() -> PackedStringArray:
	return PackedStringArray(["apikey: " + SUPA_KEY, "Authorization: Bearer " + _access, "Content-Type: application/json",
		"Prefer: resolution=merge-duplicates,return=minimal"])


func _push_week(score: int) -> void:
	if not await _auth():
		return
	var row := {"week": week_key(), "uid": st()["uid"], "name": nick(), "tier": tier(), "score": score}
	await _http(HTTPClient.METHOD_POST, SUPA_URL + "/rest/v1/league_scores?on_conflict=week,uid", _hd(), JSON.stringify(row))


func _push_daily(score: int) -> void:
	if not await _auth():
		return
	var row := {"day": Save.kst_day(), "uid": st()["uid"], "name": nick(), "score": score}
	await _http(HTTPClient.METHOD_POST, SUPA_URL + "/rest/v1/daily_scores?on_conflict=day,uid", _hd(), JSON.stringify(row))


func _rows_to_board(rows, my: int, include_me: bool) -> Array:
	var profiles:Dictionary={}
	if rows is Array and not rows.is_empty():
		var ids:=PackedStringArray()
		for entry in rows:
			var id:=str(entry.get("uid",""))
			if id.length()==36 and id.replace("-","").is_valid_hex_number(): ids.append(id)
		if not ids.is_empty():
			var response:Array=await _http(HTTPClient.METHOD_GET,SUPA_URL+"/rest/v1/profiles?uid=in.(%s)&select=uid,avatar"%",".join(ids),_hd())
			if int(response[0])==200 and response[1] is Array:
				for profile in response[1]: profiles[str(profile.uid)]=str(profile.get("avatar",""))

	var out: Array = []
	var uid := str(st().get("uid", ""))
	var found := false
	if rows is Array:
		for r in rows:
			var me: bool = str(r.get("uid", "")) == uid
			found = found or me
			out.append({"name": str(r.get("name", "?")), "score": int(r.get("score", 0)), "me": me, "bot": false,"avatar":profiles.get(str(r.get("uid","")),"")})
	if include_me and not found:
		out.append({"name": nick(), "score": my, "me": true, "bot": false})
	out.sort_custom(func(a, b): return int(a["score"]) > int(b["score"]))
	return out


func _fetch_week() -> void:
	loading = true
	if await _auth():
		var q := "/rest/v1/league_scores?week=eq.%s&tier=eq.%d&select=uid,name,score&order=score.desc&limit=100" % [week_key(), tier()]
		var res: Array = await _http(HTTPClient.METHOD_GET, SUPA_URL + q, _hd())
		if int(res[0]) == 200:
			board = await _rows_to_board(res[1], my_best(), true)
			_cache_rank()
		else:
			last_error = "랭킹을 불러오지 못했어요"
	loading = false


func _fetch_daily() -> void:
	loading = true
	if await _auth():
		var q := "/rest/v1/daily_scores?day=eq.%s&select=uid,name,score&order=score.desc&limit=50" % Save.kst_day()
		var res: Array = await _http(HTTPClient.METHOD_GET, SUPA_URL + q, _hd())
		if int(res[0]) == 200:
			daily_board = await _rows_to_board(res[1], today_score(), played_today())
		else:
			last_error = "랭킹을 불러오지 못했어요"
	loading = false


# ───────────────────────── 친구 ─────────────────────────
## 친구 코드 = 내 아이디 앞 8글자. 코드로 찾아서 친구 추가 → 친구 표(friends)에 한 줄. 서로 한 줄이면 둘 다 친구로 보여요.
## 서버 표: profiles(uid, code, name, avatar) · friends(uid, friend) — docs/랭킹-서버.md

func friend_code() -> String:
	var uid := str(st().get("uid", ""))
	if not online() or uid == "":
		return ""
	return uid.replace("-", "").left(8).to_upper()


## 서버에 연결해서 코드를 만들어 둬요 (프로필 창을 열 때)
func ensure_code() -> String:
	if not online():
		return ""
	if friend_code() == "":
		await _auth()
	return friend_code()


func push_profile() -> void:
	if not online() or not await _auth():
		return
	var row := {"uid": st()["uid"], "code": friend_code(), "name": nick(), "avatar": Save.avatar()}
	await _http(HTTPClient.METHOD_POST, SUPA_URL + "/rest/v1/profiles?on_conflict=uid", _hd(), JSON.stringify(row))


## 코드로 친구 추가. 결과 문구를 돌려줘요
func add_friend(code: String) -> String:
	code = code.strip_edges().to_upper()
	if not online():
		return "랭킹 서버를 연결하면 친구를 추가할 수 있어요"
	if code.length() < 4:
		return "친구 코드를 확인해 주세요"
	if not await _auth():
		return last_error
	if code == friend_code():
		return "내 코드예요!"
	var res: Array = await _http(HTTPClient.METHOD_GET, SUPA_URL + "/rest/v1/profiles?code=eq.%s&select=uid,name" % code.uri_encode(), _hd())
	if int(res[0]) != 200 or not (res[1] is Array) or (res[1] as Array).is_empty():
		return "그런 코드의 친구가 없어요"
	var them: Dictionary = res[1][0]
	var row := {"uid": st()["uid"], "friend": them["uid"]}
	var r2: Array = await _http(HTTPClient.METHOD_POST, SUPA_URL + "/rest/v1/friends?on_conflict=uid,friend", _hd(), JSON.stringify(row))
	if int(r2[0]) >= 300:
		return "친구 추가에 실패했어요"
	return "「%s」 님과 친구가 됐어요!" % str(them.get("name", "친구"))


## 초대 링크로 들어온 친구 코드 처리 (홈에서 불러요). 결과 문구 또는 ""
func process_pending() -> String:
	var code := str(Save.d.get("pending_friend", ""))
	if code == "" or not online():
		return ""
	Save.d.erase("pending_friend")
	Save.save()
	return await add_friend(code)


func refresh_friends() -> void:
	friend_board = []
	if not online():
		updated.emit()
		return
	loading = true
	if await _auth():
		var me := str(st()["uid"])
		var res: Array = await _http(HTTPClient.METHOD_GET, SUPA_URL + "/rest/v1/friends?or=(uid.eq.%s,friend.eq.%s)&select=uid,friend" % [me, me], _hd())
		var ids: Array = [me]
		if int(res[0]) == 200 and res[1] is Array:
			for r in res[1]:
				var o := str(r["friend"]) if str(r["uid"]) == me else str(r["uid"])
				if not ids.has(o):
					ids.append(o)
		var inl := ",".join(ids)
		var pr: Array = await _http(HTTPClient.METHOD_GET, SUPA_URL + "/rest/v1/profiles?uid=in.(%s)&select=uid,name,avatar" % inl, _hd())
		var sc: Array = await _http(HTTPClient.METHOD_GET, SUPA_URL + "/rest/v1/league_scores?week=eq.%s&uid=in.(%s)&select=uid,score" % [week_key(), inl], _hd())
		var scores := {}
		if int(sc[0]) == 200 and sc[1] is Array:
			for r in sc[1]:
				scores[str(r["uid"])] = int(r["score"])
		if int(pr[0]) == 200 and pr[1] is Array:
			for r in pr[1]:
				var u := str(r["uid"])
				friend_board.append({"name": str(r.get("name", "?")), "score": int(scores.get(u, 0)), "me": u == me, "bot": false, "avatar": str(r.get("avatar", "t:1"))})
		# 타이틀 조건용: 지금까지 가장 많았던 친구 수 (scripts/titles.gd)
		var c = Save.d.get("cnt", {})
		if not (c is Dictionary):
			c = {}
		c["friends_max"] = maxi(int(c.get("friends_max", 0)), ids.size() - 1)
		Save.d["cnt"] = c
		if not friend_board.any(func(o): return o["me"]):
			friend_board.append({"name": nick(), "score": my_best(), "me": true, "bot": false, "avatar": Save.avatar()})
		friend_board.sort_custom(func(a, b): return int(a["score"]) > int(b["score"]))
		# 타이틀 「친구들의 1등」: 친구가 있고 내가 이번 주 1등이면 표시 → 주가 바뀔 때 셈 (ensure_week)
		if friend_board.size() >= 2 and bool(friend_board[0]["me"]) and int(friend_board[0]["score"]) > 0:
			st()["fw_week"] = week_key()
	loading = false
	updated.emit()
