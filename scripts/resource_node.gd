class_name ResourceNode
extends Node3D
## 줍고·치우고·캐는 것 (Activities 가 만들어요)
##  kind = "forage"  — 돌 틈 이끼·조약돌·섬유·꼬투리: 손으로 줍기, 매일 새 자리에 생겨요
##  kind = "debris"  — 잔해 더미: 괭이·삽·곡괭이로 두 번 쳐서 치우기 (개간). 큰 잔해(big)는 곡괭이로
##  kind = "ore"     — 광석 바위: 곡괭이로 세 번. 며칠 뒤 다시 생겨요
## 나오는 것은 DROPS (임시값). 모양은 팔레트 블록·돌 메시를 빌려 써요.

const PALETTE := preload("res://assets/meshlib/nature_meshlib.tres")
const DROPS := {
	"forage:pebble": [["pebble", 1, 2, 1.0]],
	"forage:moss": [["moss", 1, 2, 1.0]],
	"forage:fiber": [["fiber", 1, 2, 1.0]],
	"forage:seedpod": [["seedpod", 1, 1, 1.0]],
	"debris:small": [["pebble", 1, 3, 1.0], ["fiber", 1, 1, 0.25], ["seedpod", 1, 1, 0.15], ["old_shard", 1, 1, 0.12]],
	"debris:big": [["pebble", 2, 4, 1.0], ["coal", 1, 2, 0.35], ["old_shard", 1, 1, 0.2]],
	"ore:coal": [["coal", 1, 3, 1.0], ["pebble", 1, 2, 0.5]],
	"ore:yellow": [["yellow_crystal", 1, 2, 1.0], ["pebble", 1, 1, 0.4]],
	"ore:red": [["red_crystal", 1, 2, 1.0], ["coal", 1, 1, 0.3]],
	"ore:cyan": [["cyan_crystal", 1, 1, 1.0], ["pebble", 1, 2, 0.5]],
}
const ORE_MESH := {"coal": "Block_Coal_Nodules_01", "yellow": "Block_Stone_YellowOre_01", "red": "Block_Stone_RedOre_01", "cyan": "Block_Stone_CyanOre_01"}
const FORAGE_COLOR := {"pebble": Color(0.75, 0.73, 0.68), "moss": Color(0.45, 0.68, 0.38), "fiber": Color(0.86, 0.76, 0.55), "seedpod": Color(0.7, 0.52, 0.34)}

@export var node_id := ""
@export var kind := "forage"
@export var variant := "pebble"

var hits_left := 1
var _model: Node3D


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("resource_node")
	hits_left = {"forage": 1, "debris": 3 if variant == "big" else 2, "ore": 3}.get(kind, 1)
	_model = Node3D.new()
	add_child(_model)
	match kind:
		"forage":
			_build_forage()
		"debris":
			_build_debris()
		"ore":
			_build_ore()


func _mesh(item: String, pos: Vector3, s: float, rot := 0.0, sink := 0.33) -> void:
	var id := PALETTE.find_item_by_name(item)
	if id < 0:
		return
	var mesh := PALETTE.get_item_mesh(id)
	var ixf := PALETTE.get_item_mesh_transform(id)
	var aabb := ixf * mesh.get_aabb()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var b := Basis(Vector3.UP, rot).scaled(Vector3.ONE * s)
	mi.transform = Transform3D(b, pos) * Transform3D(Basis(), Vector3(0, -aabb.position.y - aabb.size.y * sink, 0)) * ixf
	_model.add_child(mi)


func _build_forage() -> void:
	var r := randf() * TAU
	var c: Color = FORAGE_COLOR.get(variant, Color.WHITE)
	match variant:
		"pebble":
			_mesh("Rock_Gray_04", Vector3.ZERO, 0.28, r)
			_mesh("Rock_WarmGray_05", Vector3(0.18, 0, 0.1), 0.22, r + 1.0)
		"moss":
			_mesh("Rock_Gray_05", Vector3.ZERO, 0.42, r)
			_blob(Vector3(0, 0.16, 0), 0.13, c)
		"fiber":
			_blob(Vector3(0, 0.05, 0), 0.12, c, Vector3(1.6, 0.4, 0.8))
		"seedpod":
			_blob(Vector3(0, 0.08, 0), 0.09, c, Vector3(0.8, 1.0, 1.4))
	var gl := Fx.make_glimmer(c.lightened(0.4), 5, 0.25)
	gl.position.y = 0.2
	add_child(gl)


func _build_debris() -> void:
	var big := variant == "big"
	var r := randf() * TAU
	_mesh("Block_StoneBrick_0%d" % (1 + randi() % 3), Vector3(0, 0, 0), 0.5 if big else 0.34, r, 0.4)
	_mesh("Rock_WarmGray_0%d" % (1 + randi() % 5), Vector3(0.22, 0, 0.12), 0.45 if big else 0.32, r + 2.0)
	_mesh("Rock_Gray_0%d" % (1 + randi() % 5), Vector3(-0.2, 0, -0.1), 0.4 if big else 0.28, r + 4.0)
	if big:
		_mesh("Rock_Boulder_Gray_0%d" % (1 + randi() % 4), Vector3(0.05, 0, -0.2), 0.55, r + 1.0)


func _build_ore() -> void:
	var r := randf() * TAU
	_mesh(ORE_MESH.get(variant, "Block_Coal_Nodules_01"), Vector3.ZERO, 0.62, r, 0.3)
	_mesh("Rock_Gray_0%d" % (1 + randi() % 5), Vector3(0.3, 0, 0.15), 0.3, r + 2.0)


func _blob(pos: Vector3, rad: float, c: Color, sc := Vector3.ONE) -> void:
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = rad
	sph.height = rad * 2.0
	sph.radial_segments = 8
	sph.rings = 4
	mi.mesh = sph
	mi.scale = sc
	mi.position = pos
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	mi.material_override = m
	_model.add_child(mi)


func needed_tool() -> String:
	match kind:
		"ore":
			return "pickaxe"
		"debris":
			return "pickaxe" if variant == "big" else "any"
	return ""


func _has_tool(state: GameState) -> bool:
	var need := needed_tool()
	if need == "":
		return true
	var t := state.selected_tool()
	if need == "any":
		return t in ["hoe", "shovel", "pickaxe"]
	return t == need


func interact_label(state: GameState) -> String:
	match kind:
		"forage":
			return "줍기: %s" % state.item_name(DROPS["forage:" + variant][0][0])
		"debris":
			if not _has_tool(state):
				return "큰 잔해 — 곡괭이가 필요해요" if variant == "big" else "잔해 — 괭이·삽을 들고 치워요"
			return "잔해 치우기 (%d번 더)" % hits_left
		"ore":
			if not _has_tool(state):
				return "광석 — 곡괭이를 들고 캐요"
			return "캐기 (%d번 더)" % hits_left
	return ""


func can_interact(state: GameState) -> bool:
	return _has_tool(state)


func action_minutes(_state, _rules = null) -> int:
	return {"forage": 5, "debris": 10, "ore": 15}.get(kind, 5)


## 한 번 치기 / 줍기 → {"msg", "done", "drops": {id: n}}
func hit(state: GameState) -> Dictionary:
	if not _has_tool(state):
		return {"msg": ""}
	# 이미 다 친 것(사라지는 0.2초 동안 같은 프레임에 또 눌림)은 다시 나오지 않게
	if hits_left <= 0:
		return {"msg": ""}
	hits_left -= 1
	if hits_left > 0:
		var tw := create_tween()
		_model.position = Vector3(0.06, 0, 0)
		tw.tween_property(_model, "position", Vector3.ZERO, 0.18).set_trans(Tween.TRANS_ELASTIC)
		Fx.burst(get_parent(), global_position + Vector3(0, 0.3, 0), "dust", 0.7)
		Sfx.play("soil_land", 1.2)
		return {"msg": "", "done": false}
	var drops := {}
	for d in DROPS.get("%s:%s" % [kind, variant], []):
		if randf() <= float(d[3]):
			var n := randi_range(int(d[1]), int(d[2]))
			if n > 0:
				drops[d[0]] = int(drops.get(d[0], 0)) + n
				state.add_item(String(d[0]), n)
	var parts := PackedStringArray()
	for k in drops:
		parts.append("%s %d" % [state.item_name(k), drops[k]])
	Fx.burst(get_parent(), global_position + Vector3(0, 0.3, 0), "dirt" if kind != "forage" else "sparkle", 1.0)
	Sfx.play("gather" if kind != "forage" else "pickup")
	if not parts.is_empty():
		Fx.float_text(get_parent(), global_position + Vector3(0, 0.9, 0), "+" + ", ".join(parts), Color(1, 0.95, 0.8))
	var tw2 := create_tween()
	tw2.tween_property(_model, "scale", Vector3.ONE * 0.01, 0.2)
	tw2.tween_callback(queue_free)
	remove_from_group("interactable")
	var verb: String = {"forage": "주웠어요", "debris": "치웠어요", "ore": "캤어요"}.get(kind, "")
	return {"msg": ("%s — %s" % [verb, ", ".join(parts)]) if not parts.is_empty() else verb, "done": true, "drops": drops}


func interact(state: GameState) -> String:
	return String(hit(state).get("msg", ""))
