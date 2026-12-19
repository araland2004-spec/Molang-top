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
## 이 시각 전에 잠자리를 누르면 '정말 잘까요?' 하고 한 번 물어봐요 (0 = 안 물어봄) [제안 2026-12-20]
@export_range(0, 26) var sleep_confirm_before_hour := 18
## 한 계절 날 수
@export var days_per_season := 14
@export var season_names: PackedStringArray = ["봄", "여름", "가을", "겨울"]

## 연말 결산 목표: 올해 내 밭(열린 칸) 중 꽃을 피운 칸의 비율(%)이 이 이상이면 '꽃으로 가득한 해'.
## 꽃밭의 플로레의 마지막 날 판정(마을 화단 80% 이상)을 기준으로 삼았어요 (2026-12-06 사용자 결정). 못 채워도 다음 해에 다시 해요.
@export_range(0, 100, 1) var year_goal_bloom_percent := 80

@export_group("행동마다 흐르는 시간 (분)")
@export var minutes_plant := 10
@export var minutes_water := 5
@export var minutes_weed := 10
@export var minutes_pest := 15
@export var minutes_harvest := 10
@export var minutes_soil_change := 20
@export var minutes_gather := 15
@export var minutes_pickup := 5
