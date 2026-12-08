extends RefCounted
## 타이틀 (사용자 요청 2026-12-08, 스위치 data/features.json `titles`, 데이터 data/titles.json)
## 무언가를 달성하면 타이틀을 받아요(한 번 받으면 계속 가짐). 프로필에서 하나를 골라 달면 이름 아래에 보여요.
## 저장: Save.d["titles"] = {id: 받은 유닉스 시각}, Save.d["title"] = 단 타이틀 id ("" = 안 닮). 키가 없으면 빈 것(예전 저장 그대로).
## 리그 1등·승급 횟수는 league.gd 가 주가 바뀔 때 cnt 에 쌓고(league_win · league_top3 · league_up),
## 친구 수·친구 1등은 친구 랭킹을 불러올 때 cnt 에 남겨요(friends_max · friend_win). s = scripts/save.gd 인스턴스.

const PATH := "res://data/titles.json"
static var _list: Array = []


static func list() -> Array:
	if _list.is_empty() and FileAccess.file_exists(PATH):
		var o = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if o is Dictionary and o.get("list") is Array:
			_list = o["list"]
	return _list


static func on(s) -> bool:
	return s.feat("titles", false) and not list().is_empty()


static func info(id: String) -> Dictionary:
	for t in list():
		if str(t.get("id", "")) == id:
			return t
	return {}


static func owned(s) -> Dictionary:
	var o = s.d.get("titles")
	return o if o is Dictionary else {}


static func has(s, id: String) -> bool:
	return owned(s).has(id)


## 지금 단 타이틀 이름 (없으면 "")
static func current_name(s) -> String:
	if not on(s):
		return ""
	var id := str(s.d.get("title", ""))
	if id == "" or not has(s, id):
		return ""
	return str(info(id).get("name", ""))


static func equip(s, id: String) -> void:
	if id == "" or has(s, id):
		s.d["title"] = id
		s.save()


static func _cnt(s, k: String) -> int:
	var c = s.d.get("cnt", {})
	return int(c.get(k, 0)) if c is Dictionary else 0


## 조건에 쓰는 지금 값
static func value(s, kind: String) -> int:
	match kind:
		"best": return int(s.d.get("best", 0))
		"tier": return s.league.tier() if s.league else 0
		"dex": return s.dex_count()
		"box": return s.boxmol_count()
		"friends": return _cnt(s, "friends_max")
		"streak": return maxi(_cnt(s, "streak_max"), s.league.streak() if s.league else 0)
		"evolve":
			var ev := 0
			var I = load("res://scripts/isles.gd")
			if I.on(s):
				for t in range(s.DEX_FROM, s.DEX_TO + 1):
					if s.mol_lv(t) >= I.evolve_lv():
						ev += 1
			return ev
	return _cnt(s, kind)      # endless · daily · league_win · league_top3 · league_up · friend_win


## 새로 받은 타이틀을 저장하고 돌려줘요 (id 배열). 처음 받은 건 자동으로 달아 줘요(아무것도 안 달았을 때)
static func check(s) -> Array:
	if not on(s):
		return []
	var got := owned(s).duplicate()
	var fresh := []
	# 오늘의 판 연속 기록은 끊기면 0 이 되니 가장 길었던 값을 남겨요
	if s.league:
		var c = s.d.get("cnt", {})
		if not (c is Dictionary):
			c = {}
		c["streak_max"] = maxi(int(c.get("streak_max", 0)), s.league.streak())
		s.d["cnt"] = c
	for t in list():
		var id := str(t.get("id", ""))
		if id == "" or got.has(id):
			continue
		if value(s, str(t.get("kind", ""))) >= int(t.get("n", 1)):
			got[id] = int(Time.get_unix_time_from_system())
			fresh.append(id)
	if not fresh.is_empty():
		s.d["titles"] = got
		if str(s.d.get("title", "")) == "":
			s.d["title"] = fresh[0]
		s.save()
	return fresh
