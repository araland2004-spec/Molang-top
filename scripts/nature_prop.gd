@tool
class_name NatureProp
extends Node3D
## 자유 배치하는 장식용 자연물 (풀·나무·돌·꽃…). 레벨의 `Props` 노드 아래에 놓아요.
## - 모습은 에셋 팔레트(MeshLibrary)의 아이템 이름(`item`)으로 정해요. 인스펙터에서 바꾸면 에디터에서도 바로 바뀌어요.
## - 위치·회전·크기는 노드 변환 그대로 자유 (칸에 안 맞춰도 돼요). 크기는 가로세로 같게(균일 배율) 키우는 걸 권장.
## - 나무·큰 바위처럼 막는 것은 장면 안에 `Body`(StaticBody3D, 충돌 층 1) + 원기둥 충돌이 들어 있어요
##   (scenes/props/prop_tree.tscn · prop_boulder.tscn). 원기둥 크기는 에디터에서 직접 고쳐도 돼요.
## - 메시는 실행·편집할 때마다 팔레트에서 다시 꺼내 붙여요 (씬 파일에 메시를 복사해 넣지 않아요).

const PALETTE := preload("res://assets/meshlib/nature_meshlib.tres")

## 에셋 팔레트 아이템 이름 (예: Rock_Gray_03, Tree_Round_Lime_01, Grass_Tuft_Green_02)
@export var item: String = "Rock_Gray_03":
	set(v):
		item = v
		if is_inside_tree():
			_rebuild()
## 땅에 묻는 깊이 (m). 0 이면 메시 맨 아래가 노드 위치에 딱 닿아요. 바위는 0.1~0.3 쯤 묻으면 자연스러워요.
@export var sink := 0.0:
	set(v):
		sink = v
		if is_inside_tree():
			_rebuild()
## 그림자를 드리울지 (작은 풀은 끄면 가벼워요)
@export var cast_shadow := true:
	set(v):
		cast_shadow = v
		if is_inside_tree():
			_rebuild()

var _mesh_node: MeshInstance3D


func _ready() -> void:
	add_to_group("nature_prop")
	_rebuild()


func _rebuild() -> void:
	if _mesh_node == null or not is_instance_valid(_mesh_node):
		_mesh_node = MeshInstance3D.new()
		_mesh_node.name = "_Mesh"
		add_child(_mesh_node)   # owner 를 정하지 않아서 씬 파일에 저장되지 않아요
	var id := PALETTE.find_item_by_name(item)
	if id < 0:
		_mesh_node.mesh = null
		if item != "":
			push_warning("NatureProp: 팔레트에 없는 아이템 '%s' (%s)" % [item, get_path()])
		return
	_mesh_node.mesh = PALETTE.get_item_mesh(id)
	# 팔레트의 배율(1칸 = 1m)만 가져와요. 팔레트 변환의 -0.5 는 GridMap 칸 중심 보정이라 빼요
	# → 메시 바닥이 노드 위치 = 땅 표면.
	var basis := PALETTE.get_item_mesh_transform(id).basis
	# 일부 메시(큰 바위 등)는 바닥이 0 보다 떠 있어서, 메시 맨 아래를 땅에 맞춰요
	var bottom := _mesh_node.mesh.get_aabb().position.y * basis.y.length()
	_mesh_node.transform = Transform3D(basis, Vector3(0, -bottom - sink, 0))
	_mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 보이는 메시 노드 (PropBatcher 가 묶어 그릴 때 써요)
func mesh_node() -> MeshInstance3D:
	return _mesh_node


## 막는 자연물인지 (장면 안에 Body 가 있으면)
func is_blocking() -> bool:
	return get_node_or_null("Body") is StaticBody3D
