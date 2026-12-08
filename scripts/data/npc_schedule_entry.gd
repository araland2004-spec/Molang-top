class_name NpcScheduleEntry
extends Resource
## 마을 사람 하루 일과의 한 줄: "이 시각부터 이 자리에 가 있어요".
## NpcSchedule(data/schedules/*.tres)의 entries 안에 시각 순서대로 넣어요.

## 이 시각부터 (0~25시. 자정 넘어 새벽은 24·25)
@export_range(0, 25) var hour := 8
@export_range(0, 59, 5) var minute := 0
## 갈 자리: 레벨 `NpcSpots` 아래 NpcSpot 의 spot_id, 또는 "start" (레벨에 놓인 그 사람의 처음 자리)
@export var spot: StringName = &"start"


func minutes() -> int:
	return hour * 60 + minute
