class_name VillageMap
extends Control
## 수첩 '마을' 탭의 도면. 레벨의 GridMap 을 그대로 읽어서 그려요 → 레벨을 고치면 지도도 자동으로 바뀜.
## 화단마다 상태 표시: 목마름(파랑 물방울) · 잡초(초록 세모) · 벌레(검은 X) · 수확(분홍 꽃) · 곧 시듦(주황) · 자라는 중(작은 점)

const LEGEND := [
	["thirsty", "목말라요"],
	["weed", "잡초"],
	["pest", "벌레"],
	["harvest", "수확할 수 있어요"],
	["wilting", "곧 시들어요"],
	["growing", "자라는 중"],
	["empty", "빈 밭"],
]

var _level: Level
var _player: Node3D
var _state: GameState


func setup(level: Level, player: Node3D, state: GameState) -> void:
	_level = level
	_player = player
	_state = state
	resized.connect(queue_redraw)


static func color_for(item_name: String) -> Color:
	if item_name.contains("Water") or item_name in Level.WATER_ITEMS:
		return Color(0.55, 0.78, 0.86)
	if item_name.contains("Grass_Green"):
		return Color(0.56, 0.76, 0.45)
	if item_name.contains("Grass_Lime"):
		return Color(0.72, 0.84, 0.52)
	if item_name.contains("Grass_Teal"):
		return Color(0.47, 0.74, 0.67)   # 젖은 이끼 흙 — 예전엔 맨흙과 같은 색이라 지도에서 찾을 수 없었어요 (2026-12-17)
	if item_name.contains("Dirt_Layered"):
		return Color(0.78, 0.7, 0.52)
	if item_name.begins_with("Stairs_"):
		return Color(0.7, 0.6, 0.5)
	if item_name.contains("StoneBrick"):
		return Color(0.68, 0.67, 0.64)
	if item_name.contains("Stone_Light"):
		return Color(0.93, 0.92, 0.89)
	if item_name.contains("Dirt_Gravel"):
		return Color(0.83, 0.68, 0.52)
	if item_name.contains("Sand_Gravel"):
		return Color(0.92, 0.84, 0.72)
	if item_name.contains("Sand"):
		return Color(0.96, 0.89, 0.76)
	return Color(0.82, 0.76, 0.66)


func _draw() -> void:
	if _level == null:
		return
	var g := _level.ground
	var cells := g.get_used_cells()
	if cells.is_empty():
		return
	var mn := Vector2i(1 << 20, 1 << 20)
	var mx := Vector2i(-(1 << 20), -(1 << 20))
	var top := {}
	var top_h := {}
	var water := {}
	for c in cells:
		var key := Vector2i(c.x, c.z)
		var nm := g.mesh_library.get_item_name(g.get_cell_item(c))
		if c.y >= -1 and c.y >= int(top_h.get(key, -99)):
			top[key] = nm
			top_h[key] = c.y
			mn = Vector2i(mini(mn.x, c.x), mini(mn.y, c.z))
			mx = Vector2i(maxi(mx.x, c.x), maxi(mx.y, c.z))
		elif c.y == -2 and nm.begins_with("Block_Water"):
			water[key] = true
	# 땅 주변 2칸까지
	mn -= Vector2i(2, 2)
	mx += Vector2i(2, 2)
	var cols := mx.x - mn.x + 1
	var rows := mx.y - mn.y + 1
	var cs := minf(size.x / cols, size.y / rows)
	var origin := (size - Vector2(cols, rows) * cs) * 0.5
	var to_px := func(x: float, z: float) -> Vector2:
		return origin + Vector2(x - mn.x, z - mn.y) * cs

	draw_rect(Rect2(origin, Vector2(cols, rows) * cs), Color(0.62, 0.8, 0.86, 0.55))
	for key in water:
		draw_rect(Rect2(to_px.call(key.x, key.y), Vector2(cs, cs)), Color(0.55, 0.78, 0.86))
	for key in top:
		# 높은 칸일수록 살짝 밝게 → 언덕이 보여요
		var col := color_for(top[key]).lightened(0.12 * maxi(0, int(top_h[key]) + 1))
		draw_rect(Rect2(to_px.call(key.x, key.y), Vector2(cs, cs) + Vector2(0.5, 0.5)), col)
	# 막는 장식
	var d := _level.decor
	for c in d.get_used_cells():
		var nm2 := d.mesh_library.get_item_name(d.get_cell_item(c))
		if _level._is_blocking(nm2):
			var p: Vector2 = to_px.call(c.x + 0.5, c.z + 0.5)
			draw_status_icon(self, p, cs * 0.42, "block")
	# 내 밭: 지금 열린 구역(진한 테두리)과 끝까지 넓혔을 때(옅은 테두리)
	var farm := get_tree().get_first_node_in_group("farm_zone") as FarmZone
	if farm:
		for fr in [[farm.full_rect(), Color(0.45, 0.32, 0.2, 0.35)], [farm.open_rect(), Color(0.45, 0.32, 0.2)]]:
			var fc: Rect2i = fr[0]
			draw_rect(Rect2(to_px.call(fc.position.x, fc.position.y), Vector2(fc.size) * cs), fr[1], false, 2.0)
	# 밭
	for plot in get_tree().get_nodes_in_group("flower_plot"):
		var gp: Vector3 = plot.global_position
		var cell := g.local_to_map(g.to_local(gp + Vector3(0, -0.5, 0)))
		var r := Rect2(to_px.call(cell.x, cell.z), Vector2(cs, cs))
		var soil: SoilData = plot.get("soil")
		draw_rect(r.grow(-0.5), soil.tint if soil else Color(0.65, 0.5, 0.36))
		draw_rect(r.grow(-0.5), Color(0.35, 0.27, 0.2), false, 1.0)
		_draw_status(r.get_center(), cs, plot.call("status"))
	# 흙 더미 · 물 · 잠자리
	for src in get_tree().get_nodes_in_group("soil_source"):
		var sd := _state.get_soil(src.get("soil_id"))
		var pp := _world_px(src.global_position, g, to_px)
		var rr := Rect2(pp - Vector2(cs, cs) * 0.38, Vector2(cs, cs) * 0.76)
		draw_rect(rr, sd.tint if sd else Color.GRAY)
		draw_rect(rr, Color(0.25, 0.22, 0.2), false, 1.5)
	for n in get_tree().get_nodes_in_group("interactable"):
		if n is WaterSource:
			draw_arc(_world_px(n.global_position, g, to_px), cs * 0.4, 0, TAU, 20, Color(0.2, 0.45, 0.75), 2.0)
		elif n is Npc:
			# 마을 사람 (하루 일과로 자리를 옮겨요 — 지금 있는 곳)
			npc_icon(self, _world_px(n.global_position, g, to_px), cs * 0.42, (n as Npc).body_color)
		elif n is RequestBoard:
			# 광장 의뢰 게시판 (퀘스트 '마을 의뢰' 에서 찾아가는 곳 — 2026-12-13 지도에 추가)
			draw_status_icon(self, _world_px(n.global_position, g, to_px), cs * 0.62, "board")
		elif n is BuildSite and not (n as BuildSite).built:
			# 아직 안 지은 짓기 터 (지으면 그 자리 화단이 지도에 그려져요)
			draw_status_icon(self, _world_px(n.global_position, g, to_px), cs * 0.7, "site")
		elif n is Door and (n as Door).door_id == "home":
			# 내 집 (지붕 모양 — 잠자리는 집 안에 있어요)
			draw_status_icon(self, _world_px(n.global_position, g, to_px), cs * 0.8, "home")
	# 나
	if _player:
		var pc := _world_px(player_map_pos(), g, to_px)
		draw_circle(pc, cs * 0.45, Color(1, 1, 1))
		draw_circle(pc, cs * 0.34, Color(0.85, 0.3, 0.3))


## 지도에 '나' 를 그릴 자리. 집 안(레벨에서 멀리 떨어진 방)이면 내 집 문 앞 —
## 예전엔 지도 밖에 그려져서, 아침마다 집 안에서 지도를 열면 '나' 가 안 보였어요 (2026-12-17)
func player_map_pos() -> Vector3:
	var main := get_tree().get_first_node_in_group("main") if is_inside_tree() else null
	var door := _level.get_node_or_null("Doors/Door_home") as Node3D
	if main and bool(main.get("indoors")) and door:
		return door.global_position + door.global_transform.basis.z * 0.9
	return _player.global_position


func _world_px(world: Vector3, g: GridMap, to_px: Callable) -> Vector2:
	var local := g.to_local(world)
	# 칸 좌표(칸 크기 1, 중심 정렬) → 칸 단위 연속 좌표
	return to_px.call(local.x / g.cell_size.x, local.z / g.cell_size.z)


func _draw_status(c: Vector2, cs: float, status: String) -> void:
	draw_status_icon(self, c, cs * 0.34, status)


static func draw_status_icon(ci: CanvasItem, c: Vector2, r: float, status: String) -> void:
	match status:
		"thirsty":
			ci.draw_circle(c + Vector2(0, r * 0.25), r * 0.75, Color(0.2, 0.5, 0.95))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.6, 0), c + Vector2(-r * 0.6, 0)]), Color(0.2, 0.5, 0.95))
		"weed":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, r * 0.8), c + Vector2(-r, r * 0.8)]), Color(0.25, 0.62, 0.25))
		"pest":
			ci.draw_line(c - Vector2(r, r), c + Vector2(r, r), Color(0.1, 0.08, 0.06), 3.0)
			ci.draw_line(c + Vector2(-r, r), c + Vector2(r, -r), Color(0.1, 0.08, 0.06), 3.0)
		"harvest":
			for i in 5:
				var a := i * TAU / 5.0
				ci.draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.55, r * 0.42, Color(0.95, 0.5, 0.65))
			ci.draw_circle(c, r * 0.35, Color(1, 0.9, 0.4))
		"wilting":
			ci.draw_circle(c, r * 0.85, Color(0.95, 0.55, 0.15))
			ci.draw_line(c + Vector2(0, -r * 0.5), c + Vector2(0, r * 0.15), Color(1, 1, 1), 2.5)
			ci.draw_circle(c + Vector2(0, r * 0.45), r * 0.12, Color(1, 1, 1))
		"growing":
			ci.draw_circle(c, r * 0.35, Color(0.35, 0.5, 0.35))
		"soil_src":
			ci.draw_rect(Rect2(c - Vector2(r, r) * 0.8, Vector2(r, r) * 1.6), Color(0.45, 0.66, 0.4))
			ci.draw_rect(Rect2(c - Vector2(r, r) * 0.8, Vector2(r, r) * 1.6), Color(0.25, 0.22, 0.2), false, 1.5)
		"water_src":
			ci.draw_arc(c, r * 0.85, 0, TAU, 20, Color(0.2, 0.45, 0.75), 2.0)
		"home":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.94, r * 0.12), c + Vector2(-r * 0.94, r * 0.12)]), Color(0.8, 0.45, 0.3))
			ci.draw_rect(Rect2(c + Vector2(-r * 0.62, r * 0.12), Vector2(r * 1.25, r * 0.75)), Color(0.95, 0.9, 0.8))
			ci.draw_rect(Rect2(c + Vector2(-r * 0.62, r * 0.12), Vector2(r * 1.25, r * 0.75)), Color(0.55, 0.36, 0.26), false, 1.0)
		"npc":
			npc_icon(ci, c, r, Color(0.62, 0.55, 0.7))
		"board":
			# 나무 판 + 흰 종이 두 장
			ci.draw_rect(Rect2(c - Vector2(r, r * 0.7), Vector2(r * 2.0, r * 1.4)), Color(0.55, 0.4, 0.28))
			ci.draw_rect(Rect2(c + Vector2(-r * 0.75, -r * 0.45), Vector2(r * 0.6, r * 0.8)), Color(0.98, 0.95, 0.88))
			ci.draw_rect(Rect2(c + Vector2(r * 0.15, -r * 0.5), Vector2(r * 0.6, r * 0.8)), Color(0.98, 0.95, 0.88))
		"site":
			# 짓기 터: 에디터의 주황 테두리와 같은 색
			ci.draw_rect(Rect2(c - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), Color(0.95, 0.6, 0.2, 0.25))
			ci.draw_rect(Rect2(c - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), Color(0.9, 0.5, 0.12), false, 2.0)
		"block":
			ci.draw_circle(c, r, Color(0.5, 0.49, 0.46))
		"me":
			ci.draw_circle(c, r, Color(1, 1, 1))
			ci.draw_circle(c, r * 0.75, Color(0.85, 0.3, 0.3))


static func npc_icon(ci: CanvasItem, c: Vector2, r: float, body: Color) -> void:
	ci.draw_circle(c, r, Color(1, 1, 1))
	ci.draw_circle(c, r * 0.76, body)


## 범례용 작은 아이콘
class Swatch:
	extends Control
	var kind := ""
	var plain := false
	var body := Color(0, 0, 0, 0)   # 마을 사람 아이콘: 그 사람의 옷 색 (지도와 같게)
	func _draw() -> void:
		if not plain:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.7, 0.58, 0.44))
		if kind == "npc" and body.a > 0.0:
			VillageMap.npc_icon(self, size * 0.5, size.x * 0.36, body)
			return
		VillageMap.draw_status_icon(self, size * 0.5, size.x * 0.36, kind)
