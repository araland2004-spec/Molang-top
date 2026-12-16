class_name FarmStage
extends Resource
## 내 밭 넓히기 한 단계 (data/farm/*.tres 의 stages) — 2026-12-16 사용자 결정 '코인+재료로 단계별'.
## 값은 모두 [제안] 임시값 — 인스펙터에서 바로 고쳐요.

## 이 단계에서 열리는 구역 — 내 밭(레벨 `Farm`) 칸에서 센 자리와 크기 (앞 단계를 모두 덮게)
@export var rect := Rect2i(0, 0, 3, 3)
## 이 단계로 넓힐 때 내는 코인 (첫 단계는 0)
@export_range(0, 9999, 1) var coins := 0
## 이 단계로 넓힐 때 내는 재료: 아이템 id(data/items.json) → 개수
@export var materials: Dictionary = {}


func cell_count() -> int:
	return rect.size.x * rect.size.y
