class_name GroundTools
extends Node3D
## 도구로 땅 다루기 (기획 2026-12-06)
##  · 삽: 초록 땅(키울 수 있는 땅) 블록을 퍼서 가방에 담아요. 퍼낸 자리는 맨흙이 돼요.
##  · 흙 들고: 바닥에 깔아요 (블록이 톡 올라왔다가 또잉). 원래 있던 것이 초록 흙이면 그 흙은 가방으로 돌아와요.
##  · 괭이: 집 옆 '내 밭'(FarmZone)의 열린 구역 안에서만 갈아 밭(FlowerPlot)으로 만들어요. 심기는 밭에서.
## 바뀐 칸(edits)과 밭 자리(tilled)는 저장돼요.

signal plot_created(plot: Node)

const PLOT_SCENE := preload("res://scenes/flower_plot.tscn")
const DUG_ITEM := "Block_Dirt_Solid_01"   # 퍼낸 자리

var level: Level
var state: GameState
var player: Player
var farm: FarmZone
var edits := {}      # Vector2i -> 블록 이름
var tilled := {}     # Vector2i -> 밭 노드
var _hl: Node3D
var _busy := {}      # 애니메이션 중인 칸


func setup(lv: Level, st: GameState, pl: Player) -> void:
	level = lv
	state = st
	player = pl
	farm = get_tree().get_first_node_in_group("farm_zone") as FarmZone
	_hl = _make_highlight()
	add_child(_hl)
	_hl.visible = false


# ---------------- 고르기 ----------------

## 바라보는 앞 칸 (같은 높이의 걸을 수 있는 칸만)
func target_cell() -> Variant:
	if player == null or level == null:
		return null
	var f := player.facing()
	var p := player.global_position + Vector3(f.x, 0, f.y) * 0.85
	var k := Vector2i(floori(p.x), floori(p.z))
	var here := Vector2i(floori(player.global_position.x), floori(player.global_position.z))
	if k == here:
		k += Vector2i(roundi(f.x), roundi(f.y))
	if not level.walkable_heights.has(k):
		return null
	var h: int = level.walkable_heights[k]
	if absf(h - player.global_position.y) > 0.45:
		return null
	var v := get_tree().get_first_node_in_group("verdance") as Verdance
	if v and v.is_changing(k):   # 푸르러지는 중 — 끝난 뒤에 (2026-12-17)
		return null
	if _top_name(k).begins_with("Stairs_"):
		return null
	return k


func _top_cell(k: Vector2i) -> Vector3i:
	return Vector3i(k.x, level.top_y(k.x, k.y), k.y)


func _top_name(k: Vector2i) -> String:
	var it := level.ground.get_cell_item(_top_cell(k))
	return level.ground.mesh_library.get_item_name(it) if it >= 0 else ""


func _occupied(k: Vector2i) -> bool:
	if tilled.has(k) or _busy.has(k):
		return true
	for grp in ["interactable"]:
		for n in get_tree().get_nodes_in_group(grp):
			var p: Vector3 = (n as Node3D).global_position
			if Vector2i(floori(p.x), floori(p.z)) == k:
				return true
	return false


## 지금 들고 있는 것으로 할 수 있는 일: {"text", "ok", "do"} 또는 {}
func preview() -> Dictionary:
	var tool := state.selected_tool()
	var soil_id := state.selected_soil_id()
	if tool == "" and soil_id == &"":
		return {}
	var t = target_cell()
	if t == null:
		return {}
	var k: Vector2i = t
	var nm := _top_name(k)
	var here := _takeable(k)
	match tool:
		"shovel":
			if _occupied(k):
				return {"text": "밭이나 시설이 있는 칸은 퍼낼 수 없어요", "ok": false, "cell": k}
			if here == null:
				return {"text": "삽: 초록 흙만 퍼 담을 수 있어요", "ok": false, "cell": k}
			return {"text": "퍼 담기: %s" % _soil_name(here), "ok": true, "do": "dig", "cell": k}
		"hoe":
			if tilled.has(k):
				return {"text": "이미 갈아 둔 밭이에요", "ok": false, "cell": k}
			if farm == null or not farm.full_rect().has_point(k):
				return {"text": "괭이: 집 옆 내 밭에서만 갈 수 있어요", "ok": false, "cell": k}
			if not farm.is_open(k):
				return {"text": "아직 안 넓힌 밭이에요 — 내 밭 팻말에서 넓혀요", "ok": false, "cell": k}
			if _occupied(k):
				return {}
			return {"text": "갈기 — 밭 만들기", "ok": true, "do": "till", "cell": k}
		"pickaxe":
			return {"text": "곡괭이: 캘 수 있는 광석이 없어요", "ok": false, "cell": k}
	if soil_id != &"":
		var sd := state.get_soil(soil_id)
		if sd == null or _occupied(k):
			return {}
		if sd.ground_item == nm:
			return {"text": "이미 %s" % Josa.ieyo(_soil_name(sd)), "ok": false, "cell": k}
		var txt := "바꿔 깔기: %s → %s" % [_soil_name(here), _soil_name(sd)] if here else "깔기: %s" % _soil_name(sd)
		return {"text": txt, "ok": true, "do": "place", "cell": k}
	return {}


## 이 칸에서 가방에 담을 수 있는 흙 (없으면 null): 초록 흙, 또는 내가 깔아 둔 흙(재 흙처럼 초록이 아닌 것)
func _takeable(k: Vector2i) -> SoilData:
	var nm := _top_name(k)
	if state.is_plantable_item(nm) or (nm != DUG_ITEM and edits.get(k, "") == nm):
		return state.soil_for_item(nm)
	return null


func _soil_name(sd: SoilData) -> String:
	return sd.display_name.split(" (")[0] if sd else "흙"


func update_highlight(pv: Dictionary) -> void:
	if pv.is_empty() or not pv.has("cell"):
		_hl.visible = false
		return
	var k: Vector2i = pv["cell"]
	_hl.visible = true
	_hl.global_position = Vector3(k.x + 0.5, level.walkable_heights[k] + 0.02, k.y + 0.5)
	var col := Color(1, 1, 1, 0.9) if pv.get("ok", false) else Color(1, 0.55, 0.45, 0.8)
	for c in _hl.get_children():
		((c as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = col


# ---------------- 하기 ----------------

## 반환: {"msg", "event", "data"} (못 하면 msg 만)
func act(pv: Dictionary) -> Dictionary:
	if not pv.get("ok", false):
		return {"msg": String(pv.get("text", ""))}
	var k: Vector2i = pv["cell"]
	match String(pv.get("do", "")):
		"dig":
			var sd := _takeable(k)
			state.add_soil(sd.id, 1)
			_swap(k, DUG_ITEM)
			return {"msg": "%s 퍼 담았어요" % Josa.eul(_soil_name(sd)), "event": "dug",
				"data": {"soil": String(sd.id), "green": sd.plantable}}
		"place":
			var sd2 := state.get_soil(state.selected_soil_id())
			var old := _takeable(k)
			if not state.take_soil(sd2.id):
				return {"msg": ""}
			_swap(k, sd2.ground_item)
			var tip := ""
			if old:
				# 원래 있던 흙은 가방으로 — 예전엔 그냥 사라졌어요 (2026-12-16 사용자 요청)
				state.add_soil(old.id, 1)
				tip = " · %s 가방으로" % Josa.eun(_soil_name(old))
			return {"msg": "%s 깔았어요%s" % [Josa.eul(_soil_name(sd2)), tip], "event": "placed",
				"data": {"soil": String(sd2.id), "green": sd2.plantable}}
		"till":
			var plot := create_plot(k)
			Fx.burst(self, plot.global_position + Vector3(0, 0.1, 0), "dirt")
			return {"msg": "밭을 갈았어요 — 종자를 들고 심어요", "event": "tilled", "data": {}}
	return {"msg": ""}


func create_plot(k: Vector2i) -> Node:
	var holder := level.get_node_or_null("Plots")
	if holder == null:
		holder = Node3D.new()
		holder.name = "Plots"
		level.add_child(holder)
	var plot := PLOT_SCENE.instantiate()
	plot.name = "Plot_%d_%d" % [k.x, k.y]
	holder.add_child(plot)
	plot.global_position = Vector3(k.x + 0.5, level.walkable_heights.get(k, 0), k.y + 0.5)
	plot.call("setup", state)
	tilled[k] = plot
	plot_created.emit(plot)
	return plot


## 칸의 맨 위 블록을 바꿔요: 톡 올라왔다가 또잉
func _swap(k: Vector2i, item: String, animate := true) -> void:
	var g := level.ground
	var cell := _top_cell(k)
	var id := g.mesh_library.find_item_by_name(item)
	if id < 0:
		return
	edits[k] = item
	if not animate:
		g.set_cell_item(cell, id, g.get_cell_item_orientation(cell))
		return
	_busy[k] = true
	var world := g.to_global(g.map_to_local(cell))
	var holder := Node3D.new()
	add_child(holder)
	holder.global_position = world
	var mi := MeshInstance3D.new()
	mi.mesh = g.mesh_library.get_item_mesh(id)
	mi.transform = g.mesh_library.get_item_mesh_transform(id)
	holder.add_child(mi)
	g.set_cell_item(cell, -1)
	Sfx.play("soil_up")
	var tw := create_tween()
	tw.tween_property(holder, "position:y", world.y + 0.35, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(holder, "position:y", world.y, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		g.set_cell_item(cell, id, 0)
		holder.queue_free()
		_busy.erase(k)
		Sfx.play("soil_land")
		Fx.burst(self, world + Vector3(0, 0.55, 0), "dirt", 0.6))


func _make_highlight() -> Node3D:
	var root := Node3D.new()
	root.name = "TargetHighlight"
	var t := 0.06
	for i in 4:
		var box := BoxMesh.new()
		var horiz := i < 2
		box.size = Vector3(1.0, 0.03, t) if horiz else Vector3(t, 0.03, 1.0)
		var mi := MeshInstance3D.new()
		mi.mesh = box
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1, 1, 1, 0.9)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var off := 0.5 - t * 0.5
		mi.position = Vector3(0, 0, -off if i == 0 else off) if horiz else Vector3(-off if i == 2 else off, 0, 0)
		root.add_child(mi)
	return root


# ---------------- 저장 ----------------

func to_dict() -> Dictionary:
	var e := {}
	for k in edits:
		e["%d,%d" % [k.x, k.y]] = edits[k]
	var t := []
	for k in tilled:
		t.append([k.x, k.y])
	return {"edits": e, "tilled": t}


## 밭 노드들을 다시 만들어요 (밭 상태는 main 이 plots 로 따로 불러와요).
## 내 밭 구역 밖의 밭(2026-12-16 전 저장)은 만들지 않아요 — 종자·흙은 main 이 돌려줘요
func from_dict(d: Dictionary) -> void:
	var e: Dictionary = d.get("edits", {})
	for key in e:
		var parts := String(key).split(",")
		if parts.size() == 2:
			var cell := Vector2i(int(parts[0]), int(parts[1]))
			if not tilled.has(cell) and level.walkable_heights.has(cell):
				_swap(cell, String(e[key]), false)
	for pair in d.get("tilled", []):
		var k := Vector2i(int(pair[0]), int(pair[1]))
		if not tilled.has(k) and level.walkable_heights.has(k) and farm and farm.is_open(k):
			create_plot(k)
