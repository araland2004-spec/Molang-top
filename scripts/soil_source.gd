class_name SoilSource
extends Node3D
## 탐험하다 찾는 흙 더미. 상호작용하면 그 흙을 얻고, 다 캐면 잠시 뒤 다시 차요.
## 레벨 씬 SoilSources 아래에 scenes/soil_source.tscn 을 놓고 soil_id 를 정하세요.
## 다시 차는 시간은 게임 속 분 (main.gd 가 시계에 맞춰 advance_time / 아침에 skip_time 을 불러요).

const PALETTE := preload("res://assets/meshlib/nature_meshlib.tres")

@export var soil_id: StringName = &"earth"
## 다시 차기 전에 캘 수 있는 횟수
@export var charges := 2

var _left := 0
var _regrow := 0.0   # 다시 찰 때까지 남은 게임 속 분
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
	if _mound:
		var full := _left > 0
		_mound.scale = _mound.scale.lerp(Vector3.ONE if full else Vector3(0.6, 0.25, 0.6), delta * 6.0)
		_mound.position.y = sin(_t * 1.6) * 0.01


## 흐른 게임 속 시간(분)
func advance_time(minutes: float) -> void:
	if _left <= 0:
		_regrow -= minutes
		if _regrow <= 0.0:
			_regrow = 0.0
			_left = charges


## 잠든 동안 흐른 시간 (흙 더미는 잠든 사이에도 차요)
func skip_time(minutes: float) -> void:
	advance_time(minutes)


func interact_label(state: GameState) -> String:
	var soil := state.get_soil(soil_id)
	var nm := soil.display_name.split(" (")[0] if soil else String(soil_id)
	if _left <= 0:
		var mins := int(ceil(_regrow))
		var left_text := ("약 %d시간" % int(ceil(mins / 60.0))) if mins >= 60 else ("%d분" % mins)
		return "%s 더미 — 다시 차는 중 (%s)" % [nm, left_text]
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
		_regrow = state.rules.soil_source_regrow_minutes
	var soil := state.get_soil(soil_id)
	var nm := soil.display_name if soil else String(soil_id)
	return ("새 흙 발견! " if first else "") + "%s ×%d" % [nm, n]


func action_minutes(_state: GameState, cal: CalendarRules) -> int:
	return cal.minutes_gather


func to_dict() -> Dictionary:
	return {"left": _left, "regrow_min": _regrow}


func from_dict(d: Dictionary) -> void:
	_left = int(d.get("left", charges))
	# 예전 저장(실제 초 "regrow", 60초 = 지금 하루)은 게임 속 분으로 (1초 = 24분)
	_regrow = float(d["regrow_min"]) if d.has("regrow_min") else float(d.get("regrow", 0.0)) * 24.0
