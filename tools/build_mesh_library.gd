extends SceneTree
## Nature_Assets.glb → GridMap 용 MeshLibrary(에셋 팔레트)를 다시 만드는 도구.
##
## 실행 (프로젝트 폴더에서):
##   godot --headless -s res://tools/build_mesh_library.gd
##   → assets/meshlib/nature_meshlib.tres  (+ assets/meshlib/materials/*.tres)
##
## 팔레트 아이콘까지 만들려면 화면이 있는 상태로 한 번 더 (PC 라면 그냥 창이 잠깐 떴다 닫혀요):
##   godot -s res://tools/build_mesh_library.gd -- --previews
##   → assets/meshlib/previews/<이름>.png 를 그리고, 다음 실행 때 아이콘으로 붙여요.
##   (에디터를 한 번 열어 PNG 가 임포트된 뒤, 위의 headless 명령을 다시 실행)
##
## 규칙
## - 아이템 이름 = GLB 안의 에셋 이름 그대로 (예: Block_Grass_Green_Layered_01).
## - 아이템 번호는 한 번 정해지면 바뀌지 않아요. 이미 있는 라이브러리를 읽어서 같은 이름은
##   같은 번호를 쓰고, 새 에셋만 뒤에 붙여요. (GridMap 은 칸마다 번호를 저장하기 때문)
## - 스케일: 블록 한 변(약 0.462)이 정확히 1m 가 되게 모든 에셋을 같은 배율로 키워요.
## - 칸 안 위치: 모든 아이템은 바닥면이 칸의 바닥(-0.5)에 오고, 가로는 가운데.
##   → 땅 블록은 칸을 꽉 채우고, 장식은 위 칸에 놓으면 땅 위에 서요.
##   (GridMap: cell_size = (1,1,1), cell_center_y = true 기준)
## - 머티리얼은 GLB 원본 대신 금속·반사를 끈 사본(materials/)을 써요 → 에디터에서 직접 고칠 수 있음.
## - 충돌·내비게이션은 아직 넣지 않아요 (로드맵 Phase 1 의 "충돌 자동 생성" 단계에서).
## - 구름(Clouds)은 칸에 놓는 에셋이 아니라서 빼요.

const GLB_PATH := "res://assets/nature/Nature_Assets.glb"
const OUT_DIR := "res://assets/meshlib"
const OUT_PATH := "res://assets/meshlib/nature_meshlib.tres"
const MAT_DIR := "res://assets/meshlib/materials"
const PREVIEW_DIR := "res://assets/meshlib/previews"
const GROUPS := ["Blocks", "Rocks", "Plants", "Trees"]
const BLOCK_SIZE := 0.462          # GLB 안 블록 한 변 (Block_Sand_Solid_01 기준)
const CELL := 1.0
const PREVIEW_SIZE := 96

var _scale := CELL / BLOCK_SIZE
var _materials := {}   # 원본 Material -> 고친 사본


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var packed := load(GLB_PATH) as PackedScene
	if packed == null:
		push_error("GLB 를 불러오지 못했어요: " + GLB_PATH)
		quit(1)
		return
	var src := packed.instantiate() as Node3D
	var assets := _collect_assets(src)
	if "--previews" in args:
		_render_previews.call_deferred(src, assets)
		return
	var ok := _build_library(src, assets)
	src.free()
	quit(0 if ok else 1)


## { 이름: { "group": 그룹, "node": 에셋 루트 } } (이름순)
func _collect_assets(src: Node3D) -> Dictionary:
	var out := {}
	for g in GROUPS:
		var group := src.get_node_or_null(g)
		if group == null:
			push_warning("GLB 에 그룹이 없어요: " + g)
			continue
		for child in group.get_children():
			if child is Node3D:
				out[String(child.name)] = {"group": g, "node": child}
	var names := out.keys()
	names.sort()
	var sorted := {}
	for n in names:
		sorted[n] = out[n]
	return sorted


func _build_library(src: Node3D, assets: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MAT_DIR))
	var old: MeshLibrary = null
	if ResourceLoader.exists(OUT_PATH):
		old = load(OUT_PATH) as MeshLibrary
	var ids := {}
	var next_id := 0
	if old:
		for id in old.get_item_list():
			ids[old.get_item_name(id)] = id
			next_id = maxi(next_id, id + 1)

	var lib := MeshLibrary.new()
	var added := 0
	var with_preview := 0
	for asset_name in assets:
		var node: Node3D = assets[asset_name]["node"]
		var mesh := _merge_mesh(src, node, asset_name)
		if mesh == null:
			push_warning("메시가 없는 에셋은 건너뛰어요: " + asset_name)
			continue
		var id: int
		if ids.has(asset_name):
			id = ids[asset_name]
		else:
			id = next_id
			next_id += 1
			added += 1
		lib.create_item(id)
		lib.set_item_name(id, asset_name)
		lib.set_item_mesh(id, mesh)
		lib.set_item_mesh_cast_shadow(id, RenderingServer.SHADOW_CASTING_SETTING_ON)
		var box := mesh.get_aabb()
		var center := box.get_center()
		# 바닥면 → 칸 바닥(-0.5), 가로 가운데 → 칸 가운데
		var offset := Vector3(-center.x, -box.position.y, -center.z) * _scale + Vector3(0, -CELL * 0.5, 0)
		# 물 블록(에셋 이름은 Block_Ice_*)은 땅보다 1/3 낮게 → 땅과 같은 층(y=-1)에 칠하면 수면이 살짝 내려가요
		if String(asset_name).begins_with("Block_Ice_"):
			offset.y -= CELL / 3.0
		lib.set_item_mesh_transform(id, Transform3D(Basis.from_scale(Vector3.ONE * _scale), offset))
		var png: String = PREVIEW_DIR + "/" + String(asset_name) + ".png"
		if ResourceLoader.exists(png):
			lib.set_item_preview(id, load(png))
			with_preview += 1
	var err := ResourceSaver.save(lib, OUT_PATH)
	if err != OK:
		push_error("저장 실패: %s (%d)" % [OUT_PATH, err])
		return false
	print("MeshLibrary 저장: %s — 아이템 %d개 (새로 추가 %d, 아이콘 %d)" % [OUT_PATH, lib.get_item_list().size(), added, with_preview])
	return true


## 에셋 루트 아래 메시들을 에셋 기준 좌표(회전 포함, 스케일 전)로 한 메시에 합쳐요.
func _merge_mesh(src: Node3D, asset_root: Node3D, asset_name: String) -> ArrayMesh:
	var chain := _chain_transform(src, asset_root)
	var out := ArrayMesh.new()
	out.resource_name = asset_name
	for mi in asset_root.find_children("*", "MeshInstance3D", true, false):
		_append(out, mi, Transform3D(chain.basis, Vector3.ZERO) * _relative(mi, asset_root), asset_name)
	if asset_root is MeshInstance3D:
		_append(out, asset_root, Transform3D(chain.basis, Vector3.ZERO), asset_name)
	return out if out.get_surface_count() > 0 else null


func _append(out: ArrayMesh, mi: MeshInstance3D, xf: Transform3D, asset_name: String) -> void:
	var mesh := mi.mesh
	if mesh == null:
		return
	var nb := xf.basis.inverse().transposed()
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for v in verts.size():
			verts[v] = xf * verts[v]
		arrays[Mesh.ARRAY_VERTEX] = verts
		if arrays[Mesh.ARRAY_NORMAL] != null:
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for n in normals.size():
				normals[n] = (nb * normals[n]).normalized()
			arrays[Mesh.ARRAY_NORMAL] = normals
		if arrays[Mesh.ARRAY_TANGENT] != null:
			var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
			for t in range(0, tangents.size(), 4):
				var tv := (xf.basis * Vector3(tangents[t], tangents[t + 1], tangents[t + 2])).normalized()
				tangents[t] = tv.x
				tangents[t + 1] = tv.y
				tangents[t + 2] = tv.z
			arrays[Mesh.ARRAY_TANGENT] = tangents
		var mat: Material = mi.get_active_material(i)
		out.add_surface_from_arrays(mesh.surface_get_primitive_type(i), arrays)
		var fixed := _fixed_material(mat, asset_name)
		# 흙·모래 계열은 바랜 색 재질 (docs/블록_카탈로그.md)
		for fp in ["Block_Dirt_", "Block_Sand_", "Stairs_Dirt_", "Stairs_Sand_"]:
			if String(asset_name).begins_with(fp):
				fixed = load(MAT_DIR + "/M_Nature_Faded.tres")
		out.surface_set_material(out.get_surface_count() - 1, fixed)


## nature_library.gd 의 _fix_materials 와 같은 보정 (금속·반사 끔, 발광은 유지).
func _fixed_material(mat: Material, asset_name: String) -> Material:
	if mat == null:
		return null
	if _materials.has(mat):
		return _materials[mat]
	var copy := mat.duplicate() as Material
	if copy is StandardMaterial3D:
		var sm := copy as StandardMaterial3D
		sm.metallic = 0.0
		sm.metallic_texture = null
		sm.metallic_specular = 0.2
		sm.roughness = 1.0
		sm.roughness_texture = null
	var mat_name := mat.resource_name if mat.resource_name != "" else "M_" + asset_name
	copy.resource_name = mat_name
	var path := MAT_DIR + "/" + mat_name + ".tres"
	var err := ResourceSaver.save(copy, path)
	if err == OK:
		copy = load(path)   # 파일을 가리키는 리소스로 (라이브러리에 복사되지 않게)
	else:
		push_warning("머티리얼 저장 실패: " + path)
	_materials[mat] = copy
	return copy


func _relative(node: Node3D, root: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != root and n != null:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


func _chain_transform(src: Node3D, node: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != src:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


# ---------------- 팔레트 아이콘 (화면이 있을 때만) ----------------

func _render_previews(src: Node3D, assets: Dictionary) -> void:
	if DisplayServer.get_name() == "headless":
		push_error("--previews 는 화면이 필요해요 (--headless 없이 실행).")
		src.free()
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PREVIEW_DIR))
	var vp := SubViewport.new()
	vp.size = Vector2i(PREVIEW_SIZE, PREVIEW_SIZE)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.86, 0.86, 0.9)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 0.8
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	var holder := MeshInstance3D.new()
	vp.add_child(holder)
	var count := 0
	for asset_name in assets:
		var mesh := _merge_mesh(src, assets[asset_name]["node"], asset_name)
		if mesh == null:
			continue
		holder.mesh = mesh
		var box := mesh.get_aabb()
		var c := box.get_center()
		var radius := maxf(box.size.length() * 0.5, 0.001)
		cam.size = radius * 2.1
		var dir := Vector3(1, 0.9, 1).normalized()
		cam.look_at_from_position(c + dir * radius * 4.0, c, Vector3.UP)
		cam.near = radius * 0.5
		cam.far = radius * 8.0
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path(PREVIEW_DIR + "/" + asset_name + ".png"))
		count += 1
	print("아이콘 %d개 저장: %s (에디터에서 임포트된 뒤 headless 로 다시 실행하면 붙어요)" % [count, PREVIEW_DIR])
	src.free()
	quit(0)
