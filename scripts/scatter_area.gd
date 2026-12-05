@tool
class_name ScatterArea
extends Node3D
## 흩뿌리기 구역. 네모 구역 안의 땅에 ScatterData 규칙대로 자연물(풀·돌·나무…)을 무작위로 놓고,
## 결과를 **이 노드의 자식 노드로 씬에 구워** 둬요 → 구운 뒤엔 보통 자연물처럼 에디터에서 손으로 고쳐요.
##
## 쓰는 법 (에디터):
##   1. `scenes/scatter_area.tscn` 을 레벨 아무 곳(예: 레벨 루트나 `Props` 아래)에 끌어다 놓고, 구역 가운데로 옮겨요.
##   2. 인스펙터에서 `size`(가로·세로 m)와 `data`(data/scatter/*.tres)를 정해요. 에디터에서 구역이 선으로 보여요.
##   3. 인스펙터의 「흩뿌리기 굽기」 버튼 → 자식으로 자연물이 생겨요. 마음에 안 들면 `seed_offset` 을 바꾸고 다시 굽기.
##   4. 씬 저장. (되돌리기 Ctrl+Z 는 안 돼요 — 다시 굽거나 「구운 것 지우기」, 또는 저장하지 말고 씬 다시 불러오기)
## 다시 구울 때 지우는 것은 **구운 표시(scatter_baked)가 있는 자식만**이에요.
##   - 손으로 고친 구운 자연물을 지키려면 `Props` 같은 다른 노드로 끌어서 옮겨 두세요 (다시 구워도 남아요).
##   - 이 구역 아래에 손으로 직접 넣은 자연물은 다시 구워도 남고, 새로 놓을 때 피해서 놓아요.
## 명령줄: `godot --headless -s res://tools/bake_scatter.gd` (미리 보기) → `-- --apply` (레벨의 모든 구역을 굽고 저장)
## 게임 실행 중에는 아무것도 하지 않아요 (구운 자식이 그냥 자연물로 보이고 막혀요).

const BAKED_META := &"scatter_baked"
const NOT_WALKABLE := ["Block_Water", "Block_Lava", "Block_Ice_"]   # level.gd 와 같은 규칙

## 흩뿌리기 규칙 (data/scatter/*.tres)
@export var data: ScatterData
## 구역 크기 (가로 X · 세로 Z, m). 노드 위치가 가운데
@export var size := Vector2(10, 10):
	set(v):
		size = Vector2(maxf(v.x, 0.5), maxf(v.y, 0.5))
		_update_outline()
## data 의 시드에 더해요. 같은 규칙을 여러 구역에 쓸 때 서로 다르게, 또는 결과를 바꿔 보고 싶을 때
@export var seed_offset := 0
@export_tool_button("흩뿌리기 굽기", "Reload") var bake_button := _editor_bake
@export_tool_button("구운 것 지우기", "Remove") var clear_button := _editor_clear

var _outline: MeshInstance3D


func _ready() -> void:
	_update_outline()


# ---------------- 에디터 ----------------

func _editor_bake() -> void:
	var root := _scene_root()
	var n := bake(root)
	print("ScatterArea %s: 자연물 %d개를 구웠어요" % [name, n])
	_mark_unsaved()


func _editor_clear() -> void:
	var n := clear_baked()
	print("ScatterArea %s: 구운 자연물 %d개를 지웠어요" % [name, n])
	_mark_unsaved()


func _scene_root() -> Node:
	if Engine.is_editor_hint() and is_inside_tree() and get_tree().edited_scene_root:
		return get_tree().edited_scene_root
	return owner if owner else self


func _mark_unsaved() -> void:
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		Engine.get_singleton("EditorInterface").call("mark_scene_as_unsaved")


## 에디터에서만 보이는 구역 테두리 (씬 파일에 저장되지 않아요)
func _update_outline() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	if _outline == null or not is_instance_valid(_outline):
		_outline = MeshInstance3D.new()
		_outline.name = "_Outline"
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.4, 0.95, 0.6)
		mat.no_depth_test = true
		_outline.material_override = mat
		add_child(_outline)   # owner 없음 → 저장 안 됨
	var im := ImmediateMesh.new()
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var pts := [Vector3(-hx, 0.05, -hz), Vector3(hx, 0.05, -hz), Vector3(hx, 0.05, hz), Vector3(-hx, 0.05, hz)]
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in 4:
		im.surface_add_vertex(pts[i])
		im.surface_add_vertex(pts[(i + 1) % 4])
	im.surface_end()
	_outline.mesh = im


# ---------------- 굽기 (에디터·명령줄 공용, 씬 트리에 없어도 돼요) ----------------

## 구운 표시가 있는 자식을 지워요. 지운 개수
func clear_baked() -> int:
	var n := 0
	for c in get_children():
		if c.has_meta(BAKED_META):
			remove_child(c)
			c.free()
			n += 1
	return n


## root: 레벨 씬 루트 (Ground GridMap 이 들어 있는 노드). 새로 놓은 개수를 돌려줘요.
func bake(root: Node) -> int:
	clear_baked()
	if data == null or data.rules.is_empty():
		push_warning("ScatterArea %s: data(흩뿌리기 규칙)가 비어 있어요" % name)
		return 0
	var ground := root.get_node_or_null("Ground") as GridMap
	if ground == null or ground.mesh_library == null:
		push_warning("ScatterArea %s: 레벨에 Ground(GridMap)가 없어요" % name)
		return 0
	var decor := root.get_node_or_null("Decor") as GridMap
	var to_root := _xf_to_root(self, root)
	var ground_xf := _xf_to_root(ground, root)
	var ground_inv := ground_xf.affine_inverse()

	# 피해야 할 자리: 게임 물체(둘레 keep_clear_radius) · 이미 있는 자연물(최소 거리 + 막는 반지름)
	var clear_pts: Array[Vector2] = []
	for nm in data.keep_clear_nodes:
		var n := root.get_node_or_null(NodePath(nm))
		if n:
			_collect_points(n, root, clear_pts)
	var taken: Array = []   # [Vector2 위치, 반지름]
	for p in _all_props(root):
		if p.get_parent() == self and p.has_meta(BAKED_META):
			continue
		var w := _xf_to_root(p, root).origin
		taken.append([Vector2(w.x, w.z), _body_radius(p)])

	var weights: Array[float] = []
	var total_w := 0.0
	for r in data.rules:
		var w := r.weight if r and r.prop_scene and not r.items.is_empty() else 0.0
		weights.append(w)
		total_w += w
	if total_w <= 0.0:
		push_warning("ScatterArea %s: 쓸 수 있는 규칙이 없어요 (씬·아이템 이름 확인)" % name)
		return 0

	var rng := RandomNumberGenerator.new()
	rng.seed = hash([data.random_seed, seed_offset])
	var want := int(round(size.x * size.y * data.density))
	var placed := 0
	var tries := 0
	var heights := {}   # 칸 → 윗면 높이 (캐시, 못 놓는 칸은 NAN)
	while placed < want and tries < want * 30 + 50:
		tries += 1
		var local := Vector3(rng.randf_range(-size.x, size.x) * 0.5, 0.0, rng.randf_range(-size.y, size.y) * 0.5)
		var w := to_root * local
		var gl := ground_inv * w
		var cell := ground.local_to_map(gl)
		var k := Vector2i(cell.x, cell.z)
		if not heights.has(k):
			heights[k] = _cell_top(ground, decor, ground_xf, k)
		var top: float = heights[k]
		if is_nan(top):
			continue
		if data.avoid_edges and not _flat_around(ground, decor, ground_xf, k, top, heights):
			continue
		var p2 := Vector2(w.x, w.z)
		if _near_any(p2, clear_pts, data.keep_clear_radius):
			continue
		# 종류 고르기 (가중치)
		var pick := rng.randf() * total_w
		var ri := 0
		while ri < weights.size() - 1 and pick >= weights[ri]:
			pick -= weights[ri]
			ri += 1
		if weights[ri] <= 0.0:
			continue
		var rule: ScatterRule = data.rules[ri]
		var my_r := rule.block_radius
		var ok := true
		for t in taken:
			if p2.distance_to(t[0]) < maxf(data.min_spacing, my_r + float(t[1])):
				ok = false
				break
		if not ok:
			continue
		var sc := rng.randf_range(rule.scale_min, maxf(rule.scale_min, rule.scale_max))
		var yaw := rng.randf_range(0.0, TAU)
		var tilt := deg_to_rad(rule.tilt_max_deg)
		var basis := Basis.from_euler(Vector3(rng.randf_range(-tilt, tilt), yaw, rng.randf_range(-tilt, tilt))).scaled(Vector3.ONE * sc)
		var pos_root := Vector3(w.x, top, w.z)
		var inst := rule.prop_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		if inst == null:
			continue
		var item := rule.items[rng.randi() % rule.items.size()]
		inst.set("item", item)
		inst.set("sink", rng.randf_range(rule.sink_min, maxf(rule.sink_min, rule.sink_max)))
		inst.set("cast_shadow", rule.cast_shadow)
		inst.transform = to_root.affine_inverse() * Transform3D(basis, pos_root)
		inst.set_meta(BAKED_META, true)
		inst.name = _free_name(self, "%s_%d" % [item, placed])
		add_child(inst)
		inst.owner = root
		if my_r > 0.0 and inst.get_node_or_null("Body") == null:
			_add_body(inst, my_r / sc, root)   # 노드 크기만큼 원기둥도 커지니 나눠 줘요
		taken.append([p2, my_r])
		placed += 1
	if placed < want:
		print("ScatterArea %s: %d개 중 %d개만 놓을 자리가 있었어요" % [name, want, placed])
	return placed


## 칸의 맨 위 땅 블록 윗면 높이(레벨 루트 기준). 못 놓는 칸이면 NAN
func _cell_top(ground: GridMap, decor: GridMap, ground_xf: Transform3D, k: Vector2i) -> float:
	var ml := ground.mesh_library
	for y in range(8, -4, -1):
		var c := Vector3i(k.x, y, k.y)
		var id := ground.get_cell_item(c)
		if id < 0:
			continue
		var nm := ml.get_item_name(id)
		if nm.begins_with("Stairs_"):
			return NAN
		for bad in NOT_WALKABLE:
			if nm.begins_with(bad):
				return NAN
		if not data.ground_prefixes.is_empty():
			var ok := false
			for p in data.ground_prefixes:
				if nm.begins_with(p):
					ok = true
					break
			if not ok:
				return NAN
		# 그 위 칸에 Decor 블록(집·벽 등)이 있으면 안 돼요
		if decor and decor.get_cell_item(Vector3i(k.x, y + 1, k.y)) >= 0:
			return NAN
		var center := ground.map_to_local(c)
		var top_local := center.y + (ground.cell_size.y * 0.5 if ground.cell_center_y else ground.cell_size.y)
		return (ground_xf * Vector3(center.x, top_local, center.z)).y
	return NAN


func _flat_around(ground: GridMap, decor: GridMap, ground_xf: Transform3D, k: Vector2i, top: float, cache: Dictionary) -> bool:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nk: Vector2i = k + d
		if not cache.has(nk):
			cache[nk] = _cell_top(ground, decor, ground_xf, nk)
		var h: float = cache[nk]
		if is_nan(h) or absf(h - top) > 0.01:
			return false
	return true


static func _near_any(p: Vector2, pts: Array[Vector2], r: float) -> bool:
	if r <= 0.0:
		return false
	for q in pts:
		if p.distance_to(q) < r:
			return true
	return false


## n 과 그 자손 Node3D 의 위치(가로)를 모아요 (화단·종자 같은 게임 물체)
static func _collect_points(n: Node, root: Node, out: Array[Vector2]) -> void:
	if n is Node3D:
		var w := _xf_to_root(n, root).origin
		out.append(Vector2(w.x, w.z))
	for c in n.get_children():
		_collect_points(c, root, out)


## 레벨 안의 모든 NatureProp (Props 아래·다른 구역 아래 포함)
static func _all_props(root: Node) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is NatureProp:
			out.append(n)
			continue
		for c in n.get_children():
			stack.append(c)
	return out


static func _body_radius(p: Node3D) -> float:
	var shape := p.get_node_or_null("Body/Shape") as CollisionShape3D
	if shape and shape.shape is CylinderShape3D:
		return (shape.shape as CylinderShape3D).radius * p.transform.basis.x.length()
	return 0.0


static func _add_body(inst: Node3D, radius: float, root: Node) -> void:
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = 1
	body.collision_mask = 0
	inst.add_child(body)
	body.owner = root
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = 3.0
	shape.shape = cyl
	shape.position = Vector3(0, 1.5, 0)
	body.add_child(shape)
	shape.owner = root


## 씬 트리에 없어도 쓸 수 있는 "레벨 루트 기준 변환"
static func _xf_to_root(n: Node, root: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur := n
	while cur and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


static func _free_name(parent: Node, base: String) -> String:
	var n := base
	var k := 2
	while parent.has_node(NodePath(n)):
		n = "%s_%d" % [base, k]
		k += 1
	return n
