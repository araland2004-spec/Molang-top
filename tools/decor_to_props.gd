extends SceneTree
## `Decor` GridMap 에 칠한 장식(풀·꽃·돌·나무·버섯·선인장…)을 같은 자리의 **자유 배치 자연물 씬**
## (`scenes/props/*.tscn`, 레벨의 `Props` 아래)으로 한 번 옮기는 도구. 블록·계단·광석류는 GridMap 에 남겨요.
##
## 실행 (Godot 에디터를 닫고, 저장소 폴더에서):
##   미리 보기(아무것도 안 바꿈):  godot --headless -s res://tools/decor_to_props.gd
##   실제로 옮기기:               godot --headless -s res://tools/decor_to_props.gd -- --apply
##   다른 레벨:                   ... -- --scene res://levels/다른_레벨.tscn --apply
## 에디터 안에서 하려면: 레벨 씬을 연 채로 `tools/decor_to_props_editor.gd` 를 스크립트 편집기에서 열고
##   파일 → 실행(Ctrl+Shift+X). 결과가 마음에 들면 씬 저장, 아니면 저장하지 말고 씬 다시 불러오기.
##
## 옮기는 규칙
## - 위치: 칸 바닥 가운데 (GridMap 에서 서 있던 자리 그대로), 회전: 칸 회전 그대로, sink = 0 (GridMap 과 같은 높이).
## - 나무(Tree_*) → prop_tree (원기둥 0.3m 충돌 포함, 예전 Decor 충돌과 같음)
## - 큰 바위·돌기둥·키 큰 선인장 → prop_rock + `Body` 원기둥(예전 Decor 충돌 반지름 그대로)
## - 돌 → prop_rock / 풀 → prop_grass / 꽃 → prop_flower / 그 밖의 식물(Plant·Leaf·Mushroom·Cactus) → prop_grass(그림자 켬)
## - 남기는 것: Block_* · Stairs_* (지형 블록), Ingot_* · OrePile_* · Crystal_* (나중에 캐기·게임 물체로 쓸 수 있어 손대지 않음)
## 씬은 Godot 저장 방식 그대로 다시 써요 (노드 unique_id 유지, ext_resource 번호만 바뀔 수 있음).

const KEEP_PREFIXES := ["Block_", "Stairs_", "Ingot_", "OrePile_", "Crystal_"]
const PROP_TREE := "res://scenes/props/prop_tree.tscn"
const PROP_ROCK := "res://scenes/props/prop_rock.tscn"
const PROP_GRASS := "res://scenes/props/prop_grass.tscn"
const PROP_FLOWER := "res://scenes/props/prop_flower.tscn"
## level.gd 의 Decor 충돌과 같은 값 (나무는 prop_tree 안에 이미 0.3m)
const BLOCK_RADIUS := {"Rock_Boulder": 0.5, "Rock_Pillar": 0.42, "Cactus_Saguaro": 0.42, "Cactus_Ribbed_Tall": 0.42}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var scene_path := "res://levels/start_settlement.tscn"
	var apply := args.has("--apply")
	var i := args.find("--scene")
	if i >= 0 and i + 1 < args.size():
		scene_path = args[i + 1]
	var ps := load(scene_path) as PackedScene
	if ps == null:
		printerr("decor_to_props: 씬을 못 열었어요: ", scene_path)
		quit(1)
		return
	var root := ps.instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
	var moved := convert_decor(root, apply)
	print("decor_to_props: %s — 옮길 장식 %d개%s" % [scene_path, moved.size(), "" if apply else " (미리 보기, --apply 로 실제 적용)"])
	for m in moved:
		print("  %s  칸 %s → %s%s" % [m.item, m.cell, m.scene.get_file(), "  (막힘 %.2fm)" % m.radius if m.radius > 0.0 else ""])
	if apply and moved.size() > 0:
		var out := PackedScene.new()
		var err := out.pack(root)
		if err == OK:
			err = ResourceSaver.save(out, scene_path)
		if err != OK:
			printerr("decor_to_props: 저장 실패 ", err)
			root.free()
			quit(1)
			return
		print("decor_to_props: 저장함 → ", scene_path)
	root.free()
	quit()


## 옮길 장식인지와 어떤 씬으로 갈지. 남길 것이면 ""
static func scene_for(item: String) -> String:
	for p in KEEP_PREFIXES:
		if item.begins_with(p):
			return ""
	if item.begins_with("Tree_"):
		return PROP_TREE
	if item.begins_with("Rock_"):
		return PROP_ROCK
	if item.begins_with("Grass_"):
		return PROP_GRASS
	if item.begins_with("Flower_"):
		return PROP_FLOWER
	if item.begins_with("Cactus_Saguaro") or item.begins_with("Cactus_Ribbed_Tall"):
		return PROP_ROCK   # 키 큰 선인장은 막혀야 해서 Body 를 따로 붙여요
	if item.begins_with("Plant_") or item.begins_with("Leaf_") or item.begins_with("Mushroom_") or item.begins_with("Cactus_"):
		return PROP_GRASS
	return ""


static func block_radius(item: String) -> float:
	for p in BLOCK_RADIUS:
		if item.begins_with(p):
			return BLOCK_RADIUS[p]
	return 0.0


## root(레벨 씬 루트)의 Decor 장식을 Props 로 옮겨요. apply=false 면 목록만 돌려줘요.
## 돌려주는 값: [{item, cell, scene, radius, node}]
static func convert_decor(root: Node, apply: bool) -> Array:
	var result: Array = []
	var decor := root.get_node_or_null("Decor") as GridMap
	if decor == null or decor.mesh_library == null:
		return result
	var ml := decor.mesh_library
	var props := root.get_node_or_null("Props") as Node3D
	if props == null and apply:
		props = Node3D.new()
		props.name = "Props"
		root.add_child(props)
		props.owner = root
	var cells := decor.get_used_cells()
	cells.sort()   # 실행할 때마다 같은 순서
	for c in cells:
		var item := ml.get_item_name(decor.get_cell_item(c))
		var scene := scene_for(item)
		if scene == "":
			continue
		var info := {"item": item, "cell": c, "scene": scene, "radius": block_radius(item), "node": null}
		result.append(info)
		if not apply:
			continue
		var inst := (load(scene) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		inst.name = _free_name(props, "%s_d%d_%d_%d" % [item, c.x, c.y, c.z])
		inst.set("item", item)
		inst.set("sink", 0.0)
		inst.set("cast_shadow", not (item.begins_with("Grass_") or item.begins_with("Flower_")))
		var center := decor.map_to_local(c)
		var bottom := Vector3(center.x, center.y - decor.cell_size.y * 0.5 if decor.cell_center_y else center.y, center.z)
		var basis := decor.get_basis_with_orthogonal_index(decor.get_cell_item_orientation(c))
		# 팔레트 메시의 가로 어긋남(일부 메시가 칸 가운데서 살짝 비켜 있음)은 NatureProp 이 무시하니 위치에 더해 줘요
		var mo := ml.get_item_mesh_transform(decor.get_cell_item(c)).origin
		bottom += basis * Vector3(mo.x, 0.0, mo.z)
		# Decor·Props 가 레벨 안에서 다른 곳에 놓여 있어도 같은 자리에 오게
		var world := decor.transform * Transform3D(basis, bottom)
		inst.transform = props.transform.affine_inverse() * world
		props.add_child(inst)
		inst.owner = root
		if info.radius > 0.0 and inst.get_node_or_null("Body") == null:
			var body := StaticBody3D.new()
			body.name = "Body"
			body.collision_layer = 1
			body.collision_mask = 0
			inst.add_child(body)
			body.owner = root
			var shape := CollisionShape3D.new()
			shape.name = "Shape"
			var cyl := CylinderShape3D.new()
			cyl.radius = info.radius
			cyl.height = 3.0
			shape.shape = cyl
			shape.position = Vector3(0, 1.5, 0)
			body.add_child(shape)
			shape.owner = root
		decor.set_cell_item(c, GridMap.INVALID_CELL_ITEM)
		info.node = inst
	return result


static func _free_name(parent: Node, base: String) -> String:
	var n := base
	var k := 2
	while parent.has_node(NodePath(n)):
		n = "%s_%d" % [base, k]
		k += 1
	return n
