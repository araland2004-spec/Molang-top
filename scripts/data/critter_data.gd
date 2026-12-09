class_name CritterData
extends Resource
## 마을 밖에서 마주치는 생물 장애물 한 종류 (data/critters/*.tres) [제안 2026-12-08]
## 마법 생물이 아니라 척박한 땅의 생태 현상 — 이름·생김새·수치는 [미정] 임시값.

@export var id: StringName = &""
@export var display_name := "이름 미정 (가칭)"
@export_multiline var description := ""
## 쳐서 흩어 버리는 데 드는 횟수
@export_range(1, 10) var hits := 2
## 다가오는 빠르기 (m/초)
@export_range(0.5, 6.0, 0.1) var speed := 1.8
## 돌아다니는 빠르기
@export_range(0.2, 4.0, 0.1) var wander_speed := 0.7
## 주인공을 알아차리는 거리 (m)
@export_range(1.0, 15.0, 0.5) var sight := 5.0
## 닿으면 줄어드는 기운 (0 = 부딪혀도 기운이 줄지 않고 밀려나지도 않음 — 2026-12-09 사용자 결정 '전투 대신 불편함')
@export_range(0, 5) var damage := 1
## 밤(오후 8시~)엔 빠르기 배율
@export_range(1.0, 3.0, 0.1) var night_speed_multiplier := 1.3
## 흩어지면 나오는 것 [[아이템 id, 최소, 최대, 확률], ...] — data/items.json
@export var drops: Array = [["spore_dust", 1, 2, 1.0], ["fiber", 1, 1, 0.4], ["seedpod", 1, 1, 0.2]]
@export_group("오염 (2026-12-09)")
## 둘레의 공기·물을 다시 오염시키는 반지름 (m, 0 = 안 함)
@export var pollute_radius := 0.0
## 한가운데에서 게임 속 1시간에 늘어나는 오염
@export var pollute_rate_per_hour := 0.0
@export_group("모습 (임시)")
@export var body_color := Color(0.78, 0.72, 0.6)
@export var spot_color := Color(0.6, 0.66, 0.5)
@export_range(0.2, 1.5, 0.05) var size := 0.45
