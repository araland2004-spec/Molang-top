class_name NatureLibrary
extends RefCounted
## Nature_Assets.glb 를 한 번만 불러와서, 이름으로 에셋을 꺼내 쓰는 창고.
## - 에셋 루트(빈 노드) 이름 = 매니페스트의 이름 (예: Tree_Round_Green_01)
## - GLB 안의 원래 배치 위치는 버리고, 회전·스케일·자식 메시 배치만 유지해요.
## - 메시·머티리얼은 모든 인스턴스가 같이 써요 (새로 만들지 않음).

const GLB_PATH := "res://assets/nature/Nature_Assets.glb"

var _scene_root: Node3D
var _parts := {}   # 이름 -> Array[Dictionary{mesh, xform, material}]
var _aabb := {}    # 이름 -> AABB (에셋 기준, 스케일 전)
var _basis := {}   # 이름 -> Basis (에셋 루트까지의 회전·스케일)
var _nodes := {}   # 이름 -> Node3D
var _missing := {} # 경고를 한 번만 띄우려고


func load_library() -> bool:
	var packed := load(GLB_PATH) as PackedScene
	if packed == null:
		push_error("Nature_Assets.glb 를 불러오지 못했어요: " + GLB_PATH)
		return false
	_scene_root = packed.instantiate() as Node3D
	if _scene_root == null:
		return false
	_fix_materials(_scene_root)
	return true


## 블렌더에서 넘어온 금속 텍스처(R 채널이 전부 255)를 Godot 가 '완전 금속'으로 읽어서
## 색이 하얗게 날아가요. 저폴리 아틀라스라 금속·반사는 끄고 바탕색만 살려요.
## 발광(이미시브)은 크리스털·용암용이라 그대로 둬요.
func _fix_materials(root: Node) -> void:
	var seen := {}
	for mi in _collect_meshes(root):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if m == null or seen.has(m):
				continue
			seen[m] = true
			m.metallic = 0.0
			m.metallic_texture = null
			m.metallic_specular = 0.2
			m.roughness = 1.0
			m.roughness_texture = null


## 원본 씬은 트리에 안 붙어 있어서 직접 정리해야 해요.
func dispose() -> void:
	if is_instance_valid(_scene_root):
		_scene_root.free()
	_scene_root = null
	_nodes.clear()


func has_asset(asset_name: String) -> bool:
	return _ensure(asset_name)


func get_parts(asset_name: String) -> Array:
	if not _ensure(asset_name):
		return []
	return _parts[asset_name]


func get_aabb(asset_name: String) -> AABB:
	if not _ensure(asset_name):
		return AABB(Vector3.ZERO, Vector3.ONE)
	return _aabb[asset_name]


## 움직여야 하는 에셋(구름 등)용: 노드째로 복제해서 돌려줘요.
func instantiate_node(asset_name: String) -> Node3D:
	if not _ensure(asset_name):
		return null
	var src: Node3D = _nodes[asset_name]
	var copy := src.duplicate() as Node3D
	copy.transform = Transform3D(_basis[asset_name], Vector3.ZERO)
	return copy


func _ensure(asset_name: String) -> bool:
	if _parts.has(asset_name):
		return true
	if _scene_root == null:
		return false
	var node := _scene_root.find_child(asset_name, true, false) as Node3D
	if node == null:
		if not _missing.has(asset_name):
			_missing[asset_name] = true
			push_warning("에셋을 찾지 못했어요: " + asset_name)
		return false
	_register(asset_name, node)
	return true


func _register(asset_name: String, asset_root: Node3D) -> void:
	var chain_basis := _chain_transform(asset_root).basis
	var parts: Array = []
	var box := AABB()
	var first := true
	for mi in _collect_meshes(asset_root):
		if mi.mesh == null:
			continue
		var rel := Transform3D(chain_basis, Vector3.ZERO) * _relative(mi, asset_root)
		var mat: Material = mi.material_override
		if mat == null and mi.get_surface_override_material_count() > 0:
			mat = mi.get_surface_override_material(0)
		parts.append({"mesh": mi.mesh, "xform": rel, "material": mat})
		var part_box: AABB = rel * mi.mesh.get_aabb()
		if first:
			box = part_box
			first = false
		else:
			box = box.merge(part_box)
	_parts[asset_name] = parts
	_aabb[asset_name] = box
	_basis[asset_name] = chain_basis
	_nodes[asset_name] = asset_root


func _collect_meshes(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if root is MeshInstance3D:
		out.append(root)
	for child in root.get_children():
		out.append_array(_collect_meshes(child))
	return out


## 에셋 루트 → 메시까지의 상대 변환
func _relative(node: Node3D, root: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != root and n != null:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


## 씬 루트 → 에셋 루트까지 (에셋 루트 포함)
func _chain_transform(node: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != _scene_root:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t
