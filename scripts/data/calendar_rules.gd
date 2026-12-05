class_name CalendarRules
extends Resource
## 달력·시간 규칙 (꽃밭의 플로레처럼 날짜와 하루 시간이 흘러요). data/rules/calendar_rules.tres
## 수치는 [미정] 임시값 — 세계관 기획서 v0.2 제안(한 계절 14일, 하루 실제 약 8분)을 따랐어요.

## 게임 속 1시간이 실제 몇 초인지 (24초 × 깨어 있는 20시간 = 하루 8분)
@export var seconds_per_game_hour := 24.0
## 하루가 시작하는 시각 (6 = 오전 6시)
@export var day_start_hour := 6
## 이 시각이 되면 그 자리에서 잠들어요 (26 = 새벽 2시, 플로레처럼)
@export var day_end_hour := 26
## 한 계절 날 수
@export var days_per_season := 14
@export var season_names: PackedStringArray = ["봄", "여름", "가을", "겨울"]

@export_group("행동마다 흐르는 시간 (분)")
@export var minutes_plant := 10
@export var minutes_water := 5
@export var minutes_weed := 10
@export var minutes_pest := 15
@export var minutes_harvest := 10
@export var minutes_soil_change := 20
@export var minutes_gather := 15
@export var minutes_pickup := 5
