@tool
class_name FarmZone
extends Node3D
## 내 밭 — 꽃을 심을 수 있는 정해진 구역 (2026-12-16 사용자 결정: 여기저기 심지 않고 집 옆 밭을 넓혀 가요).
## 레벨에 scenes/farm_zone.tscn 하나를 놓으면 그 칸이 구역의 기준(왼쪽 위)이에요. 크기·넓히는 값은 `data`.
##   - 괭이는 열린 구역 안에서만 쓸 수 있어요 (땅 종류는 상관없음 — 좋은 흙은 퍼 와서 바꿔 깔아요)
##   - 자식 `Sign`(팻말)에서 코인·재료를 내고 넓혀요. 팻말은 에디터에서 옮겨도 돼요
##   - 에디터에는 단계마다 주황 테두리가 보여요. 게임에선 열린 구역 둘레에 낮은 울타리
## 지금 단계는 GameState.farm_stage (예전 저장엔 없음 → 0)

const FENCE_COLOR := Color(0.62, 0.48, 0.35)

@export var data: FarmData:
	set(v):
		data = v
		if Engine.is_editor_hint() and is_inside_tree():
			_draw_editor()

var _state: GameState
var _fence: MeshInstance3D


func _ready() -> void:
	if Engine.is_editor_hint():
		_draw_editor()
		return
	add_to_group("farm_zone")


func setup(state: GameState) -> void:
	_state = state
	refresh()


func stage() -> int:
	return clampi(_state.farm_stage if _state else 0, 0, maxi(0, data.stages.size() - 1))


func next_stage() -> FarmStage:
	return data.stages[stage() + 1] if stage() + 1 < data.stages.size() else null


func _rect(i: int) -> Rect2i:
	var r := data.stages[i].rect
	var p := global_position
	return Rect2i(r.position + Vector2i(floori(p.x), floori(p.z)), r.size)


## 지금 열린 구역 (레벨 칸 좌표)
func open_rect() -> Rect2i:
	return _rect(stage())


## 끝까지 넓혔을 때의 구역 — 잔해·채집물이 이 안엔 안 생겨요
func full_rect() -> Rect2i:
	var out := _rect(0)
	for i in data.stages.size():
		out = out.merge(_rect(i))
	return out


func is_open(k: Vector2i) -> bool:
	return open_rect().has_point(k)


func open_count() -> int:
	return data.stages[stage()].cell_count()


## 넓힐 수 있는지와 못 하는 까닭 ("" = 됨)
func block_reason() -> String:
	var st := next_stage()
	if st == null:
		return "밭을 끝까지 넓혔어요"
	if _state.coins < st.coins:
		return "코인이 모자라요 (%d / %d)" % [_state.coins, st.coins]
	var ids := st.materials.keys()
	ids.sort()
	for id in ids:
		var have := _state.item_count(String(id))
		if have < int(st.materials[id]):
			return "%s 모자라요 (%d / %d)" % [Josa.i(_state.item_name(String(id))), have, int(st.materials[id])]
	return ""


## 코인·재료를 내고 다음 구역을 열어요
func expand() -> bool:
	if block_reason() != "":
		return false
	var st := next_stage()
	for id in st.materials:
		_state.take_item(String(id), int(st.materials[id]))
	_state.spend(st.coins)
	_state.farm_stage = stage() + 1
	refresh()
	_state.changed.emit()
	return true


## 울타리를 지금 구역에 맞춰요
func refresh() -> void:
	if _fence == null:
		_fence = MeshInstance3D.new()
		_fence.name = "Fence"
		var mat := StandardMaterial3D.new()
		mat.albedo_color = FENCE_COLOR
		mat.roughness = 0.95
		_fence.material_override = mat
		add_child(_fence)
	_fence.mesh = _fence_mesh(data.stages[stage()].rect)


## 낮은 말뚝 + 가로대. 넘어 다닐 수 있게 충돌은 없어요
func _fence_mesh(r: Rect2i) -> ArrayMesh:
	var off := Vector3(floori(global_position.x) - global_position.x, 0, floori(global_position.z) - global_position.z)
	var a := Vector3(r.position.x, 0, r.position.y) + off
	var b := Vector3(r.end.x, 0, r.end.y) + off
	var st := SurfaceTool.new()
	var w := float(r.size.x)
	var d := float(r.size.y)
	var cx := (a.x + b.x) * 0.5
	var cz := (a.z + b.z) * 0.5
	for z in [a.z, b.z]:
		_box(st, Vector3(w, 0.05, 0.04), Vector3(cx, 0.2, z))
		for i in r.size.x + 1:
			_box(st, Vector3(0.08, 0.3, 0.08), Vector3(a.x + i, 0.15, z))
	for x in [a.x, b.x]:
		_box(st, Vector3(0.04, 0.05, d), Vector3(x, 0.2, cz))
		for i in range(1, r.size.y):
			_box(st, Vector3(0.08, 0.3, 0.08), Vector3(x, 0.15, a.z + i))
	return st.commit()


static func _box(st: SurfaceTool, size: Vector3, at: Vector3) -> void:
	var m := BoxMesh.new()
	m.size = size
	st.append_from(m, 0, Transform3D(Basis.IDENTITY, at))


func _draw_editor() -> void:
	var old := get_node_or_null("EditorPreview")
	if old:
		old.free()
	if data == null:
		return
	var root := Node3D.new()
	root.name = "EditorPreview"
	add_child(root)   # owner 를 안 정해서 씬에 저장되지 않아요
	for s in data.stages:
		if s == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = _fence_mesh(s.rect)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.95, 0.6, 0.2)
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override = mat
		root.add_child(mi)
