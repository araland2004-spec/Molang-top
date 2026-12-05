class_name GameState
extends Node
## 플레이 진행 상태: 종자·흙·꽃 인벤토리, 물뿌리개, 발견 기록(도감 기초), 고른 아이템.
## 고른 아이템(selected)은 종자면 "basic_a", 흙이면 "soil:earth" 처럼 앞에 soil: 이 붙어요.
## to_dict / from_dict 로 저장 구조를 처음부터 맞춰 둬요 (실제 저장 파일은 로드맵 Phase 8).

signal changed

const SEED_DIR := "res://data/seeds"
const SOIL_DIR := "res://data/soils"
const RULES_PATH := "res://data/rules/care_rules.tres"
const SOIL_PREFIX := "soil:"

var seeds := {}        # 종자 id -> 개수
var soils := {}        # 흙 id -> 개수
var flowers := {}      # 종자 id -> 수확한 꽃 개수
var discovered := {}   # 종자·흙 id -> true (도감)
var bloomed := {}      # 종자 id -> true (한 번이라도 피움)
var water := 0         # 물뿌리개에 남은 횟수
var selected: StringName = &""
var seed_defs := {}    # id -> SeedData
var soil_defs := {}    # id -> SoilData
var rules: CareRules


func _ready() -> void:
	_load_defs(SEED_DIR, seed_defs)
	_load_defs(SOIL_DIR, soil_defs)
	rules = load(RULES_PATH) as CareRules
	if rules == null:
		rules = CareRules.new()
	water = rules.watering_can_capacity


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


func get_def(id: StringName) -> SeedData:
	return seed_defs.get(id)


func get_soil(id: StringName) -> SoilData:
	return soil_defs.get(id)


## 블록 이름으로 흙 찾기 (화단의 처음 흙을 알아낼 때)
func soil_for_item(item_name: String) -> SoilData:
	for id in soil_defs:
		if (soil_defs[id] as SoilData).ground_item == item_name:
			return soil_defs[id]
	return soil_defs.get(&"barren")


# ---- 고른 아이템 ----

func selected_is_soil() -> bool:
	return String(selected).begins_with(SOIL_PREFIX)


func selected_soil_id() -> StringName:
	return StringName(String(selected).trim_prefix(SOIL_PREFIX)) if selected_is_soil() else &""


func selected_seed_id() -> StringName:
	return &"" if selected_is_soil() else selected


## 인벤토리 줄 순서: 종자들 → 흙들. 원소는 고르기용 키 (종자 id 또는 soil:흙id)
func owned_keys() -> Array:
	var keys: Array = []
	var s: Array = seeds.keys()
	s.sort()
	for id in s:
		if int(seeds[id]) > 0:
			keys.append(id)
	var so: Array = soils.keys()
	so.sort()
	for id in so:
		if int(soils[id]) > 0:
			keys.append(StringName(SOIL_PREFIX + String(id)))
	return keys


func count_of(key: StringName) -> int:
	var k := String(key)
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


# ---- 저장 구조 ----

func to_dict() -> Dictionary:
	return {
		"version": 2,
		"seeds": seeds.duplicate(),
		"soils": soils.duplicate(),
		"flowers": flowers.duplicate(),
		"discovered": discovered.keys(),
		"bloomed": bloomed.keys(),
		"water": water,
		"selected": String(selected),
	}


func from_dict(d: Dictionary) -> void:
	seeds = _int_dict(d.get("seeds", {}))
	soils = _int_dict(d.get("soils", {}))
	flowers = _int_dict(d.get("flowers", {}))
	discovered = {}
	for k in d.get("discovered", []):
		discovered[StringName(k)] = true
	bloomed = {}
	for k in d.get("bloomed", []):
		bloomed[StringName(k)] = true
	water = int(d.get("water", rules.watering_can_capacity if rules else 6))
	selected = StringName(d.get("selected", ""))
	changed.emit()


func _int_dict(src: Dictionary) -> Dictionary:
	var out := {}
	for k in src:
		out[StringName(k)] = int(src[k])
	return out
