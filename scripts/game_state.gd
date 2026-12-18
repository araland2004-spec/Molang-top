class_name GameState
extends Node
## 플레이 진행 상태: 종자·흙·꽃 인벤토리, 물뿌리개, 발견 기록(도감 기초), 고른 아이템.
## 고른 아이템(selected)은 종자면 "basic_a", 흙이면 "soil:earth" 처럼 앞에 soil: 이 붙어요.
## to_dict / from_dict 로 저장 구조를 처음부터 맞춰 둬요 (실제 저장 파일은 로드맵 Phase 8).

signal changed

const SEED_DIR := "res://data/seeds"
const SOIL_DIR := "res://data/soils"
const WATER_DIR := "res://data/waters"
const CREATURE_DIR := "res://data/creatures"
const RULES_PATH := "res://data/rules/care_rules.tres"
const SOIL_PREFIX := "soil:"
const TOOL_PREFIX := "tool:"
const RECIPES_PATH := "res://data/recipes.json"
## 도구 표시 이름 (삽·괭이는 마을 어르신이, 곡괭이는 다른 지역을 열면)
const TOOL_NAMES := {"shovel": "삽", "hoe": "괭이", "pickaxe": "곡괭이", "rod": "낚싯대"}
const TOOL_ORDER := ["shovel", "hoe", "rod", "pickaxe"]
const ITEM_PREFIX := "item:"
const ITEMS_PATH := "res://data/items.json"

var seeds := {}        # 종자 id -> 개수
var soils := {}        # 흙 id -> 개수
var flowers := {}      # 종자 id -> 수확한 꽃 개수
var discovered := {}   # 종자·흙 id -> true (도감)
var creatures := {}    # 공생체 id -> true
var water_comp: StringName = &"plain"   # 물뿌리개에 담긴 물의 성분 (data/waters) [제안 2026-12-09]
var water_defs := {}
var bloom_variants := {}   # "종자|흙|물" -> 가장 높게 피운 등급 1~3 (도감) [제안 2026-12-09]
var bloomed := {}      # 종자 id -> true (한 번이라도 피움)
var water := 0         # 물뿌리개에 남은 횟수
var selected: StringName = &""
var tools := {}        # 도구 id -> true
var coins := 0         # 재화
var products := {}     # 만든 음식·음료 id -> 개수
var items := {}        # 재료·물고기·광석·쓰는 아이템 id -> 개수 (data/items.json)
var item_defs := {}
## 플레이어가 정한 핫바(가방 줄) 순서 — 고르기용 키 목록. 여기 없는 것은 기본 순서(도구 → 종자 → 흙)로 뒤에 붙어요.
## 다 써서 없어진 것도 자리를 기억해서, 다시 얻으면 같은 칸으로 돌아와요.
var hotbar_order: Array = []
## 올해 기록 (연말 결산용, 해가 바뀌면 비워요): 심은 수·수확 수·올해 피운 꽃 종류·새로 피운 꽃·태어난 생명체·꽃을 피운 내 밭 칸(plots)
var year_log := {}
var recipes: Array = []   # data/recipes.json
var seed_defs := {}    # id -> SeedData
var soil_defs := {}    # id -> SoilData
var creature_defs := {}   # id -> CreatureData
var rules: CareRules
## 월드(생태계) 성장 단계 — 규칙은 data/rules/eco_stages.tres, 지금 단계 번호(0 = 황무지)는 저장돼요. 내려가지 않아요
var eco_rules: EcoRules
var eco_stage := 0
## 내 밭을 몇 번 넓혔는지 (FarmZone, data/farm/home_farm.tres 의 단계 번호)
var farm_stage := 0
## 열린 생명체 물길 id -> true (scripts/creature_crossing.gd)
var crossings := {}
## 마을 사람 호감도·들은 이야기 (scripts/friendship.gd)
var friends := {}
## 마을 짓기 의뢰: 짓기 터 site_id -> {"start": 의뢰한 날(절대 날짜), "done": 완성} (scripts/build_site.gd) [제안 2026-12-10]
var builds := {}
# 가게 늘리기 [제안 2026-12-10]: 늘리기 id -> {"start": 부탁한 날, "done": 들어왔는지} (scripts/shop_stock.gd)
var shop_upgrades := {}
# 주민 주문 배달 [제안 2026-12-10]: 주문 id -> {"start": 부탁을 들은 날, "status": open·done·missed, "day": 끝난 날} (scripts/delivery_orders.gd)
var orders := {}


func _ready() -> void:
	_load_defs(SEED_DIR, seed_defs)
	_load_defs(SOIL_DIR, soil_defs)
	_load_defs(CREATURE_DIR, creature_defs)
	_load_defs(WATER_DIR, water_defs)
	rules = load(RULES_PATH) as CareRules
	if rules == null:
		rules = CareRules.new()
	water = rules.watering_can_capacity
	eco_rules = load(EcoRules.PATH) as EcoRules
	if eco_rules == null:
		eco_rules = EcoRules.new()
	var fi := FileAccess.open(ITEMS_PATH, FileAccess.READ)
	if fi:
		var idata = JSON.parse_string(fi.get_as_text())
		if typeof(idata) == TYPE_DICTIONARY:
			item_defs = idata.get("items", {})
	var f := FileAccess.open(RECIPES_PATH, FileAccess.READ)
	if f:
		var data = JSON.parse_string(f.get_as_text())
		if typeof(data) == TYPE_DICTIONARY:
			recipes = data.get("recipes", [])


func _load_defs(path: String, into: Dictionary) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		push_error("데이터 폴더가 없어요: " + path)
		return
	for f in dir.get_files():
		# 웹·내보내기에선 .tres 가 .tres.remap 으로 보일 수 있어요
		var file := f.trim_suffix(".remap")
		if not file.ends_with(".tres"):
			continue
		var res := load(path + "/" + file)
		var id: StringName = res.get("id") if res else &""
		if id != &"":
			into[id] = res


## 이 꽃이 피었을 때 태어날 생명체 (아직 안 만난 것만). 없으면 null
func creature_born_from(seed_id: StringName, soil_matches: bool) -> CreatureData:
	var ids: Array = creature_defs.keys()
	ids.sort_custom(name_less)
	for cid in ids:
		var c: CreatureData = creature_defs[cid]
		if c.birth_seed == seed_id and (soil_matches or not c.needs_preferred_soil) and not creatures.has(cid):
			return c
	return null


func get_def(id: StringName) -> SeedData:
	return seed_defs.get(id)


func get_soil(id: StringName) -> SoilData:
	return soil_defs.get(id)


## 블록 이름으로 흙 찾기 (화단의 처음 흙을 알아낼 때)
func soil_for_item(item_name: String) -> SoilData:
	for id in soil_defs:
		if (soil_defs[id] as SoilData).ground_item == item_name:
			return soil_defs[id]
	for id in soil_defs:
		var sd := soil_defs[id] as SoilData
		if sd.match_prefix != "" and item_name.begins_with(sd.match_prefix):
			return sd
	return soil_defs.get(&"barren")


## 초록 땅(키울 수 있는 땅) 블록인가요?
func is_plantable_item(item_name: String) -> bool:
	var sd := soil_for_item(item_name)
	return sd != null and sd.plantable and (sd.ground_item == item_name or item_name.begins_with(sd.match_prefix))


# ---- 고른 아이템 ----

func selected_is_soil() -> bool:
	return String(selected).begins_with(SOIL_PREFIX)


func selected_soil_id() -> StringName:
	return StringName(String(selected).trim_prefix(SOIL_PREFIX)) if selected_is_soil() else &""


func selected_seed_id() -> StringName:
	return selected if seed_defs.has(selected) else &""


func selected_tool() -> String:
	var k := String(selected)
	return k.trim_prefix(TOOL_PREFIX) if k.begins_with(TOOL_PREFIX) else ""


func give_tool(id: String) -> void:
	tools[id] = true
	if selected == &"":
		selected = StringName(TOOL_PREFIX + id)
	changed.emit()


## 인벤토리 줄(핫바) 순서. 원소는 고르기용 키 (종자 id, soil:흙id, tool:도구id).
## 플레이어가 가방에서 정한 순서(hotbar_order)가 먼저, 나머지는 기본 순서로.
func owned_keys() -> Array:
	var base := _default_keys()
	var keys: Array = []
	for k in hotbar_order:
		if base.has(k):
			keys.append(k)
	for k in base:
		if not keys.has(k):
			keys.append(k)
	return keys


## 핫바에서 key 를 앞(-1)·뒤(+1)로 한 칸 옮겨요. 옮겼으면 true
func move_in_hotbar(key: StringName, dir: int) -> bool:
	var base := _default_keys()
	if dir == 0 or not base.has(key):
		return false
	# 기억한 순서(지금 없는 것 포함) + 새로 생긴 것
	var full: Array = hotbar_order.duplicate()
	for k in base:
		if not full.has(k):
			full.append(k)
	var i := full.find(key)
	var j := i + signi(dir)
	while j >= 0 and j < full.size() and not base.has(full[j]):
		j += signi(dir)   # 지금 없는 칸은 건너뛰어요 (그 자리는 기억)
	if j < 0 or j >= full.size():
		return false
	full[i] = full[j]
	full[j] = key
	hotbar_order = full
	changed.emit()
	return true


## 이름(StringName) 목록을 글자 순으로 정렬할 때 쓰는 비교 함수.
## StringName 배열의 sort() 는 글자 순이 아니라 실행마다 달라질 수 있는 내부 순서라서 이걸 써요.
static func name_less(a, b) -> bool:
	return String(a) < String(b)


## 기본 순서: 도구 → 종자 → 흙
func _default_keys() -> Array:
	var keys: Array = []
	for t in TOOL_ORDER:
		if tools.has(t):
			keys.append(StringName(TOOL_PREFIX + t))
	for iid in ["fertilizer", "herbicide", "pest_spray", "clear_incense"]:
		if int(items.get(iid, 0)) > 0:
			keys.append(StringName(ITEM_PREFIX + iid))
	var s: Array = seeds.keys()
	s.sort_custom(name_less)
	for id in s:
		if int(seeds[id]) > 0:
			keys.append(id)
	var so: Array = soils.keys()
	so.sort_custom(name_less)
	for id in so:
		if int(soils[id]) > 0:
			keys.append(StringName(SOIL_PREFIX + String(id)))
	return keys


func count_of(key: StringName) -> int:
	var k := String(key)
	if k.begins_with(TOOL_PREFIX):
		return 1 if tools.has(k.trim_prefix(TOOL_PREFIX)) else 0
	if k.begins_with(ITEM_PREFIX):
		return int(items.get(k.trim_prefix(ITEM_PREFIX), 0))
	if k.begins_with(SOIL_PREFIX):
		return int(soils.get(StringName(k.trim_prefix(SOIL_PREFIX)), 0))
	return int(seeds.get(key, 0))


func select(key: StringName) -> void:
	if count_of(key) > 0:
		selected = key
		changed.emit()


func select_cycle() -> void:
	var keys := owned_keys()
	if keys.is_empty():
		return
	var i := keys.find(selected)
	selected = keys[(i + 1) % keys.size()]
	changed.emit()


func _fix_selection() -> void:
	if count_of(selected) <= 0:
		var keys := owned_keys()
		selected = keys[0] if not keys.is_empty() else &""


# ---- 종자 ----

func add_seeds(id: StringName, n: int) -> void:
	seeds[id] = int(seeds.get(id, 0)) + n
	discovered[id] = true
	if selected == &"" or count_of(selected) <= 0:
		selected = id
	changed.emit()


func take_seed(id: StringName) -> bool:
	if int(seeds.get(id, 0)) <= 0:
		return false
	seeds[id] = int(seeds[id]) - 1
	if int(seeds[id]) <= 0:
		seeds.erase(id)
	_fix_selection()
	changed.emit()
	return true


# ---- 흙 ----

func add_soil(id: StringName, n: int) -> void:
	soils[id] = int(soils.get(id, 0)) + n
	discovered[StringName(SOIL_PREFIX + String(id))] = true
	if selected == &"" or count_of(selected) <= 0:
		selected = StringName(SOIL_PREFIX + String(id))
	changed.emit()


func take_soil(id: StringName) -> bool:
	if int(soils.get(id, 0)) <= 0:
		return false
	soils[id] = int(soils[id]) - 1
	if int(soils[id]) <= 0:
		soils.erase(id)
	_fix_selection()
	changed.emit()
	return true


# ---- 꽃 · 물 ----

## 올해 기록에 더해요. kind: planted / harvested (개수) · bloomed / new_bloom / creature (id 목록)
func log_year(kind: String, id: StringName = &"") -> void:
	if kind in ["planted", "harvested"]:
		year_log[kind] = int(year_log.get(kind, 0)) + 1
		return
	var arr: Array = year_log.get(kind, [])
	if not arr.has(String(id)):
		arr.append(String(id))
	year_log[kind] = arr


## 올해 개화도(%): 내 밭의 열린 total 칸 중 올해 꽃을 피운 칸 — 플로레의 '마을 화단을 얼마나 채웠나' 에 해당
func year_bloom_percent(total: int) -> int:
	if total <= 0:
		return 0
	return int(round(100.0 * mini((year_log.get("plots", []) as Array).size(), total) / total))


## 올해 기록을 돌려주고 비워요 (새해 아침에)
func take_year_log() -> Dictionary:
	var d := year_log.duplicate(true)
	year_log = {}
	return d


## 지금 기록으로 닿는 월드 성장 단계 (green_cells 는 Verdance.green_cells())
func eco_reachable(green_cells: int) -> int:
	return eco_rules.reachable(bloomed.size(), creatures.size(), green_cells)


func eco_stage_name(i := -1) -> String:
	var k := eco_stage if i < 0 else i
	return eco_rules.stages[k].stage_name if k >= 0 and k < eco_rules.stages.size() else "?"


func record_bloom(id: StringName) -> bool:
	log_year("bloomed", id)
	if bloomed.has(id):
		return false
	log_year("new_bloom", id)
	discovered[id] = true
	bloomed[id] = true
	changed.emit()
	return true


func discover_creature(id: StringName) -> bool:
	if not creatures.has(id):
		log_year("creature", id)
	if creatures.has(id):
		return false
	creatures[id] = true
	changed.emit()
	return true


func add_flowers(id: StringName, n: int) -> void:
	flowers[id] = int(flowers.get(id, 0)) + n
	bloomed[id] = true
	changed.emit()


func use_water() -> bool:
	if water <= 0:
		return false
	water -= 1
	changed.emit()
	return true


func refill_water() -> void:
	water = rules.watering_can_capacity
	changed.emit()


# ---- 만들기 · 팔기 ----

func recipe(id: String) -> Dictionary:
	for r in recipes:
		if r.get("id", "") == id:
			return r
	return {}


func total_flowers() -> int:
	var n := 0
	for k in flowers:
		n += int(flowers[k])
	return n


## '아무 꽃' 으로 쓸 수 있는 꽃: 보통 꽃 + 최고 등급 꽃 (의뢰·주문과 같게)
func any_flowers() -> int:
	return total_flowers() + item_count(FlowerPlot.PRIME_ITEM)


## 만들 수 있나요? needs: 꽃 id / "any"(아무 꽃) / "m:재료 id"
func can_craft(r: Dictionary) -> bool:
	var needs: Dictionary = r.get("needs", {})
	var any_need := int(needs.get("any", 0))
	var pool := any_flowers()
	for k in needs:
		var n := int(needs[k])
		if k == "any":
			continue
		if String(k).begins_with("m:"):
			if item_count(String(k).substr(2)) < n:
				return false
			continue
		if int(flowers.get(StringName(k), 0)) < n:
			return false
		pool -= n
	return pool >= any_need


func craft(r: Dictionary) -> bool:
	if not can_craft(r):
		return false
	var needs: Dictionary = r.get("needs", {})
	for k in needs:
		if k == "any":
			continue
		if String(k).begins_with("m:"):
			take_item(String(k).substr(2), int(needs[k]))
		else:
			_take_flowers(StringName(k), int(needs[k]))
	# '아무 꽃' 은 보통 꽃부터, 모자란 만큼만 최고 등급 꽃으로 — 예전엔 최고 등급으로만 피우면 꽃이 있어도
	# 꽃잎차를 못 만들어 할 일 '꽃으로 만든 것' 이 막혔어요 (2026-12-19)
	var left := int(needs.get("any", 0)) - take_any_flowers(int(needs.get("any", 0)))
	if left > 0:
		take_item(FlowerPlot.PRIME_ITEM, left)
	if r.has("soil"):
		add_soil(StringName(String(r["soil"])), int(r.get("makes", 1)))
	elif r.has("item"):
		add_item(String(r["item"]), int(r.get("makes", 1)))
	else:
		var pid := String(r.get("id", ""))
		products[pid] = int(products.get(pid, 0)) + int(r.get("makes", 1))
	changed.emit()
	return true


## '아무 꽃' n송이를 가져가요 (조리대 '아무 꽃'·의뢰 게시판 `f:any`).
## 흔한 꽃부터(특수·희귀 꽃은 맨 나중) · 많이 가진 꽃부터 · 같으면 이름 순.
## (2026-12-11 고침: 예전엔 `keys().sort()` 가 StringName 을 글자 순이 아닌 순서로 늘어놓아서
##  꽃잎차 하나에 희귀·특수 꽃이 먼저 들어갈 수 있었고, 같은 가방이라도 무엇이 빠질지 들쭉날쭉했어요)
## → 실제로 가져간 송이 수
func take_any_flowers(n: int) -> int:
	if n <= 0:
		return 0
	var ks: Array = []
	for k in flowers:
		if int(flowers[k]) > 0:
			ks.append(k)
	ks.sort_custom(func(a, b):
		var sa := get_def(a) != null and get_def(a).is_special
		var sb := get_def(b) != null and get_def(b).is_special
		if sa != sb:
			return not sa
		var ca := int(flowers[a])
		var cb := int(flowers[b])
		if ca != cb:
			return ca > cb
		return String(a) < String(b))
	var left := n
	for k in ks:
		if left <= 0:
			break
		var take := mini(left, int(flowers[k]))
		_take_flowers(k, take)
		left -= take
	return n - left


func _take_flowers(id: StringName, n: int) -> void:
	flowers[id] = int(flowers.get(id, 0)) - n
	if int(flowers[id]) <= 0:
		flowers.erase(id)


# ---- 재료 · 물고기 · 광석 ----

func item_def(id: String) -> Dictionary:
	return item_defs.get(id, {})


func item_name(id: String) -> String:
	return String(item_def(id).get("name", id))


func item_count(id: String) -> int:
	return int(items.get(id, 0))


func add_item(id: String, n := 1) -> void:
	items[id] = item_count(id) + n
	changed.emit()


func take_item(id: String, n := 1) -> bool:
	if item_count(id) < n:
		return false
	items[id] = item_count(id) - n
	if int(items[id]) <= 0:
		items.erase(id)
		if String(selected) == ITEM_PREFIX + id:
			selected = &""
	changed.emit()
	return true


## 재료·물고기·광석 목록을 보여 줄 순서로: 종류(재료 → 물고기 → 광석 → 옛 물건 → 쓰는 것) → 한국어 이름 순.
## (2026-12-13 — 예전엔 영어 id 순이라 상점 '팔기' 줄·가방·선물 목록이 '석탄 · 청록 결정 · 이끼 비료 · 섬유…' 처럼 뒤섞여 보였어요)
const ITEM_KIND_ORDER := ["material", "fish", "ore", "relic", "usable"]

func sorted_item_ids(ids: Array) -> Array:
	var out: Array = ids.duplicate()
	out.sort_custom(func(a, b):
		var ka := ITEM_KIND_ORDER.find(String(item_def(String(a)).get("kind", "")))
		var kb := ITEM_KIND_ORDER.find(String(item_def(String(b)).get("kind", "")))
		if ka < 0:
			ka = ITEM_KIND_ORDER.size()
		if kb < 0:
			kb = ITEM_KIND_ORDER.size()
		if ka != kb:
			return ka < kb
		var na := item_name(String(a))
		var nb := item_name(String(b))
		if na != nb:
			return na < nb
		return String(a) < String(b))
	return out


func selected_item() -> String:
	var k := String(selected)
	return k.trim_prefix(ITEM_PREFIX) if k.begins_with(ITEM_PREFIX) else ""


## 판매대에 올린 걸 모두 팔아요 → 번 돈
func sell_all_products() -> int:
	var earned := 0
	for pid in products:
		earned += int(recipe(pid).get("price", 10)) * int(products[pid])
	products.clear()
	coins += earned
	changed.emit()
	return earned


func spend(n: int) -> bool:
	if coins < n:
		return false
	coins -= n
	changed.emit()
	return true


# ---- 저장 구조 ----

func to_dict() -> Dictionary:
	return {
		"version": 2,
		"seeds": seeds.duplicate(),
		"soils": soils.duplicate(),
		"flowers": flowers.duplicate(),
		"discovered": discovered.keys(),
		"bloomed": bloomed.keys(),
		"water_comp": String(water_comp),
		"bloom_variants": bloom_variants,
		"creatures": creatures.keys(),
		"water": water,
		"selected": String(selected),
		"tools": tools.keys(),
		"coins": coins,
		"products": products.duplicate(),
		"items": items.duplicate(),
		"hotbar_order": hotbar_order.map(func(k): return String(k)),
		"year_log": year_log.duplicate(true),
		"eco_stage": eco_stage,
		"farm_stage": farm_stage,
		"crossings": crossings.keys().map(func(k): return String(k)),
		"friends": friends.duplicate(true),
		"builds": builds.duplicate(true),
		"shop_upgrades": shop_upgrades.duplicate(true),
		"orders": orders.duplicate(true),
	}


func from_dict(d: Dictionary) -> void:
	seeds = _int_dict(d.get("seeds", {}))
	soils = _int_dict(d.get("soils", {}))
	flowers = _int_dict(d.get("flowers", {}))
	discovered = {}
	for k in d.get("discovered", []):
		discovered[StringName(k)] = true
	creatures = {}
	for k in d.get("creatures", []):
		creatures[StringName(k)] = true
	bloomed = {}
	water_comp = StringName(String(d.get("water_comp", "plain")))
	bloom_variants = {}
	var bv: Dictionary = d.get("bloom_variants", {})
	for vk in bv:
		bloom_variants[String(vk)] = int(bv[vk])
	for k in d.get("bloomed", []):
		bloomed[StringName(k)] = true
	water = int(d.get("water", rules.watering_can_capacity if rules else 6))
	selected = StringName(d.get("selected", ""))
	tools = {}
	for t in d.get("tools", []):
		tools[String(t)] = true
	coins = int(d.get("coins", 0))
	products = {}
	items = {}
	var it: Dictionary = d.get("items", {})
	for k in it:
		items[String(k)] = int(it[k])
	year_log = (d.get("year_log", {}) as Dictionary).duplicate(true)
	for nk in ["planted", "harvested"]:   # JSON 은 숫자를 소수로 읽어요 → 개수는 정수로
		if year_log.has(nk):
			year_log[nk] = int(year_log[nk])
	eco_stage = int(d.get("eco_stage", 0))
	farm_stage = int(d.get("farm_stage", 0))   # 예전 저장엔 없음 → 처음 크기
	friends = (d.get("friends", {}) as Dictionary).duplicate(true)
	for fid in friends:
		var fr: Dictionary = friends[fid]
		for nk in ["pts", "talk_day", "gift_day"]:
			if fr.has(nk):
				fr[nk] = int(fr[nk])
	crossings = {}
	for k in d.get("crossings", []):
		crossings[StringName(k)] = true
	# 마을 짓기 의뢰 (예전 저장엔 없음 → 아직 아무것도 안 지음)
	builds = {}
	var bd: Dictionary = d.get("builds", {})
	for bk in bd:
		var rec = bd[bk]
		if typeof(rec) == TYPE_DICTIONARY:
			builds[String(bk)] = {"start": int(rec.get("start", 0)), "done": bool(rec.get("done", false))}
	# 가게 늘리기 (예전 저장엔 없음 → 아직 안 늘림)
	shop_upgrades = {}
	var su: Dictionary = d.get("shop_upgrades", {})
	for uk in su:
		var urec = su[uk]
		if typeof(urec) == TYPE_DICTIONARY:
			shop_upgrades[String(uk)] = {"start": int(urec.get("start", 0)), "done": bool(urec.get("done", false))}
	# 주민 주문 (예전 저장엔 없음 → 빈 값)
	orders = {}
	var od: Dictionary = d.get("orders", {})
	for ok in od:
		var orec = od[ok]
		if typeof(orec) == TYPE_DICTIONARY and String(orec.get("status", "")) in ["open", "done", "missed"]:
			orders[String(ok)] = {"start": int(orec.get("start", 0)), "status": String(orec["status"]), "day": int(orec.get("day", 0))}
	hotbar_order = []
	for k in d.get("hotbar_order", []):
		hotbar_order.append(StringName(k))
	var pr: Dictionary = d.get("products", {})
	for k in pr:
		products[String(k)] = int(pr[k])
	changed.emit()


func _int_dict(src: Dictionary) -> Dictionary:
	var out := {}
	for k in src:
		out[StringName(k)] = int(src[k])
	return out


# ---------------- 꽃 조합 · 등급 (흙 속성 × 물 성분) [제안 2026-12-09 — 사용자 요청] ----------------
## 같은 종자라도 흙 속성과 물 성분에 따라 다른 꽃이 피어요(꽃밭의 플로레처럼). 어떤 조합이든 꽃은 피고,
## 둘 다 종자가 좋아하는 것이면 '최고' 등급 → 그 꽃에서만 생명체가 태어나고, 최고 등급 꽃으로만 만드는 것이 있어요.

const GRADE_NAMES := ["", "보통", "좋음", "최고"]


func grade_for(sd: SeedData, soil_id: StringName, water_id: StringName) -> int:
	if sd == null:
		return 1
	var g := 1
	if sd.preferred_soil == &"none" or sd.preferred_soil == soil_id:
		g += 1
	if sd.preferred_water == &"none" or sd.preferred_water == water_id:
		g += 1
	return g


static func variant_key(seed_id: StringName, soil_id: StringName, water_id: StringName) -> String:
	return "%s|%s|%s" % [seed_id, soil_id, water_id]


func water_name(id: StringName) -> String:
	var w: WaterData = water_defs.get(id)
	return w.display_name.split(" (")[0] if w else "맑은 물"


## 꽃 이름: '꽃 A · 빛 흙 · 재' [제안 — 꽃마다 고유 이름은 사용자 결정 뒤]
func variant_name(seed_id: StringName, soil_id: StringName, water_id: StringName) -> String:
	var sd := get_def(seed_id)
	var base := sd.display_name.split(" (")[0] if sd else String(seed_id)
	var so := get_soil(soil_id)
	var w: WaterData = water_defs.get(water_id)
	var soil_word := so.display_name.split(" (")[0] if so else String(soil_id)
	return "%s · %s · %s" % [base, soil_word, w.word if w and w.word != "" else water_name(water_id)]


## 이 조합을 피웠다고 기록. 처음이면(또는 더 높은 등급이면) true
func record_variant(seed_id: StringName, soil_id: StringName, water_id: StringName, grade: int) -> bool:
	var key := variant_key(seed_id, soil_id, water_id)
	var before := int(bloom_variants.get(key, 0))
	if grade <= before:
		return false
	bloom_variants[key] = grade
	changed.emit()
	return before == 0


func variants_of(seed_id: StringName) -> Array:
	var out := []
	var keys := bloom_variants.keys()
	keys.sort()
	for k in keys:
		var parts := String(k).split("|")
		if parts.size() == 3 and parts[0] == String(seed_id):
			out.append({"soil": StringName(parts[1]), "water": StringName(parts[2]), "grade": int(bloom_variants[k])})
	return out
