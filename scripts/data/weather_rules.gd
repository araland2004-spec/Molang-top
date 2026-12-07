class_name WeatherRules
extends Resource
## 날씨 규칙 (data/rules/weather_rules.tres). 2026-12-08 사용자 요청으로 넣은 [제안] — 수치는 임시값.
## 플로레에 날씨가 있었는지는 자료에서 확인 못 함 → 스타듀 밸리처럼 '비 오는 날엔 바깥 화단에 물을 안 줘도 됨'.
## 날씨는 아침에 하루 단위로 정해져요(그날 내내 같음). 해·날로 정해지는 시드라 같은 날은 늘 같은 날씨.

## 계절별 비 올 확률 [봄, 여름, 가을, 겨울]
@export var rain_chance: PackedFloat32Array = [0.25, 0.2, 0.25, 0.15]
## 비가 아닐 때 흐릴 확률 [봄, 여름, 가을, 겨울]
@export var cloudy_chance: PackedFloat32Array = [0.25, 0.15, 0.3, 0.35]
## 1년차 봄 1일은 늘 맑음 (튜토리얼)
@export var first_day_sunny := true
## 비 오는 날엔 심은 바깥 화단이 계속 젖어 있어요 (물 주기 생략)
@export var rain_waters_plots := true
## 비 오는 날 하늘 밝기 배율 (1 = 맑은 날과 같음)
@export_range(0.2, 1.0, 0.05) var rain_light := 0.6
## 흐린 날 하늘 밝기 배율
@export_range(0.2, 1.0, 0.05) var cloudy_light := 0.8
