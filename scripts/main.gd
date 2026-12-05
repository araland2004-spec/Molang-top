extends Node3D
## Flora Isle 프로토타입 메인.
## - 레벨: levels/start_settlement.tscn (에디터에서 GridMap 으로 직접 고치는 씬)
## - 탐험해서 종자를 줍고 → 화단에 심고 → 자라서 꽃이 피면 수확 (로드맵 Phase 2 첫 조각)
## - 구름: 하늘 높이 떠서 그림자만 지나가요.

const LEVEL_SCENE := "res://levels/start_settlement.tscn"
const WORLD_SCALE := 2.13
const CLOUDS := ["Cloud_Small_01", "Cloud_Medium_01", "Cloud_Large_01"]
const INTERACT_RANGE := 1.5

var lib := NatureLibrary.new()
var rng := RandomNumberGenerator.new()
var level: Level
var state: GameState
var player: Player
var camera_rig: CameraRig
var hud: Hud
var _clouds: Array[Node3D] = []
var _focus: Node3D


func _ready() -> void:
	rng.seed = 20261205
	_setup_input()
	_setup_environment()
	state = GameState.new()
	state.name = "GameState"
	add_child(state)

	var packed := load(LEVEL_SCENE) as PackedScene
	if packed == null:
		push_error("레벨을 불러오지 못했어요: " + LEVEL_SCENE)
		return
	level = packed.instantiate() as Level
	add_child(level)
	level.build_colliders()
	for n in get_tree().get_nodes_in_group("flower_plot"):
		n.call("setup", state)
	for n in get_tree().get_nodes_in_group("soil_source"):
		n.call("setup", state)
	_build_ocean()

	if lib.load_library():
		_spawn_clouds()
	_spawn_player()
	hud = Hud.new()
	hud.name = "Hud"
	add_child(hud)
	hud.setup(self, state, player, camera_rig)
	hud.interact_pressed.connect(_on_interact)
	state.changed.connect(hud.refresh_inventory)
	hud.refresh_inventory()
	hud.toast("척박한 땅… 어딘가에 종자와 흙이 있을지도 몰라요")


func _exit_tree() -> void:
	lib.dispose()


func _process(delta: float) -> void:
	for cloud in _clouds:
		cloud.position.x += delta * 0.8
		if cloud.position.x > 45.0:
			cloud.position.x -= 90.0
	_update_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		_on_interact()
	elif event.is_action_pressed("next_seed"):
		state.select_cycle()
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).physical_keycode
		if k >= KEY_1 and k <= KEY_9:
			var keys := state.owned_keys()
			var i := k - KEY_1
			if i < keys.size():
				state.select(keys[i])


## 가장 가까운 상호작용 대상(화단·종자) 고르기
func _update_focus() -> void:
	if player == null:
		return
	var best: Node3D = null
	var best_d := INTERACT_RANGE
	var p := player.global_position
	for n in get_tree().get_nodes_in_group("interactable"):
		var node := n as Node3D
		if node == null or not node.is_inside_tree():
			continue
		var d := Vector2(node.global_position.x - p.x, node.global_position.z - p.z).length()
		if d < best_d:
			best_d = d
			best = node
	_focus = best
	if best == null:
		hud.set_prompt("", false)
	else:
		hud.set_prompt(best.call("interact_label", state), best.call("can_interact", state))
		hud.set_marker(best.global_position)


func _on_interact() -> void:
	if _focus == null or not is_instance_valid(_focus):
		return
	if not _focus.call("can_interact", state):
		return
	var msg: String = _focus.call("interact", state)
	if msg != "":
		hud.toast(msg)


# ---------------- 입력 ----------------

func _setup_input() -> void:
	_add_keys("move_forward", [KEY_W, KEY_UP])
	_add_keys("move_back", [KEY_S, KEY_DOWN])
	_add_keys("move_left", [KEY_A, KEY_LEFT])
	_add_keys("move_right", [KEY_D, KEY_RIGHT])
	_add_keys("sprint", [KEY_SHIFT])
	_add_keys("cam_left", [KEY_Q])
	_add_keys("cam_right", [KEY_E])
	_add_keys("interact", [KEY_SPACE, KEY_F, KEY_ENTER])
	_add_keys("next_seed", [KEY_TAB, KEY_R])
	_add_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_add_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_add_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_add_axis("move_back", JOY_AXIS_LEFT_Y, 1.0)
	_add_button("interact", JOY_BUTTON_A)
	_add_button("next_seed", JOY_BUTTON_Y)


func _add_keys(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _add_axis(action: String, axis: JoyAxis, value: float) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)


func _add_button(action: String, button: JoyButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


# ---------------- 환경 ----------------

func _setup_environment() -> void:
	# 세계관 v0.2: 유백색·회색의 척박한 시작, 서정적인 안개와 자연광
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.6, 0.72, 0.84)
	sky_mat.sky_horizon_color = Color(0.88, 0.9, 0.9)
	sky_mat.ground_horizon_color = Color(0.88, 0.9, 0.9)
	sky_mat.ground_bottom_color = Color(0.55, 0.65, 0.7)
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# 하늘색 환경광은 땅을 푸르게 물들여서, 중립에 가까운 색을 써요
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.88, 0.88, 0.9)
	env.ambient_light_energy = 0.24
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	# 에셋 아틀라스 원래 색에 가깝게 맞춘 값 (스크린샷으로 비교해서 정함)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.15
	env.fog_enabled = true
	env.fog_light_color = Color(0.86, 0.88, 0.88)
	env.fog_density = 0.012
	env.fog_sky_affect = 0.4
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.85
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_color = Color(1.0, 0.96, 0.9)
	sun.light_energy = 0.4
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	sun.shadow_opacity = 0.7
	add_child(sun)


func _build_ocean() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.6, 0.66)
	mat.roughness = 0.3
	var mi := MeshInstance3D.new()
	mi.name = "Ocean"
	mi.mesh = plane
	mi.material_override = mat
	mi.position.y = -1.05   # 물 블록(y=-2 칸) 윗면 바로 아래
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _spawn_clouds() -> void:
	var holder := Node3D.new()
	holder.name = "Clouds"
	add_child(holder)
	for i in 7:
		var cloud := lib.instantiate_node(CLOUDS[i % CLOUDS.size()])
		if cloud == null:
			continue
		cloud.scale *= WORLD_SCALE * rng.randf_range(1.2, 1.8)
		cloud.position = Vector3(rng.randf_range(-45, 45), rng.randf_range(20, 24), rng.randf_range(-25, 25))
		_shadow_only(cloud)
		holder.add_child(cloud)
		_clouds.append(cloud)


func _shadow_only(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for child in n.get_children():
		_shadow_only(child)


func _spawn_player() -> void:
	player = Player.new()
	player.name = "Player"
	add_child(player)
	player.global_position = level.get_spawn()

	camera_rig = CameraRig.new()
	camera_rig.name = "CameraRig"
	camera_rig.target = player
	add_child(camera_rig)
	player.camera_rig = camera_rig
