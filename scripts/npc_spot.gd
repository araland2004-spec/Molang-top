@tool
class_name NpcSpot
extends Node3D
## 마을 사람이 하루 일과(data/schedules/*.tres)에서 가 있는 자리.
## 레벨의 `NpcSpots` 아래에 scenes/npc_spot.tscn 을 놓고 `spot_id` 를 정해요.
## 걸을 수 있는 땅 위에 두세요 (사람은 걷는 칸으로만 걸어가요. 길이 없으면 그 자리로 바로 옮겨 가요).
## 에디터에서만 하늘색 기둥이 보여요 (게임에선 안 보임).

## 일과 데이터의 spot 과 맞추는 이름 (예: elder_porch · plaza_east)
@export var spot_id: StringName = &"":
	set(v):
		spot_id = v
		update_configuration_warnings()
## 사람이 읽는 자리 이름 (메모용)
@export var display_name := ""


func _ready() -> void:
	add_to_group("npc_spot")
	var m := get_node_or_null("EditorMark") as Node3D
	if m:
		m.visible = Engine.is_editor_hint()


func _get_configuration_warnings() -> PackedStringArray:
	if spot_id == &"":
		return PackedStringArray(["spot_id 를 정해 주세요 (일과 데이터의 spot 과 같은 이름)."])
	return PackedStringArray()
