class_name GameState
extends Node
## 플레이 진행 상태: 종자·꽃 인벤토리, 발견한 종자(첫 식물 도감), 고른 종자.
## to_dict / from_dict 로 저장 구조를 처음부터 맞춰 둬요 (실제 저장 파일은 로드맵 Phase 8).

signal changed

const SEED_DIR := "res://data/seeds"

var seeds := {}        # 종자 id -> 개수
var flowers := {}      # 종자 id -> 수확한 꽃 개수
var discovered := {}   # 종자 id -> true (도감)
var bloomed := {}      # 종자 id -> true (한 번이라도 피움)
var selected: StringName = &""
var seed_defs := {}    # 종자 id -> SeedData


func _ready() -> void:
	_load_seed_defs()


func _load_seed_defs() -> void:
	var dir := DirAccess.open(SEED_DIR)
	if dir == null:
		push_error("종자 데이터 폴더가 없어요: " + SEED_DIR)
		return
	for f in dir.get_files():
		# 웹·내보내기에선 .tres 가 .tres.remap 으로 바뀌어 보일 수 있어요
		var file := f.trim_suffix(".remap")
		if not file.ends_with(".tres"):
			continue
		var data := load(SEED_DIR + "/" + file) as SeedData
		if data and data.id != &"":
			seed_defs[data.id] = data


func get_def(id: StringName) -> SeedData:
	return seed_defs.get(id)


func add_seeds(id: StringName, n: int) -> void:
	seeds[id] = int(seeds.get(id, 0)) + n
	discovered[id] = true
	if selected == &"" or int(seeds.get(selected, 0)) <= 0:
		selected = id
	changed.emit()


func take_seed(id: StringName) -> bool:
	if int(seeds.get(id, 0)) <= 0:
		return false
	seeds[id] = int(seeds[id]) - 1
	if int(seeds[id]) <= 0:
		seeds.erase(id)
		_select_next()
	changed.emit()
	return true


func add_flowers(id: StringName, n: int) -> void:
	flowers[id] = int(flowers.get(id, 0)) + n
	bloomed[id] = true
	changed.emit()


func select(id: StringName) -> void:
	if int(seeds.get(id, 0)) > 0:
		selected = id
		changed.emit()


func select_cycle() -> void:
	var ids := owned_seed_ids()
	if ids.is_empty():
		return
	var i := ids.find(selected)
	selected = ids[(i + 1) % ids.size()]
	changed.emit()


func owned_seed_ids() -> Array:
	var ids: Array = []
	for id in seeds:
		if int(seeds[id]) > 0:
			ids.append(id)
	ids.sort()
	return ids


func _select_next() -> void:
	var ids := owned_seed_ids()
	selected = ids[0] if not ids.is_empty() else &""


func to_dict() -> Dictionary:
	return {
		"version": 1,
		"seeds": seeds.duplicate(),
		"flowers": flowers.duplicate(),
		"discovered": discovered.keys(),
		"bloomed": bloomed.keys(),
		"selected": String(selected),
	}


func from_dict(d: Dictionary) -> void:
	seeds = {}
	for k in d.get("seeds", {}):
		seeds[StringName(k)] = int(d["seeds"][k])
	flowers = {}
	for k in d.get("flowers", {}):
		flowers[StringName(k)] = int(d["flowers"][k])
	discovered = {}
	for k in d.get("discovered", []):
		discovered[StringName(k)] = true
	bloomed = {}
	for k in d.get("bloomed", []):
		bloomed[StringName(k)] = true
	selected = StringName(d.get("selected", ""))
	changed.emit()
