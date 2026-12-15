class_name StoryEvents
extends Node
## 날짜 이야기 이벤트 관리 (꽃밭의 플로레처럼 날짜·시각에 맞춰 일어나는 이야기).
## 데이터: data/events/*.tres (StoryEventData). 본 이벤트 기록은 저장돼요 (main.gd save_game 의 "events").
## main 이 아침에 깰 때 pick_wake(), 마을 사람에게 말 걸 때 pick_npc(), 이야기 장소에 들어갔을 때 pick_place() 를
## 불러 글을 보여 주고 mark_seen() 해요.

signal changed

const DIR := "res://data/events"

var defs: Array = []          # StoryEventData, priority 큰 것부터
var seen: Array = []          # 본 이벤트 id (String)
var last_day := {}            # once=false 인 이벤트: id -> 마지막으로 본 날(절대 일수)
var state: GameState          # 화단 조건(피운 꽃·올해 개화 기록)을 볼 때 — main 이 넣어 줘요


func _ready() -> void:
	var dir := DirAccess.open(DIR)
	if dir == null:
		push_warning("이야기 이벤트 폴더가 없어요: " + DIR)
		return
	var files := dir.get_files()
	files.sort()
	for f in files:
		var file := f.trim_suffix(".remap")   # 웹·내보내기에선 .tres.remap
		if not file.ends_with(".tres"):
			continue
		var ev := load(DIR + "/" + file) as StoryEventData
		if ev and ev.id != &"" and not ev.lines.is_empty():
			defs.append(ev)
	defs.sort_custom(func(a, b): return a.priority > b.priority)


func start_new() -> void:
	seen = []
	last_day = {}
	changed.emit()


func get_def(id: StringName) -> StoryEventData:
	for ev: StoryEventData in defs:
		if id != &"" and ev.id == id:
			return ev
	return null


## 그 날 아침 깰 때 보여 줄 이벤트 (없으면 null)
func pick_wake(clock: GameClock, quests: QuestManager) -> StoryEventData:
	return _pick("wake", &"", clock, quests)


## 잠들 때 보여 줄 이벤트 (없으면 null). 시각은 안 보고 날짜·조건만
func pick_sleep(clock: GameClock, quests: QuestManager) -> StoryEventData:
	return _pick("sleep", &"", clock, quests)


## 수첩 달력에 미리 보여 줄 '이야기가 있는 날' — 날짜가 정해진(계절·날) 이벤트 중 아직 안 본 것.
## 반환: {"계절:날": true}. 해가 정해진 이벤트는 그 해에만 [제안 2026-12-08]
func event_days(clock: GameClock) -> Dictionary:
	var out := {}
	for ev: StoryEventData in defs:
		if ev.season < 0 or ev.day <= 0:
			continue
		if ev.year > 0 and ev.year != clock.year:
			continue
		if ev.once and seen.has(String(ev.id)):
			continue
		# 오늘 것은 시각이 이미 지났거나 오늘 벌써 봤으면(해마다 되풀이되는 이야기) 빼요 (2026-12-16 —
		# 예전엔 시간이 지나 더는 볼 수 없는 날에도 '★ 이야기' 가 남아 있었어요)
		if ev.season == clock.season() and ev.day == clock.day_of_season() and _over_today(ev, clock):
			continue
		out["%d:%d" % [ev.season, ev.day]] = true
	return out


## 오늘은 더 볼 수 없는가 — 시각이 지났거나 오늘 벌써 봄
func _over_today(ev: StoryEventData, clock: GameClock) -> bool:
	if not ev.once and int(last_day.get(String(ev.id), -1)) == abs_day(clock):
		return true
	if ev.trigger == "sleep":
		return false
	if ev.trigger == "wake":   # 깰 때 이미 지나감
		return clock.minutes > clock.rules.day_start_hour * 60
	return clock.minutes >= ev.hour_to * 60


## 오늘 남은 이야기 (수첩 달력 '오늘의 이야기') — 오늘 날짜에 맞고 아직 볼 수 있는 npc·place·sleep 이벤트.
## 반환: [{"ev": StoryEventData, "ready": bool}] — ready = 시각 말고 다른 조건(퀘스트·앞 이야기·화단)은 다 채움.
## 조건을 못 채운 것은 달력에 ★ 로 보이는(날짜가 정해진) 것만 넣어요 [제안 2026-12-16]
func today_events(clock: GameClock, quests: QuestManager) -> Array:
	var out: Array = []
	for ev: StoryEventData in defs:
		if ev.trigger == "wake" or (ev.once and seen.has(String(ev.id))) or _over_today(ev, clock):
			continue
		if not ev.matches_time(clock.year, clock.season(), clock.day_of_season(), float(ev.hour_from)):
			continue
		var ok := conditions_ok(ev, quests)
		if not ok and (ev.season < 0 or ev.day <= 0):
			continue
		out.append({"ev": ev, "ready": ok})
	return out


## 날짜·시각 말고 다른 조건 (퀘스트 · 앞 이야기 · 화단)
func conditions_ok(ev: StoryEventData, quests: QuestManager) -> bool:
	if ev.requires_quest != &"" and (quests == null or not quests.completed.has(String(ev.requires_quest))):
		return false
	if ev.requires_event != &"" and not seen.has(String(ev.requires_event)):
		return false
	return bed_condition_ok(ev)


## 지금 이 사람에게 말 걸면 보여 줄 이벤트 (없으면 null)
func pick_npc(npc_id: StringName, clock: GameClock, quests: QuestManager) -> StoryEventData:
	return _pick("npc", npc_id, clock, quests)


## 지금 이 장소에 들어가면 일어날 이벤트 (없으면 null)
func pick_place(place_id: StringName, clock: GameClock, quests: QuestManager) -> StoryEventData:
	return _pick("place", place_id, clock, quests)


## 지금 이야기가 기다리는 장소 id 들
func waiting_places(clock: GameClock, quests: QuestManager) -> Array:
	var out: Array = []
	for ev: StoryEventData in defs:
		if ev.trigger == "place" and not out.has(ev.place_id) and _ready_now(ev, clock, quests):
			out.append(ev.place_id)
	return out


## 지금 이야기가 기다리는 마을 사람 id 들 (머리 위 '!' 표시용)
func waiting_npcs(clock: GameClock, quests: QuestManager) -> Array:
	var out: Array = []
	for ev: StoryEventData in defs:
		if ev.trigger == "npc" and not out.has(ev.npc_id) and _ready_now(ev, clock, quests):
			out.append(ev.npc_id)
	return out


func _pick(trigger: String, who: StringName, clock: GameClock, quests: QuestManager) -> StoryEventData:
	for ev: StoryEventData in defs:
		if ev.trigger != trigger:
			continue
		if trigger == "npc" and ev.npc_id != who:
			continue
		if trigger == "place" and ev.place_id != who:
			continue
		if _ready_now(ev, clock, quests, trigger == "sleep"):
			return ev
	return null


func _ready_now(ev: StoryEventData, clock: GameClock, quests: QuestManager, any_hour := false) -> bool:
	var id := String(ev.id)
	if ev.once and seen.has(id):
		return false
	if not ev.once and int(last_day.get(id, -1)) == abs_day(clock):
		return false
	var hr := float(ev.hour_from) if any_hour else clock.minutes / 60.0
	if not ev.matches_time(clock.year, clock.season(), clock.day_of_season(), hr):
		return false
	return conditions_ok(ev, quests)


## 화단 조건 (플로레의 '화단의 꽃이 일정만큼 피면' 이벤트) — 조건이 없으면 true
func bed_condition_ok(ev: StoryEventData) -> bool:
	if not ev.has_bed_condition():
		return true
	if state == null:
		return false
	if ev.requires_bloomed_seed != &"" and not state.bloomed.has(ev.requires_bloomed_seed):
		return false
	var plots: Array = get_tree().get_nodes_in_group("flower_plot") if is_inside_tree() else []
	var bloomed_names: Array = state.year_log.get("plots", [])
	if ev.bed_bloom_count > 0:
		var n := 0
		for p in plots:
			var soil: StringName = p.get("habitat_soil")
			if soil == &"" or (ev.bed_soil != &"" and soil != ev.bed_soil):
				continue
			if bloomed_names.has(String(p.name)):
				n += 1
		if n < ev.bed_bloom_count:
			return false
	if ev.requires_bloom_percent > 0:
		var total := 0
		for p in plots:
			if p.get("habitat_soil") != &"":
				total += 1
		if state.year_bloom_percent(total) < ev.requires_bloom_percent:
			return false
	return true


func mark_seen(ev: StoryEventData, clock: GameClock) -> void:
	var id := String(ev.id)
	if not seen.has(id):
		seen.append(id)
	if not ev.once:
		last_day[id] = abs_day(clock)
	changed.emit()


## 1년차 봄 1일 = 0 부터 센 날
static func abs_day(clock: GameClock) -> int:
	return (clock.year - 1) * clock.days_per_year() + clock.day_index


## 글상자에 넘길 글 (자리표시를 지금 입력 장치의 버튼 이름으로)
static func lines_of(ev: StoryEventData) -> Array:
	var out: Array = []
	for l in ev.lines:
		out.append(InputHints.fill(l))
	return out


func to_dict() -> Dictionary:
	return {"seen": seen.duplicate(), "last_day": last_day.duplicate()}


func from_dict(d: Dictionary) -> void:
	seen = []
	for id in d.get("seen", []):
		seen.append(String(id))
	last_day = {}
	var ld: Dictionary = d.get("last_day", {})
	for k in ld:
		last_day[String(k)] = int(ld[k])
	changed.emit()
