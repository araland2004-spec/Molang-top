class_name QuestManager
extends Node
## 퀘스트·튜토리얼 진행. 데이터는 data/quests/quests.json (글은 [제안] 임시 문장).
## 게임 곳곳에서 report(event, data) 로 일이 일어났다고 알려주면, 지금 단계 조건과 맞으면 진행돼요.

signal changed
signal quest_completed(quest: Dictionary)

const PATH := "res://data/quests/quests.json"

var intro: Array = []
var quests := {}          # id -> Dictionary
var order: Array = []     # 순서대로 id
var current_id := ""
var step := 0
var progress := 0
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
	current_id = order[0] if not order.is_empty() else ""
	step = 0
	progress = 0
	changed.emit()


func current() -> Dictionary:
	return quests.get(current_id, {})


func current_step() -> Dictionary:
	var q := current()
	var steps: Array = q.get("steps", [])
	return steps[step] if step < steps.size() else {}


func step_count() -> int:
	return (current().get("steps", []) as Array).size()


func report(event: String, data := {}) -> void:
	var st := current_step()
	if st.is_empty() or st.get("event", "") != event:
		return
	if st.has("seed") and String(data.get("seed", "")) != String(st["seed"]):
		return
	if st.has("soil_match") and bool(st["soil_match"]) and not bool(data.get("soil_match", false)):
		return
	progress += 1
	if progress >= int(st.get("count", 1)):
		progress = 0
		step += 1
		if step >= step_count():
			_complete()
			return
	changed.emit()


func _complete() -> void:
	var q := current()
	completed.append(current_id)
	current_id = String(q.get("next", ""))
	step = 0
	progress = 0
	changed.emit()
	quest_completed.emit(q)


func to_dict() -> Dictionary:
	return {"current": current_id, "step": step, "progress": progress, "completed": completed.duplicate()}


func from_dict(d: Dictionary) -> void:
	current_id = String(d.get("current", ""))
	step = int(d.get("step", 0))
	progress = int(d.get("progress", 0))
	completed = d.get("completed", [])
	changed.emit()
