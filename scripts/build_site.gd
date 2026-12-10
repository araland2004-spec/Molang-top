@tool
class_name BuildSite
extends Node3D
## 짓기 터 — 마을 짓기 의뢰 (코인 쓰임 첫 조각) [제안 2026-12-10].
## 레벨의 `BuildSites` 아래에 scenes/build_site.tscn 을 놓고,
##   - `site_id`: 저장용 이름 (레벨 안에서 겹치지 않게)
##   - `project`: 무엇을 짓는지 (data/builds/*.tres — 코인·재료·날수·글)
##   - 자식 `Built` 아래에 완성되면 나타날 것을 놓아요 (화단 scenes/flower_plot.tscn, 자연물 등).
##     에디터에서는 늘 보이고(주황 테두리 = 짓기 터), 게임에서는 완성 전엔 빠져 있어요 —
##     `Built` 안의 화단은 완성 전엔 화단으로 치지 않아요(올해 개화도·마을 지도·상호작용 모두).
## 상태는 GameState.builds[site_id] = {"start": 의뢰한 날(절대 날짜), "done": 완성했는지} (예전 저장엔 없음 → 아직 안 지음).

@export var site_id: StringName = &"plaza_bed"
@export var project: BuildProjectData
## 에디터의 주황 테두리 크기 (가로·세로 m) — 게임엔 안 보여요
@export var editor_size := Vector2(2.0, 1.0):
	set(v):
		editor_size = v
		_update_preview()

var built := false
var ordered := false
var start_day := -1
var _built_node: Node3D
var _sign: Node3D
var _scaffold: Node3D


func _enter_tree() -> void:
	if Engine.is_editor_hint():
		return
	# 게임에선 완성 전까지 Built 를 떼어 둬요 — 그 안의 화단이 처음부터 화단으로 잡히지 않게
	# (_enter_tree 는 자식보다 먼저라 Built 안의 노드는 아직 _ready 전)
	if _built_node == null:
		_built_node = get_node_or_null("Built") as Node3D
		if _built_node:
			remove_child(_built_node)


func _ready() -> void:
	_update_preview()
	if Engine.is_editor_hint():
		return
	add_to_group("build_site")
	add_to_group("interactable")
	_sign = _make_sign()
	add_child(_sign)
	_scaffold = _make_scaffold()
	add_child(_scaffold)
	_refresh_look()


func _notification(what: int) -> void:
	# 떼어 둔 Built 는 트리 밖이라 함께 지워지지 않아요 → 직접 지움
	if what == NOTIFICATION_PREDELETE and _built_node and not built and is_instance_valid(_built_node):
		_built_node.free()


func display_name() -> String:
	return project.display_name if project else String(site_id)


func days_left(today: int) -> int:
	if not ordered or project == null:
		return -1
	return maxi(start_day + project.days - today, 0)


# ---------------- 상호작용 (main 이 의뢰 창을 열어요) ----------------

func interact_label(_state = null) -> String:
	if built:
		return ""
	var c := _clock()
	if ordered:
		var left := days_left(_abs_day(c)) if c else -1
		if left <= 0:
			return "%s — 내일 아침이면 완성돼요" % display_name()
		return "%s 짓는 중 — %d일 뒤 아침에 완성" % [display_name(), left]
	return "마을 짓기 의뢰: %s" % display_name()


func can_interact(_state = null) -> bool:
	return not built and not ordered and project != null


func action_minutes(_state = null, _rules = null) -> int:
	return 0


## 의뢰할 수 있는지와 못 하는 까닭 ("" = 됨)
func order_block_reason(state: GameState, quests_done: Dictionary) -> String:
	if project == null:
		return "무엇을 지을지 정해지지 않았어요"
	if built or ordered:
		return "이미 의뢰했어요"
	if project.requires_quest != &"" and not quests_done.has(String(project.requires_quest)) and not quests_done.has(project.requires_quest):
		return project.locked_text if project.locked_text != "" else "아직 의뢰할 수 없어요"
	if state.coins < project.coins:
		return "코인이 모자라요 (%d / %d)" % [state.coins, project.coins]
	for iid in project.materials:
		var need := int(project.materials[iid])
		if state.item_count(String(iid)) < need:
			return "%s 모자라요 (%d / %d)" % [Josa.i(state.item_name(String(iid))), state.item_count(String(iid)), need]
	return ""


## 코인·재료를 내고 의뢰해요. 성공하면 true
func place_order(state: GameState, today: int) -> bool:
	if project == null or built or ordered or state.coins < project.coins:
		return false
	for iid in project.materials:
		if state.item_count(String(iid)) < int(project.materials[iid]):
			return false
	for iid in project.materials:
		state.take_item(String(iid), int(project.materials[iid]))
	state.spend(project.coins)
	ordered = true
	start_day = today
	state.builds[String(site_id)] = {"start": today, "done": false}
	_refresh_look()   # (짓는 중에도 상호작용 대상으로 남아 'n일 뒤 완성' 안내가 보여요)
	state.changed.emit()
	return true


## 아침에 불러요: 날이 다 찼으면 완성하고 true (그때 나타난 화단은 main 이 setup)
func on_new_day(state: GameState, today: int) -> bool:
	if built or not ordered or project == null:
		return false
	if today < start_day + project.days:
		return false
	_finish(state)
	return true


## 저장에서 상태를 되살려요 (main.load_game 이 화단 불러오기보다 먼저 불러요). 완성돼 있으면 true
func restore(state: GameState) -> bool:
	var rec = state.builds.get(String(site_id))
	if typeof(rec) != TYPE_DICTIONARY:
		return false
	ordered = true
	start_day = int(rec.get("start", 0))
	if bool(rec.get("done", false)):
		_finish(state)
		return true
	_refresh_look()
	return false


func _finish(state: GameState) -> void:
	built = true
	ordered = true
	state.builds[String(site_id)] = {"start": start_day, "done": true}
	remove_from_group("interactable")
	if _built_node and _built_node.get_parent() == null:
		add_child(_built_node)
	_refresh_look()


## 완성으로 나타난 화단들
func built_plots() -> Array:
	var out := []
	if _built_node == null or not _built_node.is_inside_tree():
		return out
	for n in _built_node.find_children("*", "FlowerPlot", true, false):
		out.append(n)
	return out


# ---------------- 모습 (임시: 팻말 · 비계) ----------------

func _refresh_look() -> void:
	if _sign:
		_sign.visible = not built and not ordered
	if _scaffold:
		_scaffold.visible = ordered and not built


func _make_sign() -> Node3D:
	var s := Node3D.new()
	s.name = "Sign"
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.6, 0.47, 0.34)
	wood.roughness = 0.95
	var post := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.07, 0.8, 0.07)
	post.mesh = pm
	post.position = Vector3(0, 0.4, 0)
	post.material_override = wood
	s.add_child(post)
	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.3, 0.04)
	board.mesh = bm
	board.position = Vector3(0, 0.78, 0.04)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.86, 0.74, 0.52)
	board.material_override = bmat
	s.add_child(board)
	# 터 둘레의 말뚝 (어디에 지을지 보이게)
	var stake_mat := StandardMaterial3D.new()
	stake_mat.albedo_color = Color(0.95, 0.62, 0.32)
	var hx := editor_size.x * 0.5
	var hz := editor_size.y * 0.5
	for c in [Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(-hx, hz), Vector2(hx, hz)]:
		var st := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.05, 0.3, 0.05)
		st.mesh = sm
		st.position = Vector3(c.x, 0.15, c.y)
		st.material_override = stake_mat
		st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.add_child(st)
	return s


func _make_scaffold() -> Node3D:
	var s := Node3D.new()
	s.name = "Scaffold"
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.66, 0.52, 0.36)
	wood.roughness = 0.95
	var hx := editor_size.x * 0.5
	var hz := editor_size.y * 0.5
	for c in [Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(-hx, hz), Vector2(hx, hz)]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.08, 0.9, 0.08)
		post.mesh = pm
		post.position = Vector3(c.x, 0.45, c.y)
		post.material_override = wood
		s.add_child(post)
	for z in [-hz, hz]:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(editor_size.x, 0.06, 0.06)
		bar.mesh = bm
		bar.position = Vector3(0, 0.75, z)
		bar.material_override = wood
		s.add_child(bar)
	# 쌓아 둔 흙 둔덕 (짓는 중)
	var mound := MeshInstance3D.new()
	var mm := SphereMesh.new()
	mm.radius = 0.35
	mm.height = 0.25
	mound.mesh = mm
	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color(0.45, 0.33, 0.24)
	mound.material_override = mmat
	mound.position = Vector3(0, 0.05, 0)
	s.add_child(mound)
	return s


func _update_preview() -> void:
	if not is_inside_tree():
		return
	var old := get_node_or_null("EditorPreview")
	if old:
		old.free()
	if not Engine.is_editor_hint():
		return
	var mi := MeshInstance3D.new()
	mi.name = "EditorPreview"
	var b := BoxMesh.new()
	b.size = Vector3(editor_size.x, 0.04, editor_size.y)
	mi.mesh = b
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.6, 0.2, 0.35)
	mi.material_override = m
	mi.position.y = 0.03
	add_child(mi)


func _clock() -> GameClock:
	return get_tree().get_first_node_in_group("game_clock") as GameClock if is_inside_tree() else null


static func _abs_day(c: GameClock) -> int:
	return StoryEvents.abs_day(c)
