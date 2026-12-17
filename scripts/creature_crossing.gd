@tool
class_name CreatureCrossing
extends Node3D
## 생명체 물길 — 생명체 능력으로 푸는 장애물 [제안 2026-12-08, 사용자: "미정도 일단 진행"].
## 기획 논의 선택지 A '물 머금기': 이끼방울이 깊은 물길의 물을 빨아들이면 얕은 땅길이 드러나 건널 수 있어요.
## 레벨의 `Crossings` 아래에 scenes/creature_crossing.tscn 을 물가 땅 칸에 놓고,
##   - `cells`: 땅길이 될 물 칸들 (GridMap 칸 좌표 x, z — 에디터에선 하늘색 상자로 보여요)
##   - `ability`: 이 능력을 가진 생명체(CreatureData.crossing_ability)가 곁에 있어야 열려요
##   - `path_item`: 드러날 땅 블록 이름 (땅 블록은 Block_Dirt_*·Block_Grass_* 만)
## 열린 물길은 GameState.crossings 에 저장돼요 (예전 저장엔 없음 → 닫힌 상태).

@export var crossing_id: StringName = &"west_islet"
@export var display_name := "깊은 물길"
@export var ability: StringName = &"absorb_water"
@export var cells: Array[Vector2i] = []:
	set(v):
		cells = v
		_update_preview()
@export var path_item := "Block_Dirt_Solid_01"
## 생명체가 이 거리(m) 안에 있어야 시킬 수 있어요
@export_range(1.0, 12.0, 0.5) var creature_range := 4.0
## 여는 데 드는 게임 속 시간 (분)
@export var minutes := 30

var opened := false
var _busy := false


func _ready() -> void:
	_update_preview()
	if Engine.is_editor_hint():
		return
	add_to_group("interactable")
	add_to_group("creature_crossing")


func _update_preview() -> void:
	if not is_inside_tree():
		return
	var old := get_node_or_null("EditorPreview")
	if old:
		old.free()
	if not Engine.is_editor_hint():
		return
	var holder := Node3D.new()
	holder.name = "EditorPreview"
	add_child(holder)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.3, 0.85, 1.0, 0.45)
	for k in cells:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.9, 0.1, 0.9)
		mi.mesh = b
		mi.material_override = m
		holder.add_child(mi)
		mi.global_position = Vector3(k.x + 0.5, 0.05, k.y + 0.5)


## 곁에 있는, 이 물길을 열 수 있는 생명체 (없으면 null)
func helper() -> Node3D:
	for c in get_tree().get_nodes_in_group("creature_companion"):
		var cd = c.get("data")
		if cd == null or StringName(cd.crossing_ability) != ability:
			continue
		var off: Vector3 = (c as Node3D).global_position - global_position
		if Vector2(off.x, off.z).length() <= creature_range:
			return c
	return null


func _has_ability_creature(state: GameState) -> bool:
	for cid in state.creatures:
		var cd: CreatureData = state.creature_defs.get(StringName(cid))
		if cd and cd.crossing_ability == ability:
			return true
	return false


func interact_label(state: GameState) -> String:
	if opened:
		return ""
	if _busy:
		return "물이 빠지는 중…"
	if not _has_ability_creature(state):
		return "%s — 너무 깊어서 건널 수 없어요" % display_name   # [제안 문장]
	var h := helper()
	if h == null:
		return "%s — 생명체를 곁에 데려와요" % display_name
	return "%s에게 물을 머금게 하기" % String(h.data.display_name).split(" (")[0]


func can_interact(state: GameState) -> bool:
	return not opened and not _busy and _has_ability_creature(state) and helper() != null


func action_minutes(_state = null, _rules = null) -> int:
	return minutes


func interact(state: GameState) -> String:
	if not can_interact(state):
		return ""
	var h := helper()
	_busy = true
	# 열린 것으로 먼저 기록해요 — 예전엔 연출(1.4초)이 끝나야 기록해서, 여는 30분 사이 새벽 2시가 되거나 바로
	# 저장하고 나가면 '건널 수 있어요' 라고 했던 물길이 이어하기 뒤 다시 막혀 있었어요 (2026-12-18)
	state.crossings[crossing_id] = true
	var nm := String(h.data.display_name).split(" (")[0]
	# 생명체가 물가로 가서 물을 머금고(부풀었다가) 돌아와요 — 생물학적 기능 표현, 마법 효과 없음
	h.set_physics_process(false)
	var target := global_position
	if not cells.is_empty():
		target = Vector3(cells[0].x + 0.5, global_position.y, cells[0].y + 0.5).lerp(global_position, 0.55)
	var tw := create_tween()
	tw.tween_property(h, "global_position", target, 0.5)
	tw.tween_property(h, "scale", Vector3.ONE * 1.6, 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		_open(state, true)
		Fx.burst(get_parent(), target + Vector3(0, 0.3, 0), "water", 1.4))
	tw.tween_property(h, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC)
	tw.tween_callback(func():
		h.set_physics_process(true)
		_busy = false)
	return "%s 물을 머금자 물길 바닥이 드러났어요 — 건널 수 있어요" % Josa.i(nm)


## 땅길을 드러내요. animate 면 칸마다 톡 올라오는 연출 (불러오기 때는 바로)
func _open(state: GameState, animate: bool) -> void:
	if opened:
		return
	opened = true
	state.crossings[crossing_id] = true
	remove_from_group("interactable")
	var level := _level()
	if level == null:
		return
	var g: GridMap = level.ground
	var item := g.mesh_library.find_item_by_name(path_item)
	if item < 0:
		push_warning("생명체 물길: 땅 블록 '%s' 이 팔레트에 없어요" % path_item)
		return
	for k in cells:
		var ty: int = level.top_y(k.x, k.y)
		var y := ty if ty != -999 else -1
		g.set_cell_item(Vector3i(k.x, y, k.y), item)
	level.rebuild_colliders()
	get_tree().call_group("pollution", "water_became_land", cells)
	if animate:
		Sfx.play("soil_land")


## 저장에서 열려 있으면 바로 열어요 (main.load_game 이 불러요)
func restore(state: GameState) -> void:
	if state.crossings.has(crossing_id):
		_open(state, false)


func _level() -> Level:
	var n: Node = get_parent()
	while n and not (n is Level):
		n = n.get_parent()
	return n as Level
