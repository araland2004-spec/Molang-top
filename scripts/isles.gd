extends RefCounted
## 분화 섬 — 규칙 (사용자 요청 2026-12-08, 스위치 data/features.json `isles`, 데이터 data/islands.json)
## 몰랑이를 evolve_lv 레벨까지 키우면 「분화」해요: 그 몰랑이의 생활방식 섬이 열리고(처음 한 마리일 때), 거기로 건너가 지내요.
## 저장은 새로 만들지 않아요 — 섬이 열렸는지·누가 사는지는 도감 레벨에서 그때그때 계산(예전 저장 그대로 동작).
## 다만 「새로 열린 걸 축하했는지」만 Save.d["isle_seen"] (섬 id 배열), 「건너간 걸 알렸는지」는 Save.d["isle_moved"] (숫자 단계 배열).
## s = scripts/save.gd 인스턴스.

const PATH := "res://data/islands.json"
const Story := preload("res://scripts/story.gd")      # 각성(빛나는 아이를 눌러야 건너가요 · 스위치 awake_tap)
const DEF := {"evolve_lv": 5, "main_name": "몰랑이네 섬", "list": []}
static var _conf: Dictionary = {}


static func conf() -> Dictionary:
	if _conf.is_empty():
		_conf = DEF.duplicate(true)
		if FileAccess.file_exists(PATH):
			var o = JSON.parse_string(FileAccess.get_file_as_string(PATH))
			if o is Dictionary:
				for k in o:
					_conf[k] = o[k]
	return _conf


static func on(s) -> bool:
	return s.feat("isles", false) and not (conf()["list"] as Array).is_empty()


static func evolve_lv() -> int:
	return maxi(1, int(conf()["evolve_lv"]))


static func evolved(s, t: int) -> bool:
	return on(s) and s.mol_lv(t) >= evolve_lv() and Story.awakened(t)


## 섬 정보 ("" = 처음 섬 → 빈 사전)
static func info(id: String) -> Dictionary:
	for e in conf()["list"]:
		if str(e.get("id", "")) == id:
			return e
	for e in conf().get("showcase", []):
		if str(e.get("id", "")) == id:
			return e
	return {}


## 디자인 보기 섬인가 (data/islands.json "showcase", 스위치 isle_showcase, 사용자 요청 2026-12-09) — 해금 없이 늘 열려 있고 몰랑이는 안 살아요
static func is_show(id: String) -> bool:
	return id != "" and info(id).has("show")


static func show_ids(s) -> Array:
	var out := []
	if s.feat("isle_showcase", true):
		for e in conf().get("showcase", []):
			out.append(str(e.get("id", "")))
	return out


static func name_of(id: String) -> String:
	return str(conf()["main_name"]) if id == "" else str(info(id).get("name", id))


## 숫자 단계 t 가 분화하면 가는 섬 id ("" = 정해진 섬 없음 → 처음 섬에 남아요)
static func isle_of(t: int) -> String:
	for e in conf()["list"]:
		for x in e.get("tiers", []):
			if int(x) == t:
				return str(e.get("id", ""))
	return ""


## 그 섬에 사는(분화한) 숫자 단계들
static func residents(s, id: String) -> Array:
	if id != "" and not s.isle_bought(id):      # 젤리로 열기 전엔 처음 섬에 남아요 (스위치 growth_econ)
		return []
	return _grown(s, id)


## 그 섬에 갈 만큼 자란 친구가 있나 (섬 열기 조건)
static func friend_ready(s, id: String) -> bool:
	return not _grown(s, id).is_empty()


static func _grown(s, id: String) -> Array:
	var out := []
	if not on(s) or id == "":
		return out
	for x in info(id).get("tiers", []):
		if s.mol_lv(int(x)) >= evolve_lv() and Story.awakened(int(x)):
			out.append(int(x))
	return out


## 처음 섬을 떠난 몰랑이인가 (분화했고 갈 섬이 있음)
static func moved(s, t: int) -> bool:
	return evolved(s, t) and isle_of(t) != "" and s.isle_bought(isle_of(t))


# ── 물속 섬 (상자 몰랑이 섬, 사용자 요청 2026-12-09, 스위치 isle_sea) ──
# data/islands.json 에서 "box": true 인 섬. 숫자 몰랑이 대신 save.gd BOX_MOLS 에서 "sea": true 인 상자 몰랑이(수중생물)가 살아요.
# 그런 상자 몰랑이를 "need" 종류 넘게 모으면 열리고, 열린 뒤엔 수중생물 상자 몰랑이가 처음 섬 대신 거기서 지내요.

## 상자 몰랑이 섬인가
static func is_box_isle(id: String) -> bool:
	return id != "" and bool(info(id).get("box", false))


## 모은 수중생물 상자 몰랑이 id 들
static func sea_owned(s) -> Array:
	var out := []
	for bm in s.BOX_MOLS:
		if bool(bm.get("sea", false)) and int(s.boxmol().get(bm["id"], 0)) > 0:
			out.append(str(bm["id"]))
	return out


## 처음부터 열려 있는 섬인가 (data/islands.json "always")
static func is_always(id: String) -> bool:
	return id != "" and bool(info(id).get("always", false))


static func _box_isle_open(s, e: Dictionary) -> bool:
	if bool(e.get("always", false)):      # 처음부터 열려 있는 섬 (data/islands.json "always")
		return s.feat("isle_sea", true)
	return s.feat("isle_sea", true) and sea_owned(s).size() >= maxi(1, int(e.get("need", 3)))


## 이 상자 몰랑이가 물속 섬에서 지내나 (수중생물이고 물속 섬이 열렸음)
static func box_away(s, box_id: String) -> String:
	if not on(s):
		return ""
	for bm in s.BOX_MOLS:
		if str(bm["id"]) == box_id:
			if not bool(bm.get("sea", false)):
				return ""
			break
	for e in conf()["list"]:
		if bool(e.get("box", false)) and _box_isle_open(s, e):
			return str(e.get("id", ""))
	return ""


## 그 섬에 사는 몰랑이 수 (분화 섬 = 분화한 숫자 몰랑이, 물속 섬 = 수중생물 상자 몰랑이)
static func count(s, id: String) -> int:
	if is_box_isle(id):
		return sea_owned(s).size()
	return residents(s, id).size()


## 위아래로 놓나 (스위치 isle_vertical, 사용자 요청 2026-12-16)
static func vertical(s) -> bool:
	return s.feat("isle_vertical", true) and conf().get("order") is Array


## 놓인 순서대로 모든 섬 id (위아래면 위 → 아래, 아니면 처음 섬 → data 순서)
static func all_ids(s) -> Array:
	var out := [""]
	for e in conf()["list"]:
		out.append(str(e["id"]))
	if not vertical(s):
		return out
	var ord: Array = (conf()["order"] as Array).map(func(x): return str(x))
	var res := ord.filter(func(x): return out.has(x))
	return res + out.filter(func(x): return not res.has(x))


## 섬 이름 앞의 층 (「중층」, 없으면 "")
static func floor_of(id: String) -> String:
	return str(conf().get("main_floor", "")) if id == "" else str(info(id).get("floor", ""))


## 열린 섬 id 들 (놓인 순서대로 — 위아래면 위 → 아래, 아니면 처음 섬 "" 이 맨 앞, 그 뒤는 data 순서)
static func unlocked(s) -> Array:
	var open := _unlocked(s)
	if not vertical(s):
		return open
	var res := all_ids(s).filter(func(x): return open.has(x))
	return res + open.filter(func(x): return not res.has(x))


static func _unlocked(s) -> Array:
	var out := [""]
	if not on(s):
		return out + show_ids(s)
	for e in conf()["list"]:
		if bool(e.get("box", false)):
			if _box_isle_open(s, e):
				out.append(str(e["id"]))
		elif not residents(s, str(e.get("id", ""))).is_empty():
			out.append(str(e["id"]))
	return out + show_ids(s)


## 아직 축하하지 않은 새 섬 (하나씩). 없으면 ""
static func next_new(s) -> String:
	var seen = s.d.get("isle_seen", [])
	for id in unlocked(s):
		if id != "" and not is_show(id) and not (seen is Array and seen.has(id)):
			return id
	return ""


static func mark_seen(s, id: String) -> void:
	var seen = s.d.get("isle_seen", [])
	if not (seen is Array):
		seen = []
	if not seen.has(id):
		seen.append(id)
	s.d["isle_seen"] = seen
	for t in residents(s, id):
		mark_moved(s, t)


static func mark_moved(s, t: int) -> void:
	var mv = s.d.get("isle_moved", [])
	if not (mv is Array):
		mv = []
	if not mv.has(t) and not mv.has(float(t)):
		mv.append(t)
	s.d["isle_moved"] = mv


## 이미 열린 섬으로 새로 건너갔는데 아직 알리지 않은 몰랑이 (숫자 단계들)
static func new_movers(s) -> Array:
	var out := []
	var mv = s.d.get("isle_moved", [])
	var seen = s.d.get("isle_seen", [])
	for id in unlocked(s):
		if id == "" or not (seen is Array and seen.has(id)):
			continue
		for t in residents(s, id):
			if not (mv is Array and (mv.has(t) or mv.has(float(t)))):
				out.append(t)
	return out
