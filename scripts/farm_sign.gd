class_name FarmSign
extends Node3D
## 내 밭 팻말 — 상호작용하면 main.gd 가 '밭 넓히기' 창을 열어요 (scenes/farm_zone.tscn 의 자식)


func _ready() -> void:
	add_to_group("interactable")


func zone() -> FarmZone:
	return get_parent() as FarmZone


func interact_label(_state = null) -> String:
	var z := zone()
	return "내 밭 팻말 — %s" % ("밭 넓히기" if z.next_stage() else "끝까지 넓혔어요")


func can_interact(_state = null) -> bool:
	return true
