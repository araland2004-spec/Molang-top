class_name SoilSource
extends Node3D
## 탐험하다 찾는 흙 더미. 상호작용하면 그 흙을 얻고, 다 캐면 잠시 뒤 다시 차요.
## 레벨 씬 SoilSources 아래에 scenes/soil_source.tscn 을 놓고 soil_id 를 정하세요.

const PALETTE := preload("res://assets/meshlib/nature_meshlib.tres")

@export var soil_id: StringName = &"earth"
## 다시 차기 전에 캘 수 있는 횟수
@export var charges := 2

var _left := 0
var _regrow := 0.0
var _mound: Node3D
var _state: GameState
var _t := 0.0


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("soil_source")
	_left = charges


func setup(state: GameState) -> void:
	_state = state
	var soil := state.get_soil(soil_id)
	_mound = Node3D.new()
	add_child(_mound)
	if soil:
		var id := PALETTE.find_item_by_name(soil.ground_item)
		if id >= 0:
			# 땅에서 반쯤 솟은 흙 덩이 3개
			for i in 3:
				var mi := MeshInstance3D.new()
				mi.mesh = PALETTE.get_item_mesh(id)
				var t := PALETTE.get_item_mesh_transform(id)
				var s: float = t.basis.x.length() * ([0.42, 0.32, 0.26][i] as float)
				mi.scale = Vector3.ONE * s
				mi.position = [Vector3(0, 0, 0), Vector3(0.26, 0, 0.12), Vector3(-0.18, 0, 0.22)][i]
				mi.rotation = Vector3(0.15 * i, randf() * TAU, -0.1 * i)
				_mound.add_child(mi)


func _process(delta: float) -> void:
	_t += delta
	if _left <= 0:
		_regrow -= delta
		if _regrow <= 0.0:
			_left = charges
	if _mound:
		var full := _left > 0
		_mound.scale = _mound.scale.lerp(Vector3.ONE if full else Vector3(0.6, 0.25, 0.6), delta * 6.0)
		_mound.position.y = sin(_t * 1.6) * 0.01


func interact_label(state: GameState) -> String:
	var soil := state.get_soil(soil_id)
	var nm := soil.display_name.split(" (")[0] if soil else String(soil_id)
	if _left <= 0:
		return "%s 더미 — 다시 차는 중 (%d초)" % [nm, int(ceil(_regrow))]
	return "흙 퍼 담기: %s" % nm


func can_interact(_s: GameState) -> bool:
	return _left > 0


func interact(state: GameState) -> String:
	if _left <= 0:
		return ""
	_left -= 1
	var n := state.rules.soil_per_gather
	var first := not state.discovered.has(StringName(GameState.SOIL_PREFIX + String(soil_id)))
	state.add_soil(soil_id, n)
	if _left <= 0:
		_regrow = state.rules.soil_source_regrow_seconds
	var soil := state.get_soil(soil_id)
	var nm := soil.display_name if soil else String(soil_id)
	return ("새 흙 발견! " if first else "") + "%s ×%d" % [nm, n]


func action_minutes(_state: GameState, cal: CalendarRules) -> int:
	return cal.minutes_gather


func to_dict() -> Dictionary:
	return {"left": _left, "regrow": _regrow}


func from_dict(d: Dictionary) -> void:
	_left = int(d.get("left", charges))
	_regrow = float(d.get("regrow", 0.0))
