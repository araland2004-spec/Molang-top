class_name QuestManager
extends Node
## 퀘스트 v2 — "해결하는 대로 완료" (2026-12-06 사용자 결정)
## - 게임 곳곳에서 report(event, data) 로 일이 일어났다고 알려주면 **처음부터 쌓인 기록**(stats)에 더해요.
## - 단계는 순서가 없어요. 기록이 조건을 넘으면 그 단계는 바로 끝 (퀘스트가 열리기 전에 한 일도 인정).
## - 단계가 모두 끝나면 퀘스트 완료 → requires 로 이어진 다음 퀘스트들이 열려요. 여러 개가 동시에 열릴 수 있어요.
## 데이터: data/quests/quests.json

signal changed
signal quest_completed(quest: Dictionary)

const PATH := "res://data/quests/quests.json"

var intro: Array = []
var quests := {}          # id -> Dictionary
var order: Array = []     # 데이터 순서
var stats := {}           # "event" / "event:값" -> 횟수 (게임 시작부터 누적)
var completed: Array = []


func _ready() -> void:
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		push_error("퀘스트 데이터를 못 읽었어요: " + PATH)
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		push_error("퀘스트 데이터 형식 오류")
		return
	intro = data.get("intro", [])
	for q in data.get("quests", []):
		quests[q["id"]] = q
		order.append(q["id"])


func start_new() -> void:
	completed = []
	stats = {}
	changed.emit()


## 일이 일어났어요. data 의 글자 값마다 "event:값" 기록도 함께 올라가요.
## 예) report("planted", {"seed": "special_a"}) → planted, planted:special_a
func report(event: String, data := {}) -> void:
	_add(event)
	for k in data:
		var v = data[k]
		if typeof(v) == TYPE_STRING or typeof(v) == TYPE_STRING_NAME:
			if String(v) != "":
				_add("%s:%s" % [event, v])
		elif typeof(v) == TYPE_BOOL and v:
			_add("%s:%s" % [event, k])
	_check()
	changed.emit()


func _add(key: String) -> void:
	stats[key] = int(stats.get(key, 0)) + 1


func count(key: String) -> int:
	return int(stats.get(key, 0))


# ---- 상태 ----

func is_unlocked(id: String) -> bool:
	var q: Dictionary = quests.get(id, {})
	for r in q.get("requires", []):
		if not completed.has(r):
			return false
	return true


func active() -> Array:
	var out := []
	for id in order:
		if not completed.has(id) and is_unlocked(id):
			out.append(quests[id])
	return out


## 지금 화면에 보여 줄 퀘스트 (열린 것 중 맨 앞)
func current() -> Dictionary:
	var a := active()
	return a[0] if not a.is_empty() else {}


func step_key(st: Dictionary) -> String:
	var ev := String(st.get("event", ""))
	return "%s:%s" % [ev, st["key"]] if st.has("key") else ev


## 이 단계로 세는 기록 수 — "or" 에 적은 다른 기록("bought", "crafted:bloom_cookie" 등)도 같이 세요.
## 예전엔 안내대로 상점에서 종자를 사도 '종자 찾기' 가 안 끝나 첫 밭(그 뒤의 곡괭이·이야기·주문까지)이 막혔어요 (2026-12-19)
func step_count(st: Dictionary) -> int:
	var n := count(step_key(st))
	for k in st.get("or", []):
		n += count(String(k))
	return n


func step_progress(st: Dictionary) -> int:
	return mini(step_count(st), int(st.get("count", 1)))


func step_done(st: Dictionary) -> bool:
	return step_count(st) >= int(st.get("count", 1))


## 열린 퀘스트에서 아직 안 끝난 첫 단계 (힌트용)
func current_step() -> Dictionary:
	for st in current().get("steps", []):
		if not step_done(st):
			return st
	return {}


func _check() -> void:
	var again := true
	while again:
		again = false
		for id in order:
			if completed.has(id) or not is_unlocked(id):
				continue
			var q: Dictionary = quests[id]
			var all := true
			for st in q.get("steps", []):
				if not step_done(st):
					all = false
					break
			if all:
				completed.append(id)
				quest_completed.emit(q)
				again = true


func to_dict() -> Dictionary:
	return {"version": 2, "stats": stats.duplicate(), "completed": completed.duplicate()}


func from_dict(d: Dictionary) -> void:
	stats = {}
	var s: Dictionary = d.get("stats", {})
	for k in s:
		stats[String(k)] = int(s[k])
	completed = []
	for id in d.get("completed", []):
		if quests.has(id):
			completed.append(id)
	_check()
	changed.emit()
