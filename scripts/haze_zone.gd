@tool
class_name HazeZone
extends Node3D
## 짙은 탁기 구역 [제안 2026-12-09 — 사용자 결정 "짙은 탁기가 길을 막음"].
## 레벨의 `HazeZones` 아래에 scenes/haze_zone.tscn 을 놓고 `radius`·`depth` 를 정해요. 에디터에선 보랏빛 고리가 보여요.
## 이 안의 땅·물은 처음에 아주 짙게 탁해서(1 보다 큼) 지나갈 수 없어요(PollutionRules.wall_above 넘으면 벽).
## 주인공 혼자 '맑게 하기' 로는 못 맑히고, 핀 꽃·푸른 땅·맑음의 향만 맑게 해요 → 그 너머를 탐험할 수 있게 돼요.

## 이 반지름(m) 안이 짙은 탁기
@export_range(1.0, 30.0, 0.5) var radius := 4.0:
	set(v):
		radius = v
		_update_ring()
## 한가운데 탁함 (보통 탁함은 1, 이보다 크면 짙은 탁기)
@export_range(1.0, 4.0, 0.1) var depth := 2.0
## 가장자리에서 점점 옅어지는 폭 (m)
@export_range(0.0, 6.0, 0.5) var soft_edge := 1.5


func _ready() -> void:
	add_to_group("haze_zone")
	var ring := get_node_or_null("EditorRing") as Node3D
	if ring:
		ring.visible = Engine.is_editor_hint()
	_update_ring()


func _update_ring() -> void:
	if not is_inside_tree():
		return
	var ring := get_node_or_null("EditorRing") as MeshInstance3D
	if ring and ring.mesh is TorusMesh:
		var t := ring.mesh as TorusMesh
		t.outer_radius = radius
		t.inner_radius = max(radius - 0.15, 0.05)


## 이 칸 가운데의 처음 탁함 (구역 밖이면 0)
func value_at(p: Vector3) -> float:
	var d := Vector2(p.x - global_position.x, p.z - global_position.z).length()
	if d >= radius + soft_edge:
		return 0.0
	if d <= radius or soft_edge <= 0.0:
		return depth
	return lerpf(depth, 1.0, (d - radius) / soft_edge)
