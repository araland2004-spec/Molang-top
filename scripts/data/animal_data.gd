class_name AnimalData
extends Resource
## 마을 둘레를 돌아다니는 동물 한 종류 (data/animals/*.tres) [제안 2026-12-09]
## 마을 사람처럼 둘레의 오염된 공기·물을 저절로 맑게 해요. 싸우지 않고, 주인공이 다가가면 살짝 비켜요.
## 이름·생김새·수치는 [미정] 임시값 — 생명체(꽃에서 태어나는 공생체)와는 다른 보통 동물.

@export var id: StringName = &""
@export var display_name := "이름 미정 (가칭)"
@export_multiline var description := ""
## 섬에 사는 수
@export_range(0, 30) var count := 4
## 돌아다니는 빠르기 (m/초)
@export_range(0.2, 4.0, 0.1) var wander_speed := 0.8
## 처음 자리에서 이만큼(m) 안을 돌아다녀요
@export var wander_radius := 5.0
## 오염된 쪽으로 가려는 정도 (0 = 아무 데나, 1 = 늘 오염된 쪽)
@export_range(0.0, 1.0, 0.05) var seek_polluted := 0.6
## 둘레에서 저절로 맑아지는 반지름 (m)
@export var purify_radius := 2.0
## 한가운데에서 게임 속 1시간에 줄어드는 오염
@export var purify_rate_per_hour := 0.5
## 주인공이 이만큼(m) 가까이 오면 비켜요
@export var shy_distance := 1.6
@export_group("모습 (임시)")
@export var body_color := Color(0.86, 0.82, 0.74)
@export var accent_color := Color(0.62, 0.7, 0.62)
@export_range(0.2, 1.5, 0.05) var size := 0.5
