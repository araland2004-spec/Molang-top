class_name NpcSchedule
extends Resource
## 마을 사람 하루 일과 [제안] — 스타듀 밸리처럼 시간마다 다른 자리에 가 있어요.
## 파일 이름을 그 사람의 npc_id 로: data/schedules/<npc_id>.tres (없으면 그 사람은 처음 자리에 그대로 있어요).
## 자리는 레벨의 `NpcSpots` 아래 scenes/npc_spot.tscn (spot_id) — 에디터에서 옮기면 돼요.
## 시각은 [미정] 임시값. 인스펙터에서 고쳐요.

## 시각 순서대로. 첫 줄 시각 전(이른 새벽)은 마지막 줄 자리에 있어요
@export var entries: Array[NpcScheduleEntry] = []
## 이 퀘스트를 마치기 전에는 일과 없이 처음 자리에 있어요 (예: 첫 퀘스트가 "광장의 어르신 만나기"면 q_tools). 비우면 처음부터 일과대로
@export var requires_quest := ""
## 레벨에 놓인 처음 자리("start")를 부르는 이름 (수첩 '사람' 탭 '지금 있는 곳')
@export var start_name := "늘 있는 자리"
## 걷는 빠르기 (m/초)
@export_range(0.5, 5.0, 0.1) var walk_speed := 1.6


## 그 시각(오늘 0시부터 분)에 있어야 할 자리
func spot_at(day_minutes: int) -> StringName:
	if entries.is_empty():
		return &"start"
	var best: NpcScheduleEntry = null
	for e in entries:
		if e and e.minutes() <= day_minutes and (best == null or e.minutes() >= best.minutes()):
			best = e
	if best == null:   # 첫 줄보다 이른 시각 → 가장 늦은 줄 (어젯밤 자리)
		for e in entries:
			if e and (best == null or e.minutes() > best.minutes()):
				best = e
	return best.spot if best else &"start"


## 이 시각 사이(오늘 0시부터 분)에 차례로 가 있는 자리 — [[그 자리에 있기 시작하는 분, spot], …]
## 첫 줄은 from_min 에 있는 자리. 같은 자리가 이어지면 한 줄로 묶어요 (수첩 달력 '오늘의 이야기')
func spots_between(from_min: int, to_min: int) -> Array:
	var out: Array = [[from_min, spot_at(from_min)]]
	var starts: Array = []
	for e in entries:
		if e and e.minutes() > from_min and e.minutes() < to_min:
			starts.append(e.minutes())
	starts.sort()
	for m: int in starts:
		var s := spot_at(m)
		if s != out[out.size() - 1][1]:
			out.append([m, s])
	return out
