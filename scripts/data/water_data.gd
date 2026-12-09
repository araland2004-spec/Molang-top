class_name WaterData
extends Resource
## 물 성분 한 가지 (data/waters/*.tres) [제안 2026-12-09 — 사용자 요청]
## 섬 곳곳의 물가마다 성분이 달라요(레벨 WaterSources 의 `composition`). 물뿌리개에 뜬 물의 성분이 화단에 들어가고,
## 같은 종자라도 흙 속성 × 물 성분에 따라 다른 꽃이 피어요(꽃밭의 플로레처럼). 이름·색은 [미정] 임시값.

@export var id: StringName = &""
@export var display_name := "이름 미정 물 (가칭)"
## 꽃 이름에 붙는 짧은 말 (예: 재 → '꽃 A · 빛 흙 · 재')
@export var word := ""
@export_multiline var description := ""
@export var tint := Color(0.7, 0.85, 0.95)
