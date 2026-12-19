class_name Activities
extends Node3D
## 개화 전 할거리 (2026-12-07 사용자 요청: 플로레·루마 아일랜드처럼 꽃이 피기 전에도 할 일)
##  · 채집: 매일 아침 섬 곳곳에 줍는 것(조약돌·이끼·섬유·꼬투리)이 새로 생겨요
##  · 개간: 마을 둘레 잔해 더미를 괭이·삽(큰 것은 곡괭이)으로 치워요. 치운 곳은 다시 안 생겨요
##  · 광석: 회색 돌 언덕의 광석 바위를 곡괭이로 캐요. 사흘 뒤 다시 생겨요
##  · 낚시: 낚싯대를 들고 물가에서. 찌가 「!」 하면 바로 상호작용 키
##  · 의뢰 게시판: 광장 게시판에 매일 의뢰 3개
## 수치·확률은 전부 [제안] 임시값.

const DEBRIS_COUNT := 22
const ORE_COUNT := 12
const FORAGE_PER_DAY := 8
const ORE_RESPAWN_DAYS := 3
const REQUESTS_PER_DAY := 3
## 채집물은 마을 밖에만 생겨요 (꽃밭의 플로레처럼 재료는 마을 밖에서 — 2026-12-08 사용자 결정, 거리는 [제안] 임시값)
## 마을 광장(어르신)에서 이 거리(m) 안은 마을, 주인공 집 둘레도 이 거리(m) 안은 피해요
const FORAGE_VILLAGE_RADIUS := 13.0
const FORAGE_HOME_RADIUS := 6.0
const REQUESTS_PATH := "res://data/requests.json"
## 낚시로 낚이는 것 [아이템 id, 가중치]
const FISH_TABLE := [["murk_minnow", 50], ["stone_loach", 25], ["glass_eel", 6], ["fiber", 10], ["seedpod", 6], ["old_shard", 3]]

var main: Node
var level: Level
var state: GameState
var clock: GameClock
var player: Player
var cleared := {}       # 잔해 id -> true
var ore_back := {}      # 광석 id -> (마지막으로 캔 뒤) 다시 생기는 날 (해*100 + 날). 생긴 뒤에도 남겨서 종류를 정하는 데 써요
var forage_taken := {}  # 오늘 주운 채집 id
var forage_day := -1
var requests_done := {} # "해:날" -> [번호]
var request_pool: Array = []
var _holder: Node3D
var _cells: Array = []        # 놓을 수 있는 칸 후보
var _ore_cells: Array = []    # 광석 자리 후보 — 레벨 처음 모습의 회색 돌땅 칸 (흙을 깔아도 바뀌지 않게)
var _fish := {}
var _bobber: Node3D
var board: Node3D
## 부드러운 전투 [제안 2026-12-08]: 마을 밖 생물 장애물 (data/rules/combat_rules.tres)
const COMBAT_RULES_PATH := "res://data/rules/combat_rules.tres"
var combat: CombatRules
var critters_gone := {}   # 오늘 흩어 버린 생물 id
var critter_day := -1


func setup(m: Node) -> void:
	main = m
	add_to_group("activities")
	combat = load(COMBAT_RULES_PATH) as CombatRules
	if combat == null:
		combat = CombatRules.new()
	level = m.level
	state = m.state
	clock = m.clock
	player = m.player
	_holder = Node3D.new()
	_holder.name = "ActivityNodes"
	add_child(_holder)
	var f := FileAccess.open(REQUESTS_PATH, FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if typeof(d) == TYPE_DICTIONARY:
			request_pool = d.get("requests", [])
	_collect_cells()
	_place_board()


func day_key() -> int:
	return clock.year * 100 + clock.day_index


## 오늘에서 days 일 뒤의 day_key. 해가 바뀌면 다음 해 날짜로 넘겨요
## (예전엔 day_key() + days 라서 겨울 끝에 캔 광석이 새해 첫날 바로 다시 생겼어요)
func day_key_after(days: int) -> int:
	var y := clock.year
	var d := clock.day_index + days
	var dpy := maxi(1, clock.days_per_year())
	while d >= dpy:
		d -= dpy
		y += 1
	return y * 100 + d


# ---------------- 자리 고르기 ----------------

func _collect_cells() -> void:
	var blocked := {}
	for n in get_tree().get_nodes_in_group("interactable"):
		var p: Vector3 = (n as Node3D).global_position
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				blocked[Vector2i(floori(p.x) + dx, floori(p.z) + dz)] = true
	for holder_name in ["Props", "AutoProps", "Rocks"]:
		var h := level.get_node_or_null(holder_name)
		if h == null:
			continue
		for c in h.get_children():
			if c is Node3D:
				var p2: Vector3 = (c as Node3D).global_position
				blocked[Vector2i(floori(p2.x), floori(p2.z))] = true
	var farm := get_tree().get_first_node_in_group("farm_zone") as FarmZone
	for k in level.walkable_heights:
		if blocked.has(k) or (farm and farm.full_rect().has_point(k)):   # 내 밭(넓힐 자리까지)엔 아무것도 안 생겨요
			continue
		var top := level.ground.get_cell_item(Vector3i(k.x, level.top_y(k.x, k.y), k.y))
		var nm := level.ground.mesh_library.get_item_name(top) if top >= 0 else ""
		if nm.begins_with("Stairs_") or state.is_plantable_item(nm):
			continue
		# 막힌 Decor(집 벽 등) 칸 빼기
		var dc := level.decor.get_cell_item(Vector3i(k.x, level.walkable_heights[k], k.y))
		if dc >= 0:
			continue
		_cells.append(k)
	_cells.sort()
	# 광석 자리 후보는 처음 모습으로 정해 둬요 — 예전엔 아침마다 지금 땅으로 다시 골라서, 돌땅 한 칸에
	# 흙을 깔면 광석 12개 자리가 통째로 바뀌고 캔 광석(사흘 기다림)이 다른 자리 id 로 바로 다시 생겼어요 (2026-12-12)
	for k in _cells:
		if _top_name(k).begins_with("Block_Stone_Light"):
			_ore_cells.append(k)


func _pos(k: Vector2i) -> Vector3:
	return Vector3(k.x + 0.5, level.walkable_heights.get(k, 0), k.y + 0.5)


func _top_name(k: Vector2i) -> String:
	var it := level.ground.get_cell_item(Vector3i(k.x, level.top_y(k.x, k.y), k.y))
	return level.ground.mesh_library.get_item_name(it) if it >= 0 else ""


## 광석·이끼가 나는 돌땅인가 — 레벨 처음 모습으로 봐요(플레이어가 흙을 깔아 둔 동안만 빼고).
## 예전엔 지금 땅 블록으로 봐서, 푸른 땅이 돌 언덕까지 번지면 광석이 다시는 안 생겼어요(한 해 끝엔 12개 → 0~1개) (2026-12-17)
func _is_stone(k: Vector2i) -> bool:
	if not _ore_cells.has(k):
		return false
	var gt = main.get("ground_tools") if main else null
	return gt == null or String(gt.edits.get(k, GroundTools.DUG_ITEM)) == GroundTools.DUG_ITEM


func _near_water(k: Vector2i) -> bool:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if not level.walkable_heights.has(k + d) and _top_name(k + d).begins_with("Block_Ice_"):
			return true
	return false


func _home_pos() -> Vector3:
	var door := level.get_node_or_null("Doors/Door_home") as Node3D
	return door.global_position if door else Vector3.ZERO


func _town_pos() -> Vector3:
	var elder := level.get_node_or_null("Npcs/Npc_elder") as Node3D
	if elder == null:
		return Vector3.ZERO
	# 어르신은 하루 일과로 걸어 다녀요 → 레벨에 놓인 처음 자리(광장)를 마을 한가운데로
	return elder.get("home_position") if elder.get("home_position") != null else elder.global_position


# ---------------- 만들기 ----------------

## 잔해·광석은 고정 시드로 자리를 정해요 → 저장·불러오기 해도 같은 자리
func spawn_all() -> void:
	for c in _holder.get_children():
		c.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7707
	var home := _home_pos()
	var town := _town_pos()
	# 잔해: 집·마을 둘레 (집에서 4~18칸, 광장 한가운데는 피해서)
	var cand := []
	for k in _cells:
		var p := _pos(k)
		var dh := Vector2(p.x - home.x, p.z - home.z).length()
		var dt := Vector2(p.x - town.x, p.z - town.z).length()
		if dh > 3.5 and dh < 18.0 and dt > 5.0:
			cand.append(k)
	var used := {}
	var n := 0
	var tries := 0
	while n < DEBRIS_COUNT and tries < 2000 and not cand.is_empty():
		tries += 1
		var k: Vector2i = cand[rng.randi() % cand.size()]
		if used.has(k):
			continue
		_mark(used, k)
		var big := rng.randf() < 0.3
		var id := "d_%d_%d" % [k.x, k.y]
		n += 1
		if cleared.has(id):
			continue
		_spawn(id, "debris", "big" if big else "small", k)
	# 광석: 회색 돌땅
	cand = []
	for k in _ore_cells:
		if not used.has(k):
			cand.append(k)
	var busy := _busy_cells()
	n = 0
	tries = 0
	while n < ORE_COUNT and tries < 2000 and not cand.is_empty():
		tries += 1
		var k: Vector2i = cand[rng.randi() % cand.size()]
		if used.has(k):
			continue
		_mark(used, k)
		var id := "o_%d_%d" % [k.x, k.y]
		var v := _ore_variant(id, rng.randf())
		n += 1
		if int(ore_back.get(id, 0)) > day_key():
			continue
		# 그 칸에 흙을 깔았거나 밭·시설이 생겼으면 그동안은 안 생겨요 (자리 고르는 순서는 그대로)
		if not _is_stone(k) or busy.has(k):
			continue
		_spawn(id, "ore", v, k)
	_spawn_forage(used)
	_spawn_critters(used)


## 광석 종류: 처음 것은 고정 시드(first), 캔 뒤 다시 생길 때마다 '자리 + 다시 생긴 날' 로 새로 뽑아요 → 이어하기 해도 같은 광석.
## 그래서 다시 생긴 뒤에도 ore_back 기록을 남겨 둬요(자리가 12곳뿐이라 저장에 안 쌓여요).
## 예전엔 종류까지 늘 같은 시드라 석탄 7·노랑 4·빨강 1 로 굳어서, '드물어요' 라던 청록 결정이 몇 년을 캐도 안 나왔어요 (2026-12-20)
func _ore_variant(id: String, first: float) -> String:
	var r := first
	if ore_back.has(id):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("%s|%d" % [id, int(ore_back[id])])
		r = rng.randf()
	return "coal" if r < 0.4 else ("yellow" if r < 0.7 else ("red" if r < 0.9 else "cyan"))


func _mark(used: Dictionary, k: Vector2i) -> void:
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			used[k + Vector2i(dx, dz)] = true


func _spawn_forage(used: Dictionary) -> void:
	if forage_day != day_key():
		forage_day = day_key()
		forage_taken = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 991 + day_key() * 31
	var busy := _busy_cells()
	var n := 0
	var tries := 0
	while n < FORAGE_PER_DAY and tries < 800 and not _cells.is_empty():
		tries += 1
		var k: Vector2i = _cells[rng.randi() % _cells.size()]
		if used.has(k) or not is_outside_village(k):
			continue
		_mark(used, k)
		var v := "pebble"
		var r := rng.randf()
		if _near_water(k):
			v = "fiber" if r < 0.6 else "moss"
		elif _is_stone(k):
			v = "moss" if r < 0.6 else "pebble"
		else:
			v = "pebble" if r < 0.45 else ("seedpod" if r < 0.75 else "moss")
		var id := "f_%d_%d_%d" % [day_key(), k.x, k.y]
		n += 1
		# 나중에 만든 밭·시설이 있는 칸엔 놓지 않아요 (고르는 순서는 그대로 → 같은 날 다시 불러와도 같은 id)
		if forage_taken.has(id) or busy.has(k):
			continue
		_spawn(id, "forage", v, k)


## 생물 장애물: 날마다 정해진 시드로 마을 밖 먼 곳에 (오늘 흩어 버린 것은 다시 안 생겨요)
func _spawn_critters(used: Dictionary) -> void:
	for c in get_tree().get_nodes_in_group("wild_critter"):
		c.queue_free()
	if critter_day != day_key():
		critter_day = day_key()
		critters_gone = {}
	if combat == null or combat.kinds.is_empty() or combat.per_day <= 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 3131 + day_key() * 17
	var town := _town_pos()
	var home := _home_pos()
	var n := 0
	var tries := 0
	while n < combat.per_day and tries < 600 and not _cells.is_empty():
		tries += 1
		var k: Vector2i = _cells[rng.randi() % _cells.size()]
		var p := _pos(k)
		if used.has(k) or Vector2(p.x - town.x, p.z - town.z).length() <= combat.min_town_distance \
				or Vector2(p.x - home.x, p.z - home.z).length() <= combat.min_home_distance:
			continue
		used[k] = true
		var cd := combat.kinds[rng.randi() % combat.kinds.size()] as CritterData
		var id := "c_%d_%d_%d" % [day_key(), k.x, k.y]
		n += 1
		if critters_gone.has(id):
			continue
		var c := WildCritter.new()
		c.data = cd
		c.critter_id = id
		c.level = level
		c.town = town
		c.town_radius = FORAGE_VILLAGE_RADIUS
		c.name = id
		_holder.add_child(c)
		c.global_position = p
		c.home = p


func on_critter_gone(id: String) -> void:
	critters_gone[id] = true


## 마을 밖 칸인가 (채집물 자리)
func is_outside_village(k: Vector2i) -> bool:
	var p := _pos(k)
	var town := _town_pos()
	var home := _home_pos()
	return Vector2(p.x - town.x, p.z - town.z).length() > FORAGE_VILLAGE_RADIUS \
		and Vector2(p.x - home.x, p.z - home.z).length() > FORAGE_HOME_RADIUS


## 지금 밭(괭이로 간 칸)이나 다른 게임 물체가 있는 칸 — 처음 칸 목록을 만든 뒤에 생긴 것까지
func _busy_cells() -> Dictionary:
	var busy := {}
	for n in get_tree().get_nodes_in_group("interactable"):
		if not (n is Node3D) or _holder.is_ancestor_of(n):
			continue
		var p: Vector3 = (n as Node3D).global_position
		busy[Vector2i(floori(p.x), floori(p.z))] = true
	var gt = main.get("ground_tools") if main else null
	if gt:
		for k in gt.tilled:
			busy[k] = true
	return busy


func _spawn(id: String, kind: String, variant: String, k: Vector2i) -> void:
	var node := ResourceNode.new()
	node.node_id = id
	node.kind = kind
	node.variant = variant
	node.name = id
	_holder.add_child(node)
	node.global_position = _pos(k)


## 새 날 아침: 어제 채집물 지우고 새로, 다시 생길 광석 살리기
func on_new_day() -> void:
	spawn_all()


## 자원 노드를 다 쳤어요
func on_node_done(node: ResourceNode) -> void:
	match node.kind:
		"debris":
			cleared[node.node_id] = true
		"ore":
			ore_back[node.node_id] = day_key_after(ORE_RESPAWN_DAYS)
		"forage":
			forage_taken[node.node_id] = true


# ---------------- 낚시 ----------------

func is_fishing() -> bool:
	return not _fish.is_empty()


func fish_preview() -> Dictionary:
	if state.selected_tool() != "rod" or main.indoors or is_fishing():
		return {}
	var f := player.facing()
	for dist in [1.0, 1.8]:
		var p: Vector3 = player.global_position + Vector3(f.x, 0, f.y) * dist
		var k := Vector2i(floori(p.x), floori(p.z))
		if level.walkable_heights.has(k):
			if dist == 1.0:
				continue
			return {}
		if _top_name(k).begins_with("Block_Ice_") or (level.top_y(k.x, k.y) == -999 and dist > 1.0):
			return {"text": "낚시하기", "ok": true, "cell": k}
	return {}


func start_fishing(pv: Dictionary) -> String:
	if is_fishing():
		return ""
	var k: Vector2i = pv["cell"]
	_fish = {"t": 0.0, "bite_at": randf_range(1.6, 4.5), "state": "wait", "from": player.global_position}
	_bobber = Node3D.new()
	add_child(_bobber)
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.07
	sph.height = 0.14
	mi.mesh = sph
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.95, 0.4, 0.35)
	mi.material_override = m
	_bobber.add_child(mi)
	_bobber.global_position = Vector3(k.x + 0.5, -0.32, k.y + 0.5)
	player.play_action("reach", _bobber.global_position)
	Sfx.play("water", 1.3)
	return "찌를 던졌어요… 「!」 가 뜨면 바로 %s" % InputHints.key("interact")


func _process(delta: float) -> void:
	if _fish.is_empty():
		return
	_fish["t"] = float(_fish["t"]) + delta
	var t: float = _fish["t"]
	if _bobber:
		_bobber.position.y = -0.32 + sin(t * 3.0) * 0.015 - (0.06 if _fish["state"] == "bite" else 0.0)
	if player.global_position.distance_to(_fish["from"]) > 0.5:
		_end_fishing("낚싯줄을 거뒀어요")
		return
	if _fish["state"] == "wait" and t >= float(_fish["bite_at"]):
		_fish["state"] = "bite"
		Sfx.play("step_done", 1.4)
		Fx.float_text(self, _bobber.global_position + Vector3(0, 0.6, 0), "!", Color(1, 0.9, 0.4))
		Fx.burst(self, _bobber.global_position, "water", 0.6)
	elif _fish["state"] == "bite" and t > float(_fish["bite_at"]) + 0.9:
		_end_fishing("아, 놓쳤어요")


func reel() -> void:
	if _fish.is_empty():
		return
	if _fish["state"] != "bite":
		_end_fishing("너무 일렀어요 — 「!」 를 기다려요")
		return
	var total := 0
	for e in FISH_TABLE:
		total += int(e[1])
	var r := randi() % total
	var got := String(FISH_TABLE[0][0])
	for e in FISH_TABLE:
		r -= int(e[1])
		if r < 0:
			got = String(e[0])
			break
	state.add_item(got)
	Sfx.play("harvest")
	Fx.burst(self, _bobber.global_position, "water", 1.2)
	Fx.float_text(self, player.global_position + Vector3(0, 1.3, 0), "+%s" % state.item_name(got), Color(0.8, 0.95, 1.0))
	clock.advance_minutes(20)
	main.quests.report("fished", {"item": got})
	var pod: String = main.open_seedpod() if got == "seedpod" else ""
	_end_fishing("%s 낚았어요!%s" % [Josa.eul(state.item_name(got)), "\n" + pod if pod != "" else ""])


## 알림 없이 낚시를 거둬요 (잠들 때·쓰러질 때 — 아침·깨어남 알림을 덮지 않게)
func cancel_fishing() -> void:
	if is_fishing():
		_end_fishing("")


func _end_fishing(msg: String) -> void:
	_fish = {}
	if _bobber:
		_bobber.queue_free()
		_bobber = null
	if msg != "":
		main.hud.toast(msg)


# ---------------- 의뢰 게시판 ----------------

func _place_board() -> void:
	var town := _town_pos()
	var best: Variant = null
	var bd := INF
	for k in _cells:
		var p := _pos(k)
		var d := Vector2(p.x - (town.x + 3.0), p.z - (town.z + 1.0)).length()
		if d < bd:
			bd = d
			best = k
	board = RequestBoard.new()
	board.name = "RequestBoard"
	add_child(board)
	if best != null:
		board.global_position = _pos(best)
	_cells.erase(best)


func today_requests() -> Array:
	if request_pool.is_empty():
		return []
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242 + day_key() * 13
	var idx := []
	var tries := 0
	while idx.size() < mini(REQUESTS_PER_DAY, request_pool.size()) and tries < 50:
		tries += 1
		var i := rng.randi() % request_pool.size()
		if not idx.has(i):
			idx.append(i)
	return idx


func _have(want: String) -> int:
	var kind := want.substr(0, 2)
	var id := want.substr(2)
	match kind:
		"m:":
			return state.item_count(id)
		"p:":
			return int(state.products.get(id, 0))
		"f:":
			# '아무 꽃' 이면 최고 등급 꽃도 꽃이에요 — 예전엔 최고로만 피우면 꽃이 있어도 '가진 것 0' 이었어요 (2026-12-18)
			return state.total_flowers() + state.item_count(FlowerPlot.PRIME_ITEM) if id == "any" else int(state.flowers.get(StringName(id), 0))
	return 0


func _want_name(want: String) -> String:
	var id := want.substr(2)
	match want.substr(0, 2):
		"m:":
			return state.item_name(id)
		"p:":
			return String(state.recipe(id).get("name", id))
		"f:":
			if id == "any":
				return "아무 꽃"
			var d := state.get_def(StringName(id))
			return (d.display_name.split(" (")[0] + " 꽃") if d else id
	return want


func _take(want: String, n: int) -> void:
	var id := want.substr(2)
	match want.substr(0, 2):
		"m:":
			state.take_item(id, n)
		"p:":
			state.products[id] = int(state.products.get(id, 0)) - n
			if int(state.products[id]) <= 0:
				state.products.erase(id)
		"f:":
			if id == "any":
				# 보통 꽃부터, 모자란 만큼만 최고 등급 꽃으로
				var left := n - state.take_any_flowers(n)
				if left > 0:
					state.take_item(FlowerPlot.PRIME_ITEM, left)
			else:
				state._take_flowers(StringName(id), n)


## '아무 꽃' 을 건넬 때 보통 꽃이 모자라 최고 등급 꽃이 나가면(조리대도 같아요) 미리 알려 주는 글 (아니면 "")
func prime_note(want: String, n: int) -> String:
	if want != "f:any" or _have(want) < n or state.total_flowers() >= n:
		return ""
	return " · 보통 꽃이 없어 최고 등급 꽃을 써요" if state.total_flowers() == 0 else " · 모자란 만큼 최고 등급 꽃을 써요"


## 다른 곳(주민 주문 배달)에서도 같은 적는 법(f:·m:·p:)을 쓰게
func have_want(want: String) -> int:
	return _have(want)


func want_name(want: String) -> String:
	return _want_name(want)


func take_want(want: String, n: int) -> void:
	_take(want, n)


func board_builder() -> Dictionary:
	var rows := []
	var key := "%d" % day_key()
	var done: Array = requests_done.get(key, [])
	for i in today_requests():
		var rq: Dictionary = request_pool[i]
		var want := String(rq["want"])
		var n := int(rq.get("n", 1))
		var have := _have(want)
		var reward := "%d 코인" % int(rq.get("coins", 0))
		if rq.has("seed"):
			var sd := state.get_def(StringName(rq["seed"]))
			reward += " + %s 종자" % (sd.display_name.split(" (")[0] if sd else String(rq["seed"]))
		if rq.has("item"):   # requests.json 에 적을 수 있다고 해 두고 실제로는 안 주던 것 (2026-12-19)
			reward += " + %s" % state.item_name(String(rq["item"]))
		var finished := done.has(i)
		var ii: int = i
		rows.append({"text": "%s: %s" % [rq.get("from", ""), rq.get("text", "")],
			"sub": ("완료했어요" if finished else "%s ×%d (가진 것 %d) → %s%s" % [_want_name(want), n, have, reward, prime_note(want, n) + (main.orders.use_note({want: n}) if have >= n else "")]),
			"button": "완료" if finished else "건네기", "enabled": not finished and have >= n,
			"do": func(): _deliver(ii)})
	return {"title": "마을 의뢰 게시판", "sub": "%s · 매일 아침 새 의뢰가 붙어요 · 가진 돈 %d 코인" % [clock.date_text(), state.coins], "rows": rows}


func _deliver(i: int) -> void:
	var rq: Dictionary = request_pool[i]
	var want := String(rq["want"])
	var n := int(rq.get("n", 1))
	if _have(want) < n:
		return
	_take(want, n)
	state.coins += int(rq.get("coins", 0))
	var got := "+%d 코인" % int(rq.get("coins", 0))
	if rq.has("seed"):
		state.add_seeds(StringName(rq["seed"]), 1)
		var sd := state.get_def(StringName(rq["seed"]))
		got += " · %s 종자 +1" % (sd.display_name.split(" (")[0] if sd else String(rq["seed"]))
	if rq.has("item"):
		state.add_item(String(rq["item"]))
		got += " · %s +1" % state.item_name(String(rq["item"]))
	state.changed.emit()
	var key := "%d" % day_key()
	var done: Array = requests_done.get(key, [])
	done.append(i)
	requests_done[key] = done
	Sfx.play("quest")
	main.hud.toast("의뢰 완료 — " + got)   # 종자 답례도 (2026-12-18 — 예전엔 코인만 보였어요)
	main.quests.report("request_done", {"from": String(rq.get("from", ""))})
	if rq.has("seed"):
		main.quests.report("seed_got", {"seed": String(rq["seed"])})


# ---------------- 저장 ----------------

func to_dict() -> Dictionary:
	# 오늘 것만 남겨요 (의뢰 기록이 쌓이지 않게)
	var key := "%d" % day_key()
	return {"cleared": cleared.keys(), "ore_back": ore_back.duplicate(), "forage_day": forage_day,
		"forage_taken": forage_taken.keys(), "requests_done": {key: requests_done.get(key, [])},
		"critter_day": critter_day, "critters_gone": critters_gone.keys()}


func from_dict(d: Dictionary) -> void:
	cleared = {}
	for id in d.get("cleared", []):
		cleared[String(id)] = true
	ore_back = {}
	var ob: Dictionary = d.get("ore_back", {})
	for k in ob:
		ore_back[String(k)] = int(ob[k])
	forage_day = int(d.get("forage_day", -1))
	forage_taken = {}
	for id in d.get("forage_taken", []):
		forage_taken[String(id)] = true
	critter_day = int(d.get("critter_day", -1))
	critters_gone = {}
	for id in d.get("critters_gone", []):
		critters_gone[String(id)] = true
	requests_done = {}
	var rd: Dictionary = d.get("requests_done", {})
	for k in rd:
		var arr := []
		for v in rd[k]:
			arr.append(int(v))
		requests_done[String(k)] = arr
	spawn_all()
