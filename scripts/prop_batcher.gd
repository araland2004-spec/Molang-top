class_name PropBatcher
extends RefCounted
## 자유 배치 자연물(NatureProp)을 실행할 때 한 덩이로 묶어 그려요 (그리기 횟수 줄이기 — 폰 웹·Steam Deck).
## - 레벨 씬(에디터)은 그대로예요. 게임을 켤 때 메시만 구역(CHUNK m)별로 합치고, 원래 노드의 메시는 숨겨요.
##   노드·충돌(Body)·위치는 그대로 남아서 '이 칸에 자연물이 있나' 같은 검사는 예전과 같아요.
## - 같은 종류끼리 묶는 MultiMesh 가 아니라 '재질이 같은 것끼리' 합쳐요: 지금 레벨은 165개가 34종이라
##   종류별로 묶으면 덩이가 많이 남는데, 재질은 거의 다 아틀라스 하나(M_Nature_Atlas)예요.
## - 묶은 뒤에는 자연물 노드를 옮기거나 숨겨도 그림이 안 바뀌어요 → 게임 중에 사라지는 것(잔해·채집물)은 Activities 쪽으로.

const CHUNK := 24.0


## root 아래의 NatureProp 를 묶어 parent 에 `PropBatches` 로 붙여요. 묶은 자연물 수를 돌려줘요.
## (parent 를 따로 받는 까닭: Activities 가 `Props` 의 자식마다 '막힌 칸' 으로 세서, 그 아래에 붙이면 빈 칸 하나가 막혀요)
static func batch(root: Node3D, parent: Node3D) -> int:
	var inv := parent.global_transform.affine_inverse()
	var groups := {}   # [칸, 재질, 그림자] -> SurfaceTool
	var count := 0
	for n in root.find_children("*", "Node3D", true, false):
		if not (n is NatureProp) or not (n as Node3D).is_visible_in_tree():
			continue
		var mi := (n as NatureProp).mesh_node()
		if mi == null or mi.mesh == null:
			continue
		var xf := inv * mi.global_transform
		var cell := Vector2i(floori(xf.origin.x / CHUNK), floori(xf.origin.z / CHUNK))
		for i in mi.mesh.get_surface_count():
			var key := [cell, mi.mesh.surface_get_material(i), mi.cast_shadow]
			if not groups.has(key):
				groups[key] = SurfaceTool.new()
			(groups[key] as SurfaceTool).append_from(mi.mesh, i, xf)
		mi.visible = false
		count += 1
	if count == 0:
		return 0
	var holder := Node3D.new()
	holder.name = "PropBatches"
	parent.add_child(holder)
	for key in groups:
		var out := MeshInstance3D.new()
		out.mesh = (groups[key] as SurfaceTool).commit()
		out.mesh.surface_set_material(0, key[1])
		out.cast_shadow = key[2]
		holder.add_child(out)
	return count
