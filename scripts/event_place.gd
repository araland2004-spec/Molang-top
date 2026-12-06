@tool
class_name EventPlace
extends Node3D
## 이야기 장소 — 꽃밭의 플로레처럼 "그 날, 그 시각에 그 장소에 가면" 일어나는 이야기의 자리.
## 레벨의 `EventPlaces` 아래에 scenes/event_place.tscn 을 놓고 `place_id` 와 `radius` 를 정해요.
## 이벤트 데이터(data/events/*.tres)의 trigger = place, place_id 가 이 값과 같으면 그곳에서 일어나요.
## 에디터에서는 반지름만큼 노란 고리가 보여요 (게임에선 안 보임).

## 이벤트 데이터의 place_id 와 맞추는 이름 (예: plaza · north_ruins)
@export var place_id: StringName = &"":
	set(v):
		place_id = v
		update_configuration_warnings()
## 사람이 읽는 장소 이름 (수첩 등에 쓸 수 있게, 지금은 메모용)
@export var display_name := ""
## 이 거리 안(가로 m)에 들어오면 그 장소에 온 것
@export_range(0.5, 20.0, 0.5) var radius := 3.0:
	set(v):
		radius = v
		_update_ring()
## 높이 차이가 이보다 크면 (언덕 위·아래) 그 장소가 아님
@export_range(0.5, 10.0, 0.5) var height_range := 1.5


func _ready() -> void:
	add_to_group("event_place")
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
		t.inner_radius = max(radius - 0.12, 0.05)


## 이 위치가 장소 안인가
func contains(pos: Vector3) -> bool:
	var g := global_position
	if absf(pos.y - g.y) > height_range:
		return false
	return Vector2(pos.x - g.x, pos.z - g.z).length() <= radius


func _get_configuration_warnings() -> PackedStringArray:
	if place_id == &"":
		return PackedStringArray(["place_id 를 정해 주세요 (이벤트 데이터의 place_id 와 같은 이름)."])
	return PackedStringArray()
