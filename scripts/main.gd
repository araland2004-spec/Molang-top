extends Node3D
## 몰랑팝 홈 화면: 하늘에 뜬 작은 블록 섬 하나 + 도감에 모은 몰랑이들이 통통 돌아다녀요.
## 아래: 스테이지 · 무한 모드 · 오늘의 판, 메뉴(도감 · 랭킹 · 상점 · 퀘스트 · 음악). 집·꾸미기는 뺐어요.
## 섬을 한 손가락으로 밀면 빙글 돌고, 두 손가락으로 벌리면 커져요. 몰랑이를 누르면 폴짝.

const Synth := preload("res://scripts/synth.gd")
const HomeMolang := preload("res://scripts/home_molang.gd")
const HomeMenus := preload("res://scripts/home_menus.gd")
const GameCore := preload("res://scripts/game_core.gd")

const FLOOR_TOP := 1.0
const ZOOM_MIN := 11.0      # [사용자 요청 2026-12-09] 섬을 더 가깝게 볼 수 있게 (예전 16)
const ZOOM_MAX := 60.0
const BLOCK_DIR := "res://assets/blocks/"
const GRASS := ["Block_Grass_01", "Block_Grass_02", "Block_Grass_03_flower"]
const UNDER := ["Block_Soil_Dark_01", "Block_Dirt_Stony_01", "Block_Stone_Slate_01"]
const SKY := [[0, "#0b1030", "#25305a"], [4.5, "#141a44", "#3a3a6a"], [6, "#4a5a9a", "#f0a888"], [7.5, "#86b4e2", "#f8d8b8"], [10, "#7ec0f0", "#d4ecfb"],
	[13, "#5aaef0", "#c4e6fb"], [16, "#78b6ea", "#e4eefa"], [17.8, "#6a70b0", "#f6a878"], [19, "#3a3a78", "#c87890"], [20.5, "#18204a", "#3a4070"], [24, "#0b1030", "#25305a"]]

const C_INK := Color("#E9F2EE")
const C_CREAM := Color(0.047, 0.137, 0.149, 0.94)
const C_YELLOW := Color("#FFC171")
const C_VIOLET := Color("#B9A2FF")
const C_SUB := Color(0.624, 0.737, 0.714)
const HUD_COL_W := 608.0
const PIXEL_ROWS := 180.0
const StageCard := preload("res://scripts/ui/stage_card.gd")
const STAGE_ITEMS := [["shake", "흔들기", "item_shake"], ["undo", "되돌리기", "item_undo"], ["hammer", "뿅망치", "item_hammer"],
	["tilt", "기울이기", "tilt_right"], ["x2", "×2", "item_x2star"]]

var blocks := {}           # 블록 이름 → 모델 (복제해서 씀)
var land_root: Node3D
var mol_root: Node3D
var molangs: Array = []
var sun: DirectionalLight3D
var sun_far: DirectionalLight3D
var fill: DirectionalLight3D
var rim: DirectionalLight3D
var env: Environment
var cam: Camera3D
var pivot := Vector3(0.0, FLOOR_TOP, 0.0)
var yaw := deg_to_rad(45.0)
var pitch := deg_to_rad(-30.0)
var zoom := 27.0
var idle_t := 0.0
var touches := {}
var gesture_dist := 0.0
var tap_travel := 0.0
var tap_multi := false
var input_guard := 0.0
var debug_hour := -1.0

var sky_grad: Gradient
var stars: Array = []
var _stars_off := false
var _stars_vs := Vector2.ZERO
var snow: CPUParticles2D
var pixel_fx: MeshInstance3D
var pixel_mat: ShaderMaterial
static var _blob_mat: StandardMaterial3D
static var _blob_mesh: QuadMesh

var synth: Node
var menus: HomeMenus
var island_home
var ui_root: Control
var hud_blocks: Array[Control] = []
var hud_groups: Array = []
var hud_bot: Control
var name_label: Label
var dex_label: Label
var jelly_btn: Button
var shared_top:=Control.new()
var shared_dock:=HBoxContainer.new()
var daily_btn: Button
var daily_title: Label
var daily_sub: Label
var empty_hint: Label
var toast_label: Label
var home_hint_active := false
var toast_t := 0.0
var hud_t := 0.0
var shop_panel: Control
# 시안 구조: 도감·랭킹·상점·퀘스트는 아래 탭으로 바뀌는 「페이지」 (홈 가운데가 페이지로 바뀌고 탭은 그대로)
var page_tab := ""
var dock_btns := {}
var logo_node: Control
var farm_btn: Button
var farm_bar: Button      # 「젤리 모으기」 막대 (스위치 farm_bar, scripts/ui/farm_bar.gd)
var crow_node: Control
var stage_pop: Control
var stage_pick := {}
var _gem_tex: Texture2D
var avatar_icon: Control
const MolIcon := preload("res://scripts/ui/mol_icon.gd")
const JellyShort := preload("res://scripts/ui/jelly_short.gd")      # 젤리 모자랄 때 「어디서 버나요」 (F4, 스위치 jelly_where)


func _ready() -> void:
	get_viewport().gui_disable_input = true
	get_tree().create_timer(0.35).timeout.connect(func(): get_viewport().gui_disable_input = false)
	input_guard = 0.35
	Bgm.unlocked.connect(func(nm: String): _toast("새 음악이 열렸어요: " + nm))
	Bgm.set_scene("home")
	if OS.has_feature("web") and str(JavaScriptBridge.eval("location.hash")) in ["#bench", "#benchgd"]:      # #benchgd = 판 물리 C++ 끄고 비교
		_go_game.call_deferred("endless")
		return
	_build_world()
	# 지난번에 본 칸까지는 바로 놓고, 그 뒤로 늘어난 칸은 홈에서 쏙 올라오게
	var seen := int(Save.d.get("land_seen", 0))
	var want := _land_count_for(_mol_list_count())
	_grow_land_to(mini(seen, want) if seen > 0 else want)
	zoom = _cam_zoom_for_land()
	_build_sky()
	if Save.feat("voxel_clouds", true):      # [사용자 요청 2026-12-09] 섬 뒤 하늘에 블록 에셋 모양의 반투명 구름
		var vc := preload("res://scripts/voxel_clouds.gd").new()
		add_child(vc)
		vc.setup(self)
		_vclouds = vc
	_build_hud()
	_apply_theme.call_deferred()
	synth = Synth.new()
	add_child(synth)
	menus = HomeMenus.new()
	add_child(menus)
	menus.setup(self, ui_root)
	island_home = preload("res://scripts/ui/island_home.gd").new()
	ui_root.get_parent().add_child(island_home)
	ui_root.get_parent().move_child(island_home, ui_root.get_index())
	island_home.setup(self)
	hud_blocks.append(island_home)
	if Save.Story.on():
		marks = preload("res://scripts/ui/mol_marks.gd").new()
		add_child(marks)
		marks.setup(self)
	spawn_molangs()
	refresh_names()
	_restore_view()
	_update_camera()
	_update_mood()
	refresh_ui()
	_check_update()
	if preload("res://scripts/ui/first_coach.gd").on():      # 처음 30분 손가락 안내 (로드맵 F7, 스위치 first_coach)
		var coach = preload("res://scripts/ui/first_coach.gd").new()
		add_child(coach)
		coach.setup(self)
	preload("res://scripts/ui/back_tidy.gd").attach(self)      # 창과 겹치는 홈 줄은 창이 떠 있는 동안 쉬어요 (스위치 back_tidy)
	if Save.Story.cine_due():      # 맨 처음 한 번: 산호가 연구소를 깨고 몰랑이가 팡 (스위치 intro_cine)
		cine = preload("res://scripts/ui/intro_cine.gd").open(self)
	if Save.home_popup == "stage":
		Save.home_popup = ""
		open_stage_popup.call_deferred(mini(int(Save.d.get("prog", 0)), maxi(0, Save.data.get("stages", []).size() - 1)), "")      # 다 깨면 마지막 단계 (PR #4 옮김 — 199 면 50단계 다 깬 뒤 범위 밖)
	else:
		_greet.call_deferred()


var hud_layer: CanvasLayer      # 홈 버튼들이 있는 층
var marks: CanvasLayer          # 몰랑이 머리 위 표시 (scripts/ui/mol_marks.gd)
var cine: CanvasLayer      # 떠 있는 첫 영상


## 설정 「처음 이야기 다시 보기」
func replay_cine() -> void:
	if is_instance_valid(cine):
		return
	menus.close_sheet()
	cine = preload("res://scripts/ui/intro_cine.gd").open(self)


func _greet() -> void:
	if is_instance_valid(cine):
		await cine.done
	await get_tree().create_timer(0.4).timeout
	var fm: String = await Save.league.process_pending()      # 친구 초대 링크로 들어왔으면 친구 추가
	if fm != "":
		_toast(fm)
	if menus.run_onboarding():
		return
	if page_tab != "" or is_instance_valid(stage_pop) or is_instance_valid(menus.sheet):      # 켜지는 사이 벌써 다른 창을 열었으면 그 위·아래로 겹쳐 띄우지 않고 다음에 홈에 올 때 (12-19)
		return
	if Save.d.get("gem_note") is Dictionary:      # 가지고 있던 보석을 젤리로 바꿨다고 한 번 알려요
		var gn: Dictionary = Save.d["gem_note"]
		Save.d.erase("gem_note")
		Save.save()
		menus.say(Save.Story.rec("gem", ["이제 보석은 쓰지 않아요.", "가지고 있던 보석 %s개를 젤리 %s개로 바꿔 넣었어요!" % [_comma(int(gn.get("n", 0))), _comma(int(gn.get("j", 0)))]], {"n": _comma(int(gn.get("n", 0))), "j": _comma(int(gn.get("j", 0)))}), func(): pass)
		return
	if int(Save.d.get("gbox_note", 0)) > 0 and Save.econ2():      # 하던 사람에게 새 경제를 한 번 알려요
		var gb := int(Save.d["gbox_note"])
		Save.d.erase("gbox_note")
		Save.save()
		menus.say(Save.Story.rec("econ", ["이제 젤리는 친구를 키우는 데 써요.\n레벨을 올리고, 섬을 살리고, 새 섬을 열어 봐요!", "상자는 날마다 선물로 와요.\n먼저 %d개를 넣어 뒀어요. 상점에서 열어 봐요!" % gb], {"n": gb}), func(): pass)
		return
	var want = Save.next_card      # 결과 카드에서 「키우기」를 눌러 왔으면 그 친구 카드로
	Save.next_card = null
	if want != null:      # 직접 누른 친구가 먼저 (예전부터 기다리던 데려오기 카드가 대신 열리던 것, 12-19 QA). 데려오기는 다음에 홈에 올 때
		preload("res://scripts/ui/grow_pick.gd").open(self, want)
		return
	if preload("res://scripts/ui/offline_popup.gd").try_show(self, menus):
		return
	var pending := Save.Grow.waiting()
	var deferred:bool = str(pending) == Save.d.get("defer_group","")
	if pending.size() > 1 and not deferred:
		menus.welcome_group()
		return
	var came: int = Save.Grow.bring_ready()      # 바가 다 찬 아이가 있으면 바로 데려오기 카드
	if came > 0 and not deferred and menus.MolCard.on():
		menus.MolCard.open(self, came, menus.close_sheet, Save.feat("bring_go"))
		return
	if menus.show_shiny_news():
		return
	if menus.show_league_result():
		return
	if check_isle_news():      # 분화 섬이 새로 열렸으면 (예전 저장에서 이미 레벨이 찬 경우도 여기서 한 번)
		return
	if _show_ready():      # 반짝이는 아이가 있으면 앞으로
		return
	menus.quest_greet()


# ───────────────────────── 세상 ─────────────────────────

func _build_world() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.9, 0.9, 1.0)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.9
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_hdr_threshold = 1.5
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 100, 0)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.6
	sun.shadow_blur = 1.6
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.directional_shadow_max_distance = 30.0
	add_child(sun)
	sun_far = DirectionalLight3D.new()      # 새 홈 맵 뒤쪽 먼 바위만 비추는, 그림자 없는 같은 해 (먼 바위는 그림자 계산을 안 해요)
	sun_far.light_cull_mask = SHOW.D1_FAR_LAYER
	sun_far.visible = false
	add_child(sun_far)
	sun.light_cull_mask &= ~SHOW.D1_FAR_LAYER
	fill = DirectionalLight3D.new()
	fill.light_color = Color(0.62, 0.84, 0.9)
	fill.light_energy = 0.25
	fill.light_specular = 0.0
	add_child(fill)
	rim = DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, -135, 0)
	rim.light_color = Color(1.0, 0.9, 0.78)
	rim.light_energy = 0.35
	add_child(rim)
	cam = Camera3D.new()
	cam.near = 0.05
	cam.far = 200.0
	add_child(cam)
	cam.make_current()
	_setup_pixel_art()
	land_root = Node3D.new()
	add_child(land_root)
	mol_root = Node3D.new()
	add_child(mol_root)


func _block(name: String) -> Node3D:
	if not blocks.has(name):
		var ps := load(BLOCK_DIR + name + ".glb") as PackedScene
		if ps == null:
			return null
		var r := ps.instantiate() as Node3D
		_pixel(r)
		blocks[name] = r
	return (blocks[name] as Node3D).duplicate() as Node3D


# ───────────────────────── 흰 산호 섬 (스위치 coral_island) ─────────────────────────
## 세계관(흰 요람 위 이끼·뿌리 섬)에 맞춘 섬: 흰 산호 기둥 + 이끼 윗면, 뒤쪽으로 갈수록 한 층씩 높아지는 계단식 땅,
## 층 사이 계단, 뒤쪽에 흰 돔(흰 요람) 조각과 산호 가지. 그림 파일 없이 상자·공으로 지어요 — 흰 블록·계단 에셋이 들어오면 _put_coral 의 상자만 바꾸면 돼요.
const DOME_CELL := Vector2i(-1, -1)
var land_top := {}                 # Vector2i → 그 칸 윗면 높이 (FLOOR_TOP 기준 +0 / +0.5 계단 / +1 / +2)
var walk_cells: Array[Vector2i] = []      # 몰랑이가 다니는 칸 (돔·산호 가지 칸 빼고)
var decor_root: Node3D
var _coral_mats := {}
var _coral_box: BoxMesh
static var _h_noise: FastNoiseLite


func coral_on() -> bool:
	return Save.feat("coral_island", true)


## 칸의 층 (0·1·2). 카메라에서 먼 뒤쪽(-x, -z)일수록 높아서 앞을 가리지 않아요. 돔 둘레 3×3 은 늘 1층
static func _cell_level(c: Vector2i) -> int:
	if absi(c.x - DOME_CELL.x) <= 1 and absi(c.y - DOME_CELL.y) <= 1:
		return 1
	if _h_noise == null:
		_h_noise = FastNoiseLite.new()
		_h_noise.seed = 23
		_h_noise.frequency = 0.17
	var s := -float(c.x + c.y) * 0.2 + _h_noise.get_noise_2d(c.x, c.y) * 1.1
	return 2 if s > 1.15 else (1 if s > 0.42 else 0)


## 이 칸에 계단을 놓을 방향 (한 층 높은 이웃 쪽). 없으면 ZERO. 낮은 칸 둘 중 하나쯤만
func _stair_dir(c: Vector2i) -> Vector2i:
	if absi(hash(c * 131)) % 2 != 0:
		return Vector2i.ZERO
	var lv := _cell_level(c)
	for d in [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1)]:
		if land_set.has(c + d) and _cell_level(c + d) == lv + 1:
			return d
	return Vector2i.ZERO


## (x, z) 자리의 땅 높이 — 몰랑이가 딛는 높이
func ground_y(x: float, z: float) -> float:
	var sk := _show_kind(isle)
	if sk != "":
		var h := SHOW.height(sk, Vector2(x, z), 0.0)
		if h != -INF:
			return h
	return FLOOR_TOP + float(land_top.get(Vector2i(roundi(x), roundi(z)), 0.0))


func _coral_mat(mossy: bool) -> ShaderMaterial:
	if not _coral_mats.has(mossy):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/coral_block.gdshader")
		m.set_shader_parameter("moss", 1.0 if mossy else 0.0)
		_coral_mats[mossy] = m
	return _coral_mats[mossy]


func _coral_piece(size: Vector3, pos: Vector3, mossy: bool) -> MeshInstance3D:
	if _coral_box == null:
		_coral_box = BoxMesh.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _coral_box
	mi.scale = size
	mi.position = pos
	mi.material_override = _coral_mat(mossy)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	land_root.add_child(mi)
	return mi


## 칸 하나: 흰 산호 기둥(층 + 아래 깊이를 상자 하나로) + 계단 칸이면 두 단
func _put_coral(c: Vector2i, fresh: bool, idx: int) -> void:
	var lv := _cell_level(c)
	var k := float(_col_depth(c)) + lv
	var sd := _stair_dir(c)
	var bare := sd != Vector2i.ZERO or absi(hash(c * 53)) % 8 == 0
	var nodes: Array = [_coral_piece(Vector3(1, k, 1), Vector3(c.x, FLOOR_TOP + lv - k * 0.5, c.y), not bare)]
	land_top[c] = float(lv)
	if sd != Vector2i.ZERO:
		var base := FLOOR_TOP + lv
		nodes.append(_coral_piece(Vector3(1, 0.34, 1), Vector3(c.x, base + 0.17, c.y), false))
		var half := Vector3(0.5 if sd.x != 0 else 1.0, 0.33, 0.5 if sd.y != 0 else 1.0)
		nodes.append(_coral_piece(half, Vector3(c.x + sd.x * 0.25, base + 0.34 + 0.165, c.y + sd.y * 0.25), false))
		land_top[c] = lv + 0.5
	if fresh:
		var delay := 0.25 + idx * 0.07
		for nd in nodes:
			var y0: float = nd.position.y
			var s0: Vector3 = nd.scale
			nd.position.y = y0 - 2.5
			nd.scale = s0 * 0.3
			var tw: Tween = nd.create_tween().set_parallel()
			tw.tween_property(nd, "position:y", y0, 0.45).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(nd, "scale", s0, 0.35).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _decor_part(mesh: Mesh, col: Color, pos: Vector3, rot := Vector3.ZERO, glow := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.85
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot
	decor_root.add_child(mi)
	return mi


## 돔(흰 요람 조각)·산호 가지를 다시 놓고, 몰랑이가 다닐 칸을 정해요. 섬 칸이 바뀔 때마다
func _decor_rebuild() -> void:
	walk_cells.clear()
	var sk := _show_kind(isle)
	if sk != "":
		if decor_root == null:
			decor_root = Node3D.new()
			add_child(decor_root)
		for n in decor_root.get_children():
			SHOW.release(n)
		decor_root.add_child(SHOW.build(sk))
		var bl: Array = SHOW.blocked.get(sk, [])
		for c in land_cells:
			var ok := true
			for q in bl:
				if Vector2(c.x, c.y).distance_to(q[0]) < float(q[1]) + 0.35:
					ok = false
					break
			if ok:
				walk_cells.append(c)
		if walk_cells.is_empty():
			walk_cells.append_array(land_cells)
		_place_isles()
		return
	if not coral_on() or isle != "":      # 분화 섬은 그 섬의 블록 그대로 (돔·산호 가지는 처음 섬에만)
		if decor_root:
			for n in decor_root.get_children():
				SHOW.release(n)
		walk_cells.append_array(land_cells)
		return
	if decor_root == null:
		decor_root = Node3D.new()
		add_child(decor_root)
	for n in decor_root.get_children():
		n.queue_free()
	var blocked := {}
	# 흰 돔: 둘레 3×3 이 다 생기면 크게, 그 전엔 한 칸짜리 작은 돔
	if land_set.has(DOME_CELL):
		var big := true
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				if not land_set.has(DOME_CELL + Vector2i(dx, dz)):
					big = false
		var r := 1.2 if big else 0.56
		var base := Vector3(DOME_CELL.x, ground_y(DOME_CELL.x, DOME_CELL.y), DOME_CELL.y)
		var sp := SphereMesh.new()
		sp.radius = r
		sp.height = r * 1.05
		sp.is_hemisphere = true
		sp.radial_segments = 20
		sp.rings = 8
		_decor_part(sp, Color("#f1ece4"), base)
		# 문(따뜻한 빛) — 카메라 쪽(+x, +z)
		var door := CapsuleMesh.new()
		door.radius = r * 0.24
		door.height = r * 0.8
		_decor_part(door, Color("#ffd9a0"), base + Vector3(r * 0.66, r * 0.2, r * 0.66), Vector3.ZERO, 1.4)
		# 이끼 덩이 두 개
		var ms := SphereMesh.new()
		ms.radius = r * 0.36
		ms.height = r * 0.4
		_decor_part(ms, Color("#8fcf63"), base + Vector3(-r * 0.25, r * 0.92, r * 0.3))
		_decor_part(ms, Color("#7cc257"), base + Vector3(r * 0.5, r * 0.72, -r * 0.45))
		blocked[DOME_CELL] = true
		if big:
			for dx in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					if dx <= 0 or dz <= 0:
						blocked[DOME_CELL + Vector2i(dx, dz)] = true
	# 산호 가지: 가장자리 칸 몇 군데 (늘 같은 자리, 최대 6)
	var made := 0
	for c in land_cells:
		if made >= 6 or blocked.has(c) or _stair_dir(c) != Vector2i.ZERO:
			continue
		if absi(hash(c * 977)) % 9 != 0 or c.length() < 1.5 or _col_depth(c) > 2:
			continue
		var p := Vector3(c.x, ground_y(c.x, c.y), c.y)
		var col := Color("#f6dfe0") if made % 2 == 0 else Color("#efe9f3")
		var trunk := CapsuleMesh.new()
		trunk.radius = 0.09
		trunk.height = 0.95
		_decor_part(trunk, col, p + Vector3(0, 0.45, 0))
		var br := CapsuleMesh.new()
		br.radius = 0.07
		br.height = 0.55
		_decor_part(br, col, p + Vector3(0.17, 0.62, 0), Vector3(0, 0, -38))
		_decor_part(br, col, p + Vector3(-0.15, 0.78, 0.05), Vector3(0, 0, 34))
		_decor_part(br, col, p + Vector3(0.02, 0.5, 0.16), Vector3(40, 0, 0))
		blocked[c] = true
		made += 1
	for c in land_cells:
		if not blocked.has(c):
			walk_cells.append(c)
	if walk_cells.is_empty():
		walk_cells.append_array(land_cells)


## 섬: 모은 몰랑이 한 마리마다 땅이 LAND_PER 칸씩 넓어져요 (처음 LAND_BASE 칸).
## 가운데에서 가까운 칸부터 채우되 칸마다 정해진 흔들림을 섞어 울퉁불퉁 자연스러운 모양. 늘 같은 순서라 껐다 켜도 같은 섬.
## 아래로는 흙(늘) → 돌(이웃 4칸이 다 땅이면) → 돌(두 칸 안쪽이면): 하늘에 뜬 섬. 새로 생긴 칸은 아래에서 쏙 올라와요.
const LAND_BASE := 13
const LAND_PER := 4
const LAND_MAX := 160
var land_cells: Array[Vector2i] = []      # 지금 섬 칸 (가운데부터)
var land_set := {}                         # Vector2i → true
static var _land_order: Array[Vector2i] = []


static func _order() -> Array[Vector2i]:
	if _land_order.is_empty():
		var all: Array = []
		for x in range(-9, 10):
			for z in range(-9, 10):
				var c := Vector2i(x, z)
				var j := float(absi(hash(c * 7919)) % 1000) / 1000.0     # 칸마다 늘 같은 흔들림
				all.append([Vector2(x, z).length() + j * 1.3, c])
		all.sort_custom(func(p, q): return p[0] < q[0])
		for e in all:
			_land_order.append(e[1])
	return _land_order


func _land_count_for(n: int) -> int:
	return mini(LAND_MAX, LAND_BASE + LAND_PER * maxi(0, n - 1))


## 섬 반지름(카메라 맞추기용): 칸 수로 어림
func _land_radius() -> float:
	if _show_kind(isle) != "":
		return SHOW.radius(_show_kind(isle))
	return sqrt(float(land_cells.size()) / PI)


func _in_island(x: int, z: int) -> bool:
	return land_set.has(Vector2i(x, z))


func _land_noise() -> FastNoiseLite:
	var n1 := FastNoiseLite.new()
	n1.seed = 7
	n1.frequency = 0.3
	return n1


# ───────────────────────── 분화 섬 (스위치 isles, 규칙 scripts/isles.gd) ─────────────────────────
const ISLES := preload("res://scripts/isles.gd")
const FOG_BAND := preload("res://scripts/fog_band.gd")      # 화면 위·아래 안개 띠 (스위치 isle_fog_band)
var fog_band: FOG_BAND
const SHOW := preload("res://scripts/isle_showcase.gd")      # 디자인 보기 섬 (스위치 isle_showcase, 사용자 요청 2026-12-09)


var d1_stage_test := 0      # 시험용: 1~5 로 두면 몰랑이 수와 상관없이 그 단계로 보여요
var d1_decor_test := 0      # 시험용: 몰랑이 수를 이 값으로 치고 꾸밈을 보여요 (0 = 진짜 수)


## 새 홈 맵 꾸밈이 나타난 정도 0~1: 몰랑이 1마리 = 0, data/home_stage.json decor_full_at 마리에서 전부
func _d1_decor_frac() -> float:
	if Save.Revive.on() and d1_decor_test == 0:
		return Save.Revive.frac()
	_d1_grow()
	var n := d1_decor_test if d1_decor_test > 0 else _mol_list_count()
	return clampf(float(n - 1) / maxf(1.0, float(_d1_decor_full - 1)), 0.0, 1.0)


## ───────── 섬 살리기 (scripts/revive.gd · 창 scripts/ui/revive_panel.gd) [사용자 결정 2026-12-17] ─────────
func open_revive() -> void:
	if not Save.Revive.on() or isle_busy or focusing:
		return
	if menus.sheet or page_tab != "":
		menus.close_sheet()
	if isle != "":
		var ids := ISLES.unlocked(Save)
		await switch_isle("", signi(ids.find("") - ids.find(isle)))
		await get_tree().create_timer(0.6).timeout
	if isle == "" and _home_clear():
		preload("res://scripts/ui/revive_panel.gd").open(self)


func _d1_root() -> Node3D:
	if isle != "" or decor_root == null or _show_kind("") != "home_d1":
		return null
	for c in decor_root.get_children():
		if str(c.name).begins_with("Showcase_home_d1") and not c.is_queued_for_deletion():
			return c
	return null


## 배양관 가운데 자리(화면). 젤리 방울이 날아가는 곳
func revive_spot() -> Vector2:
	var r := _d1_root()
	if r:
		var l := r.find_children("D1_Liquid*", "MeshInstance3D", true, false)
		if not l.is_empty():
			var p: Vector3 = (l[0] as Node3D).global_position
			if not cam.is_position_behind(p):
				return cam.unproject_position(p)
	return get_viewport().get_visible_rect().size * Vector2(0.2, 0.5)


## 배양관을 눌렀나 (홈에서 관을 톡 누르면 젤리 붓기 창)
func _on_tube(pos: Vector2) -> bool:
	var r := _d1_root()
	if r == null or not Save.Revive.on() or not _home_clear():
		return false
	for l in r.find_children("D1_Liquid*", "MeshInstance3D", true, false):
		var p: Vector3 = (l as Node3D).global_position
		if not cam.is_position_behind(p) and cam.unproject_position(p).distance_to(pos) < 62.0:
			return true
	return false


## 부은 만큼 물이 차오름
func revive_fill(v: float) -> void:
	var r := _d1_root()
	if r:
		SHOW.d1_set_liquid(r, v)


## 단계가 오른 뒤: 섬을 다시 짓지 않고 그 자리에서 새 물체가 생겨요.
## [사용자 요청 2026-12-18] 이끼·불빛만으로는 티가 안 나서: 단계마다 새 물체 한 묶음이 생기고, 카메라가 그 물체로 다가가 보여 준 뒤 섬 전체로 돌아와요 (스위치 revive_cam)
const REVIVE_NAMES := [["SC_coral_shrub", "산호"], ["SC_sponge_rock", "구멍 바위"], ["VineRopeCard", "큰 덩굴"], ["SC_tube_vine", "배양관 덩굴"], ["VineLeaves", "덩굴잎"], ["Citrus_Cluster", "버섯 송이"], ["SC_mushroom", "버섯"],
	["RootCascade", "늘어진 뿌리"], ["RootFan", "뿌리"], ["D1_Lip", "이끼 방석"], ["Pipe_Moss", "파이프 이끼"], ["Edge_Moss", "이끼 풀"], ["River_Stone", "조약돌"]]


## 물체들의 이름 (눈에 띄는 것부터 둘까지): 「산호 · 버섯」
func _revive_names(nodes: Array) -> String:
	var out: Array = []
	for e in REVIVE_NAMES:
		for n in nodes:
			if str(n.name).begins_with(e[0]) and not out.has(e[1]):
				out.append(e[1])
	return " · ".join(out.slice(0, 2))


## i 번째 단계(0부터)를 채우면 생기는 것 — 붓기 창에 미리 보여 줘요. 모르면 ""
func revive_look(i: int) -> String:
	var r := _d1_root()
	var n: int = Save.Revive.steps().size()
	if r == null or SHOW.d1_decor_steps <= 0 or i >= n:
		return ""
	var list: Array = SHOW.d1_decor_nodes(decor_root)
	var nodes: Array = list.slice(SHOW.d1_decor_count_at(list.size(), float(i) / n), SHOW.d1_decor_count_at(list.size(), float(i + 1) / n))
	for v in SHOW.d1_vine_nodes(r):
		if int(v.get_meta("d1_vine")) == i + 1:
			nodes.append(v)
	var nm := _revive_names(nodes)
	return "" if nm == "" else "%s 생겨요" % Mol.josa(nm, "이", "가")


func _node_box(n: Node3D) -> AABB:
	var box := AABB(n.global_position, Vector3.ZERO)
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false) + [n]:
		if m is MeshInstance3D and (m as MeshInstance3D).mesh:
			var a: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).mesh.get_aabb()
			box = a if first else box.merge(a)
			first = false
	return box


var _focus_flat := false


func revive_show() -> void:
	var r := _d1_root()
	var g0: float = SHOW.d1_grow
	var m0: float = SHOW.d1_mush
	var had := {}
	if r:
		for v in SHOW.d1_vine_nodes(r):
			had[v] = int(v.get_meta("d1_vine")) <= SHOW.d1_step
	_show_kind("")      # 새 단계 값으로
	_show_built = "home_d1:%d:%.3f" % [SHOW.d1_stage, SHOW.d1_decor_frac]
	if r == null:
		return
	SHOW.d1_apply_stage(r)
	SHOW.d1_set_mush(r, m0)
	var tw := create_tween().set_parallel(true)
	tw.tween_method(func(v: float):
		if is_instance_valid(r): SHOW.d1_set_grow(r, v), g0, SHOW.d1_grow, 1.6).set_trans(Tween.TRANS_SINE)
	tw.tween_method(func(v: float):
		if is_instance_valid(r): SHOW.d1_set_mush(r, v), m0, SHOW.d1_mush, 1.2).set_delay(0.3)
	if SHOW.d1_decor_steps <= 0 or focusing:      # 스위치 끔: 예전처럼 제자리에서만
		_d1_decor_pop(0.15)
		for v in had:
			if not had[v] and (v as Node3D).visible:
				var base0: Vector3 = v.get_meta("d1_scale", v.scale)
				(v as Node3D).scale = base0 * 0.02
				tw.tween_property(v, "scale", base0, 1.3).set_delay(0.3).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
		return
	# 이번에 생기는 것들: 꾸밈 한 묶음 + (그 단계의) 덩굴
	var stops: Array = []
	var list: Array = SHOW.d1_decor_nodes(decor_root)
	var now: int = SHOW.d1_decor_count(list.size())
	var seen := mini(int(Save.d.get("d1_decor_seen", now)), now)
	Save.d["d1_decor_seen"] = now
	Save.save()
	if now > seen:
		SHOW.d1_batch_decor(r, seen)      # 새것만 따로 두고, 다 나온 뒤 다시 합쳐요
		var grp: Array = []
		for i in range(seen, now):
			(list[i] as Node3D).visible = true
			grp.append(list[i])
		stops.append(grp)
	var vines: Array = []
	for v in had:
		if not had[v] and (v as Node3D).visible:
			vines.append(v)
	if not vines.is_empty():
		stops.append(vines)
	for grp in stops:
		for n in grp:
			(n as Node3D).scale = (n.get_meta("d1_scale", n.scale) as Vector3) * 0.01
	if stops.is_empty():
		return
	focusing = true
	_focus_zoom = zoom
	var v0 := [pivot, zoom, yaw, pitch]
	var near0: float = cam.near
	_talk_hud(false)
	var from := v0
	var pt := deg_to_rad(-42.0)      # 앞의 계단·기둥 너머로 내려다봐요
	_focus_flat = true
	for grp in stops:
		var box := _node_box(grp[0])
		for n in grp:
			box = box.merge(_node_box(n))
		var c := box.get_center()
		var rad := maxf(0.7, box.size.length() * 0.5)
		var z := clampf(rad * 2.6 + 4.5, 6.0, 14.0)
		c.y += 0.9      # 물체가 화면 가운데쯤 오게 (제목 글 아래)
		var v1 := [c, z, _clear_yaw(c, pt, z * _dist_k()), pt]
		await _cam_tween(from, v1, 0.8).finished
		cam.near = maxf(0.05, z * _dist_k() - rad - 3.0)      # 사이를 가리는 기둥·계단은 잘라 내요
		var nm := _revive_names(grp)
		if marks: marks.title("새로 생겼어요!", nm)
		else: _toast("%s 새로 생겼어요!" % Mol.josa(nm, "이", "가"))
		for i in grp.size():
			var n := grp[i] as Node3D
			if not is_instance_valid(n):
				continue
			var base: Vector3 = n.get_meta("d1_scale", n.scale)
			n.create_tween().tween_property(n, "scale", base, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			var fx := Node3D.new()
			mol_root.add_child(fx)
			var nb := _node_box(n)
			fx.global_position = Vector3(nb.get_center().x, nb.position.y, nb.get_center().z)
			HomeMolang.Parts.burst(fx, clampf(nb.size.y * 0.5, 0.2, 0.7))
			get_tree().create_timer(1.5).timeout.connect(fx.queue_free)
			sfx_tone("decor_pop", 640 + i * 90, 960 + i * 130, 0.16, 0.06)
			Save.buzz(15)
			await get_tree().create_timer(0.22).timeout
		var v2 := [c, z * 0.9, v1[2] + 0.12, pt]      # 살짝 돌며 다가가요
		await _cam_tween(v1, v2, 1.5).finished
		cam.near = near0
		from = v2
	await _cam_tween(from, v0, 0.8).finished
	focusing = false
	_focus_flat = false
	_update_camera()
	_talk_hud(true)
	if is_instance_valid(r):
		SHOW.d1_batch_decor(r)


## 새로 나타난 꾸밈은 땅에서 쏙 올라와요 (이미 본 개수는 저장의 d1_decor_seen)
func _d1_decor_pop(wait := 1.2) -> void:
	if isle != "" or _show_kind("") != "home_d1" or decor_root == null or decor_root.get_child_count() == 0:
		return
	var list: Array = SHOW.d1_decor_nodes(decor_root)
	var now: int = SHOW.d1_decor_count(list.size())
	if not Save.d.has("d1_decor_seen"):
		Save.d["d1_decor_seen"] = now
		Save.save()
		return
	var seen := int(Save.d["d1_decor_seen"])
	if now <= seen:
		return
	Save.d["d1_decor_seen"] = now
	Save.save()
	var r := _d1_root()
	if r:
		SHOW.d1_batch_decor(r, seen)      # 새로 나타나는 것만 따로 두고, 다 올라온 뒤 다시 합쳐요
		var done := create_tween()
		done.tween_interval(wait + 0.12 * float(now - seen) + 0.6)
		done.tween_callback(func():
			if is_instance_valid(r): SHOW.d1_batch_decor(r))
	for i in range(seen, now):
		var dn := list[i] as Node3D
		var base: Vector3 = dn.get_meta("d1_scale", dn.scale)
		dn.visible = true
		dn.scale = base * 0.01
		var tw := create_tween()
		tw.tween_interval(wait + 0.12 * float(i - seen))
		tw.tween_property(dn, "scale", base, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	sfx_tone.call_deferred("decor_pop", 700, 1050, 0.2, 0.05)



## 새 홈 맵 땅 단계 1~5: 몰랑이 수가 data/home_stage.json 의 need 를 넘을 때마다 한 단계
func _d1_stage() -> int:
	_d1_grow()
	var n := _mol_list_count()
	var st := 1
	for i in _d1_stages.size():
		if n >= int(_d1_stages[i].get("need", 1)):
			st = i + 1
	return st


## 새 홈 맵 바닥 이끼가 퍼진 정도: 몰랑이 수가 data/home_stage.json 의 need 를 넘을 때마다 그 단계의 grow
static var _d1_stages: Array = []
static var _d1_decor_full := 12
func _d1_grow() -> float:
	if _d1_stages.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/home_stage.json"))
		_d1_stages = (d as Dictionary).get("stages", []) if d is Dictionary else []
		if d is Dictionary:
			_d1_decor_full = int((d as Dictionary).get("decor_full_at", 12))
	var n := _mol_list_count()
	var g := 0.2
	for st in _d1_stages:
		if n >= int(st.get("need", 1)):
			g = float(st.get("grow", g))
	return g


## 그 섬을 isle_showcase.gd 모양으로 짓나 → 모양 이름 ("" = 예전 칸 블록 섬).
## 처음 섬은 스위치 main_show_coral 이면 넓은 흰 산호 이끼섬 (사용자 요청 2026-12-09: 몰랑이네 섬 대신)
func _show_kind(id: String) -> String:
	if id == "":
		if Save.feat("main_stage_d1", true):      # 새 홈 맵 · 중층 연구소 (사용자 요청 2026-12-16 · isle_showcase.gd home_d1)
			SHOW.d1_plates = Save.feat("home_d1_plates", true)
			SHOW.d1_grow = clampf(_d1_grow() + 0.1, 0.0, 1.0)      # 블렌더 Growth 값으로 (지금 블렌더 화면이 0.5 = 2단계)
			SHOW.d1_stage_on = Save.feat("d1_stage_grow", false)
			if Save.Revive.on():      # 섬 살리기 단계로 이끼·버섯 불·덩굴
				SHOW.d1_grow = lerpf(0.0, 1.0, Save.Revive.frac())
				SHOW.d1_mush = Save.Revive.mush()
				SHOW.d1_step = Save.Revive.step()
				SHOW.d1_fill = Save.Revive.level()
				SHOW.d1_vines = Save.Revive.vines()
			SHOW.d1_decor_steps = Save.Revive.steps().size() if Save.Revive.on() and Save.feat("revive_cam", true) else 0
			SHOW.d1_merge = Save.feat("home_merge", true)
			SHOW.d1_decor_on = Save.feat("d1_decor_grow", true)
			SHOW.d1_decor_frac = _d1_decor_frac()
			SHOW.d1_stage = d1_stage_test if d1_stage_test > 0 else _d1_stage()
			return "home_d1"
		if Save.feat("main_stage_land", true):      # 블록 스테이지 섬 (사용자 요청 2026-12-10 · isle_showcase.gd stage_land)
			return "stage_land"
		return "coral_main" if Save.feat("main_show_coral", true) else ""
	if ISLES.is_show(id):
		return str(ISLES.info(id).get("show", "coral"))
	var kd := str(ISLES.info(id).get("kind", ""))      # 모양을 따로 정한 진짜 섬 (예: 물속 = water_cube, data/islands.json "kind")
	if kd == "water_cube" and Save.feat("lake_d2", true):      # 호수 = 블렌더에서 지은 호수 맵 (사용자 요청 2026-12-16 · isle_showcase.gd lake_d2)
		SHOW.lake_decor_frac = _lake_decor_frac(id)
		return "lake_d2"
	if kd == "autumn" and Save.feat("forest_e4", true):      # 중층 가을숲 = 블렌더에서 지은 가을숲 맵 (사용자 요청 2026-12-18 · isle_showcase.gd forest_e4)
		return "forest_e4"
	if kd != "":
		return kd
	return ""


var _show_built := ""      # 지금 지어 둔 모양 (같으면 다시 안 지어요)


## 모양 섬의 칸·높이를 맞추고 섬을 지어요 (칸은 몰랑이가 다니는 자리)
func _show_land() -> void:
	var kind := _show_kind(isle)
	var built_key := kind + (":%d:%.3f" % [SHOW.d1_stage, SHOW.d1_decor_frac] if kind == "home_d1" else "")
	if kind == "lake_d2":
		built_key += ":%.3f" % SHOW.lake_decor_frac      # 새 홈 맵은 단계가 바뀌면 다시
	if _show_built == built_key and not land_cells.is_empty():
		return
	_show_built = built_key
	land_cells = SHOW.cells(kind)
	land_set.clear()
	land_top.clear()
	for c in land_cells:
		land_set[c] = true
		land_top[c] = SHOW.height(kind, Vector2(c.x, c.y), 0.0) - FLOOR_TOP
	_land_shadow_rebuild()
	_decor_rebuild()
	_fill_roam()


## 그 섬의 기본 카메라 거리
func _zoom_for_isle(id: String) -> float:
	var k := _show_kind(id)
	if k == "home_d1":
		return clampf(D1_DIST / _dist_k(), ZOOM_MIN, ZOOM_MAX)
	if k == "lake_d2":
		return clampf(float(SHOW.LAKE_VIEW["dist"]) / _dist_k(), ZOOM_MIN, ZOOM_MAX)
	if k == "forest_e4":
		return clampf(float(SHOW.FOREST_VIEW["dist"]) / _dist_k(), ZOOM_MIN, ZOOM_MAX)
	if k != "":
		var kk := _peek_conf("view_zoom", 0.88) if isle_peek_on() else 1.0
		return clampf(27.0 * (SHOW.radius(k) + 0.8) / 3.6 * kk * (CAM_CLOSE if id == "" and k != "home_d1" else 1.0) * float(ISLES.info(id).get("zoom", 1.0)), ZOOM_MIN, ZOOM_MAX)      # zoom = data/islands.json 섬마다 거리 배수(작을수록 크게)
	return _zoom_for_cells(_isle_cells_for(id).size())


## [사용자 요청 2026-12-09] 확대 상한·하한: 그 섬 기본 거리의 0.7배 ~ 1.8배 (너무 가까워서 몰랑이 안으로 들어가지 않게, 절대 하한 ZOOM_LO_ABS)
const CAM_CLOSE := 0.6      # 처음 섬 기본 거리를 예전보다 40% 가깝게 (디자인 보기 섬은 섬 전체가 보이게 그대로)
const ZOOM_LO_ABS := 13.0
## [사용자 결정 2026-12-17] 가장 멀리 볼 수 있는 한계: 사용자가 보낸 홈 화면(섬 전체와 아래 뿌리까지 보이는 정도)이 최대.
## 그 화면이 기본 거리(D1_DIST 15.6)의 약 1.2배라서, 모든 섬에 기본 거리 × 1.2 로 맞춰요 (예전 1.8배).
const ZOOM_OUT_K := 1.2


func _zoom_lo() -> float:
	return maxf(ZOOM_LO_ABS, _zoom_for_isle(isle) * 0.7)


func _zoom_hi() -> float:
	# 가장 멀리 = 기본 거리의 ZOOM_OUT_K 배까지 (모든 섬 같음)
	return minf(ZOOM_MAX, maxf(_zoom_lo() + 1.0, _zoom_for_isle(isle) * ZOOM_OUT_K))
var isle := ""            # 지금 보고 있는 섬 ("" = 처음 섬)
var isle_busy := false    # 넘기는 연출 중
const ISLE_SLIDE := 16.0  # 옆으로 밀려 나가는 거리 (3D 단위)


func _isle_blocks(k: String, def: Array, id: Variant = null) -> Array:
	var who: String = isle if id == null else str(id)
	var a = ISLES.info(who).get(k, def) if who != "" else def
	if not (a is Array) or a.size() < 3:
		return def
	for n in a:
		if not ResourceLoader.exists(BLOCK_DIR + str(n) + ".glb"):
			return def
	return a


func _want_cells() -> int:
	if _show_kind(isle) != "":
		return SHOW.cells(_show_kind(isle)).size()
	if isle == "":
		return _land_count_for(_mol_list_count())
	return _land_count_for(ISLES.count(Save, isle))


## 화살표: 옆 섬으로 (dir −1 왼쪽 · +1 오른쪽)
func isle_step(dir: int) -> void:
	if focusing:
		return
	var ids := ISLES.unlocked(Save)
	var i := ids.find(isle) + dir
	if i < 0 or i >= ids.size():
		return
	Snd.sfx("ui_tab")
	switch_isle(ids[i], dir)


## 섬을 화면 가로 방향(카메라 오른쪽)으로 x 만큼 옮겨요 (옆 섬 엿보기도 같이 움직여요)
func _isle_shift(x: float) -> void:
	_isle_ofs = x
	_place_isles()


## 엿보기 넘기기 한 프레임: t 0 → 1 동안 옆 섬이 가운데로 오고, 카메라 거리도 그 섬에 맞춰 가요
func _isle_slide_step(t: float, z0: float, z1: float) -> void:
	_isle_slide_t = t
	zoom = clampf(lerpf(z0, z1, t), ZOOM_MIN, ZOOM_MAX)
	_update_camera()


var _fog_hold := false      # 안개가 화면을 덮고 있는 동안은 안개 색을 바꾸지 않아요


func _fog_lift(on: bool) -> void:
	if not on or fog_band == null:
		return
	await get_tree().process_frame      # 새 섬을 지은 프레임(잠깐 멈칫)이 지나간 뒤에 걷어요
	await get_tree().process_frame
	await fog_band.cover_to(0.0, 0.5).finished
	_fog_hold = false


## 섬 바꾸기: 지금 섬이 옆으로 밀려 나가고 새 섬이 반대쪽에서 미끄러져 들어와요. fresh = 처음 열리는 섬(칸이 쏙쏙 올라옴)
func switch_isle(id: String, dir: int, fresh := false) -> void:
	if isle_busy or id == isle or not ISLES.unlocked(Save).has(id):
		return
	isle_busy = true
	# 새 홈 맵이 끼면: 안개가 화면을 다 덮은 뒤에 섬을 바꾸고 걷어요 (중경·원경이 다른 섬 뒤로 따라오거나 뚝 사라지는 게 안 보이게)
	var d1x: bool = fog_band != null and (_show_kind(isle) == "home_d1" or _show_kind(id) == "home_d1")
	if d1x:
		fog_band.set_sky(SHOW.D1_LOOK["fog_top"], SHOW.D1_LOOK["fog_bottom"])
		_fog_hold = true
		await fog_band.cover_to(1.0, 0.24).finished
		if _show_kind(isle) == "home_d1" and decor_root:
			SHOW.d1_backdrop(decor_root, false)
	elif fog_band:      # 섬을 바꿀 때 안개가 화면을 덮었다가 걷혀요 (세로 넘기기는 조금 길게)
		fog_band.pulse(1.25 if ISLES.vertical(Save) else 1.0)
	if not fresh and _peek.has(dir) and str(_peek[dir]["id"]) == id:
		# 옆 섬 엿보기가 있으면: 섬들이 한 줄로 밀려서 엿보던 섬이 가운데로 (사용자 요청 2026-12-09)
		var z1 := _zoom_for_isle(id)
		_isle_slide_dir = dir
		var tws := create_tween()
		tws.tween_method(_isle_slide_step.bind(zoom, z1), 0.0, 1.0, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		await tws.finished
		isle = id
		for c in land_root.get_children():
			c.free()
		land_cells.clear()
		land_set.clear()
		land_top.clear()
		_grow_land_to(_want_cells())
		_isle_slide_dir = 0
		_isle_slide_t = 0.0
		spawn_molangs()
		_zoom_to(z1)
		isle_peek_refresh(true)
		_update_mood()
		if island_home:
			island_home.refresh()
		_fog_lift(d1x)
		isle_busy = false
		return
	var slide := ISLE_SLIDE * (1.7 if ISLES.vertical(Save) else 1.0)
	var tw := create_tween()
	tw.tween_method(_isle_shift, 0.0, -dir * slide, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tw.finished
	isle = id
	for c in land_root.get_children():
		c.free()
	land_cells.clear()
	land_set.clear()
	land_top.clear()
	if fresh:
		_isle_shift(0.0)
		_grow_land(true)
	else:
		_grow_land_to(_want_cells())
		_isle_shift(dir * slide)
	spawn_molangs()
	_zoom_to(_cam_zoom_for_land())
	isle_peek_refresh(true)
	if island_home:
		island_home.refresh()
	_update_mood()
	if not fresh:
		var tw2 := create_tween()
		tw2.tween_method(_isle_shift, dir * slide, 0.0, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await tw2.finished
	_fog_lift(d1x)
	isle_busy = false


## 새로 열린 분화 섬 축하(말풍선 → 그 섬으로) 또는 건너간 몰랑이 알림. 뭔가 띄웠으면 true
func check_isle_news() -> bool:
	if not ISLES.on(Save) or isle_busy:
		return false
	var id := ISLES.next_new(Save)
	if id != "":
		var who: Array = ISLES.residents(Save, id)
		var nm: String = Save.mol_label(int(who[0])) if not who.is_empty() else ""
		ISLES.mark_seen(Save, id)
		Save.save()
		if not who.is_empty() and Save.feat("evolve_cam"):      # 카메라가 그 몰랑이를 따라 새 섬으로
			_follow_evolve(int(who[0]), true)
			return true
		var inf := ISLES.info(id)
		var first := "%s 몰랑이가 분화했어요!" % nm
		var last := "이제 거기서 지내요. 화살표로 구경 가요!"
		if ISLES.is_box_isle(id):      # 물속 섬: 수중생물 상자 몰랑이를 모아서 열림
			first = "물속 친구들이 %d마리 모였어요!" % ISLES.count(Save, id)
			# [자동 결정 2026-12-11 02시] 처음부터 열린 섬(islands.json always)은 모은 수와 상관없이 열려서
			# 「물속 친구들이 0마리 모였어요!」로 뜨던 것 → 새 섬 안내로 (스위치 isle_always_msg, 끄면 예전 문구)
			if ISLES.is_always(id) and Save.feat("isle_always_msg", true):
				# 처음부터 열린 섬은 안내로 홈 조작을 막거나 카메라를 옮기지 않아요.
				_toast("오른쪽 위 화살표를 누르면 호수로 올라가요!" if ISLES.vertical(Save) else "섬 옆 화살표로 물속 친구들의 섬을 구경해요!")
				home_hint_active = true
				return true
		menus.say([first, "「%s」%s 열렸어요.\n%s" % [str(inf.get("name", "")), Mol.josa(str(inf.get("name", "")), "이", "가").right(1), str(inf.get("life", ""))], last], func():
			sfx_tone("jg_awaken", 520, 1560, 0.32, 0.1)
			var ids := ISLES.unlocked(Save)
			switch_isle(id, 1 if ids.find(id) > ids.find(isle) else -1, true))
		return true
	var mv := ISLES.new_movers(Save)
	if not mv.is_empty():
		for t in mv:
			ISLES.mark_moved(Save, int(t))
		Save.save()
		if Save.feat("evolve_cam"):
			_follow_evolve(int(mv[0]), false)
			return true
		var to: String = ISLES.isle_of(int(mv[0]))
		_toast("%s 몰랑이가 분화해서 「%s」%s 건너갔어요!" % [Save.mol_label(int(mv[0])), ISLES.name_of(to), Mol.josa(ISLES.name_of(to), "으로", "로").substr(ISLES.name_of(to).length())])
		if isle == "" or isle == to:
			spawn_molangs()
		if island_home:
			island_home.refresh()
		return true
	return false


func _mol_list_count() -> int:
	var n := 0
	for t in range(Save.DEX_FROM, Save.DEX_TO + 1):
		var e: Dictionary = Save.dex().get(str(t), {})
		if Save.dex_has(t):
			n += 2 if int(e.get("s", 0)) > 0 else 1
	return n + Save.boxmol_count()


func _cam_zoom_for_land() -> float:
	return _zoom_for_isle(isle)


## 칸 수 n 인 섬에 맞는 카메라 거리. 스위치 isle_peek 이면 data/islands.json view_zoom 만큼 더 가깝게(확대)
func _zoom_for_cells(n: int) -> float:
	var k := _peek_conf("view_zoom", 0.88) if isle_peek_on() else 1.0
	return clampf(27.0 * (sqrt(float(n) / PI) + 0.8) / 3.6 * k * CAM_CLOSE, ZOOM_MIN, ZOOM_MAX)


# ───────────────────────── 옆 섬 엿보기 (스위치 isle_peek, 사용자 요청 2026-12-09) ─────────────────────────
## 섬이 둘 이상이면 지금 섬 양옆에 이웃 섬 끝이 섬 영역 폭의 peek(기본 12%)만큼 보여요.
## 이웃 섬은 가벼운 미리보기: 블록 종류마다 MultiMesh 하나(그리기 몇 번), 몰랑이·그림자 없음.
## 화면 가로 방향(카메라 오른쪽)에 놓아서 섬을 돌려도 늘 화면 양옆에 있어요. 넘기면 섬들이 한 줄로 밀려 엿보던 섬이 가운데로.
var isle_peek_root: Node3D
var _peek := {}            # -1 왼쪽 / 1 오른쪽 → {"id", "node", "r"}
var _peek_key := ""
var _isle_ofs := 0.0       # 예전 넘기기(처음 열리는 섬)의 밀린 거리
var _isle_slide_dir := 0   # 엿보기 넘기기 중인 방향 (0 = 아님)
var _isle_slide_t := 0.0
var _part_cache := {}      # 블록 이름 → [[메시, 모양 변환, 재질], ...]


func isle_peek_on() -> bool:
	return Save.feat("isle_peek", true)


func _peek_conf(k: String, def: float) -> float:
	return float(ISLES.conf().get(k, def))


## 그 섬의 칸들 (지금 섬과 같은 규칙: 처음 섬 = 모은 몰랑이 수, 분화 섬 = 사는 몰랑이 수)
func _isle_cells_for(id: String) -> Array:
	var n := _land_count_for(_mol_list_count() if id == "" else ISLES.count(Save, id))
	if _show_kind(id) != "":
		return SHOW.cells(_show_kind(id))
	var o := _order()
	return o.slice(0, mini(n, o.size()))


## 이웃 섬 미리보기를 맞춰요. 이웃·칸 수가 그대로면 아무것도 안 해요 (isle_nav.refresh 에서 불러요)
func isle_peek_refresh(force := false) -> void:
	if land_root == null:
		return
	var want := {}
	var ids := ISLES.unlocked(Save)
	if isle_peek_on() and ids.size() > 1:
		var i := ids.find(isle)
		if i > 0:
			want[-1] = str(ids[i - 1])
		if i >= 0 and i < ids.size() - 1:
			want[1] = str(ids[i + 1])
	var key := str(coral_on())
	for s in want:
		key += ";%d:%s:%d" % [s, want[s], _isle_cells_for(want[s]).size()]
	if key == _peek_key and not force:
		return
	_peek_key = key
	for s in _peek:
		SHOW.release(_peek[s]["node"] as Node)
	_peek.clear()
	if want.is_empty():
		return
	if isle_peek_root == null:
		isle_peek_root = Node3D.new()
		add_child(isle_peek_root)
	for s in want:
		var cells := _isle_cells_for(want[s])
		var nd := _build_isle_preview(want[s], cells)
		isle_peek_root.add_child(nd)
		_peek[s] = {"id": want[s], "node": nd, "r": (SHOW.radius(_show_kind(want[s])) if _show_kind(want[s]) != "" else sqrt(float(cells.size()) / PI) + 0.5)}
	_place_isles()


## 섬이 늘어선 방향(화면 기준): 위아래면 화면 아래쪽, 아니면 오른쪽. dir +1 = 이 방향의 다음 섬
func _isle_axis() -> Vector3:
	if ISLES.vertical(Save) and cam:
		return -cam.global_transform.basis.y.normalized()
	return Vector3.RIGHT.rotated(Vector3.UP, yaw)


## 지금 섬 가운데에서 side 쪽 이웃 섬 가운데까지 거리: 이웃 섬 끝이 섬 영역 가장자리 안쪽 peek 만큼 들어오게, 단 두 섬이 겹치진 않게
func _isle_gap(side: int) -> float:
	if not _peek.has(side) or cam == null:
		return ISLE_SLIDE
	var vp := get_viewport().get_visible_rect().size
	if ISLES.vertical(Save):      # 위아래: 섬 영역 높이 기준. 위에서 비스듬히 보니 섬의 세로 폭은 반지름보다 조금 작아요
		var hh := zoom * _dist_k() * tan(deg_to_rad(cam.fov) * 0.5)
		if island_home:
			var wr2: Rect2 = island_home.world_rect()
			if wr2.size.y > 0.0:
				hh *= minf(1.0, wr2.size.y / maxf(1.0, vp.y))
		var r2: float = float(_peek[side]["r"]) * 0.8
		return maxf(hh * (1.0 - 2.0 * _peek_conf("peek", 0.12)) + r2, (_land_radius() + 0.5) * 0.8 + r2 + 2.0)
	var half := zoom * _dist_k() * tan(deg_to_rad(cam.fov) * 0.5) * vp.x / maxf(1.0, vp.y)
	if island_home:
		var wr: Rect2 = island_home.world_rect()
		if wr.size.x > 0.0:
			half *= minf(1.0, wr.size.x / maxf(1.0, vp.x))
	var rn: float = _peek[side]["r"]
	return maxf(half * (1.0 - 2.0 * _peek_conf("peek", 0.12)) + rn, _land_radius() + 0.5 + rn + 1.0)


## 지금 섬·이웃 섬 자리 (매 카메라 갱신마다 — 섬을 돌리거나 확대해도 이웃 섬은 화면 양옆에)
func _place_isles() -> void:
	if land_root == null or mol_root == null:
		return
	var right := _isle_axis()
	var base := right * _isle_ofs
	if _isle_slide_dir != 0 and _peek.has(_isle_slide_dir):
		base -= right * (_isle_slide_dir * _isle_slide_t * _isle_gap(_isle_slide_dir))
	land_root.position = base
	mol_root.position = base
	if land_shadow:
		land_shadow.position = base
	if decor_root:
		decor_root.position = base
	for s in _peek:
		(_peek[s]["node"] as Node3D).position = base + right * (float(s) * _isle_gap(s))


## 칸 c 의 기둥 깊이 (set = 그 섬의 칸들). _col_depth 와 같은 규칙
static func _depth_in(cs: Dictionary, c: Vector2i) -> int:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if not cs.has(c + d):
			return 2
	for d in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
		if not cs.has(c + d):
			return 3
	return 4


## 이웃 섬 미리보기 한 개 (섬 가운데가 원점). 블록 섬은 _put_column 과 같은 블록 고르기, 처음 섬(흰 산호)은 기둥 + 흰 돔
func _build_isle_preview(id: String, cells: Array) -> Node3D:
	if _show_kind(id) != "":
		var pv := SHOW.build(_show_kind(id))
		if _show_kind(id) == "lake_d2":
			SHOW.lake_backdrop(pv, false)
		if _show_kind(id) == "forest_e4":
			SHOW.forest_backdrop(pv, false)      # 엿보이는 가을숲은 앞뜰만 (중경·원경은 가을숲에 있을 때만)
		if _show_kind(id) == "home_d1":
			SHOW.d1_backdrop(pv, false)      # 엿보이는 홈 섬은 섬만 (중경·원경은 홈에 있을 때만)
		return pv
	var root := Node3D.new()
	var cs := {}
	for c in cells:
		cs[c] = true
	if id == "" and coral_on():
		if _coral_box == null:
			_coral_box = BoxMesh.new()
		var xs: Array[Transform3D] = []
		for c in cells:
			var lv := _cell_level(c)
			var k := float(_depth_in(cs, c)) + lv
			xs.append(Transform3D(Basis.from_scale(Vector3(1, k, 1)), Vector3(c.x, FLOOR_TOP + lv - k * 0.5, c.y)))
		root.add_child(_multi_part(_coral_box, xs, _coral_mat(true)))
		if cs.has(DOME_CELL):
			var big := true
			for dx in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					if not cs.has(DOME_CELL + Vector2i(dx, dz)):
						big = false
			var r := 1.2 if big else 0.56
			var sp := SphereMesh.new()
			sp.radius = r
			sp.height = r * 1.05
			sp.is_hemisphere = true
			sp.radial_segments = 20
			sp.rings = 8
			var dm := StandardMaterial3D.new()
			dm.albedo_color = Color("#f1ece4")
			dm.roughness = 0.85
			var dome := MeshInstance3D.new()
			dome.mesh = sp
			dome.material_override = dm
			dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			dome.position = Vector3(DOME_CELL.x, FLOOR_TOP + _cell_level(DOME_CELL), DOME_CELL.y)
			root.add_child(dome)
		return root
	var n1 := _land_noise()
	var tops := _isle_blocks("top", GRASS, id)
	var unders := _isle_blocks("under", UNDER, id)
	var groups := {}      # 블록 이름 → 자리들
	for c in cells:
		var v := n1.get_noise_2d(c.x, c.y)
		var top: String = tops[0]
		if v > 0.25:
			top = tops[1]
		elif absi(hash(c)) % 9 == 0:
			top = tops[2]
		var depth := _depth_in(cs, c)
		var layers := [[top, 0], [unders[0], -1]]
		if depth >= 3:
			layers.append([unders[1], -2])
		if depth >= 4:
			layers.append([unders[2], -3])
		for L in layers:
			if not groups.has(L[0]):
				groups[L[0]] = []
			groups[L[0]].append(Vector3(c.x, FLOOR_TOP - 1.0 + L[1], c.y))
	for nm in groups:
		for part in _block_parts(str(nm)):
			var xs: Array[Transform3D] = []
			for p in groups[nm]:
				xs.append(Transform3D(Basis(), p) * (part[1] as Transform3D))
			root.add_child(_multi_part(part[0], xs, part[2]))
	return root


## 블록 모델 안의 메시들 (모델 기준 변환·재질과 함께). 한 번 꺼내면 기억해요
func _block_parts(name: String) -> Array:
	if not _part_cache.has(name):
		var out := []
		var n := _block(name)
		if n:
			_collect_parts(n, Transform3D(n.transform.basis, Vector3.ZERO), out)
			n.free()
		_part_cache[name] = out
	return _part_cache[name]


func _collect_parts(n: Node, xf: Transform3D, out: Array) -> void:
	if n is MeshInstance3D and n.mesh:
		var mat: Material = n.material_override
		if mat == null and n.get_surface_override_material_count() > 0:
			mat = n.get_surface_override_material(0)
		out.append([n.mesh, xf, mat])
	for c in n.get_children():
		var cx := xf
		if c is Node3D:
			cx = xf * (c as Node3D).transform
		_collect_parts(c, cx, out)


func _multi_part(mesh: Mesh, xs: Array[Transform3D], mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if mat:
		mi.material_override = mat
	return mi


## 칸 수를 맞춰요. 늘어난 칸만 새로 놓고(쏙 올라오는 연출), 줄면(처음부터 새로 등) 다시 지어요. 늘어난 칸 수를 돌려줘요
func _grow_land(animate: bool) -> int:
	if _show_kind(isle) != "":
		_show_land()
		return 0
	var want := _want_cells()
	var order := _order()
	if want < land_cells.size():
		for c in land_root.get_children():
			c.queue_free()
		_grow_land_to(want)
		return 0
	var added: Array[Vector2i] = []
	for i in range(land_cells.size(), want):
		land_cells.append(order[i])
		land_set[order[i]] = true
		added.append(order[i])
	if added.is_empty():
		return 0
	# 새 칸 + 그 이웃 칸(아래층 모양이 바뀔 수 있음)을 다시 놓아요
	var redo := {}
	for c in added:
		redo[c] = true
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
			if land_set.has(c + d):
				redo[c + d] = true
	for node in land_root.get_children():
		var k := Vector2i(roundi(node.position.x), roundi(node.position.z))
		if redo.has(k) and not added.has(k):
			node.queue_free()
	var n1 := _land_noise()
	for c in redo:
		_put_column(c, n1, animate and added.has(c), added.find(c))
	_land_shadow_rebuild()
	_decor_rebuild()
	_fill_roam()
	return added.size()


## 칸의 블록 층수 (_put_column 과 같은 규칙: 잔디 + 흙 2층, 이웃 4칸이 다 땅이면 3층, 두 칸 안쪽이면 4층)
func _col_depth(c: Vector2i) -> int:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if not land_set.has(c + d):
			return 2
	for d in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
		if not land_set.has(c + d):
			return 3
	return 4


## [최적화 12-08] 섬 그림자만 드리우는 기둥 상자 묶음 (MultiMesh 하나 = 그리기 1번). 블록은 정확히 1×1×1 이라 모양이 같아요
var land_shadow: MultiMeshInstance3D
func _land_shadow_rebuild() -> void:
	if land_shadow == null:
		land_shadow = MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = BoxMesh.new()
		land_shadow.multimesh = mm
		land_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		add_child(land_shadow)
	var mm2 := land_shadow.multimesh
	if _show_kind(isle) != "":      # 모양 섬은 제 땅이 그림자를 드리워요
		mm2.instance_count = 0
		return
	mm2.instance_count = land_cells.size()
	for i in land_cells.size():
		var c: Vector2i = land_cells[i]
		var top := float(land_top.get(c, 0.0))
		var k := float(_col_depth(c)) + top
		mm2.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(1, k, 1)), Vector3(c.x, FLOOR_TOP + top - k * 0.5, c.y)))


## 칸 하나: 위 잔디 + 아래로 흙(늘) · 돌(이웃 4칸이 다 땅) · 돌(두 칸 안쪽)
func _put_column(c: Vector2i, n1: FastNoiseLite, fresh: bool, idx: int) -> void:
	if _show_kind(isle) != "":      # 모양 섬: 땅은 _decor_rebuild 에서 통째로 지어요
		land_top[c] = 0.0
		return
	if coral_on() and isle == "":
		_put_coral(c, fresh, idx)
		return
	var v := n1.get_noise_2d(c.x, c.y)
	var tops := _isle_blocks("top", GRASS)
	var unders := _isle_blocks("under", UNDER)
	var top: String = tops[0]
	if v > 0.25:
		top = tops[1]
	elif absi(hash(c)) % 9 == 0:
		top = tops[2]
	var nodes: Array = []
	nodes.append(_put(top, c.x, 0, c.y))
	nodes.append(_put(unders[0], c.x, -1, c.y))
	var inner := 0
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if land_set.has(c + d):
			inner += 1
	if inner >= 4:
		nodes.append(_put(unders[1], c.x, -2, c.y))
		var deep := true
		for d in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
			if not land_set.has(c + d):
				deep = false
		if deep:
			nodes.append(_put(unders[2], c.x, -3, c.y))
	if fresh:
		var delay := 0.25 + idx * 0.07
		for nd in nodes:
			if nd == null:
				continue
			var y0: float = nd.position.y
			nd.position.y = y0 - 2.5
			nd.scale = Vector3.ONE * 0.3
			var tw: Tween = nd.create_tween().set_parallel()
			tw.tween_property(nd, "position:y", y0, 0.45).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(nd, "scale", Vector3.ONE, 0.35).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _put(name: String, x: int, y: int, z: int) -> Node3D:
	var n := _block(name)
	if n == null:
		return null
	n.position = Vector3(x, FLOOR_TOP - 1.0 + y, z)
	land_root.add_child(n)
	return n


## 도감에 모은 숫자마다 몰랑이 한 마리 (반짝이를 만났으면 반짝이도 한 마리 더). 처음엔 2 몰랑이만.
## 처음 지을 때 칸 수를 정해서 (연출 없이)
func _grow_land_to(k: int) -> void:
	if _show_kind(isle) != "":
		_show_built = ""
		_show_land()
		return
	var order := _order()
	var n1 := _land_noise()
	land_cells.clear()
	land_set.clear()
	land_top.clear()
	for i in k:
		land_cells.append(order[i])
		land_set[order[i]] = true
	for c in land_cells:
		_put_column(c, n1, false, 0)
	_land_shadow_rebuild()
	_decor_rebuild()
	_fill_roam()


## 솜털이: 같은 상자 친구가 또 나와 생긴 가족. 이 섬에 사는 친구의 색으로 작은 털뭉치가 돌아다녀요 (섬마다 최대 FLUFF_MAX, 친구마다 골고루)
const FLUFF_MAX := 10
func _add_fluffs(list: Array) -> void:
	if not Save.econ2():
		return
	var out := []
	for k in range(1, int(Save._gv("family_max")) + 1):
		for it in list:
			var w := str(it[0])
			if w.begins_with("b:") and int(it[2]) > 0 and Save.family(w.substr(2)) >= k:
				out.append(["f:" + w.substr(2), false, 0])
	out = out.slice(0, mini(FLUFF_MAX, maxi(0, 30 - list.size())))
	for f in out:
		list.push_front(f)


## 몰랑이가 다니는 칸. 시점이 정해진 분화 섬(가을숲·호수)은 땅이 화면보다 넓어서, 기본 시점에서 화면 안이고 아래 버튼 묶음에 안 가리는 칸만.
## 화면 크기가 바뀌면(폴드 펼침) 같은 배열을 다시 채워요. 스위치 isle_in_view [자동 결정 2026-12-20 05시]
var roam: Array[Vector2i] = []
func _fill_roam() -> void:
	var seen: Array[Vector2i] = []
	var fv := _fixed_view()
	if isle != "" and not fv.is_empty() and Save.feat("isle_in_view", true):
		var vs := get_viewport().get_visible_rect().size
		var asp := vs.x / maxf(1.0, vs.y)
		var th := tan(deg_to_rad(_vfov()) * 0.5)
		var look: Vector3 = (fv["pivot"] as Vector3) + Vector3(0, -0.4, 0)
		var dir := Vector3(0, 0, 1).rotated(Vector3.RIGHT, float(fv["pitch"])).rotated(Vector3.UP, float(fv["yaw"]))
		var inv := Transform3D(Basis(), look + dir * _zoom_for_isle(isle) * _dist_k()).looking_at(look, Vector3.UP).affine_inverse()
		var woods := _show_kind(isle) == "forest_e4"
		for c in walk_cells:
			if woods and (c.y < SHOW.FOREST_SEE_Z.x or c.y > SHOW.FOREST_SEE_Z.y):
				continue
			var p := inv * Vector3(c.x, ground_y(c.x, c.y), c.y)
			if p.z > -0.5:
				continue
			var q := Vector2(0.5 + p.x / (-p.z * th * asp) * 0.5, 0.5 - p.y / (-p.z * th) * 0.5)
			if q.x > 0.09 and q.x < 0.91 and q.y > 0.3 and q.y < ROAM_LOW:
				seen.append(c)
	roam.assign(seen if seen.size() >= 8 else walk_cells)


const ROAM_LOW := 0.68      # 이보다 아래는 「말을 걸어요」·섬 이름·「젤리 받기」가 덮는 자리


func spawn_molangs() -> void:
	var added := _grow_land(true)
	if isle != "":
		pass      # 분화 섬은 「땅이 넓어졌어요」 알림·land_seen 과 상관없어요
	elif added > 0:
		_zoom_to(maxf(zoom, _cam_zoom_for_land()))
		Save.d["land_seen"] = land_cells.size()
		Save.save()
		_toast.call_deferred("새 몰랑이 덕분에 땅이 %d칸 넓어졌어요!" % added)
		synth_tone.call_deferred(520, 1040, 0.25, 0.07)
	elif int(Save.d.get("land_seen", 0)) != land_cells.size():
		Save.d["land_seen"] = land_cells.size()
	for m in molangs:
		if is_instance_valid(m):
			m.queue_free()
	molangs.clear()
	var list: Array = []
	for t in range(Save.DEX_FROM, Save.DEX_TO + 1):
		var e: Dictionary = Save.dex().get(str(t), {})
		if Save.dex_has(t):      # 데려온 아이만 (스위치 meet_grow 를 끄면 한 번이라도 만든 숫자)
			# 분화한 몰랑이는 제 생활방식 섬에서 지내요 (반짝이는 처음 섬에 남아요)
			var away := ISLES.moved(Save, t)
			if (isle == "" and not away) or (isle != "" and away and ISLES.isle_of(t) == isle):
				list.append(["t:%d" % t, false, int(e["n"])])
			if isle == "" and int(e.get("s", 0)) > 0 and Save.dex_has(t):
				list.append(["t:%d" % t, true, int(e["s"])])
	for bm in Save.BOX_MOLS:
		var n := int(Save.boxmol().get(bm["id"], 0))
		# 수중생물 상자 몰랑이는 물속 섬이 열리면 거기서 지내요 (isles.gd box_away)
		var away_to: String = ISLES.box_away(Save, str(bm["id"]))
		if n > 0 and ((isle == "" and away_to == "") or (isle != "" and away_to == isle)):
			list.append(["b:" + str(bm["id"]), false, n])
	if list.is_empty() and isle == "":
		list.append(["t:1", false, 0])
	var water := _show_kind(isle) == "water_cube" or _show_kind(isle) == "lake_d2"
	if water and list.is_empty():       # 아직 수중생물 몰랑이가 없으면 구경용으로 몇 마리 (모으면 진짜 내 몰랑이로 바뀌어요)
		for bm in Save.BOX_MOLS:
			if bool(bm.get("sea", false)) and list.size() < 6:
				list.append(["b:" + str(bm["id"]), false, 0])
	_add_fluffs(list)
	if list.size() > 30:
		var key := func(it): return str(it[0]).substr(2) if str(it[0]).begins_with("b:") else int(str(it[0]).substr(2))
		var rank := func(it) -> int:      # 2 = 반짝임·각성 준비 · 1 = 아직 첫 대화 전 · 0 = 나머지
			if it[1]:
				return 0
			var k = key.call(it)
			if Save.pals().has(str(it[0])) and not it[1]: return 3
			if Save.Grow.ready(k) or Save.Story.awake_ready(k):
				return 2
			return 0 if Save.Story.met(k) or Save.Story.met_before(k) else 1
		var by := [[], [], [], []]
		for it in list:
			by[rank.call(it)].append(it)
		list = by[0] + by[1] + by[2] + by[3]      # 눌러야 하는 아이는 빠지지 않게 (못 누르면 못 자라고, 각성도 못 해 새 섬이 안 열려요)
		list = list.slice(list.size() - 30)       # 너무 많으면 큰 숫자·상자 몰랑이 쪽으로 (가벼움)
	_fill_roam()
	for it in list:
		var m := HomeMolang.new()
		mol_root.add_child(m)
		m.ground = ground_y
		m.water = water
		m.setup(str(it[0]), bool(it[1]), int(it[2]), roam, FLOOR_TOP)
		# 섬 안에 서로 떨어지게 자리 잡기 (예전엔 한쪽에 뭉쳐 있었음)
		var best_p := Vector2.ZERO
		var best_d := -1.0
		for tries in 24:
			var cc: Vector2i = roam[randi() % roam.size()]
			var p := Vector2(cc.x, cc.y) + Vector2(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3))
			var dmin := 99.0
			for o in molangs:
				dmin = minf(dmin, p.distance_to(Vector2(o.position.x, o.position.z)) - o.r)
			if dmin > best_d:
				best_d = dmin
				best_p = p
		m.position = Vector3(best_p.x, ground_y(best_p.x, best_p.y), best_p.y)
		molangs.append(m)
		if is_instance_valid(_rider) and m.look.is_empty() and not m.shiny and m.t == _rider.t:
			m.visible = false      # 분화해서 날아오는 중 — 내려앉을 때 나타나요
	if empty_hint:
		empty_hint.visible = Save.dex_count() + Save.boxmol_count() <= (0 if Save.Grow.on() else 1) and not focusing
	_d1_birth_check()
	_talk_marks()
	_d1_decor_pop()


## ───────── 새 홈 맵: 새 몰랑이가 부서진 구조체에서 튀어나와요 [사용자 요청 2026-12-16 · 스위치 d1_birth] ─────────
## 이미 나온 아이는 Save.d["born"] 에 적어 두고(없으면 지금 있는 아이들을 다 나온 걸로), 처음 보는 아이만 한 마리씩 연출해요.
const D1_BIRTH_AT := Vector3(-2.4, 4.4, 5.0)      # 구조체가 부서져 열린 곳 (게임 좌표)
var _d1_birth_busy := false


func _d1_birth_key(m: Node) -> String:
	return str(m.who) + ("s" if m.shiny else "")


func _d1_birth_check() -> void:
	if isle != "" or _show_kind("") != "home_d1" or not Save.feat("d1_birth", true):
		return
	var keys: Array = []
	for m in molangs:
		if m.made > 0:
			keys.append(_d1_birth_key(m))
	if not Save.d.has("born"):
		Save.d["born"] = keys.duplicate() if keys.size() > 1 else []      # 예전 저장: 지금 있는 아이들은 이미 나온 걸로 (첫 아이 하나뿐이면 그 아이부터 보여 줘요)
		Save.save()
	var born: Array = Save.d["born"]
	var fresh: Array = []
	for m in molangs:
		if m.made > 0 and not born.has(_d1_birth_key(m)):      # made 0 = 아무도 없을 때 서 있는 구경용 아이 (태어난 게 아니에요)
			m.visible = false
			m.held = true
			fresh.append(m)
	if not fresh.is_empty() and not _d1_birth_busy:
		_d1_birth_run(fresh.size())


## 홈 섬만 보이는 때인가 (창·페이지·공개 장면·섬 넘기기가 없을 때). 탄생 연출은 이때만 — 데려오기 카드나 상점 위에 창이 겹쳐 뜨고 누르기를 가로채던 것 [2026-12-17 02시]
func _home_clear() -> bool:
	return page_tab == "" and not focusing and not isle_busy and stage_pop == null \
		and not (shop_panel != null and is_instance_valid(shop_panel)) \
		and not (menus and menus.sheet != null and is_instance_valid(menus.sheet))


func _d1_unborn() -> Node3D:
	var born: Array = Save.d.get("born", [])
	for m in molangs:
		if is_instance_valid(m) and m.made > 0 and not born.has(_d1_birth_key(m)):
			return m
	return null


## n = 기다리는 아이 수. 셋 이상(상자 10개 등)이면 한 마리마다 창을 띄우지 않고 다 나온 뒤 한 번만 [자동 결정 2026-12-17]
func _d1_birth_run(n: int) -> void:
	_d1_birth_busy = true
	await get_tree().create_timer(0.9).timeout
	var came := 0
	while true:
		while isle == "" and not _home_clear():      # 창을 닫고 홈이 보일 때까지 기다려요 (그사이 섬이 다시 지어져도 아래에서 새로 찾아요)
			await get_tree().process_frame
			if not is_inside_tree():
				return
		if not is_inside_tree():      # 태어나는 사이 판으로 나갔으면 그만 — 남은 아이는 다음에 홈에 올 때 (12-19)
			return
		var m := _d1_unborn() if isle == "" else null
		if m == null:
			break
		var born: Array = Save.d.get("born", [])
		born.append(_d1_birth_key(m))
		Save.d["born"] = born
		Save.save()
		came += 1
		await _d1_birth_one(m, n < 3)
	for m in molangs:      # 섬을 바꾸느라 건너뛴 아이가 숨은 채로 남지 않게
		if is_instance_valid(m) and m.held and not m.visible:
			m.held = false
			m.visible = true
	_d1_birth_busy = false
	if n >= 3 and came > 0 and _home_clear():
		_toast("새 몰랑이 %d마리가 섬에 왔어요!" % came)


func _d1_birth_one(m: Node3D, popup := true) -> void:
	var at := D1_BIRTH_AT
	var home := m.position
	var fc := _front_cells() if Save.Story.on() else []
	if not fc.is_empty():      # 태어난 아이는 화면에 보이는 자리로 내려앉아요
		var f: Vector2i = fc[randi() % fc.size()]
		home = Vector3(f.x, ground_y(f.x, f.y), f.y)
	# 1) 부서진 틈이 빛나요: 빛 + 반짝이 가루
	var fx := Node3D.new()
	fx.position = at
	mol_root.add_child(fx)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(0.72, 1.0, 0.82)
	lamp.omni_range = 4.5
	lamp.light_energy = 0.0
	fx.add_child(lamp)
	var glow := MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 0.5
	gm.height = 1.0
	gm.radial_segments = 16
	gm.rings = 8
	glow.mesh = gm
	var gmat := StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gmat.albedo_color = Color(0.75, 1.0, 0.85, 0.0)
	glow.material_override = gmat
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx.add_child(glow)
	var sp := CPUParticles3D.new()
	sp.amount = 28
	sp.lifetime = 0.9
	sp.one_shot = true
	sp.explosiveness = 0.85
	sp.emitting = false
	sp.direction = Vector3(0.6, 1.0, 0.0)
	sp.spread = 55.0
	sp.initial_velocity_min = 2.0
	sp.initial_velocity_max = 4.5
	sp.gravity = Vector3(0, -6.0, 0)
	sp.scale_amount_min = 0.5
	sp.scale_amount_max = 1.1
	var qm := QuadMesh.new()
	qm.size = Vector2(0.16, 0.16)
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.albedo_color = Color(0.85, 1.0, 0.8, 0.9)
	var pg := GradientTexture2D.new()      # 네모 조각으로 보이던 가루를 동그란 빛으로 [2026-12-17 02시]
	pg.fill = GradientTexture2D.FILL_RADIAL
	pg.fill_from = Vector2(0.5, 0.5)
	pg.fill_to = Vector2(0.5, 0.0)
	pg.width = 32
	pg.height = 32
	pg.gradient = Gradient.new()
	pg.gradient.set_color(0, Color.WHITE)
	pg.gradient.set_color(1, Color(1, 1, 1, 0))
	pmat.albedo_texture = pg
	qm.material = pmat
	sp.mesh = qm
	fx.add_child(sp)
	sfx_tone("mol_birth", 420, 1260, 0.5, 0.08)
	var t1 := create_tween().set_parallel(true)
	t1.tween_property(lamp, "light_energy", 1.6, 0.55).set_trans(Tween.TRANS_SINE)
	t1.tween_property(gmat, "albedo_color:a", 0.85, 0.55)
	t1.tween_property(glow, "scale", Vector3.ONE * 1.9, 0.55).from(Vector3.ONE * 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await t1.finished
	# 2) 몰랑이가 튀어나와 제자리로 통통
	sp.emitting = true
	if is_instance_valid(m):
		m.position = at
		m.scale = Vector3.ONE * 0.15
		m.visible = true
		var mid := at.lerp(home, 0.5) + Vector3(0, 2.4, 0)
		var t2 := create_tween()
		t2.tween_method(func(k: float):
			if is_instance_valid(m):
				m.position = at.lerp(mid, k).lerp(mid.lerp(home, k), k)
				m.scale = Vector3.ONE * lerpf(0.15, 1.0, minf(1.0, k * 1.6)), 0.0, 1.0, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		var t3 := create_tween().set_parallel(true)
		t3.tween_property(lamp, "light_energy", 0.0, 0.8)
		t3.tween_property(gmat, "albedo_color:a", 0.0, 0.6)
		t3.tween_property(glow, "scale", Vector3.ONE * 2.6, 0.6)
		await t2.finished
		if is_instance_valid(m):
			m.position = home
			m.scale = Vector3.ONE
			m.held = false
			sfx_tone("mol_land", 660, 990, 0.18, 0.06)
			if not popup:
				pass      # 한꺼번에 여럿: 머리 위 「…」로 기다려요 (한 마리씩 눌러서 첫 대화)
			elif not m.shiny and Save.Story.on() and not Save.Story.met(m.gkey()):
				if _home_clear(): await _first_talk(m)
			else:
				await _d1_birth_popup(m)
	get_tree().create_timer(1.2).timeout.connect(fx.queue_free)


class TapWatch:
	extends Node
	var hit := false
	func _input(e: InputEvent) -> void:
		if (e is InputEventScreenTouch and e.pressed) or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
			hit = true


var birth_card: Control      # 지금 떠 있는 탄생 창 (first_coach 가 글을 겹치지 않게 봐요)


## 어떤 몰랑이가 나왔는지 알려 주는 창 (누르거나 3.5초 뒤 닫힘)
func _d1_birth_popup(m: Node3D) -> void:
	var nm := ""
	var sub := ""
	var col := Color("#fff1d6")
	if str(m.who).begins_with("t:"):
		var t := int(m.t)
		nm = "숫자 %d 몰랑이" % int(pow(2, t))
		var spc: Dictionary = Save.species(t)
		col = Color(str(spc.get("fur", "#fff1d6")))
		sub = ("%s로 자라는 중" % str(spc.get("animal", ""))) if Save.species_known(t) and spc.has("animal") else "어떤 아이로 자랄까요?"
	else:
		nm = str(m.look.get("n", "몰랑이"))
		col = Color(str(m.look.get("col", "#fff1d6")))
		sub = str(Save.RARITY[clampi(int(m.look.get("r", 0)), 0, Save.RARITY.size() - 1)]) + " 몰랑이"
	if m.shiny:
		nm = "반짝이 " + nm
	while toast_t > 0.0 and _home_clear():      # 같은 자리에 뜨는 알림 글과 겹쳐 둘 다 안 읽히지 않게, 알림이 사라진 뒤에 [2026-12-17 야간 QA]
		await get_tree().process_frame
	if not _home_clear():
		return
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	var watch := TapWatch.new()      # 화면 아무 데나 누르면 닫혀요 (누르기는 가로채지 않아서 아래 탭도 한 번에 눌려요)
	layer.add_child(watch)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Mol.panel(false, 32))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	birth_card = card
	card.set_anchors_preset(Control.PRESET_CENTER_TOP)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.position.y = get_viewport().get_visible_rect().size.y * 0.27
	layer.add_child(card)
	var pad := MarginContainer.new()
	for sd in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + sd, 30 if sd in ["left", "right"] else 20)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(pad)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(v)
	var l0 := Mol.lbl("새 몰랑이가 태어났어요!", 24, Color("#a9e8ff"), "b")
	l0.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l0)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(row)
	var dot := Panel.new()      # 그 아이 털 색
	dot.custom_minimum_size = Vector2(34, 34)
	var ds := StyleBoxFlat.new()
	ds.bg_color = col
	ds.set_corner_radius_all(17)
	ds.set_border_width_all(3)
	ds.border_color = Color(1, 1, 1, 0.85)
	dot.add_theme_stylebox_override("panel", ds)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(dot)
	var l1 := Mol.lbl(nm, 38, Color.WHITE, "b")
	row.add_child(l1)
	var l2 := Mol.lbl(sub, 23, Color("#d9d0ff"), "m")
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l2)
	card.pivot_offset = Vector2(160, 60)
	card.scale = Vector2(0.7, 0.7)
	card.modulate.a = 0.0
	var tin := create_tween().set_parallel(true)
	tin.tween_property(card, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tin.tween_property(card, "modulate:a", 1.0, 0.2)
	var left := 3.5
	while not watch.hit and left > 0.0 and toast_t <= 0.0 and _home_clear():
		await get_tree().process_frame
		left -= get_process_delta_time()
	var tout := create_tween()
	tout.tween_property(card, "modulate:a", 0.0, 0.18)
	await tout.finished
	layer.queue_free()


func _update_mood() -> void:
	var s := _sky_now()
	var night: float = s["night"]
	sun.light_energy = lerpf(0.75, 0.3, night)
	sun.light_color = Color(1.0, 0.93, 0.82).lerp(Color(0.6, 0.75, 0.9), night)
	env.ambient_light_color = Color(0.95, 0.92, 0.86).lerp(Color(0.42, 0.6, 0.66), night)
	env.ambient_light_energy = lerpf(0.6, 0.9, night)
	fill.light_energy = lerpf(0.3, 0.4, night)
	fill.light_color = Color(1.0, 0.95, 0.88).lerp(Color(0.45, 0.75, 0.8), night)
	rim.light_energy = lerpf(0.35, 0.28, night)
	rim.light_color = Color(1.0, 0.9, 0.78).lerp(Color(0.55, 0.95, 0.85), night)
	env.glow_intensity = lerpf(0.2, 1.0, night)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.9
	if Save.feat("tone_soft", true):
		# [사용자 요청 2026-12-09] ACES 는 파스텔 털을 칙칙하게 누르고 흰 털을 회색빛으로 만들어서 → Filmic + 노출 1.05 (털 색이 맑게)
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.tonemap_exposure = 1.05
	if ISLES.is_show(isle) or _show_kind(isle) != "":
		# 디자인 보기 섬: 블렌더에서 본 색 그대로 보이게 — 밤에도 낮 조명, 약한 주변광, 글로우 거의 없음, 리니어 톤맵
		sun.light_energy = 0.95
		sun.light_color = Color(1.0, 0.96, 0.9)
		env.ambient_light_color = Color(0.86, 0.9, 1.0)
		env.ambient_light_energy = 0.42
		fill.light_energy = 0.22
		fill.light_color = Color(0.85, 0.92, 1.0)
		rim.light_energy = 0.3
		rim.light_color = Color(1.0, 0.92, 0.8)
		env.glow_intensity = 0.08
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR      # 텍스처 색 그대로 (블렌더 「Standard」 보기와 같은 방식)
		env.tonemap_exposure = 1.0
	if Save.feat("tone_blender", true):
		# [사용자 요청 2026-12-09] 「블렌더에서 렌더한 정도의 색감」: 블렌더 4.x 기본 색 처리(AgX)와 같은 방식으로 모든 섬을 맞춰요.
		# 리니어는 색이 쨍하고, ACES 는 칙칙했음. 노출은 data/islands.json tone_exposure
		env.tonemap_mode = Environment.TONE_MAPPER_AGX
		env.tonemap_exposure = float(ISLES.conf().get("tone_exposure", 1.0))
	sun.rotation_degrees = Vector3(-50, 100, 0)
	if _show_kind(isle) == "home_d1":
		# 새 홈 맵: 블렌더 화면(위에서 내리는 부드러운 빛 3개 + 푸른 주변광, AgX)에 맞춘 값 — isle_showcase.gd D1_LOOK
		var L: Dictionary = SHOW.D1_LOOK
		sun.light_energy = float(L["sun"])
		sun.light_color = L["sun_color"]
		sun.rotation_degrees = L["sun_rot"]
		env.ambient_light_color = L["amb_color"]
		env.ambient_light_energy = float(L["amb"])
		fill.light_energy = float(L["fill"])
		fill.light_color = L["fill_color"]
		rim.light_energy = float(L["rim"])
		env.glow_intensity = float(L["glow"])
		env.tonemap_mode = Environment.TONE_MAPPER_AGX
		env.tonemap_exposure = float(L["exposure"])
	env.fog_enabled = false
	if _show_kind(isle) == "lake_d2":
		# 호수 맵: 물속 — 청록 주변광 + 거리 안개 (isle_showcase.gd LAKE_LOOK)
		var LL: Dictionary = SHOW.LAKE_LOOK
		sun.light_energy = float(LL["sun"])
		sun.light_color = LL["sun_color"]
		sun.rotation_degrees = Vector3(-78, 100, 0)
		env.ambient_light_color = LL["amb_color"]
		env.ambient_light_energy = float(LL["amb"])
		fill.light_energy = 0.15
		rim.light_energy = 0.0
		env.glow_intensity = 0.05
		env.tonemap_mode = Environment.TONE_MAPPER_AGX
		env.tonemap_exposure = float(LL["exposure"])
		env.fog_enabled = true
		env.fog_light_color = LL["fog"]
		env.fog_density = float(LL["fog_density"])
	if _show_kind(isle) == "forest_e4":
		# 가을숲 맵: 꿀빛 햇살 + 옅은 호박색 안개 (isle_showcase.gd FOREST_LOOK)
		var FL: Dictionary = SHOW.FOREST_LOOK
		sun.light_energy = float(FL["sun"])
		sun.light_color = FL["sun_color"]
		sun.rotation_degrees = Vector3(-52, 118, 0)
		env.ambient_light_color = FL["amb_color"]
		env.ambient_light_energy = float(FL["amb"])
		fill.light_energy = float(FL["fill"])
		rim.light_energy = 0.0
		env.glow_intensity = float(FL["glow"])
		env.tonemap_mode = Environment.TONE_MAPPER_AGX
		env.tonemap_exposure = float(FL["exposure"])
		env.fog_enabled = true
		env.fog_light_color = FL["fog"]
		env.fog_density = float(FL["fog_density"])
	var mood = ISLES.info(isle).get("mood") if isle != "" and _show_kind(isle) != "forest_e4" else null      # 층마다 다른 빛 (data/islands.json mood) [사용자 요청 2026-12-16]
	if mood is Dictionary:
		var tint := Color(str(mood.get("tint", "#ffffff")))
		sun.light_energy *= float(mood.get("sun", 1.0))
		fill.light_energy *= float(mood.get("sun", 1.0))
		env.ambient_light_energy *= float(mood.get("amb", 1.0))
		sun.light_color *= tint
		env.ambient_light_color *= tint
	sun_far.visible = Save.feat("home_merge", true) and (_show_kind(isle) == "home_d1")
	if sun_far.visible:
		sun_far.light_energy = sun.light_energy
		sun_far.light_color = sun.light_color
		sun_far.rotation = sun.rotation


var sky_pic: TextureRect


func _build_sky() -> void:
	var back := CanvasLayer.new()
	back.layer = -1
	add_child(back)
	sky_grad = Gradient.new()
	var gt := GradientTexture2D.new()
	gt.gradient = sky_grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 256
	var sky_rect := TextureRect.new()
	sky_rect.texture = gt
	sky_rect.stretch_mode = TextureRect.STRETCH_SCALE
	sky_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(sky_rect)
	# 피그마 홈 배경: 구름 낀 하늘 그림 (낮에만 · 밤엔 서서히 사라져요)
	sky_pic = TextureRect.new()
	sky_pic.texture = load("res://assets/ui/kit/tw_bg.jpg")
	sky_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	sky_pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(sky_pic)
	var star_layer := Control.new()
	star_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	star_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(star_layer)
	for i in 40:
		var s := ColorRect.new()
		s.size = Vector2(3, 3)
		s.color = Color("#fff8dc")
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		star_layer.add_child(s)
		stars.append([s, randf(), randf() * 0.55, randf() * 9.0])
	_update_sky(0.0)
	var cloud_layer := Control.new()
	cloud_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	cloud_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(cloud_layer)
	_make_clouds(cloud_layer)
	cloud_layer.visible = false     # 구름이 버튼·아이콘 뒤에 겹쳐 보여서 빼요
	# 섬은 다시 3D (픽셀 블록 섬 + 돌아다니는 3D 몰랑이). HD 섬 그림(2D)은 12-06 에 지웠어요 (사용자 결정)
	var front := CanvasLayer.new()
	front.layer = 1
	add_child(front)
	if Save.feat("isle_fog_band", true):      # 위·아래 안개 띠 (사용자 요청 2026-12-16 · scripts/fog_band.gd)
		fog_band = FOG_BAND.new()
		front.add_child(fog_band)
	snow = CPUParticles2D.new()
	snow.amount = 50
	snow.lifetime = 14.0
	snow.preprocess = 14.0
	snow.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	snow.direction = Vector2(0, 1)
	snow.spread = 8.0
	snow.gravity = Vector2.ZERO
	snow.initial_velocity_min = 40.0
	snow.initial_velocity_max = 80.0
	snow.scale_amount_min = 3.0
	snow.scale_amount_max = 6.0
	snow.color = Color(1, 1, 1, 0.85)
	front.add_child(snow)
	snow.emitting = false       # 시안: 맑은 하늘 (눈 없음)
	snow.visible = false
	for s in stars:
		s[0].visible = false


# ───────────────────────── 카메라 ─────────────────────────

## 새 홈 맵(home_d1)은 블렌더 카메라(D1 • Portrait)와 같은 자리에서 봐요 [사용자 요청 2026-12-16]:
## 높이 각도는 고정, 좌우로는 ±10° 까지만, 확대·축소만 자유. 다른 섬으로 가면 예전 시점으로 돌아와요.
const D1_YAW := 1.5638            # 블렌더 카메라가 보는 방향
const D1_PITCH := -0.4108         # 아래로 23.5° (블렌더 카메라 13.5° 에서 10° 더 숙임 — 바닥이 더 보이게 [사용자 요청 2026-12-17])
const D1_PIVOT := Vector3(0.53, 3.3, 0.55)
const D1_DIST := 15.6
const D1_YAW_FREE := 0.1745       # 10°
var _d1_view := false
var _fv_isle := ""
var _vclouds: Node3D      # 블록 구름 — 새 홈 맵에서는 뒤 배경 그림 앞에 떠 보여서 숨겨요


## 그 섬의 고정 시점 (없으면 빈 것): 새 홈 맵 · 호수 맵
func _fixed_view() -> Dictionary:
	if isle == "" and Save.feat("main_stage_d1", true):
		return {"yaw": D1_YAW, "pitch": D1_PITCH, "pivot": D1_PIVOT, "dist": D1_DIST}
	if isle != "" and _show_kind(isle) == "lake_d2":
		return SHOW.LAKE_VIEW
	if isle != "" and _show_kind(isle) == "forest_e4":
		return SHOW.FOREST_VIEW
	return {}


## 호수 식생이 나타난 정도: 호수 몰랑이 0마리 = 조금, lake_full(8)마리에서 전부
func _lake_decor_frac(id: String) -> float:
	var n := lake_decor_test if lake_decor_test >= 0 else ISLES.count(Save, id)
	return clampf(float(n) / 8.0, 0.0, 1.0)


var lake_decor_test := -1      # 시험용: 호수 몰랑이 수를 이 값으로 치고 식생을 보여요


func _d1_view_on() -> bool:
	return isle == "" and Save.feat("main_stage_d1", true)


func _update_camera() -> void:
	var fv := _fixed_view()
	if not fv.is_empty():
		if not focusing:      # 몰랑이를 가까이 볼 때(focusing)는 그 연출이 시점을 정해요
			if not _d1_view or _fv_isle != isle:
				yaw = float(fv["yaw"])
			pivot = fv["pivot"]
			pitch = float(fv["pitch"])
			yaw = clampf(yaw, float(fv["yaw"]) - D1_YAW_FREE, float(fv["yaw"]) + D1_YAW_FREE)
		_d1_view = true
		_fv_isle = isle
	elif _d1_view:
		_d1_view = false
		pivot = Vector3(0.0, FLOOR_TOP, 0.0)
		pitch = deg_to_rad(-30.0)
	if not _d1_view and not focusing and Save.feat("cam_limited", true):
		# 다른 섬도 홈처럼: 높이 각도 고정 · 좌우 ±10° · 확대만 [사용자 요청 2026-12-16]
		pitch = deg_to_rad(-30.0)
		yaw = clampf(yaw, D1_YAW - D1_YAW_FREE, D1_YAW + D1_YAW_FREE)
	var dir := Vector3(0, 0, 1).rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, yaw)
	var look := pivot + Vector3(0, -0.4, 0)
	var dist := zoom * _dist_k()
	cam.global_transform = Transform3D(Basis(), look + dir * dist).looking_at(look, Vector3.UP)
	cam.fov = _vfov()
	# 섬이 위 프로필과 아래 버튼 묶음 사이(화면 위쪽 1/3쯤)에 오게 시선을 내려요
	cam.v_offset = -dist * 0.14
	if island_home and island_home.v2:
		# 홈 v2: 섬을 섬 영역 가운데에 (화면 가운데에서 얼마나 아래인지만큼 시선을 내려요)
		cam.v_offset = -island_home.v2.view_shift() * 2.0 * dist * tan(deg_to_rad(cam.fov) * 0.5)
	if _vclouds:
		_vclouds.visible = not _d1_view and _show_kind(isle) != "forest_e4"      # 가을숲 맵도 흰 산호 천장 앞에 떠 보여서 숨겨요
	if _d1_view:
		# 블렌더 화면 그대로 (섬이 화면 아래쪽, 뒤 배경이 위쪽). 몰랑이에게 다가갈 때는 다가간 만큼만 시선을 내려요 —
		# 공개·분화 연출의 시작과 끝에서 화면이 위아래로 튀고, 끝난 뒤 몇 초 동안 섬이 올라간 채 있던 것 [2026-12-17 야간 QA]
		cam.v_offset *= clampf((_focus_zoom - zoom) / maxf(1.0, _focus_zoom - 7.5), 0.0, 1.0) if focusing else 0.0
	if _focus_flat and focusing:      # 새로 생긴 물체를 화면 한가운데에
		cam.v_offset = 0.0
	fill.rotation_degrees = Vector3(-18, rad_to_deg(yaw) + 20.0, 0)
	_place_isles()


const CAM_HFOV := 32.0


func _zoom_to(z: float) -> void:
	zoom = clampf(z, _zoom_lo(), _zoom_hi())
	_update_camera()


func _restore_view() -> void:
	var v: Dictionary = Save.home_view
	Save.home_view = {}
	if v.is_empty():
		return
	yaw = float(v.get("yaw", yaw))
	zoom = clampf(float(v.get("zoom", zoom)), _zoom_lo(), _zoom_hi())


func _go_game(m: String) -> void:
	Save.next_mode = m
	Save.home_view = {"yaw": yaw, "zoom": zoom}
	get_tree().change_scene_to_file("res://scenes/game.tscn")


## 웹: 브라우저·홈 화면 앱이 예전 빌드를 캐시해 두는 경우가 있어서(PWA), version.txt 를 새로 받아 비교해요.
## 다르면 위에 「새 버전」 띠 → 누르면 캐시를 비우고 새로 고침.
const BuildId := preload("res://scripts/build_id.gd")


## 새 버전 받기 (JS). 옛 서비스워커가 이 페이지를 쥐고 있는 동안엔 fetch 가 옛 캐시로 빠질 수 있어서,
## 1) 서비스워커·캐시 삭제 → 주소 바꿔 다시 열기  2) 다시 열린 페이지(서비스워커 없음)가 아직 옛 버전이면
## 파일을 cache:'reload' 로 새로 받아 브라우저 HTTP 캐시까지 갈아 끼우고 한 번 더 열기. (자동, 최대 3번)
const UPD_JS := "(async function(){try{var n=+(sessionStorage.getItem('mlupd')||0);sessionStorage.setItem('mlupd',n+1);}catch(e){}try{if(navigator.serviceWorker){var rs=await navigator.serviceWorker.getRegistrations();for(var r of rs){await r.unregister();}}if(window.caches){var ks=await caches.keys();for(var k of ks){await caches.delete(k);}}if(!(navigator.serviceWorker&&navigator.serviceWorker.controller)){var fs=['index.html','index.js','index.pck','index.wasm','index.audio.worklet.js','index.audio.position.worklet.js','index.service.worker.js','index.manifest.json'];await Promise.all(fs.map(function(f){return fetch(f,{cache:'reload'}).catch(function(){})}));}}catch(e){}location.replace(location.pathname+'?u='+Date.now());})()"


## 버튼 없이: 옛 버전이 열렸으면 조용히 새로 받아 다시 열어요 (한 번만). PWA 서비스워커는 껐어요.
func _check_update() -> void:
	if not OS.has_feature("web") or BuildId.ID == "dev":
		return
	JavaScriptBridge.eval("window.__mlv='';fetch('version.txt?t='+Date.now(),{cache:'no-store'}).then(function(r){return r.ok?r.text():''}).then(function(t){window.__mlv=(t||'').trim()}).catch(function(){})")
	await get_tree().create_timer(2.5).timeout
	var v := str(JavaScriptBridge.eval("window.__mlv||''"))
	var tried := str(JavaScriptBridge.eval("(function(){try{return sessionStorage.getItem('mlupd')||'0'}catch(e){return '0'}})()")).to_int()
	if v == BuildId.ID:
		if tried > 0:
			JavaScriptBridge.eval("try{sessionStorage.removeItem('mlupd')}catch(e){}")
		_note_new_build()
		return
	if v == "" or tried >= 2:
		return
	JavaScriptBridge.eval(UPD_JS)


## 업데이트 날짜 「12월 7일 11:06」 (로컬 빌드는 빈칸)
static func build_date_text() -> String:
	var day: String = BuildId.DATE
	if day.length() < 16:
		return ""
	return "%d월 %d일 %s" % [day.substr(5, 2).to_int(), day.substr(8, 2).to_int(), day.substr(11, 5)]


## 새 빌드로 처음 열었으면 한 번 「새 버전으로 업데이트됐어요 · 빌드 … · 날짜」 (폰에서 바뀐 걸 바로 알게).
## version.txt 와 같다고 확인됐을 때만 불러서(받기 실패·옛 캐시 빌드면 기록 안 함) 중복·누락이 없어요.
## 처음 설치는 기록만, 이 기능 전부터 하던 저장(seen_build 없음 + 처음 안내 끝)은 업데이트로 보고 알림.
## [자동 결정 2026-12-07] 끄기: data/features.json build_toast
func _note_new_build() -> void:
	if BuildId.ID == "dev" or not Save.feat("build_toast", true):
		return
	var prev := str(Save.d.get("seen_build", ""))
	if prev == BuildId.ID:
		return
	Save.d["seen_build"] = BuildId.ID
	Save.save()
	if prev != "" or str(Save.d.get("onb", "")) == "done":
		var day := build_date_text()
		_toast("새 버전으로 업데이트됐어요\n빌드 " + BuildId.ID + ((" · " + day) if day != "" else ""))
		toast_t = 4.0   # 두 줄이라 조금 더 오래


## 공유: 웹은 폰 공유 창(안 되면 링크 복사), 앱은 링크 복사. 서버가 있으면 내 친구 코드를 붙여요 (받은 사람이 열면 친구 추가)
func share_game() -> void:
	var url := "https://araland2004-spec.github.io/Molang-top/"
	var code: String = Save.league.friend_code()
	if code != "":
		url += "?f=" + code
	var best := int(Save.d.get("best", 0))
	var txt := "몰랑팝에서 같이 놀자! 내 최고 점수 %s · 몰랑이 %d마리 모았어" % [_comma(best), Save.dex_count() + Save.boxmol_count()]
	if OS.has_feature("web"):
		var js := "(function(){var d={title:'몰랑팝',text:%s,url:%s};if(navigator.share){navigator.share(d).catch(function(){});return 'share';}navigator.clipboard&&navigator.clipboard.writeText(d.text+' '+d.url);return 'copy';})()" % [JSON.stringify(txt), JSON.stringify(url)]
		var r = JavaScriptBridge.eval(js)
		if str(r) == "copy":
			_toast("링크를 복사했어요 · 친구에게 붙여 넣어 보내요")
		return
	DisplayServer.clipboard_set(txt + " " + url)
	_toast("링크를 복사했어요 · 친구에게 붙여 넣어 보내요")


## [사용자 요청 2026-12-09] 오늘의 판은 늘 오늘의 판 창으로 (예전엔 오늘 한 뒤 누르면 랭킹으로 갔어요). 오늘 한 뒤엔 창에서 오늘 기록 + 「내일 또 도전」
func open_daily_or_rank() -> void:
	if Save.league.played_today() and not Save.feat("daily_no_rank", true):
		menus.open_rank("daily")
	else:
		open_daily_popup()


## 피그마 11 「오늘의 판」: 청록 판 + 분홍 챌린지 카드(몰랑이 · 규칙 이름 · 설명) + 금색 「도전하기 ▶」
func open_daily_popup() -> void:
	var c:=PopArt.popup(menus)
	var rule:Dictionary=Save.league.rule()
	var done:bool=Save.league.played_today()
	var head:=PopArt.panel(c,95,58,450,110,55)
	PopArt.pic(head,PopArt.glyph(6),22,-22,127,127)
	PopArt.label(head,"오늘의 판",156,0,263,110,55)
	var body:=PopArt.panel(c,22,204,596,430,46)
	PopArt.label(body,"오늘의 규칙",34,22,528,73,52)
	var badge:=PopArt.panel(body,88,111,164,164,82)
	PopArt.pic(badge,PopArt.glyph(7),18,18,128,128)
	var pill:=PopArt.panel(body,268,143,237,102,51,true)
	PopArt.label(pill,str(rule.get("n","오늘의 판")),26,0,185,102,48,PopArt.INK)      # 「100번 승부」가 알약 끝에 닿지 않게 양옆 26
	PopArt.label(body,str(rule.get("d","")),18,274,560,54,29)
	var foot:=PopArt.panel(body,48,330,500,78,32)
	PopArt.pic(foot,PopArt.glyph(6),50,4,70,70)
	PopArt.label(foot,"오늘 기록 "+GameCore.score_text(Save.league.today_score()) if done else "하루 한 번 · 최대 %d회" % Save.league.rule_throws(str(rule["id"])),122,0,350,78,31,PopArt.GOLD if done else Color.WHITE)
	var go:=PopArt.button(c,"내일 또 도전" if done else "도전하기",68,673,504,119,Callable(),not done,51)
	go.set_meta("wide", true)
	go.set_meta("coach", "daily_go")      # 처음 안내 화살표 (first_coach.gd)
	go.custom_minimum_size.y = 116
	go.disabled = done
	go.pressed.connect(func():
		if Save.league.played_today():
			return
		menus.close_sheet()
		_go_game("daily"))


# ───────────────────────── 매 프레임 ─────────────────────────

func _process(delta: float) -> void:
	if input_guard > 0:
		input_guard -= delta
	var now := Time.get_ticks_msec() / 1000.0
	_update_sky(now)
	if Engine.get_process_frames() % 30 == 0:
		_update_mood()
	var vs := get_viewport().get_visible_rect().size
	snow.position = Vector2(vs.x * 0.5, -20)
	snow.emission_rect_extents = Vector2(vs.x * 0.6, 10)
	_separate()
	_drift_clouds(delta)
	if is_instance_valid(_rider): _rider_step(delta)
	# 가만히 두면 섬이 천천히 돌아요
	idle_t += delta
	if idle_t > 6.0 and touches.is_empty():
		if not _d1_view and not Save.feat("cam_limited", true):      # 시점 고정일 땐 혼자 돌지 않아요
			yaw += delta * 0.06
		_update_camera()
	hud_t -= delta
	if hud_t <= 0 and jelly_btn:
		hud_t = 1.0
		_paint_hud()
		_paint_farm()
	if toast_t > 0:
		toast_t -= delta
		toast_label.modulate.a = clampf(toast_t * 2.0, 0, 1)


## 몰랑이끼리 겹치지 않게 살짝 밀어내요 (땅에 있을 때만, 섬 밖으로는 안 나가게)
func _separate() -> void:
	var n := molangs.size()
	for i in n:
		var a = molangs[i]
		if not is_instance_valid(a):
			continue
		for j in range(i + 1, n):
			var b = molangs[j]
			if not is_instance_valid(b):
				continue
			var d := Vector2(b.position.x - a.position.x, b.position.z - a.position.z)
			var want: float = (a.r + b.r) * 1.15
			var l := d.length()
			if l < want and l > 0.0001:
				var push := d / l * (want - l) * 0.5
				if a.hop_t < 0.0 and not a.busy:      # 이야기 장면 중인 아이는 안 밀어요 (숨겨 둔 다른 아이들이 지나가며 밀어서 대화 도중 화면 밖으로 나갔어요, 12-20 QA)
					a.position.x -= push.x
					a.position.z -= push.y
				if b.hop_t < 0.0 and not b.busy:
					b.position.x += push.x
					b.position.z += push.y
	# 섬 칸 밖으로 나가면 가장 가까운 칸 쪽으로
	for m in molangs:
		if is_instance_valid(m):
			var k := Vector2i(roundi(m.position.x), roundi(m.position.z))
			if not land_set.has(k):
				var best := Vector2.ZERO
				var bd := 1e9
				for c in land_cells:
					var dd := Vector2(c.x, c.y).distance_squared_to(Vector2(m.position.x, m.position.z))
					if dd < bd:
						bd = dd
						best = Vector2(c.x, c.y)
				var p := Vector2(m.position.x, m.position.z).move_toward(best, 0.08)
				m.position.x = p.x
				m.position.z = p.y


# ───────────────────────── 구름 ─────────────────────────
## 하늘에 천천히 흘러가는 뭉게구름 (그림 파일 없이 동그라미로). 밤엔 어둡고 옅게

class Cloud extends Control:
	var puffs: Array = []
	var col := Color(1, 1, 1, 0.85)
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		# 납작한 바닥 위에 가운데가 볼록한 뭉게구름
		var n := randi_range(3, 4)
		for k in n:
			var u := (k - (n - 1) / 2.0) / maxf(1.0, (n - 1) / 2.0)     # -1 ~ 1
			puffs.append([Vector2(u * 46.0, -18.0 * (1.0 - u * u) + randf_range(-3, 3)), 26.0 + 16.0 * (1.0 - u * u)])
	func _draw() -> void:
		var shade := Color(col.r * 0.9, col.g * 0.92, col.b * 0.97, col.a)
		# 바닥(납작한 캡슐) → 볼록한 윗부분
		draw_rect(Rect2(-60, 0, 120, 22), shade)
		draw_circle(Vector2(-60, 11), 11, shade)
		draw_circle(Vector2(60, 11), 11, shade)
		for p in puffs:
			draw_circle(p[0], p[1], col)
		draw_rect(Rect2(-60, -2, 120, 13), col)


var clouds: Array = []


func _make_clouds(parent: Control) -> void:
	var vs := get_viewport().get_visible_rect().size
	for k in 5:
		var c := Cloud.new()
		var sc := randf_range(0.7, 1.3)
		c.scale = Vector2.ONE * sc
		c.position = Vector2(randf() * vs.x, vs.y * (0.08 + 0.42 * randf()))
		parent.add_child(c)
		clouds.append([c, randf_range(6.0, 16.0) * sc])


func _drift_clouds(dt: float) -> void:
	if clouds.is_empty() or not (clouds[0][0] as Control).is_visible_in_tree():
		return      # 구름 층을 숨겨 둔 동안엔 움직이지 않아요 (매 프레임 헛일)
	var vs := get_viewport().get_visible_rect().size
	var night: float = _sky_now()["night"]
	var col := Color(1, 1, 1, 0.8).lerp(Color(0.3, 0.36, 0.55, 0.16), night)
	for c in clouds:
		var node: Cloud = c[0]
		node.position.x += c[1] * dt
		if node.position.x > vs.x + 200:
			node.position.x = -200
			node.position.y = vs.y * (0.08 + 0.42 * randf())
		if node.col != col:
			node.col = col
			node.queue_redraw()


# ───────────────────────── 입력 ─────────────────────────

func _unhandled_input(e: InputEvent) -> void:
	if input_guard > 0:
		return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_to(zoom * 0.9)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_to(zoom * 1.1)
		return
	if focusing and (e is InputEventScreenDrag or (e is InputEventScreenTouch and e.pressed)):
		return      # 공개 연출 동안은 섬을 돌리지 않아요
	if e is InputEventScreenTouch:
		idle_t = 0.0
		if e.pressed:
			if _over_ui(e.position):
				return
			touches[e.index] = e.position
			if touches.size() == 1:
				tap_travel = 0.0
				tap_multi = false
			else:
				tap_multi = true
				gesture_dist = maxf(_two_dist(), 1.0)
		else:
			if not touches.has(e.index):
				return
			touches.erase(e.index)
			if touches.size() == 0 and not tap_multi and tap_travel < 14.0:
				_on_tap(e.position)
			if touches.size() >= 2:
				gesture_dist = maxf(_two_dist(), 1.0)
		return
	if e is InputEventScreenDrag and touches.has(e.index):
		idle_t = 0.0
		touches[e.index] = e.position
		tap_travel += e.relative.length()
		if touches.size() == 1 and tap_travel >= 14.0:
			var lim: bool = _d1_view or Save.feat("cam_limited", true)
			yaw -= e.relative.x * (0.002 if lim else 0.006)
			if not lim:
				pitch = clampf(pitch - e.relative.y * 0.003, deg_to_rad(-60.0), deg_to_rad(-18.0))
			_update_camera()
		elif touches.size() >= 2:
			var d := maxf(_two_dist(), 1.0)
			_zoom_to(zoom * gesture_dist / d)
			gesture_dist = d


func _two_dist() -> float:
	var k := touches.keys()
	return (touches[k[0]] - touches[k[1]]).length()


func _over_ui(pos: Vector2) -> bool:
	for i in range(hud_blocks.size() - 1, -1, -1):
		if not is_instance_valid(hud_blocks[i]):
			hud_blocks.remove_at(i)
	if menus and menus.sheet != null and is_instance_valid(menus.sheet):
		return true
	if (shop_panel != null and is_instance_valid(shop_panel)) or stage_pop != null:
		return true
	for c in hud_blocks:
		if c == island_home and island_home.world_rect().has_point(pos):
			continue
		if c.is_visible_in_tree() and c.get_global_rect().has_point(pos):
			return true
	return false


var _tri: TriangleMesh
var _tri_of: Mesh
var _tri_inv := Transform3D()
## 지금 섬 모양(StageLand 한 덩이)의 삼각형 — 처음 쓸 때 한 번만 만들어요
func _stage_tri() -> TriangleMesh:
	var n := land_root.find_child("StageLand", true, false) as MeshInstance3D if land_root else null
	if n == null or n.mesh == null:
		return null
	if _tri_of != n.mesh:
		_tri_of = n.mesh
		_tri = n.mesh.generate_triangle_mesh()
	_tri_inv = n.global_transform.affine_inverse()
	return _tri


## p 를 pt 각도·거리 dist 에서 볼 때 땅·블록에 가리지 않는 방향 (지금 방향에서 가까운 것부터). 다 가리면 가장 덜 가리는 쪽
func _clear_yaw(p: Vector3, pt: float, dist: float, from := INF) -> float:
	var y0 := yaw if from == INF else yaw + wrapf(from - yaw, -PI, PI)
	var best := y0
	var best_hit := 1e9
	for i in 16:
		var y1 := y0 + ceilf(i / 2.0) * (PI / 8.0) * (1.0 if i % 2 == 0 else -1.0)
		var dir := Vector3(0, 0, 1).rotated(Vector3.RIGHT, pt).rotated(Vector3.UP, y1)
		var hit := 0.0
		for k in 12:
			var q := p + Vector3(0, 0.45, 0) + dir * (0.5 + k * 0.4)
			if 0.5 + k * 0.4 < dist and ground_y(q.x, q.z) > q.y:
				hit += 1.0
		# 바로 앞 블록이 발밑·볼을 가리지 않게: 몸 아래쪽과 양옆도 봐요 (가까운 2칸 안만 — 더 앞은 카메라가 잘라 내요) [2026-12-17 03시]
		var sd := Vector3(dir.z, 0, -dir.x).normalized() * 0.42
		for g in [Vector3(0, 0.12, 0), sd + Vector3(0, 0.3, 0), -sd + Vector3(0, 0.3, 0)]:
			for k in 6:
				var q: Vector3 = p + g + dir * (0.45 + k * 0.3)
				if ground_y(q.x, q.z) > q.y:
					hit += 1.0
					break
		# 나무·기둥·바위: 섬이 한 덩이 모양이라 삼각형에 직접 쏘아 봐요. 가까운 것(카메라가 잘라 내지 못하는 2칸 안)은 더 크게 쳐요
		var tri := _stage_tri()
		if tri:
			var side := Vector3(dir.z, 0, -dir.x).normalized()
			for g in [Vector3(0, 0.5, 0), side * 0.45 + Vector3(0, 0.5, 0), side * -0.45 + Vector3(0, 0.5, 0), Vector3(0, 1.15, 0)]:
				var a0: Vector3 = _tri_inv * (p + g)
				if not tri.intersect_segment(a0, _tri_inv * (p + g + dir * 2.2)).is_empty():
					hit += 3.0
				elif not tri.intersect_segment(a0, _tri_inv * (p + g + dir * dist)).is_empty():
					hit += 1.0
		if hit < best_hit - 0.5:
			best_hit = hit
			best = y1
		if best_hit <= 0.0:
			break
	return best


## 홈에 왔을 때 반짝이는 아이가 있으면: 그 아이가 앞에 오게 섬을 돌리고 그 자리에서 기다리게 해요
func _show_ready() -> bool:
	for m in molangs:
		if is_instance_valid(m) and m.mark() in ["up", "awake"]:
			m.hold_still(40.0)
			idle_t = -14.0      # 그동안은 섬이 저절로 안 돌아요
			var y1 := _clear_yaw(m.global_position, pitch, 20.0, atan2(m.global_position.x, m.global_position.z))      # 섬 앞쪽으로
			create_tween().tween_method(func(v: float): yaw = v; _update_camera(), yaw, y1, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			_toast("%s 반짝여요! 톡 눌러 봐요" % (Mol.josa(str(m.look["n"]), "이", "가") if not m.look.is_empty() else Save.mol_label(m.t) + " 몰랑이가"))
			return true
	return false


## 공개 장면에서 카메라와 아이 사이를 가리는 장식·다른 몰랑이를 잠깐 숨겨요 (숨긴 것들을 돌려줌)
func _hide_front(m: Node3D, v0: Array, v1: Array, skip: Node3D = null) -> Array:
	var out := []
	for o in molangs:
		if is_instance_valid(o) and o != m and o.visible:
			o.visible = false
			out.append(o)
	pivot = v1[0]; zoom = v1[1]; yaw = v1[2]; pitch = v1[3]
	_update_camera()
	var eye := cam.global_position
	var side := cam.global_transform.basis.x
	pivot = v0[0]; zoom = v0[1]; yaw = v0[2]; pitch = v0[3]
	_update_camera()
	var goals := []
	for q in [Vector2(0, 0.5), Vector2(-0.6, 0.5), Vector2(0.6, 0.5), Vector2(0, 1.3)]:
		goals.append(m.global_position + side * q.x + Vector3(0, q.y, 0))
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not n.visible or n is MultiMeshInstance3D or n is CPUParticles3D or m.is_ancestor_of(n) or (skip and skip.is_ancestor_of(n)) or not n.is_visible_in_tree():
			continue
		var box: AABB = n.global_transform * n.get_aabb()
		if box.size.length() > 12.0:
			continue
		for g in goals:
			if box.intersects_segment(eye, g):
				n.visible = false
				out.append(n)
				break
	return out


## 다 자란 아이 공개: 카메라가 다가가고 → 말랑하게 눌렸다가 귀·꼬리가 뽁 → 제자리로 (스위치 meet_grow) [사용자 결정 2026-12-16]
var focusing := false
var _focus_zoom := 0.0      # 연출을 시작할 때의 카메라 거리
func _reveal(m: Node3D) -> void:
	if Save.Story.on():
		await _reveal_story(m)
		return
	var gift := Save.Grow.first_gift(m.gkey())
	var gs: int = Save.Grow.reveal(m.gkey())
	if gs>0 and gift>0: _toast("첫 귀 선물 · 젤리 +%d" % gift)
	if gs <= 0:
		return
	focusing = true
	_focus_zoom = zoom
	if empty_hint: empty_hint.hide()
	m.hold_still(4.0)
	var v0 := [pivot, zoom, yaw, pitch]
	var near0: float = cam.near
	var p: Vector3 = m.global_position
	var y1 := _clear_yaw(p, deg_to_rad(-38.0), 6.5 * _dist_k())
	var v1 := [p + Vector3(0, 0.75, 0), 6.5, y1, deg_to_rad(-38.0)]
	var hid := _hide_front(m, v0, v1)
	var go := func(k: float, a: Array, b: Array):
		idle_t = 0.0
		pivot = a[0].lerp(b[0], k); zoom = lerpf(a[1], b[1], k); yaw = lerpf(a[2], b[2], k); pitch = lerpf(a[3], b[3], k)
		_update_camera()
	var tw := create_tween()
	tw.tween_method(go.bind(v0, v1), 0.0, 1.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		cam.near = maxf(0.05, 6.5 * _dist_k() - 1.9)      # 카메라와 아이 사이를 가리는 기둥·울타리는 잘라 내요
		if is_instance_valid(m):
			m.reveal(gs)
		Save.buzz(45)
		sfx_tone("jg_awaken", 520, 1560, 0.32, 0.1)
		_toast(Save.Grow.reveal_text(m.gkey(), gs)))
	tw.tween_interval(2.4)
	tw.tween_callback(func():
		cam.near = near0
		for n in hid:
			if is_instance_valid(n): n.visible = true)
	tw.tween_method(go.bind(v1, v0), 0.0, 1.0, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func(): focusing = false)


# ───────────────────────── 몰랑이와 이야기 (스위치 story · 글 data/story.json) [사용자 결정 2026-12-17] ─────────────────────────
const MolTalk := preload("res://scripts/ui/mol_talk.gd")


## 카메라가 몰랑이에게 다가가요. 돌려받은 것을 _close_out 에 넘기면 제자리로
func _close_in(m: Node3D, sec := 0.55) -> Dictionary:
	focusing = true
	_focus_zoom = zoom
	if empty_hint: empty_hint.hide()
	m.hold_still(600.0)
	m.busy = true
	m._check_ready()
	_talk_hud(false)
	var v0 := [pivot, zoom, yaw, pitch]
	var near0: float = cam.near
	var p: Vector3 = m.global_position
	var y1 := _clear_yaw(p, deg_to_rad(-22.0), 4.5 * _dist_k())
	var v1 := [p + Vector3(0, 0.6, 0), 4.5, y1, deg_to_rad(-22.0)]      # 아래 말풍선 자리만큼 몰랑이를 위로
	var hid := _hide_front(m, v0, v1)
	await _cam_tween(v0, v1, sec).finished
	cam.near = maxf(0.05, 4.5 * _dist_k() - 1.9)
	if is_instance_valid(m):
		m.face_cam()
	return {"v0": v0, "v1": v1, "near": near0, "hid": hid}


func _close_out(m, c: Dictionary) -> void:      # m 은 그사이 섬이 다시 지어져 없어졌을 수도 있어요
	cam.near = c["near"]
	for n in c["hid"]:
		if is_instance_valid(n): n.visible = true
	if is_instance_valid(m):
		m.busy = false
		m.hold_still(1.5)
	await _cam_tween(c["v1"], c["v0"], 0.6).finished
	focusing = false
	_update_camera()      # 섬마다 정해진 시점으로 한 번 더 맞춰요
	_talk_hud(true)
	_talk_marks()


## 이야기하는 동안 홈 버튼들은 쉬어요 (몰랑이와 말풍선만 보이게)
var _scene_block: CanvasLayer      # 장면 동안 누르기를 막는 투명 판
func _talk_hud(show: bool) -> void:
	# 버튼은 투명해질 뿐이라 그대로 두면 안 보이는 아래 탭·플레이 버튼이 눌려 장면 위로 상점이 열렸어요 → 말풍선(layer 7) 아래에 투명 판
	if not show and not is_instance_valid(_scene_block):
		_scene_block = CanvasLayer.new()
		_scene_block.layer = 6
		var stop := Control.new()
		stop.set_anchors_preset(Control.PRESET_FULL_RECT)
		stop.mouse_filter = Control.MOUSE_FILTER_STOP
		_scene_block.add_child(stop)
		add_child(_scene_block)
	elif show and is_instance_valid(_scene_block):
		_scene_block.queue_free()
		_scene_block = null
	for c in hud_layer.get_children():
		if c is CanvasItem:
			c.create_tween().tween_property(c, "modulate:a", 1.0 if show else 0.0, 0.2)


## 새로 태어난(또는 아직 말을 안 나눈) 아이의 첫인사
func visit_pal(k) -> void:
	if not _home_clear(): return
	var to:=preload("res://scripts/ui/grow_chip.gd").home_of(k)
	if to!=isle:
		var ids:=ISLES.unlocked(Save)
		if not ids.has(to): return
		await switch_isle(to,signi(ids.find(to)-ids.find(isle)))
		await get_tree().create_timer(0.7).timeout
	if not _home_clear() or isle!=to: return
	for m in molangs:
		if not is_instance_valid(m) or not m.visible or m.shiny or m.fluff or str(m.who)!=Save.Story.key_of(k): continue
		if m.can_reveal():
			_reveal(m)
			return
		var c:=await _close_in(m)
		if is_instance_valid(m):
			m.poke()
			await get_tree().create_timer(1.35).timeout
		await _close_out(m,c)
		return
	_toast("친구가 섬에 도착하는 중이에요")

func _first_talk(m: Node3D) -> void:
	var k = m.gkey()
	var c := await _close_in(m)
	if is_instance_valid(m):
		if m.m3d: m.m3d.react(14, 1.6)
		m.squash = 1.0
	Save.Story.mark_met(k)
	marks.title("새 몰랑이!" if not Save.Story.met_before(k) else "첫 대화", Save.Story.title(k))
	await MolTalk.talk(self, k, Save.Story.lines(k, "birth"))
	if is_instance_valid(m) and m.m3d: m.m3d.react(11, 1.4)
	await _close_out(m, c)


## 귀 · 꼬리(상자 몰랑이는 제 모습 · 다 큼): 다가가서 한마디 → 뽁 → 한마디
func _reveal_story(m: Node3D) -> void:
	var k = m.gkey()
	if focusing or not Save.Grow.ready(k):
		return
	var s: int = Save.Grow.stage(k) + 1
	var ln: Array = Save.Story.lines(k, ["ear", "tail"][s - 1] if not (k is String) else "g%d" % s)
	var c := await _close_in(m)
	if ln.size() > 1:
		await MolTalk.talk(self, k, [ln[0]])
	var gift := Save.Grow.first_gift(k)
	if is_instance_valid(m) and Save.Grow.reveal(k) > 0:
		m.reveal(s)
		Save.buzz(45)
		sfx_tone("jg_awaken", 520, 1560, 0.32, 0.1)
		marks.burst(cam.unproject_position(m.head_pos()), Color("#ffd84a"))
		var reveal_title: String = ["귀가 나왔어요!", "꼬리가 나왔어요!"][s - 1] if not (k is String) else ["제 모습이 나왔어요!", "다 자랐어요!"][s - 1]
		marks.title("첫 귀 선물 · 젤리 +%d" % gift if gift>0 else reveal_title)
		await get_tree().create_timer(1.9).timeout
		if is_instance_valid(m): m.face_cam()
	if not ln.is_empty():
		await MolTalk.talk(self, k, [ln[-1]])
	await _close_out(m, c)


## 각성: 빛나는 아이를 누르면 다가가서 대화 → 빛에 감싸여 팡 → 한마디 → 새 섬으로 (스위치 awake_tap)
func _awaken(m: Node3D) -> void:
	var k = m.gkey()
	if focusing or not Save.Story.awake_ready(k):
		return
	var ln: Array = Save.Story.lines(k, "awake")
	var c := await _close_in(m)
	if ln.size() > 1:
		await MolTalk.talk(self, k, ln.slice(0, -1))
	if is_instance_valid(m):
		Save.Story.awaken(int(k))
		m._check_ready()
		m.awaken_fx()
		sfx_tone("jg_awaken", 390, 1560, 0.8, 0.1)
		await get_tree().create_timer(0.75).timeout
		Save.buzz(70)
		sfx_tone("ui_reward", 660, 1320, 0.14, 0.12)
		marks.burst(cam.unproject_position(m.head_pos()), Color("#b78cff"))
		marks.title("각성!", Save.mol_label(int(k)) + " 몰랑이")
		await get_tree().create_timer(1.3).timeout
	if not ln.is_empty():
		await MolTalk.talk(self, k, [ln[-1]])
	await _close_out(m, c)
	refresh_ui()
	# 이 아이의 새 섬으로 (다른 섬 소식이 밀려 있어도 이 아이가 먼저)
	var to: String = ISLES.isle_of(int(k))
	if to != "" and ISLES.on(Save) and not Save.isle_bought(to):      # 갈 섬이 아직 잠겨 있으면 여기 남고, 섬을 열지 바로 물어봐요 (스위치 growth_econ)
		if island_home:
			island_home.refresh()
		preload("res://scripts/ui/isle_nav.gd").ask_open(self, ISLES.info(to))
		return
	if to == "" or not ISLES.on(Save) or not Save.feat("evolve_cam"):
		check_isle_news()
		return
	var seen = Save.d.get("isle_seen", [])
	var opened: bool = not (seen is Array and seen.has(to))
	ISLES.mark_seen(Save, to)
	ISLES.mark_moved(Save, int(k))
	Save.save()
	_follow_evolve(int(k), opened)


## 지금 시점에서 화면 가운데쯤에 보이는 칸들 (위 버튼·아래 탭에 안 가리는 곳)
func _front_cells() -> Array:
	var out: Array = []
	var vs := get_viewport().get_visible_rect().size
	for c in roam:
		var p := Vector3(c.x, ground_y(c.x, c.y), c.y)
		if cam.is_position_behind(p):
			continue
		var q := cam.unproject_position(p) / vs
		if absf(q.x - 0.5) * vs.x < minf(vs.x * 0.32, 300.0) and q.y > 0.46 and q.y < 0.76:
			out.append(c)
	return out


## 「…」는 한 섬에 셋까지만 — 예전부터 있던 아이가 많을 때 화면이 어지럽지 않게
func _talk_marks() -> void:
	var left := 3
	var front := _front_cells()
	for m in molangs:
		if not is_instance_valid(m):
			continue
		m.mute_talk = false
		m.front_cells = front
		if m.mark() == "talk":
			m.mute_talk = left <= 0
			left -= 1


## 분화: 카메라가 그 몰랑이를 붙잡고 새 섬까지 따라가요 (스위치 evolve_cam) [사용자 요청 2026-12-16]
## 살던 섬에서 다가가기 → 폴짝 떠올라 화면 앞에 떠서 같이 이동(뒤로 섬이 지나감) → 새 섬에 내려앉기 → 한 바퀴 돌며 보여 주기 → 섬 전체
var _rider: Node3D          # 이동하는 동안 카메라 앞에 떠 있는 몰랑이
var _rider_k := 0.0         # 0 = 떠나온 자리, 1 = 카메라 앞
var _rider_from := Vector3.ZERO
var _rider_t := 0.0


func _cam_view(a: Array) -> void:
	idle_t = 0.0
	pivot = a[0]; zoom = a[1]; yaw = a[2]; pitch = a[3]
	_update_camera()


func _cam_mix(k: float, a: Array, b: Array) -> void:
	_cam_view([a[0].lerp(b[0], k), lerpf(a[1], b[1], k), lerpf(a[2], b[2], k), lerpf(a[3], b[3], k)])


func _cam_tween(a: Array, b: Array, sec: float) -> Tween:
	var tw := create_tween()
	tw.tween_method(_cam_mix.bind(a, b), 0.0, 1.0, sec).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	return tw


func _mol_of(t: int) -> Node3D:
	for m in molangs:
		if is_instance_valid(m) and m.look.is_empty() and not m.shiny and m.t == t and m.made > 0:
			return m
	return null


func _rider_step(dt: float) -> void:
	_rider_t += dt
	var vs := get_viewport().get_visible_rect().size
	var front := cam.project_position(vs * Vector2(0.5, 0.47), 8.5)
	var bob := Vector3(0, sin(_rider_t * 3.2) * 0.12, 0)
	_rider.global_position = _rider_from.lerp(front + bob, _rider_k) + Vector3(0, sin(_rider_k * PI) * 0.8, 0)
	var dv := cam.global_position - _rider.global_position
	_rider.rotation.y = atan2(dv.x, dv.z) + sin(_rider_t * 2.0) * 0.35
	var s := sin(_rider_t * 6.4) * 0.05
	_rider.body.scale = Vector3(1.0 - s, 1.0 + s, 1.0 - s)


func _follow_evolve(t: int, opened: bool) -> void:
	var id: String = ISLES.isle_of(t)
	if focusing or id == "" or not ISLES.unlocked(Save).has(id):
		return
	focusing = true
	_focus_zoom = zoom
	if empty_hint: empty_hint.hide()
	var who := Save.mol_label(t)
	var near0: float = cam.near
	var base := [pivot, zoom, yaw, pitch]
	var old := _mol_of(t)
	if old and isle != id:
		old.hold_still(6.0)
		var y1 := _clear_yaw(old.global_position, deg_to_rad(-34.0), 7.5 * _dist_k())
		var v1 := [old.global_position + Vector3(0, 0.75, 0), 7.5, y1, deg_to_rad(-34.0)]
		var hid := _hide_front(old, base, v1)
		_toast("%s 몰랑이가 새 섬으로 떠나요!" % who if Save.Story.awake_on() else "%s 몰랑이가 분화해요!" % who)
		await _cam_tween(base, v1, 0.6).finished
		if is_instance_valid(old):
			old.squash = 1.0
			old.face_cam()
		Save.buzz(40)
		sfx_tone("jg_awaken", 520, 1560, 0.32, 0.1)
		await get_tree().create_timer(0.7).timeout
		for n in hid:
			if is_instance_valid(n): n.visible = true
		if is_instance_valid(old):
			molangs.erase(old)
			old.set_process(false)
			if old.shadow: old.shadow.visible = false
			_rider = old
			_rider_from = old.global_position
			_rider_k = 0.0
			create_tween().tween_property(self, "_rider_k", 1.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		base[2] = y1
		await _cam_tween(v1, base, 0.7).finished
	if isle != id:
		var ids := ISLES.unlocked(Save)
		await switch_isle(id, 1 if ids.find(id) > ids.find(isle) else -1, opened)
		if opened:
			await get_tree().create_timer(0.7).timeout      # 새 섬 칸이 올라오는 걸 잠깐
	var m := _mol_of(t)
	if m:
		m.hold_still(12.0)
		m.visible = _rider == null
		var b2 := [pivot, zoom, yaw, pitch]
		var y2 := _clear_yaw(m.global_position, deg_to_rad(-34.0), 6.5 * _dist_k(), atan2(m.global_position.x, m.global_position.z))
		var v2 := [m.global_position + Vector3(0, 0.75, 0), 6.5, y2, deg_to_rad(-34.0)]
		var hid2 := _hide_front(m, b2, v2, _rider)
		if _rider:
			_rider_from = m.global_position
			create_tween().tween_property(self, "_rider_k", 0.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		await _cam_tween(b2, v2, 0.9).finished
		cam.near = maxf(0.05, 6.5 * _dist_k() - 1.9)
		if _rider:
			_rider.queue_free()
			_rider = null
		if is_instance_valid(m):
			m.visible = true
			m.squash = 1.0
			m.face_cam()
			m.Parts.burst(m, m.r)
			if m.m3d: m.m3d.react(11, 2.4)
			Save.buzz(40)
			sfx_tone("ui_reward", 660, 1320, 0.12, 0.12)
			_toast(("「%s」%s 열렸어요! %s" % [ISLES.name_of(id), Mol.josa(ISLES.name_of(id), "이", "가").right(1), who]) + " 몰랑이가 여기서 지내요" if opened else "%s 몰랑이가 「%s」에 도착했어요" % [who, ISLES.name_of(id)])
			await get_tree().create_timer(0.9).timeout
			if is_instance_valid(m):      # 앞모습 → 한 바퀴 돌며 귀·꼬리까지
				await m.create_tween().tween_property(m, "rotation:y", m.rotation.y + TAU, 2.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).finished
			await get_tree().create_timer(0.5).timeout
		cam.near = near0
		for n in hid2:
			if is_instance_valid(n): n.visible = true
		# 떠나온 홈 섬의 시점(base)이 아니라 지금 섬의 시점으로 돌아가요 — 새 섬이 비뚤게 잡힌 채 남던 것 [2026-12-17 야간 QA]
		var y3 := clampf(y2, D1_YAW - D1_YAW_FREE, D1_YAW + D1_YAW_FREE) if Save.feat("cam_limited", true) else y2
		var fv := _fixed_view()
		if not fv.is_empty(): y3 = float(fv["yaw"])      # 시점이 정해진 섬(가을숲·호수)은 그 방향 그대로 — 10° 비뚤게 남아 왼쪽에 배경 밖 남색 하늘이 보였어요 (12-20 QA)
		await _cam_tween(v2, [b2[0], _cam_zoom_for_land(), y3, b2[3]], 0.8).finished
	if _rider:
		_rider.queue_free()
		_rider = null
	if island_home:
		island_home.refresh()
	focusing = false


## 몰랑이 누르기: 화면에서 가장 가까운 몰랑이가 폴짝 + 이름
func _on_tap(pos: Vector2) -> void:
	if focusing:
		return
	var best: Node3D = null
	var best_d := 90.0
	for m in molangs:
		if not is_instance_valid(m):
			continue
		var w: Vector3 = m.head_pos()
		if cam.is_position_behind(w):
			continue
		var d := cam.unproject_position(w).distance_to(pos)
		if marks and m.mark() != "":
			d = minf(d, (marks.at_of(m) as Vector2).distance_to(pos))      # 느낌표를 눌러도 돼요
		if m.mark() != "":
			d = maxf(0.0, d - 60.0)      # 표시(느낌표 · 「…」)가 있는 아이는 그 근처를 눌러도 되게
		if d < best_d:
			best_d = d
			best = m
	if best == null or (best.mark() == "" and best_d > 40.0):
		if _on_tube(pos):
			Snd.sfx("ui_open")
			open_revive()
			return
	if best == null:
		return
	if best.can_reveal():
		_reveal(best)
		return
	match best.mark():
		"awake":
			_awaken(best)
			return
		"talk":
			_first_talk(best)
			return
	best.poke()
	Save.buzz(10)
	sfx_tone("mol_poke", 700 + best.t * 30, 980 + best.t * 30, 0.08, 0.06)
	var nm := GameCore.num_text(best.t)
	if best.fluff:
		_toast("%s 솜털이" % best.look["n"])
	elif not best.look.is_empty():
		_toast("%s · %s · %d마리" % [best.look["n"], Save.RARITY[int(best.look["r"])], best.made])
	elif best.made <= 0:
		_toast("나는 몰랑이! 같은 숫자를 여러 번 만들면 친구를 데려올 수 있어요" if Save.Grow.on() else "나는 몰랑이! 게임에서 새 숫자를 만들면 친구들이 놀러 와요")
	elif best.shiny:
		_toast("반짝이 %s 몰랑이 · 만난 %d번" % [nm, best.made])
	else:
		_toast("%s 몰랑이 · 만든 %d번" % [nm, best.made])


# ───────────────────────── HUD ─────────────────────────

func refresh_ui() -> void:
	for c in hud_groups:
		c.visible = true
	if empty_hint:
		empty_hint.visible = Save.dex_count() + Save.boxmol_count() <= (0 if Save.Grow.on() else 1) and not focusing
	# 새로 받은 타이틀 알림 (스위치 titles, scripts/titles.gd)
	var fresh: Array = preload("res://scripts/titles.gd").check(Save)
	if not fresh.is_empty():
		var nm := str(preload("res://scripts/titles.gd").info(str(fresh[0])).get("name", ""))
		_toast.call_deferred("타이틀을 받았어요! 「%s」%s · 프로필에서 바꿀 수 있어요" % [nm, (" 외 %d개" % (fresh.size() - 1)) if fresh.size() > 1 else ""])
		sfx_tone.call_deferred("ui_reward", 660, 1320, 0.12, 0.12)
	_paint_hud()
	_apply_page()


func _paint_farm() -> void:
	if is_instance_valid(farm_bar):
		farm_bar.visible = Save.farm_rate() > 0 and page_tab == ""
		if farm_bar.visible:
			farm_bar.refresh()
		if is_instance_valid(farm_btn):
			farm_btn.visible = false
		return
	if not is_instance_valid(farm_btn):
		return
	var rate := Save.farm_rate()
	farm_btn.visible = rate > 0 and page_tab == "" and Save.farm_pending() > 0
	if rate <= 0:
		return
	if not Save.d.has("farm_t"):
		Save.d["farm_t"] = Time.get_unix_time_from_system()
	var p := Save.farm_pending()
	farm_btn.text = ("몰랑이 농장 · 젤리 %d 받기" % p) if p > 0 else ("몰랑이 농장 · " + Save.farm_rate_label(str(rate)))


func set_page(tab: String) -> void:
	# 섬 이동 안내만 걷어내고 보상·오류 알림은 그대로 둬요.
	if tab != "" and home_hint_active:
		home_hint_active = false
		toast_t = 0.0
		toast_label.modulate.a = 0.0
	page_tab = tab
	_apply_page()


func _apply_page() -> void:
	var home := page_tab == ""
	if island_home:
		island_home.visible = home
		for group in hud_groups: group.hide()
		island_home.select_page(page_tab)
		empty_hint.hide()
	_apply_theme()
	for n in [logo_node, daily_btn, crow_node]:
		if is_instance_valid(n):
			n.visible = home and island_home == null
	if empty_hint and not home:
		empty_hint.visible = false
	_paint_farm()
	if dock_btns.is_empty(): return
	var selection: String = "home" if home else page_tab
	if dock_selected == selection: return
	dock_selected = selection
	var keys := dock_btns.keys()
	var active := keys.find(selection)
	for i in keys.size():
		var key:String = keys[i]
		var b:Button = dock_btns[key]
		var art:Control = b.get_child(0)
		var selected := i == active
		var side := signf(i-active) if active>=0 else 0.0
		var shift := side * (9.0 if abs(i-active)==1 else 4.0) if active >= 0 else 0.0
		var target := Vector2(shift * 0.45, -15 if selected else 0)
		var zoom := 1.035 if selected else 0.96      # 홈(고른 탭 없음)에선 넷 다 같은 크기
		if dock_motion.has(key): dock_motion[key].kill()
		var tw := b.create_tween().set_parallel()
		dock_motion[key] = tw
		tw.set_trans(Tween.TRANS_BACK if selected else Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		var duration := 0.36 if selected else 0.22
		tw.tween_property(art, "position", target, duration)
		tw.tween_property(art, "scale", Vector2.ONE*zoom, duration)
		tw.tween_property(art.material, "shader_parameter/active", 1.0 if selected else 0.0, 0.18).set_trans(Tween.TRANS_SINE)


## 아래 탭: 홈 버튼 없이, 지금 보는 페이지의 탭을 한 번 더 누르면 홈으로 (스위치 dock_toggle) [사용자 요청 2026-12-16]
func dock_toggle() -> bool:
	return Save.feat("dock_toggle", true)


func _dock_home(key: String) -> bool:
	if not dock_toggle() or page_tab != key:
		return false
	menus.close_sheet()
	return true


var dock_selected := ""
var dock_motion := {}

var prof_btn: Button
var gear_btn: Button
var chip_btns: Array = []
var icon_chips := {}
var _hud_light := {}      # 밝은 화면용 원래 모양 (처음 한 번 저장)
const PAGE_BG := {"": "tw_bg", "dex": "tw_bg", "shop": "tw_bg", "rank": "tw_bg", "quests": "tw_bg"}


## Twilight Opal 플레이 카드 (오팔 · 청록 유리)
func _tw_card(b: Button, tex: String) -> void:
	var st := Mol.tw(tex.substr(3), Vector2(20, 14))
	for k in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(k, st)
	b.custom_minimum_size.y = 140


## 화면 테마: 홈 = Twilight Opal(남색 유리) · 페이지 = 밝은 시안(크림/캔디/민트). 배경 그림과 위 줄·아래 탭을 바꿔요.
func _apply_theme() -> void:
	var dark: bool = PAGE_BG.get(page_tab, "tw_bg") == "tw_bg"
	if sky_pic:
		sky_pic.texture = load("res://assets/ui/kit/%s.jpg" % PAGE_BG.get(page_tab, "tw_bg"))
		sky_pic.modulate.a = 1.0
	var pills: Array = [prof_btn] + chip_btns
	if _hud_light.is_empty() and is_instance_valid(prof_btn):
		_hud_light["prof"] = prof_btn.get_theme_stylebox("normal")
		_hud_light["chip"] = (chip_btns[0] as Button).get_theme_stylebox("normal") if not chip_btns.is_empty() else null
		_hud_light["gear"] = gear_btn.get_theme_stylebox("normal")
	for b in pills:
		if not is_instance_valid(b):
			continue
		var is_prof: bool = b == prof_btn
		var st: StyleBox = _hud_light["prof" if is_prof else "chip"]
		if dark:
			st = Mol.tw("pill", Vector2(10 if is_prof else 18, 6 if is_prof else 10))
		for k in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
			(b as Button).add_theme_stylebox_override(k, st)
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			(b as Button).add_theme_color_override(k, Color.WHITE if dark else Mol.CREAM_TEXT)
	if name_label:
		name_label.add_theme_color_override("font_color", Color.WHITE if dark else Mol.CREAM_TEXT)
	if dex_label:
		dex_label.add_theme_color_override("font_color", Color("#C9DBFF") if dark else Color(Mol.CREAM_TEXT, 0.75))
	for k in icon_chips:
		if is_instance_valid(icon_chips[k]):
			(icon_chips[k] as Button).icon = Mol.icon(str(k), not dark)
	if is_instance_valid(gear_btn):
		var gst: StyleBox = Mol.tw("glass", Vector2(14, 14)) if dark else _hud_light["gear"]
		for k in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
			gear_btn.add_theme_stylebox_override(k, gst)
	if empty_hint:
		empty_hint.add_theme_color_override("font_color", Color.WHITE)


func dock_play() -> bool:
	return Save.feat("dock_play", true) and Save.feat("home_v2", true)


const PopArt=preload("res://scripts/ui/social_art.gd")
const Store = preload("res://scripts/ui/store_art.gd")

## 페이지 영역: 위 프로필·재화 줄 아래부터 아래 탭 바로 위까지 (ui_root 기준)
func page_inset() -> float:
	var vs:=get_viewport().get_visible_rect().size
	var ratio:=vs.x/maxf(1,vs.y)
	return 12.0 if ratio<0.49 else (16.0 if ratio<0.7 else 24.0)

## 화면 폭에 맞춰 늘리기 (data/features.json `ui_fill`, 끄면 예전 최대 폭)
func ui_fill() -> bool:
	return Save.feat("ui_fill", true)


# 펼치는 도중에는 자식의 resized가 상단 바 재배치보다 먼저 올 수 있다.
func _top_scale() -> float:
	return minf(ui_root.size.x/842.0,1.2)

func _dock_scale() -> float:
	return clampf(ui_root.size.x/720.0,1.0,1.3)

func page_rect() -> Rect2:
	var top := 252.0
	# The dock has not completed its first container layout when a page opens.
	var bottom: float = ui_root.size.y - 224.0
	if ui_fill() and shared_top:
		top = shared_top.size.y*_top_scale() + 16.0      # 폰 세로(0.855배)에선 예전 252 그대로
		bottom = ui_root.size.y - 184.0*_dock_scale() - 40.0
	var gap:=page_inset()
	if page_tab not in ["shop","rank","dex","quests","profile","friends","play"] and Save.feat("page_popup", true) and Mol.x_corner_on():
		gap += 18.0      # 모서리 X 가 절반 밖으로 나가도 화면 안에 들어오게
		top += 10.0
	return Rect2(gap, top, ui_root.size.x - 2*gap, maxf(400, bottom - top))


func refresh_names() -> void:
	if name_label:
		name_label.text = str(Save.home().get("name", "몰랑이네"))
	if avatar_icon:
		avatar_icon.set_who(Save.avatar())
	if island_home:
		island_home.refresh()      # 위 줄 프로필 사진·이름도 바로 (hud_avatar)


func toast(text: String) -> void:
	_toast(text)


func _toast(text: String) -> void:
	home_hint_active = false
	toast_label.text = Mol.keep(text)
	toast_label.z_index = 0
	toast_t = 2.4


## 떠 있는 창 안의 버튼이 보내는 알림: 창 위에 보여요 (그냥 _toast 는 창 뒤에 깔려서 눌러도 반응이 없는 것처럼 보였어요) [2026-12-17 야간 QA]
func toast_top(text: String) -> void:
	_toast(text)
	toast_label.z_index = 10


func synth_tone(f0: float, f1: float, dur: float, vol: float) -> void:
	if synth:
		synth.muted = bool(Save.d.get("muted", false))
		synth.tone(f0, f1, dur, vol)


## 기획서 ID 효과음: assets/audio/sfx/<id> 파일이 있으면 그 소리, 없으면 지금 합성음 (Snd 참고)
func sfx_tone(id: String, f0: float, f1: float, dur: float, vol: float) -> void:
	Snd.sfx(id, func(): synth_tone(f0, f1, dur, vol))


func _paint_hud() -> void:
	if island_home: island_home.refresh()

	var jn := int(Save.d.get("jelly", 0))
	if Save.jelly_seen >= 0 and jn >= Save.jelly_seen + 10:
		_jelly_gain(Save.jelly_seen, jn)
	else:
		jelly_btn.text = _cur_text(jn)
	Save.jelly_seen = jn
	dex_label.text = "몰랑이 %d/%d · %s" % [Save.dex_count(), Save.DEX_TO - Save.DEX_FROM + 1, Save.league.badge()]
	var L = Save.league
	daily_title.text = "오늘의 판 · " + str(L.rule()["n"])
	if L.played_today():
		daily_sub.text = "오늘 기록 %s" % GameCore.score_text(L.today_score())
	else:
		daily_sub.text = str(L.rule()["d"]) + ((" · %d일 연속" % L.streak()) if L.streak() > 0 else "")


## 몰랑이 얼굴 (프로필·말풍선)
func face(sz: float) -> Control:
	var av := Panel.new()
	av.custom_minimum_size = Vector2(sz, sz)
	av.add_theme_stylebox_override("panel", Mol.sb(Color(0.094, 0.231, 0.231, 0.9), Color(0.494, 0.941, 0.784, 0.3), 24, Vector2.ZERO))
	av.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var k := sz / 88.0
	var fc := ColorRect.new()
	fc.color = Color.WHITE
	fc.position = Vector2(20, 30) * k
	fc.size = Vector2(48, 30) * k
	av.add_child(fc)
	for ex in [30, 52]:
		var e := ColorRect.new()
		e.color = Color("#2a2533")
		e.position = Vector2(ex, 40) * k
		e.size = Vector2(6, 6) * k
		av.add_child(e)
	for bx in [24, 58]:
		var b := ColorRect.new()
		b.color = Color("#f7b7c2")
		b.position = Vector2(bx, 50) * k
		b.size = Vector2(6, 4) * k
		av.add_child(b)
	for c in av.get_children():
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	return av


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	hud_layer = layer
	add_child(layer)
	ui_root = Control.new()
	ui_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui_root)
	# 폴더블(펼친 화면)처럼 넓으면 가운데 최대 960 폭으로 모아요
	var fit := func():
		var vs := get_viewport().get_visible_rect().size
		var w := vs.x
		var limit:=960.0 if page_inset()>16 else 780.0
		if ui_fill():      # [사용자 요청 2026-12-09] 세로 화면은 폭 전체를 써요(폴드 펼친 화면 양옆 빈칸 없앰), 가로·정사각형만 가운데로
			limit = maxf(780.0, vs.y * 0.72)
		var m := maxf(0.0, (w - limit) / 2.0)
		ui_root.offset_left = m
		ui_root.offset_right = -m
	get_viewport().size_changed.connect(fit)
	fit.call()
	var day := Mol.is_day()
	var txt := Mol.DAY_TEXT if day else Mol.TEXT
	var sub := Mol.DAY_TEXT_SUB if day else Mol.TEXT_SUB
	var frame := Mol.Brackets.new()
	if day:
		frame.col = Mol.DAY_LINE
	frame.queue_free()      # 시안엔 모서리 장식 없음

	# 위 왼쪽: 프로필 (누르면 프로필 — 사진·이름·친구 코드)
	var tl := Button.new()
	tl.focus_mode = Control.FOCUS_NONE
	var tls := Mol.bevel(Mol.sb(Color(1, 1, 1, 0.94), Color(0, 0, 0, 0), 36, Vector2(10, 6)), Color(0.55, 0.45, 0.35, 0.35), Color.WHITE)
	for k in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
		tl.add_theme_stylebox_override(k, tls)
	prof_btn = tl
	tl.position = Vector2(26, 52)
	tl.size = Vector2(500, 112)
	tl.pressed.connect(func(): menus.open_profile())
	Mol.press(tl, "icon")
	ui_root.add_child(tl)
	hud_groups.append(tl)
	hud_blocks.append(tl)
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 18)
	ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ph.position = Vector2(10, 10)
	tl.add_child(ph)
	var avp := Panel.new()
	avp.custom_minimum_size = Vector2(92, 92)
	avp.add_theme_stylebox_override("panel", Mol.sb(Color("#2A5A60"), Color("#FFF5E5"), 30, Vector2.ZERO, 4))
	avp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ph.add_child(avp)
	avatar_icon = MolIcon.new()
	avatar_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	avatar_icon.show_num = false
	avp.add_child(avatar_icon)
	var pv := VBoxContainer.new()
	pv.alignment = BoxContainer.ALIGNMENT_CENTER
	pv.add_theme_constant_override("separation", 0)
	pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ph.add_child(pv)
	name_label = Mol.lbl(str(Save.home().get("name", "몰랑이네")), 34, Mol.CREAM_TEXT, "b")
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv.add_child(name_label)
	dex_label = Mol.lbl("", 21, Color(Mol.CREAM_TEXT, 0.75), "m")
	dex_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv.add_child(dex_label)
	# 위 오른쪽: 설정
	var gear := Button.new()
	gear.focus_mode = Control.FOCUS_NONE
	var gsb := Mol.bevel(Mol.sb(Color("#1E4A50"), Color(0, 0, 0, 0), 24, Vector2(12, 12)), Color("#0C2428"), Color(0.494, 0.941, 0.784, 0.45))
	for k in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
		gear.add_theme_stylebox_override(k, gsb)
	gear.icon = load("res://assets/ui/hd/ic_gear.png")
	gear.expand_icon = true
	gear.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Mol.press(gear, "icon")
	gear.anchor_left = 1.0
	gear.anchor_right = 1.0
	gear.offset_left = -32 - 90
	gear.offset_right = -32
	gear.offset_top = 62
	gear.offset_bottom = 62 + 90
	gear.pressed.connect(func(): menus.open_settings())
	gear_btn = gear
	ui_root.add_child(gear)
	hud_groups.append(gear)
	hud_blocks.append(gear)

	# 둘째 줄: 젤리(상점) ··· 친구 · 공유
	var chip_sb := Mol.bevel(Mol.sb(Color(1, 1, 1, 0.94), Color(0, 0, 0, 0), 999, Vector2(16, 10)), Color(0.55, 0.45, 0.35, 0.35), Color.WHITE)
	chip_sb.shadow_offset = Vector2(0, 4)
	var cur_row := HBoxContainer.new()
	cur_row.add_theme_constant_override("separation", 10)
	cur_row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	cur_row.offset_left = 36
	cur_row.offset_right = -36
	cur_row.offset_top = 182
	cur_row.offset_bottom = 182 + 72
	ui_root.add_child(cur_row)
	hud_groups.append(cur_row)
	var mk_chip := func(icon: Texture2D, text: String, cb: Callable, num := true) -> Button:
		var c := Button.new()
		c.focus_mode = Control.FOCUS_NONE
		for k in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
			c.add_theme_stylebox_override(k, chip_sb)
		c.custom_minimum_size = Vector2(128 if num else 104, 68)
		c.add_theme_font_override("font", Mol.font("num" if num else "b"))
		c.add_theme_font_size_override("font_size", 26 if num else 23)
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			c.add_theme_color_override(k, Mol.CREAM_TEXT)
		if icon:
			c.icon = icon
		c.text = text
		c.add_theme_constant_override("h_separation", 8)
		c.pressed.connect(cb)
		Mol.press(c, "icon")
		if num:
			# 시안: 재화 칩 오른쪽 + 동그라미
			c.alignment = HORIZONTAL_ALIGNMENT_LEFT
			c.custom_minimum_size.x = 196
			var pl := TextureRect.new()
			pl.texture = load("res://assets/ui/hd/ic_plus.png")
			pl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pl.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pl.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
			pl.offset_left = -50
			pl.offset_right = -18
			pl.offset_top = -16
			pl.offset_bottom = 16
			pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			c.add_child(pl)
		cur_row.add_child(c)
		hud_blocks.append(c)
		chip_btns.append(c)
		return c
	jelly_btn = mk_chip.call(_jelly_icon(), "", _open_shop)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cur_row.add_child(sp)
	var fc: Button = mk_chip.call(Mol.icon("friend", true), "", func(): menus.open_friends(), false)
	var sc2: Button = mk_chip.call(Mol.icon("share", true), "", share_game, false)
	icon_chips = {"friend": fc, "share": sc2}
	for c in [fc, sc2]:
		c.custom_minimum_size = Vector2(92, 68)
		c.expand_icon = false
		c.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.add_theme_constant_override("icon_max_width", 40)

	# 몰랑이 농장: 각성한 몰랑이들이 시간마다 젤리를 벌어 와요
	farm_btn = Mol.btn("", "sec", 24)
	var fst := Mol.tex9("kit:tw_btn_mint", 50, 44, 50, 50, Vector2(30, 14))
	fst.content_margin_bottom = 22
	for fk0 in ["normal", "hover", "focus", "pressed", "hover_pressed", "disabled"]:
		farm_btn.add_theme_stylebox_override(fk0, fst)
	farm_btn.add_theme_font_override("font", Mol.font("b"))
	for fk in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		farm_btn.add_theme_color_override(fk, Mol.MINT_TEXT)
	farm_btn.custom_minimum_size = Vector2(520, 84)
	farm_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	farm_btn.pressed.connect(func():
		var n := Save.farm_collect()
		if n > 0:
			_toast("몰랑이들이 젤리 %d개를 벌어 왔어요!" % n)
			Save.buzz(30)
		else:
			_toast("아직 모인 젤리가 없어요 · %s개" % Save.farm_rate_label(str(Save.farm_rate())))
		hud_t = 0
		_paint_farm())
	hud_blocks.append(farm_btn)     # 아래 묶음 맨 위(오늘의 판 위)에 붙여요

	# 타이틀 로고 (시안 리소스)
	var logo := TextureRect.new()
	logo.texture = load("res://assets/ui/hd/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.set_anchors_preset(Control.PRESET_CENTER_TOP)
	logo.offset_left = -140
	logo.offset_right = 140
	logo.offset_top = 290
	logo.offset_bottom = 290 + 138
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(logo)
	hud_groups.append(logo)
	logo_node = logo
	(func(): Mol.bob(logo, 7.0, 2.4)).call_deferred()

	# 처음 온 사람: 섬 위 안내
	empty_hint = Mol.lbl("같은 숫자를 여러 번 만들면\n친구를 데려올 수 있어요" if Save.Grow.on() else "게임에서 새 숫자를 만들면\n몰랑이 친구들이 놀러 와요", 24, txt, "m")
	empty_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_hint.set_anchors_preset(Control.PRESET_CENTER_TOP)
	empty_hint.offset_left = -300
	empty_hint.offset_right = 300
	empty_hint.offset_top = 560
	empty_hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	empty_hint.add_theme_constant_override("shadow_outline_size", 6)
	empty_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(empty_hint)

	# 아래 묶음
	var bot := VBoxContainer.new()
	bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot.offset_left = 18
	bot.offset_right = -18
	bot.offset_bottom = -40
	bot.offset_top = -40 - 620
	bot.alignment = BoxContainer.ALIGNMENT_END
	bot.add_theme_constant_override("separation", 22)
	bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(bot)
	hud_bot = bot
	hud_groups.append(bot)
	var n_st: int = Save.data.get("stages", []).size()
	var st_done := int(Save.d.get("prog", 0)) >= n_st
	var cur := mini(int(Save.d.get("prog", 0)), n_st - 1)
	var amber := Mol.DAY_PRIMARY_TEXT if day else Mol.AMBER
	var mint := Mol.DAY_LINE if day else Mol.MINT
	bot.add_child(farm_btn)
	# 「젤리 모으기」 막대 (로드맵 F2) — 켜져 있으면 예전 농장 버튼 대신
	if Save.feat("farm_bar", true):
		farm_bar = preload("res://scripts/ui/farm_bar.gd").new()
		farm_bar.setup(self, jelly_btn)
		hud_blocks.append(farm_bar)
		bot.add_child(farm_bar)
		bot.move_child(farm_bar, farm_btn.get_index())
	# 오늘의 판 띠
	daily_btn = Button.new()
	daily_btn.focus_mode = Control.FOCUS_NONE
	var dsb := Mol.tw("daily", Vector2(20, 12))      # Twilight Opal: 보라→청록 유리 띠
	for k in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
		daily_btn.add_theme_stylebox_override(k, dsb)
	daily_btn.custom_minimum_size.y = 128
	Mol.press(daily_btn, "primary")
	daily_btn.pressed.connect(open_daily_or_rank)
	hud_blocks.append(daily_btn)
	bot.add_child(daily_btn)
	var dv := VBoxContainer.new()
	dv.set_anchors_preset(Control.PRESET_FULL_RECT)
	dv.offset_left = 118
	dv.offset_right = -16
	dv.alignment = BoxContainer.ALIGNMENT_CENTER
	dv.add_theme_constant_override("separation", 0)
	dv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	daily_btn.add_child(dv)
	var cal := TextureRect.new()
	cal.texture = load("res://assets/ui/hd/ic_calendar.png")
	cal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cal.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	cal.offset_left = 26
	cal.offset_right = 26 + 70
	cal.offset_top = -35
	cal.offset_bottom = 35
	cal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	daily_btn.add_child(cal)
	var dcap := Mol.lbl("DAILY · 하루 한 번", 18, Color("#BFF5EA"), "b")
	dcap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dv.add_child(dcap)
	cal.visible = false
	dv.offset_left = 44
	daily_title = Mol.lbl("", 30, Color.WHITE, "b")
	daily_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dv.add_child(daily_title)
	daily_sub = Mol.lbl("", 21, Color("#E3E9FF"), "m")
	daily_sub.clip_text = true
	daily_sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	daily_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dv.add_child(daily_sub)
	var dmol := TextureRect.new()
	dmol.texture = load("res://assets/ui/hd/chr_peach.png")
	dmol.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dmol.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dmol.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	dmol.offset_left = -112
	dmol.offset_right = -12
	dmol.offset_top = -50
	dmol.offset_bottom = 46
	dmol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	daily_btn.add_child(dmol)
	(func(): Mol.bob(dmol, 5.0, 1.4)).call_deferred()
	dv.offset_right = -120
	# 스테이지 · 무한 모드
	var crow := HBoxContainer.new()
	crow_node = crow
	crow.add_theme_constant_override("separation", 24)
	bot.add_child(crow)
	var sc_btn := _big_play("gold", "flag", "스테이지\n플레이", Color("#4A2A33"))
	_tw_card(sc_btn, "tw_card_stage")
	sc_btn.pressed.connect(func(): open_stage_popup(cur, ""))
	crow.add_child(sc_btn)
	var run: Dictionary = Save.d.get("run", {})
	var going: bool = run.get("blobs", []).size() > 0 and not run.get("over", false)
	var en_btn := _big_play("mint", "infinity", "무한 모드", Color.WHITE)
	_tw_card(en_btn, "tw_card_endless")
	en_btn.pressed.connect(func(): _go_game("endless"))
	crow.add_child(en_btn)
	Mol.pop_in(sc_btn, 0.02)
	Mol.pop_in(en_btn, 0.08)
	Mol.pop_in(daily_btn, 0.0)
	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 18)
	mrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mrow.visible = false
	bot.add_child(mrow)
	for k in 3:
		if k == 1:
			mrow.add_child(Mol.lbl("MENU", 19, sub, "num_m"))
		else:
			var g := Mol.GradLine.new(Mol.DAY_LINE if day else Color(0.494, 0.941, 0.784, 0.35))
			g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			mrow.add_child(g)
	ui_root.add_child(shared_top)
	shared_top.size=Vector2(842,110)
	shared_top.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var dock:=shared_dock
	ui_root.add_child(dock)
	dock.add_theme_constant_override("separation",10)
	var arrange:=func():
		if ui_fill():
			# [사용자 요청 2026-12-09] 위 줄·아래 탭도 화면 폭에 맞춰 같은 배율로 (폰 세로 720 폭은 예전과 똑같음)
			var k:=_top_scale()
			shared_top.scale=Vector2.ONE*k
			shared_top.position=Vector2((ui_root.size.x-842*k)/2,0)
			var s:=_dock_scale()
			dock.size=Vector2(minf(680,ui_root.size.x/s-40),168)
			dock.scale=Vector2.ONE*s
			dock.position=Vector2((ui_root.size.x-dock.size.x*s)/2,ui_root.size.y-184*s)
			return
		var k:=minf(ui_root.size.x/842.0,0.88)
		shared_top.scale=Vector2.ONE*k
		shared_top.position=Vector2((ui_root.size.x-842*k)/2,0)
		var w:=minf(680,ui_root.size.x-40)
		dock.size=Vector2(w,168)
		dock.position=Vector2((ui_root.size.x-w)/2,ui_root.size.y-184)
	ui_root.resized.connect(arrange)
	arrange.call()
	var tabs:=[["home","홈",0],["book","도감",1],["play","플레이",4],["rank","랭킹",2],["shop","상점",3]]
	if dock_toggle(): tabs.remove_at(0)
	for d in tabs:
		var b:=Button.new()
		b.set_meta("snd","ui_tab")
		b.focus_mode=Control.FOCUS_NONE
		b.accessibility_name=d[1]
		for state in ["normal","hover","pressed","hover_pressed","focus","disabled"]:
			b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		b.custom_minimum_size=Vector2(0,134)
		var key:String={"home":"home","book":"dex","rank":"rank","shop":"shop","list":"quests","play":"play"}[d[0]]
		dock_btns[key]=b
		b.set_meta("coach", key)      # 처음 안내 화살표가 찾는 이름 (first_coach.gd)
		Store.dock(b,d[2],d[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		match d[0]:
			"home": b.pressed.connect(func(): menus.close_sheet())
			"book": b.pressed.connect(func():
				if not _dock_home("dex"): menus.open_dex())
			"rank": b.pressed.connect(func():
				if not _dock_home("rank"): menus.open_rank())
			"shop": b.pressed.connect(func():
				if not _dock_home("shop"): _open_shop())
		if d[0]=="play":
			b.pressed.connect(func():
				if _dock_home("play"): return
				if island_home and island_home.v2 and island_home.row3(): island_home.v2.open_play_pick()
				else: _go_game("endless"))
		dock.add_child(b)
		hud_blocks.append(b)
		if key=="shop": preload("res://scripts/ui/dex_dot.gd").attach(b.get_child(0), "shop")      # 오늘의 무료 선물을 안 받았으면 빨간 점 (스위치 act_mark)
		if key=="dex": preload("res://scripts/ui/dex_dot.gd").attach(b.get_child(0))      # 각성할 몰랑이가 있으면 빨간 점 (F7, 스위치 dex_lv_dot)



	# 알림: 게임 화면과 같은 어두운 알약 (낮 하늘에서 흰 글씨만 있으면 안 읽혔음)
	toast_label = Mol.lbl("", 24, Mol.TEXT, "m")
	toast_label.add_theme_stylebox_override("normal", Mol.toast_sb())
	toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_label.offset_left = -310
	toast_label.offset_right = 310
	toast_label.offset_top = 296
	toast_label.modulate.a = 0
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(toast_label)
	get_viewport().size_changed.connect(_layout_hud)
	get_viewport().size_changed.connect(_fill_roam)
	_layout_hud()


## 넓은 화면(가로): 아래 묶음은 폰 폭 그대로 오른쪽 아래에
func _layout_hud() -> void:
	if hud_bot == null:
		return
	var vs := get_viewport().get_visible_rect().size
	# hud_bot 은 ui_root(넓은 화면에선 가운데 최대 960 폭) 안에 있어서, 화면 폭이 아니라 그 열의 폭으로 판단해요.
	# (화면 폭으로 판단하면 가로 화면에서 아래 묶음만 열 안 오른쪽으로 밀려 위 프로필 줄과 어긋났음)
	var col_w := ui_root.size.x
	var wide := col_w > HUD_COL_W + 112 + 260 and col_w > vs.y * 1.1
	hud_bot.anchor_left = 1.0 if wide else 0.0
	hud_bot.offset_left = (-18 - HUD_COL_W) if wide else 18.0
	hud_bot.anchor_right = 1.0
	hud_bot.offset_right = -18
	apply_pixel_art()


# ───────────────────────── 예전 홈에서 그대로 옮긴 것 (상점·스테이지 입장·도우미) ─────────────────────────

func _px_style(bg: Color) -> StyleBoxFlat:
	if bg == C_YELLOW:
		return Mol.primary_solid(28)
	if bg == C_VIOLET:
		return Mol.sb(Color(0.725, 0.635, 1.0, 0.16), Color(0.725, 0.635, 1.0, 0.45), 28, Vector2(24, 14))
	if bg == C_CREAM:
		return Mol.sb(C_CREAM, Color(0.494, 0.941, 0.784, 0.16), 28, Vector2(24, 14))
	return Mol.sb(bg, Color(0.494, 0.941, 0.784, 0.16), 28, Vector2(24, 14))


func _px_btn(text: String, bg := C_CREAM, size := 26) -> Button:
	var b := Button.new()
	b.text = text
	if bg == C_YELLOW:
		b.set_meta("snd", "ui_tap_big")
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", Mol.font("b" if bg == C_YELLOW else "m"))
	b.add_theme_font_size_override("font_size", size)
	var fg := Mol.ORANGE_TEXT if bg == C_YELLOW else (Color("#E4DBFF") if bg == C_VIOLET else (Mol.CREAM_TEXT if bg == C_CREAM else C_INK))
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(st, fg)
	b.add_theme_color_override("font_disabled_color", Color(fg, 0.35))
	var st0 := _px_style(Mol.sb(Color(0.094, 0.231, 0.231, 0.8)).bg_color if bg == C_CREAM else bg)
	if bg == C_CREAM:
		st0 = Mol.secondary()
	b.add_theme_stylebox_override("normal", st0)
	b.add_theme_stylebox_override("hover", st0)
	b.add_theme_stylebox_override("focus", st0)
	var pr := st0.duplicate() as StyleBoxFlat
	pr.bg_color = pr.bg_color.lightened(0.15)
	b.add_theme_stylebox_override("pressed", pr)
	b.add_theme_stylebox_override("hover_pressed", pr)
	var ds := st0.duplicate() as StyleBoxFlat
	ds.bg_color.a *= 0.45
	b.add_theme_stylebox_override("disabled", ds)
	if bg == C_YELLOW:
		Mol.skin(b, "gold")
	elif bg == C_CREAM:
		Mol.skin(b, "cream")
	b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, 80)
	hud_blocks.append(b)
	return b


func _label(text: String, size: int, col: Color, outline := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Mol.font("b" if size >= 28 else "m"))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if outline:
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", 2)
		l.add_theme_constant_override("shadow_outline_size", 6)
	return l


## 젤리·보석 칩 숫자: 스위치 big_num(data/features.json)이 켜져 있으면 1.2만처럼, 끄면 쉼표 그대로
func _cur_text(n: int) -> String:
	return GameCore.big_text(n) if Save.feat("big_num", true) else _comma(n)


func _comma(n: int) -> String:
	var s := str(n)
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += ","
		out += s[i]
	return out


## 피그마 홈: 큰 젤리 버튼 (왼쪽 아이콘 + 굵은 글자)
func _big_play(kind: String, ic: String, text: String, fg: Color) -> Button:
	var b := Button.new()
	b.set_meta("snd", "ui_tap_big")
	b.focus_mode = Control.FOCUS_NONE
	Mol.skin(b, kind, Vector2(20, 14))
	b.custom_minimum_size = Vector2(0, 132)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_bottom = -6
	h.add_theme_constant_override("separation", 14)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var t := TextureRect.new()
	t.texture = load("res://assets/ui/hd/ic_%s.png" % ic)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(62, 62)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(t)
	var l := Mol.lbl(text, 32, fg, "b")
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(l)
	Mol.press(b, "primary")
	hud_blocks.append(b)
	return b


func _play_card(day: bool, col: Color, bg: Color, cap: String, title: String, line1: String, line2: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	Mol.skin(b, "gold" if cap == "STAGE" else "mint", Vector2(20, 14))
	b.custom_minimum_size.y = 150
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Mol.press(b, "primary")
	hud_blocks.append(b)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 24
	v.offset_right = -16
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var pic := TextureRect.new()
	pic.texture = Mol.art("stage" if cap == "STAGE" else "infinite", 72)
	pic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	pic.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	pic.offset_left = -88
	pic.offset_right = -12
	pic.offset_top = -40
	pic.offset_bottom = 36
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(pic)
	v.offset_right = -76
	for ln in [[cap, 18, Color(col, 0.85), "num_m"], [title, 34, col, "b"], [line1, 19, Color(col, 0.85), "r"], [line2, 19, Color(col, 0.7), "r"]]:
		var l := Mol.lbl(str(ln[0]), int(ln[1]), ln[2], str(ln[3]))
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
	return b


func gem_icon() -> Texture2D:
	if _gem_tex:
		return _gem_tex
	_gem_tex = Mol.art("cur_jelly" if Save.gem_off() else "cur_gem", 36)      # 보석을 없앤 뒤엔 보상 그림도 젤리
	return _gem_tex


func _jelly_icon() -> Texture2D:
	return Mol.art("cur_jelly", 40)


func _jelly_gain(a: int, b: int) -> void:
	var chip: Button = island_home.jelly.get_parent() if island_home else jelly_btn
	chip.pivot_offset = chip.size / 2
	chip.scale = Vector2.ONE * 1.05
	chip.create_tween().tween_property(chip, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if not island_home: jelly_btn.text = _cur_text(b)
	var f := Mol.lbl("+%s" % _comma(b - a), 30, Mol.JELLY, "num")
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(f)
	f.position = chip.get_global_rect().get_center() - ui_root.global_position + Vector2(0,16)
	f.add_theme_constant_override("outline_size",6)
	f.add_theme_color_override("font_outline_color",Color.WHITE)
	var tw := f.create_tween().set_parallel(true)
	tw.tween_property(f, "position:y", f.position.y - 70, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(f, "modulate:a", 0.0, 0.6).set_delay(0.3)
	tw.chain().tween_callback(f.queue_free)


## 상점 (시안 Candy Pop Accent Mix): 차양 간판 → 탭 4개(추천 · 패키지 · 아이템 · 재화) → 빈 칸 틀.
## 지금은 틀만 있어요 — 상품·가격은 기획이 정해지면 채워요. (예전 상점 코드 _shop_row · _skin_card · _shop_paid 는 아래에 그대로 남겨 뒀어요)
const SkinShop := preload("res://scripts/ui/skin_shop.gd")      # 「몰랑이」·「화면」 탭 (스위치 skin_shop)
const SHOP_TABS := [["rec", "추천", "star"], ["pack", "패키지", "gift"], ["item", "아이템", "bag"], ["cur", "재화", "gem"]]
const POP_INK := Color("#f2eaff")
const POP_CHIP := {"lav": ["#A27DEA", "#6F52CF"], "coral": ["#FF7088", "#D8405F"], "blue": ["#55AEF2", "#2E7FC9"], "green": ["#5DB57D", "#2C7550"]}


## 지금 쓰는 탭: 능력 스킨 상점이면 추천 · 몰랑이 · 화면 · 아이템 (광고 제거·구매 복원은 추천 아래로) [사용자 요청 2026-12-16]
func _shop_tabs() -> Array:
	if SkinShop.Skins.on():
		return [["rec", "추천"], ["mol", "몰랑이"], ["board", "화면"], ["item", "아이템"]]
	return SHOP_TABS.filter(func(t): return t[0] != "cur") if Save.gem_off() else SHOP_TABS


func _open_shop() -> void:
	if not _shop_tabs().any(func(t): return t[0] == shop_tab):
		shop_tab = "rec"
	var v: VBoxContainer = menus._page("shop")
	shop_panel = menus.sheet
	v.add_theme_constant_override("separation", 20)
	var tabs_row := _pop_tabs()
	v.add_child(tabs_row)
	if menus.Mark.shop_gift():      # 받을 선물이 있는 탭
		menus.Mark.dot(tabs_row.get_child(0))
	if Save.feat("shop_fill", true):      # data/features.json — 끄면 아래 빈 칸 틀(12-06 시안) 그대로
		_shop_fill(v)
		return
	match shop_tab:
		"pack":
			var tone := ["lav", "coral", "green"]
			for i in 3:
				v.add_child(_pop_banner("패키지 %d" % (i + 1), tone[i]))
		"item":
			v.add_child(_pop_grid("아이템", "green", 9, 3, "아이템 이름", "가격"))
		"cur":
			v.add_child(_pop_grid("젤리", "coral", 3, 3, "젤리 --", "가격"))
			v.add_child(_pop_grid("보석", "blue", 3, 3, "보석 --", "가격"))
		_:
			v.add_child(_pop_banner("추천 패키지", "lav"))
			v.add_child(_pop_grid("인기 상품", "coral", 3, 3, "상품 이름", "가격"))
			v.add_child(_pop_grid("일일 특가", "blue", 4, 4, "", "보석 --", "남은 시간 --:--:--"))


func _shop_fill(v: VBoxContainer) -> void:
	var prog := int(Save.d.get("prog", 0))
	var list: Array = Save.data.get("shop", []).duplicate()
	list.sort_custom(func(x, y): return Save.shop_open_at(x) < Save.shop_open_at(y))
	match shop_tab:
		"item":
			var grid:=GridContainer.new()
			grid.columns=3
			grid.add_theme_constant_override("h_separation",14)
			grid.add_theme_constant_override("v_separation",18)
			v.add_child(grid)
			for it in list:
				grid.add_child(_shop_tile(it,prog))
			if list.size()==5:
				var locked:=Store.panel(322)
				locked.modulate=Color(.67,.69,.82)
				grid.add_child(locked)
				var lock:=Mol.lbl("준비 중",26,Color.WHITE,"b")
				lock.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
				locked.add_child(lock)
				Store.lock_badge(locked)
		"pack":
			var card:=Store.panel(285)
			card.add_child(_pop_skin("jelly"))
			v.add_child(card)
			_shop_paid(v)
		"cur":
			_currency_page(v)
		"mol", "board":
			SkinShop.page(self, v, shop_tab)
		_:
			v.add_child(_shop_banner())
			if SkinShop.Skins.on(): SkinShop.paid_row(self, v)      # 상자 → 광고 제거 → 인기 아이템 [사용자 요청 2026-12-16]
			var card:=Store.panel(294)
			v.add_child(card)
			var col:=VBoxContainer.new()
			card.add_child(col)
			var head:=HBoxContainer.new()
			col.add_child(head)
			head.custom_minimum_size.y=76
			var popular:=Mol.lbl(" 인기 아이템",34,Color.WHITE,"b")
			popular.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			head.add_child(popular)
			if Save.feat("shop_free",true): head.add_child(_shop_free_tile())
			var row:=HBoxContainer.new()
			col.add_child(row)
			for id in [6,7,8,9,10]:
				var b:=Button.new()
				b.flat=true
				b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
				b.custom_minimum_size.y=166
				var item_name:String=["흔들기","뿅망치","기울이기","되돌리기","두 배 별"][id-6]
				b.accessibility_name=item_name+" 아이템 보기"
				var pic:=Store.shop_pic(id-3,0,0) if id in [6,7,8] else Store.picture(id,0,0)
				b.add_child(pic)
				pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				pic.offset_bottom=-52
				var caption:=Mol.lbl(item_name,24,Color.WHITE,"b")
				caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
				caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
				b.add_child(caption)
				caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
				caption.offset_top=-52
				b.pressed.connect(func(): shop_tab="item"; _open_shop())
				row.add_child(b)

func _shop_cur(v: VBoxContainer) -> void:
	var sec := _pop_section("보석 → 젤리 교환", "coral")
	var g := GridContainer.new()
	g.columns = 1
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	var L: Array = Save.gem_exchange_list()
	for i in L.size():
		g.add_child(_gem_ex_tile(i, L[i]))
	sec[1].add_child(g)
	var tip := Mol.lbl("섬이 클수록 같은 보석으로 젤리를 더 많이 받아요.", 20, POP_INK, "m")
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sec[1].add_child(tip)
	v.add_child(sec[0])
	var gs := _pop_section("보석은 어디서 받나요?", "blue")
	var gl := Mol.lbl("퀘스트 보상 · 주간 리그 결과 · 오늘의 판 7일 연속에서 받아요.", 20, POP_INK, "m")
	gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gs[1].add_child(gl)
	var qb := Mol.btn("퀘스트 보기", "sec", 22)
	qb.custom_minimum_size = Vector2(320, 64)
	qb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	qb.pressed.connect(func(): menus.open_quests())
	gs[1].add_child(qb)
	v.add_child(gs[0])


func _shop_confirm(title:String, detail:String, image:Texture2D, action:String, accept:Callable, gem_cost:=0) -> void:
	if action=="교환" and detail.contains(" → "):
		var missing:=maxi(0,gem_cost-Save.gem())
		var c:=PopArt.popup(menus,Callable(),638,false)
		var amounts:=detail.split(" → ",false,1)
		PopArt.label(c,title,34,21,572,94,56)
		PopArt.pic(c,Mol.art("cur_gem"),73,141,174,151)
		PopArt.pic(c,image,388,137,177,159)
		PopArt.spark(c,69,165,15)
		PopArt.spark(c,558,158,18)
		PopArt.label(c,"→",256,153,126,124,70)
		for i in 2:
			var pill:=PopArt.panel(c,48+i*301,304,243,75,37)
			PopArt.label(pill,amounts[i],7,0,229,75,35)
		var status:="보유 보석 %s개"%_comma(Save.gem())
		if missing>0: status+=" · %s개 부족"%_comma(missing)
		else: status+="  →  교환 후 %s개"%_comma(Save.gem()-gem_cost)
		PopArt.label(c,status,22,389,596,68,32,PopArt.GOLD if missing>0 else PopArt.MINT)
		PopArt.button(c,"취소",56,480,252,111,_open_shop,false,46)
		if missing>0:
			PopArt.button(c,"퀘스트 보기",329,480,256,111,menus.open_quests,true,37)
			return
		var confirm:=PopArt.button(c,"교환",329,480,256,111,Callable(),true,48)
		confirm.pressed.connect(func():
			if confirm.disabled: return
			confirm.disabled=true
			accept.call()
			_open_shop())
		return
	var panel:VBoxContainer=menus._sheet(title,636,false)
	var icon:=Mol.hero(0,154)
	icon.texture=image
	panel.add_child(icon)
	panel.add_child(menus._wrap(detail,28,Color.WHITE,500))
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",16)
	panel.add_child(row)
	var cancel:=Mol.btn("취소","sec",26)
	var ok:=Mol.btn(action,"glow",26)
	for b in [cancel,ok]:
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(b)
	cancel.pressed.connect(_open_shop)
	ok.pressed.connect(func():
		if ok.disabled: return
		ok.disabled=true
		accept.call()
		_open_shop())


## 오늘의 무료 선물 칸 (로드맵 F4) [자동 결정 2026-12-09 02시] — 하루 한 번 젤리(섬 1시간치·최소 30, economy.json shop_free)
func _shop_free_tile() -> Control:
	var ready:=Save.free_gift_ready()
	var b:=Button.new()
	b.text="무료 젤리 %s 받기"%_comma(Save.free_gift_jelly()) if ready else "오늘 선물 받음"
	Store.skin(b,ready)
	b.add_theme_font_size_override("font_size",23)
	b.custom_minimum_size=Vector2(236,56)
	b.disabled = not ready
	if ready: menus.Mark.dot(b)
	b.set_meta("snd", "none")
	b.pressed.connect(func():
		var got := Save.take_free_gift()
		if got <= 0:
			return
		_toast("오늘의 선물 · 젤리 %s 받았어요!" % _comma(got))
		Snd.sfx("ui_reward")
		hud_t = 0
		_open_shop.call_deferred())
	return b


func _currency_page(v:VBoxContainer):
	var mo=Save.monet
	if not mo.changed.is_connected(_shop_refresh): mo.changed.connect(_shop_refresh)
	if not mo.notice.is_connected(toast_top) and not mo.notice.is_connected(_toast): mo.notice.connect(_toast)
	var sc:=ScrollContainer.new()
	sc.name="CurrencyScroll"
	sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.custom_minimum_size.y=762
	sc.scroll_deadzone=10
	v.add_child(sc)
	var col:=VBoxContainer.new()
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation",16)
	sc.add_child(col)
	var heading:=Store.panel(96)
	col.add_child(heading)
	var preview:bool=OS.has_feature("web") and not mo.real()
	var caption:=Mol.lbl("보석 가격 안내 · 웹 결제 불가" if preview else ("보석 구매   ·   "+("인앱 결제" if mo.real() else "가격 예시")),34,Color.WHITE,"b")
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	heading.add_child(caption)
	var i:=0
	for sku in mo.GEMS:
		var card:=Store.panel(187)
		col.add_child(card)
		var row:=HBoxContainer.new()
		card.add_child(row)
		row.add_child(Store.shop_pic(6+i,164,148))
		var count:=Mol.lbl(_comma(mo.GEMS[sku][0])+"개",39,Color.WHITE,"b")
		count.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		count.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(count)
		var b:=Button.new()
		Store.skin(b)
		b.custom_minimum_size=Vector2(238,88)
		b.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		b.text=mo.price(sku)
		if preview:
			b.disabled=true
			b.modulate=Color("#e0d7f7",.74)
			b.accessibility_name="가격 예시 "+b.text+" · 웹 결제 불가"
		else:
			b.pressed.connect(mo.buy.bind(sku))
		row.add_child(b)
		i+=1
	var note:=Mol.lbl("구매한 보석은 이 기기에 저장돼요." if mo.real() else "웹에서는 결제할 수 없어요.",25,Color("#dfd5ff"),"b")
	note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(note)
	# [사용자 요청 2026-12-16] 보석 구매가 위, 보석 → 젤리 교환이 아래
	if Save.feat("gem_exchange",true):
		var header:=Store.panel(99)
		col.add_child(header)
		var row:=HBoxContainer.new()
		row.alignment=BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation",14)
		header.add_child(row)
		row.add_child(Store.shop_pic(6,75,64))
		row.add_child(Mol.lbl("→",38,Color.WHITE,"b"))
		row.add_child(Store.picture(11,70,58))
		row.add_child(Mol.lbl("  보석 → 젤리 교환",36,Color.WHITE,"b"))
		for k in Save.gem_exchange_list().size():
			col.add_child(_gem_ex_tile(k,Save.gem_exchange_list()[k]))

func _gem_ex_tile(i:int, _e:Dictionary)->Control:
	var p:=Store.panel(143)
	var c := HBoxContainer.new()
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_theme_constant_override("separation", 12)
	p.add_child(c)
	var ic:=Store.picture(11,168,103)
	if i>0: ic.texture=Mol.reward(8+i)
	c.add_child(ic)
	var j:int=Save.gem_exchange_jelly(i)
	var nl:=Mol.lbl(_comma(j),44,Color.WHITE,"b")
	nl.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	nl.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	c.add_child(nl)
	var cost := int(_e.get("gem", 0))
	var b:=Button.new()
	b.text=str(cost)
	b.icon = gem_icon()
	b.add_theme_constant_override("icon_max_width", 26)
	b.custom_minimum_size = Vector2(0, 64)
	Store.skin(b)
	b.custom_minimum_size=Vector2(240,96)
	Store.price(b,40,80)
	b.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	b.accessibility_name="보석 %d개로 젤리 %d개 교환"%[cost,j]
	b.set_meta("snd", "none")
	var exchange:=func():
		var got: int = Save.gem_exchange(i)
		if got <= 0:
			_toast("보석이 모자라요")
			return
		_toast("젤리 %s 받았어요!" % _comma(got))
		Snd.sfx("ui_buy")
		hud_t = 0
	b.pressed.connect(func():
		_shop_confirm("보석 교환","보석 %d개 → 젤리 %s개"%[cost,_comma(j)],Mol.reward(8+i),"교환",exchange,cost))
	c.add_child(b)
	return p


## 상품 묶음 판(흰 칸 + 머리 딱지). [판, 안쪽 VBox]
func _pop_section(title: String, tone: String) -> Array:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Mol.glass("toolbar",Vector2(22,24)))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	var heading:=Mol.lbl(title,26,Color("#fff1b5") if tone=="coral" else Color.WHITE,"b")
	heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(heading)
	return [p, v]


func _shop_tile_grid(list: Array, prog: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2 if list.size()>3 else 3
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 14)
	for it in list:
		var t := _shop_tile(it, prog)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(t)
	return g


## 판 스킨 칸 (밝은 상점 판 위라 진한 글씨) — 사고 끄고 켜는 동작은 예전 _skin_card 와 같아요
func _pop_skin(k: String) -> Control:
	var sk: Dictionary = Save.SKINS[k]
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	var pic:=Store.picture(13,266,180)
	h.add_child(pic)
	var c:=VBoxContainer.new()
	c.alignment=BoxContainer.ALIGNMENT_CENTER
	c.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	c.add_theme_constant_override("separation",12)
	h.add_child(c)
	var label:=Mol.lbl("젤리 스킨",42,Color.WHITE,"b")
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(label)
	var b: Button
	if not Save.skin_owned(k):
		b = Mol.btn("%s %d" % [Save.rw_name(), Save.skin_cost(k)], "primary", 22)
		# 보석이 모자라면: 흐리게 보이고, 누르면 얼마나 모자란지 알려 줘요 (예전엔 밝은 버튼인데 눌러도 아무 반응이 없었어요)
		b.pressed.connect(func():
			if not Save.skin_can(k):
				_toast("%s가 모자라요" % "젤리" if Save.gem_off() else "보석이 %d개 모자라요 · 퀘스트에서 받을 수 있어요" % (int(sk["gem"]) - Save.gem()))
				return
			if Save.skin_buy(k):
				_toast(Mol.josa(str(sk["n"]), "을", "를") + " 샀어요! 다음 판부터 바뀌어요")
				hud_t = 0
				_open_shop())
	else:
		var on := Save.skin_on() == k
		b = Mol.btn("사용 중 · 끄기" if on else "사용하기", "sec" if on else "primary", 22)
		b.pressed.connect(func():
			Save.d["skin"] = "basic" if on else k
			Save.save()
			_toast("기본 몰랑이로 바꿨어요" if on else str(sk["n"]) + " 사용!")
			_open_shop())
	Store.skin(b)
	if not Save.skin_owned(k): b.icon=gem_icon()
	if b.icon: Store.price(b,34,68)
	var wrap := MarginContainer.new()      # 흐리기는 감싼 칸에 (버튼 자체는 누르는 효과가 색을 되돌려요)
	if not Save.skin_owned(k) and not Save.skin_can(k):
		wrap.modulate.a = 0.55
	wrap.add_child(b)
	c.add_child(wrap)
	return h


func _pop_pic(path: String, w: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(w, w)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## 차양 + 「상점」 간판 + 위에 앉은 몰랑이 셋
func _pop_header() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 196)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for m in [["chr_peach", -206.0, 10.0, 118.0], ["chr_leaf", 92.0, 14.0, 114.0], ["chr_sun", -74.0, -14.0, 148.0]]:
		var mp := _pop_pic("res://assets/ui/hd/%s.png" % m[0], m[3])
		mp.anchor_left = 0.5
		mp.anchor_right = 0.5
		mp.offset_left = m[1]
		mp.offset_right = m[1] + m[3]
		mp.offset_top = m[2]
		mp.offset_bottom = m[2] + m[3]
		c.add_child(mp)
	var aw := TextureRect.new()
	aw.texture = load("res://assets/ui/kit/pop_awning.png")
	aw.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	aw.stretch_mode = TextureRect.STRETCH_SCALE
	aw.anchor_right = 1.0
	aw.offset_top = 92
	aw.offset_bottom = 196
	aw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(aw)
	var sign := TextureRect.new()
	sign.texture = load("res://assets/ui/kit/pop_sign.png")
	sign.anchor_left = 0.5
	sign.anchor_right = 0.5
	sign.offset_left = -160
	sign.offset_right = 160
	sign.offset_top = 78
	sign.offset_bottom = 182
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(sign)
	var sh := HBoxContainer.new()
	sh.alignment = BoxContainer.ALIGNMENT_CENTER
	sh.add_theme_constant_override("separation", 12)
	sh.set_anchors_preset(Control.PRESET_FULL_RECT)
	sh.offset_bottom = -8
	sign.add_child(sh)
	sh.add_child(_pop_pic("res://assets/ui/kit/pop_ic_shop_on.png", 52))
	sh.add_child(Mol.lbl("상점", 48, Color("#8A4B2A"), "b"))
	return c


func _pop_tabs() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	for d in _shop_tabs():
		var on: bool = d[0] == shop_tab
		var b := Button.new()
		b.set_meta("snd", "ui_tab")
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 84)
		Store.skin(b,on,true)
		b.accessibility_name = d[1]
		var st := StyleBoxEmpty.new()
		for k in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(k, st)
		var bh := HBoxContainer.new()
		bh.alignment = BoxContainer.ALIGNMENT_CENTER
		bh.add_theme_constant_override("separation", 6)
		bh.set_anchors_preset(Control.PRESET_FULL_RECT)
		bh.offset_bottom = 0
		bh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(bh)

		bh.add_child(Mol.lbl(d[1], 32, Mol.Cool.INK, "b"))
		Mol.press(b, "icon")
		var key: String = d[0]
		b.pressed.connect(func():
			shop_tab = key
			_open_shop())
		h.add_child(b)
	return h


func _pop_chip(text: String, tone: String) -> Control:
	var col: Array = POP_CHIP[tone]
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Mol.bevel(Mol.sb(Color(str(col[0])), Color(1, 1, 1, 0.9), 999, Vector2(22, 5), 2), Color(str(col[1])), Color(1, 1, 1, 0.5)))
	pc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pc.add_child(Mol.lbl(text, 23, Color.WHITE, "b"))
	return pc


## 빈 자리 (점선 칸 대신 옅은 칸)
func _pop_slot(min_size: Vector2, line := Color("#E2C9A0")) -> Panel:
	var s := Panel.new()
	var sb := Mol.sb(Color(1, 1, 1, 0.6), line, 16, Vector2.ZERO, 2)
	s.add_theme_stylebox_override("panel", sb)
	s.custom_minimum_size = min_size
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


func _pop_price(text: String, blue := false) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 58)
	b.add_theme_font_override("font", Mol.lbl("", 22, POP_INK, "b").get_theme_font("font"))
	b.add_theme_font_size_override("font_size", 22)
	var st: StyleBox = Mol.tex9("kit:cp_price", 34, 30, 34, 36, Vector2(8, 2))
	var ink := Color("#5A3A08")
	if blue:
		st = Mol.sb(Color("#E3F3FF"), Color("#BFE0FA"), 999, Vector2(8, 4), 2)
		ink = Color("#1F5F99")
	else:
		(st as StyleBoxTexture).content_margin_bottom = 8
	for k in ["normal", "hover", "focus", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(k, st)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, ink)
	Mol.press(b, "soft")
	b.pressed.connect(func(): toast("준비 중이에요"))
	return b


## 큰 패키지 칸: 이름·설명·구성 4칸 + 그림 자리·가격
func _pop_banner(title: String, tone: String) -> Control:
	var tex: String = {"lav": "kit:cp_card_lav", "coral": "kit:cp_card_pink", "green": "kit:pop_card_green"}[tone]
	var ink: Color = {"lav": Color.WHITE, "coral": Color("#B5304F"), "green": Color("#2F6F4C")}[tone]
	var line: Color = {"lav": Color("#C9B4EE"), "coral": Color("#F0B4C0"), "green": Color("#A9D6B5")}[tone]
	var p := PanelContainer.new()
	var st := Mol.tex9(tex, 44, 44, 44, 52, Vector2(20, 16))
	st.content_margin_bottom = 26
	p.add_theme_stylebox_override("panel", st)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var heading:=Mol.lbl(title,26,Color("#fff1b5") if tone=="coral" else Color.WHITE,"b")
	heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(heading)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	v.add_child(h)
	var l := VBoxContainer.new()
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_constant_override("separation", 6)
	h.add_child(l)
	l.add_child(Mol.lbl("패키지 이름 자리", 28, ink, "b"))
	l.add_child(Mol.lbl("설명 자리", 21, POP_INK, "m"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	l.add_child(row)
	for i in 4:
		var s := _pop_slot(Vector2(0, 64), line)
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(s)
	var r := VBoxContainer.new()
	r.custom_minimum_size = Vector2(200, 0)
	r.add_theme_constant_override("separation", 10)
	h.add_child(r)
	var pic := _pop_slot(Vector2(0, 86), line)
	pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r.add_child(pic)
	var pl := Mol.lbl("그림 자리", 20, ink, "b")
	pl.set_anchors_preset(Control.PRESET_FULL_RECT)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pic.add_child(pl)
	r.add_child(_pop_price("가격"))
	return p


## 작은 상품 칸 묶음: 머리 딱지 + n칸 (cols 줄)
func _pop_grid(title: String, tone: String, n: int, cols: int, label: String, price: String, right := "") -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Mol.glass("toolbar",Vector2(22,24)))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	head.add_child(_pop_chip(title, tone))
	if right != "":
		var rl := Mol.lbl(right, 20, Color("#2E6FA8"), "b")
		rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		head.add_child(rl)
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	v.add_child(g)
	for i in n:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cst := Mol.tex9("kit:pop_card", 34, 34, 34, 38, Vector2(10, 10))
		cst.content_margin_bottom = 14
		card.add_theme_stylebox_override("panel", cst)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		card.add_child(cv)
		cv.add_child(_pop_slot(Vector2(0, 92 if cols < 4 else 74)))
		if label != "":
			var nl := Mol.lbl(label, 21, POP_INK, "b")
			nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cv.add_child(nl)
		cv.add_child(_pop_price(price, price.begins_with("보석")))
		g.add_child(card)
	return p


## 피그마 39 아이템 줄: 「흔들기 · 가방 2개 ——— 젤리 150」 (누르면 1개 삼)
func _shop_row(it: Dictionary, prog: int, with_bag: bool) -> Control:
	var open: bool = Save.shop_open(it)
	var k := str(it["k"])
	var name_s := str(it["n"]) + (" · 가방 %d개" % Save.bag_count(k) if (with_bag and open) else "")
	var b := Mol.row_btn(name_s, ("젤리 %s" % _comma(int(it["p"]))) if open else Save.shop_lock_text(it), false, 76)
	b.set_meta("snd", "none")      # 사면 ui_buy 를 따로 울려요
	var rst := Mol.tex9("kit:cp_item", 32, 32, 32, 40, Vector2(24, 12))      # Candy Pop: 흰 카드 줄
	for rk in ["normal", "hover", "focus", "disabled", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(rk, rst)
	if not open:
		b.disabled = true
		b.modulate.a = 0.55
		return b
	var item: Dictionary = it
	b.pressed.connect(func():
		if int(Save.d["jelly"]) < int(item["p"]):
			Snd.sfx("ui_error")
			if JellyShort.on():
				JellyShort.open(self, int(item["p"]), str(item["n"]) + " 1개", _open_shop)
			else:
				_toast("젤리가 모자라요")
			return
		Save.d["jelly"] = int(Save.d["jelly"]) - int(item["p"])
		Save.d["bag"][item["k"]] = Save.bag_count(str(item["k"])) + 1
		Save.save()
		_toast(str(item["n"]) + " 1개를 가방에 넣었어요")
		Snd.sfx("ui_buy")
		hud_t = 0
		_open_shop())
	return b


var shop_tab := "rec"


## 판 스킨 (피그마 40): 가운데 캐릭터 → 이름 → 설명 → 금색 알약 (산 뒤엔 켜고 끄기)
func _skin_card(v: VBoxContainer, k: String) -> void:
	var sk: Dictionary = Save.SKINS[k]
	var pic := TextureRect.new()
	pic.texture = load("res://assets/ui/hd/chr_lilac.png")
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(0, 170)
	v.add_child(pic)
	(func(): Mol.bob(pic, 5.0, 1.6)).call_deferred()
	var nl := Mol.lbl(str(sk["n"]), 30, Mol.CREAM, "b")
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nl)
	var dl := Mol.lbl(str(sk["d"]) + ".", 20, Mol.TEXT, "m")
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(dl)
	var b: Button
	if not Save.skin_owned(k):
		b = _px_btn("보석 %d" % int(sk["gem"]), C_YELLOW, 24)
		b.disabled = Save.gem() < int(sk["gem"])
		b.pressed.connect(func():
			if Save.skin_buy(k):
				_toast(Mol.josa(str(sk["n"]), "을", "를") + " 샀어요! 다음 판부터 바뀌어요")
				hud_t = 0
				_open_shop())
	else:
		var on := Save.skin_on() == k
		b = _px_btn("사용 중 · 끄기" if on else "사용하기", C_CREAM if on else C_YELLOW, 24)
		b.pressed.connect(func():
			Save.d["skin"] = "basic" if on else k
			Save.save()
			_toast("기본 몰랑이로 바꿨어요" if on else str(sk["n"]) + " 사용!")
			_open_shop())
	b.custom_minimum_size.x = 516
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(b)


## 추천 배너: 몰랑이 상자 (분홍 젤리 카드 + 캐릭터)
func _shop_banner() -> Control:
	var p:=Store.panel(432)
	var c:=HBoxContainer.new()
	c.alignment=BoxContainer.ALIGNMENT_CENTER
	p.add_child(c)
	var hero:=Store.shop_pic(0,312,314)
	c.add_child(hero)
	hero.draw.connect(func():
		for pos in [Vector2(.18,.3),Vector2(.8,.19),Vector2(.13,.62),Vector2(.87,.61),Vector2(.24,.12),Vector2(.74,.45)]:
			var center:Vector2=hero.size*pos
			for a in 12:
				hero.draw_circle(center,3+a*2,Color(1,.73,1,.024),true,-1,true)
			var pts:=PackedVector2Array()
			for i in 8: pts.append(center+Vector2(13 if i%2==0 else 4,0).rotated(i*PI/4)*Vector2(1,1.35))
			hero.draw_colored_polygon(pts,Color("#fff6ce")))
	var row:=VBoxContainer.new()
	row.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.alignment=BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",16)
	c.add_child(row)
	var title:=Mol.lbl("몰랑이 상자",44,Color.WHITE,"b")
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(title)
	if not Save.box_on():      # 첫 시험에선 상자를 꺼 둬요 (스위치 box_on)
		title.text = "몰랑이 상자 준비 중"
		title.add_theme_font_size_override("font_size", 34)
		var wl := Mol.lbl("모은 젤리는 그대로 두고\n상자가 열리면 써요", 25, Color("#d9d0ff"), "b")
		wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(wl)
	if Save.box_on() and not Save.season.is_empty():      # 시즌 새 친구 (data/seasons.json)
		var all: int = Save.season["mols"].size()
		var se := Mol.lbl("%s · 새 친구 %d/%d" % [Save.season["n"], Save.season_got(), all], 25, Color("#a9e8ff"), "b")
		se.name = "SeasonLine"
		se.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(se)
		row.add_theme_constant_override("separation", 9)
	if Save.box_on() and Save.box_sure():
		var sl := Mol.lbl("다음 상자는 새 몰랑이 확정!", 27, Color("#ffe68d"), "b")
		sl.name = "BoxSure"
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(sl)
	if Save.box_on() and Save.econ2():
		_box_gift_rows(row)
		return p
	for pk in ([[1, Save.box_price(1), "1개"], [10, Save.box_price(10), "10개"]] if Save.box_on() else []):
		var bb := Button.new()
		bb.text=_comma(int(pk[1]))
		Store.skin(bb)
		bb.icon=Store.icon(11)
		Store.price(bb,34,58,pk[2])
		bb.custom_minimum_size.y=84
		var short_j: bool = int(Save.d["jelly"]) < int(pk[1])
		bb.disabled = short_j and not JellyShort.on()      # 젤리 모자라도 누르면 「어디서 버나요」 창 (스위치 끄면 예전처럼 흐린 버튼)
		if short_j:
			bb.modulate = Color("#d8e0ff")
			bb.accessibility_name += " · 젤리 부족"
		Mol.press(bb, "soft")
		hud_blocks.append(bb)
		var cnt: int = pk[0]
		if cnt == 1:
			bb.set_meta("coach", "box")      # 처음 안내 화살표 (first_coach.gd)
		bb.pressed.connect(func():
			menus.close_sheet()
			menus.open_box(cnt))
		row.add_child(bb)
	var wallet:=Mol.lbl("보유 젤리  "+_comma(int(Save.d["jelly"])),27,Color("#ffef9c"),"b")
	wallet.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(wallet)
	return p


## 선물 상자: 가진 상자 열기 · 광고로 하나 · 젤리로 하나 (스위치 growth_econ)
func _box_gift_rows(row: VBoxContainer) -> void:
	row.add_theme_constant_override("separation", 10)
	var have := Save.box_stock()
	var b := Button.new()
	Store.skin(b, have > 0)
	b.name = "BoxOpen"
	b.text = "상자 열기  ×%d" % have if have > 0 else "받은 상자가 없어요"
	b.add_theme_font_size_override("font_size", 34 if have > 0 else 27)
	b.custom_minimum_size.y = 88
	b.disabled = have <= 0
	b.set_meta("coach", "box")      # 처음 안내 화살표 (first_coach.gd)
	b.pressed.connect(func():
		menus.close_sheet()
		menus.open_box(mini(10, have)))
	row.add_child(b)
	if have > 0: menus.Mark.dot(b)
	if Save.box_gift_left("ad"):
		var ab := Button.new()
		Store.skin(ab)
		ab.name = "BoxAd"
		ab.text = "선물 상자 받기" if Save.monet.has_no_ads() else "광고 보고 상자 1개"
		ab.add_theme_font_size_override("font_size", 27)
		ab.custom_minimum_size.y = 76
		ab.pressed.connect(func():
			Save.monet.rewarded(func(ok: bool):
				if not ok:
					_toast("광고를 불러오지 못했어요")
				elif Save.box_gift("ad") > 0:
					Snd.sfx("ui_reward")
					_toast("상자 1개를 받았어요!")
					_open_shop()))
		row.add_child(ab)
	var price := Save.box_price(1)
	var left := Save.box_buy_left()
	if have <= 0 and left > 0:
		var jb := Button.new()
		jb.name = "BoxBuy"
		jb.text = _comma(price)
		Store.skin(jb)
		jb.icon = Store.icon(11)
		Store.price(jb, 32, 54, "1개")
		jb.custom_minimum_size.y = 76
		if int(Save.d["jelly"]) < price: jb.modulate = Color("#d8e0ff")
		jb.pressed.connect(func():
			menus.close_sheet()
			menus.open_box(1))
		row.add_child(jb)
	var way := []
	if Save.box_gift_left("play"): way.append("오늘 첫 판")
	if Save.box_gift_left("mission"): way.append("미션 3개")
	var tip := Mol.lbl(Save.box_hint() + "\n" + (" · ".join(way) + " 선물" if not way.is_empty() else "내일 또 선물이 와요"), 21, Color("#d9d0ff"), "b")
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART      # 글이 길어도 카드가 옆으로 늘어나지 않게
	row.add_child(tip)


## 아이템 타일 (크림 카드: 큰 그림 · 이름 · 가방 · 가격 알약)
func _shop_tile(it: Dictionary, prog: int) -> Control:
	var open: bool = Save.shop_open(it)
	var k:=str(it["k"])
	var p:=Store.panel(322)
	var c:=VBoxContainer.new()
	c.alignment=BoxContainer.ALIGNMENT_CENTER
	c.add_theme_constant_override("separation",5)
	p.add_child(c)
	var idx:int={"shake":3,"hammer":4,"tilt":5}.get(k,-1)
	var ic:=Store.shop_pic(idx,148,145) if idx>=0 else Store.picture(9 if k=="undo" else 10,142,136)
	c.add_child(ic)
	var nl:=Mol.lbl("두 배 별" if k=="x2" else str(it["n"]),32,Color.WHITE,"b")
	nl.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(nl)
	if open and Save.jelly_box_only():      # 젤리는 상자에만 → 아이템은 광고를 보고 하루 1개씩
		var ab := Button.new()
		var ok := Save.item_ad_ok(k)
		ab.name = "ItemAd_" + k
		ab.text = ("무료 받기" if Save.monet.has_no_ads() else "광고 보기") if ok else "내일 또"
		Store.skin(ab, ok)
		ab.disabled = not ok
		ab.add_theme_font_size_override("font_size", 26)
		ab.custom_minimum_size = Vector2(142, 70)
		var itn := str(it["n"])
		ab.pressed.connect(func():
			Save.monet.rewarded(func(done: bool):
				if not done:
					_toast("광고를 불러오지 못했어요")
				elif Save.item_ad_take(k):
					Snd.sfx("ui_buy")
					_toast(itn + " 1개를 가방에 넣었어요")
					_open_shop()))
		c.add_child(ab)
	elif open:
		var b:=Button.new()
		b.text=_comma(int(it["p"]))
		b.icon=Store.icon(11)
		Store.skin(b)
		b.custom_minimum_size=Vector2(142,70)
		Store.price(b,30,50)
		b.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		b.add_theme_font_size_override("font_size",28)
		b.add_theme_constant_override("icon_max_width",44)
		var short_j: bool = int(Save.d["jelly"]) < int(it["p"])
		b.disabled = short_j and not JellyShort.on()      # 젤리 모자라도 누르면 「어디서 버나요」 창 (스위치 끄면 예전처럼 흐린 버튼)
		if short_j and not b.disabled:
			b.modulate = Color("#d8e0ff")
		var item: Dictionary = it
		b.set_meta("snd", "none")      # 사면 ui_buy 를 따로 울려요
		var purchase:=func():
			if int(Save.d["jelly"]) < int(item["p"]):
				return
			Save.d["jelly"] = int(Save.d["jelly"]) - int(item["p"])
			Save.d["bag"][item["k"]] = Save.bag_count(str(item["k"])) + 1
			Save.save()
			_toast(str(item["n"]) + " 1개를 가방에 넣었어요")
			Snd.sfx("ui_buy")
			hud_t = 0
		var image:=ic.texture
		b.pressed.connect(func():
			var balance:=int(Save.d["jelly"])
			if balance < int(item["p"]) and JellyShort.on():
				Snd.sfx("ui_error")
				JellyShort.open(self, int(item["p"]), str(item["n"]) + " 1개", _open_shop)
				return
			var detail:="%s 1개\n젤리 %s → %s"%[item["n"],_comma(balance),_comma(balance-int(item["p"]))]
			_shop_confirm("구매 확인",detail,image,"구매",purchase))
		c.add_child(b)
	else:
		var lk:=Mol.lbl(Save.shop_lock_text(it),23,Color("#d5caff"),"b")
		lk.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		c.add_child(lk)
		Store.lock_badge(p)
		p.modulate=Color(.86,.83,1)
	return p


func _pack_row(v:VBoxContainer,title:String,b:Button):
	var p:=Store.panel(242)
	v.add_child(p)
	var h:=HBoxContainer.new()
	p.add_child(h)
	h.add_child(Store.shop_pic(1,266,202))
	var c:=VBoxContainer.new()
	c.alignment=BoxContainer.ALIGNMENT_CENTER
	c.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	h.add_child(c)
	if title!="":
		var l:=Mol.lbl(title,40,Color.WHITE,"b")
		l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		c.add_child(l)
	Store.skin(b,false)
	b.get_child(0).material.set_shader_parameter("lavender",1.0)
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_disabled_color"]:
		b.add_theme_color_override(state,Color("#251348"))
	b.add_theme_font_size_override("font_size",36)
	c.add_child(b)

func _shop_paid(v:VBoxContainer)->void:
	var mo=Save.monet
	if not mo.changed.is_connected(_shop_refresh): mo.changed.connect(_shop_refresh)
	if not mo.notice.is_connected(toast_top) and not mo.notice.is_connected(_toast): mo.notice.connect(_toast)
	var ids:Array=[mo.NO_ADS]
	for id in mo.PACKS:
		if mo.PACKS[id]["on"] or mo.owns(id): ids.append(id)
	for id in ids:
		var b:=Button.new()
		b.text="구매함" if mo.owns(id) else mo.price(id)
		b.disabled=mo.owns(id) or (id!=mo.NO_ADS and mo.PACKS[id]["items"].is_empty())
		b.pressed.connect(mo.buy.bind(id))
		_pack_row(v,"광고 제거" if id==mo.NO_ADS else mo.PACKS[id]["n"],b)
	var rb:=Button.new()
	rb.accessibility_name="구매 복원"
	Store.skin(rb,false)
	var row:=HBoxContainer.new()
	row.alignment=BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",14)
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rb.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_child(Store.shop_pic(2,70,70))
	var label:=Mol.lbl("구매 복원",40,Color.WHITE,"b")
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	rb.custom_minimum_size.y=98
	rb.pressed.connect(mo.restore.bind(true))
	v.add_child(rb)

func _shop_refresh() -> void:
	if is_instance_valid(shop_panel) and shop_panel==menus.sheet and not shop_panel.is_queued_for_deletion():
		var sc:=shop_panel.find_child("CurrencyScroll",true,false) as ScrollContainer
		var offset:=sc.scroll_vertical if sc else 0
		_open_shop()
		if offset: shop_panel.find_child("CurrencyScroll",true,false).set_deferred("scroll_vertical",offset)


func open_stage_popup(cur: int, goal := "") -> void:
	if stage_pop:
		stage_pop.queue_free()
	var c13 := Save.feat("stage_card13", false)      # 피그마 09 「13 · 스테이지 시작」 (scripts/ui/stage_card.gd)
	var g_parts: Array = []      # [앞 글, 숫자, 뒤 글] — c13 목표 카드
	var g_tier := 0
	var g_icon := 8      # rewards.png: 8 젤리 · 12 메달(점수) · 3 두 젤리(위로 합치기)
	var stg: Array = Save.data.get("stages", [])
	if cur < stg.size():
		var st: Dictionary = stg[cur]
		match str(st["goal"]):
			"tier":
				g_parts = ["", _num_text(int(st["t"])), "만들기"]
				g_tier = int(st["t"])
			"score":
				g_parts = ["점수", _comma(int(st["v"])), ""]
				g_icon = 12
			"up":
				g_parts = ["위로", "%d번" % int(st["v"]), "합치기"]
				g_icon = 3
			_:
				g_parts = ["대기줄에서", _num_text(int(st["t"])), ""]
				g_tier = int(st["t"])
		if goal == "":
			goal = " ".join(g_parts.filter(func(x): return str(x) != ""))
	var day := Mol.is_day()
	var dim := ColorRect.new()
	dim.color = Color.TRANSPARENT
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.offset_left = -2000      # 폴더블: 가운데 최대 960 폭 밖까지 어둡게
	dim.offset_right = 2000
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(ev):
		# 왼쪽 클릭(폰 터치)만 닫기 — 휠·오른쪽 클릭까지 받으면 PC 웹에서 스크롤만 해도 창이 닫혔어요 (PR #8 옮김)
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_close_stage_popup())
	ui_root.add_child(dim)
	stage_pop = dim
	hud_blocks.append(dim)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Mol.jelly_sheet())
	p.anchor_left = 0.5; p.anchor_right = 0.5; p.anchor_top = 0.5; p.anchor_bottom = 0.5
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.custom_minimum_size.x = minf(636.0, ui_root.get_viewport_rect().size.x - 48)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	p.add_child(v)
	if c13: PopArt.frame(p,Vector2(36,46),60)
	# 피그마 26 · 27: 가운데 제목 + 오른쪽 위 X · 금색 목표 · 아이템은 줄 목록(고른 줄은 민트)
	var t: Label
	if c13:
		t = StageCard.title(cur)
		v.add_child(t)
	else:
		t = Mol.lbl("스테이지 %d" % (cur + 1), 36, Mol.CREAM, "b")
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		t.custom_minimum_size.y = 64
		v.add_child(t)
		Mol.ribbon(t)
	if Mol.x_corner_on():
		var dismiss:=Mol.corner_close(p,_close_stage_popup,76)
		dismiss.icon=null
		dismiss.accessibility_name="닫기"
		Store.skin(dismiss,false)
		dismiss.custom_minimum_size=Vector2(76,76)
		dismiss.position+=Vector2(-23,13)
		dismiss.draw.connect(func():
			for dir in [-1,1]:
				var diag:=Vector2(14,dir*14)
				dismiss.draw_line(Vector2(38,38)-diag,Vector2(38,38)+diag,Mol.Cool.SUB,8,true))
	else:
		var x := Mol.close_btn(60)
		x.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		x.offset_left = -68
		x.offset_right = -8
		x.offset_top = -30
		x.offset_bottom = 30
		x.pressed.connect(_close_stage_popup)
		t.add_child(x)
	if c13 and not g_parts.is_empty():
		v.add_child(StageCard.goal_card(g_parts, g_tier, g_icon))
	elif goal != "":
		var gl := Mol.lbl("목표 · " + goal, 28, Mol.AMBER, "b")
		gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(gl)
	# 아이템 고르기
	if cur + 1 == Save.SHINY_STAGE and not Save.shiny_on():
		var shl := Mol.lbl("✦ 이 단계를 깨면 판에서 반짝이 몰랑이가 나와요", 20, Mol.AMBER, "m")
		shl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(shl)
	# 아직 안 열린 아이템은 안 보여 줘요 (가방에 이미 있으면 보임) — 10단계까지는 아이템 없음 [사용자 요청 2026-12-08]
	var pick_items: Array = STAGE_ITEMS.filter(func(x): return Save.endless_open(str(x[0])) or Save.bag_count(str(x[0])) > 0)
	if c13 and not pick_items.is_empty():
		v.add_child(StageCard.divider("아이템 선택"))
	if not pick_items.is_empty():
		var hint := Mol.lbl("가방에서 가져오면 이번 판에 1개씩 더 써요.", 20, Mol.TEXT, "m")
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(hint)
	var rows := HBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	v.add_child(rows)
	stage_pick = {}
	for it in pick_items:
		var k: String = it[0]
		var n := Save.bag_count(k)
		if c13:
			rows.add_child(StageCard.item_tile(k, str(it[1]), n, func(on: bool):
				stage_pick[k] = on
				sfx_tone("ui_toggle", 660 if on else 520, 880 if on else 400, 0.05, 0.06)))
			continue
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		b.disabled = n <= 0
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y=148
		b.set_meta("snd", "none")      # 고를 때 ui_toggle 을 따로 울려요
		var off_sb:=Mol.glass("slot",Vector2(2,2))
		var on_sb:=Mol.glass("mint",Vector2(2,2))
		for st in ["normal", "hover", "focus", "disabled"]:
			b.add_theme_stylebox_override(st, off_sb)
		for st in ["pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(st, on_sb)
		var hb := VBoxContainer.new()
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 2
		hb.offset_right = -2
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(hb)
		hb.alignment=BoxContainer.ALIGNMENT_CENTER
		var icon:=Mol.hero(0,62)
		icon.texture=load("res://assets/ui/jelly26/%s.png"%k)
		hb.add_child(icon)
		var nl := Mol.lbl(str(it[1]), 20, Color.WHITE, "b")
		nl.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(nl)
		var cl := Mol.lbl("%d개" % n, 19, Color.WHITE, "b")
		cl.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(cl)
		if n <= 0:
			nl.modulate.a = 0.5
			cl.modulate.a = 0.5
		b.toggled.connect(func(on: bool):
			stage_pick[k] = on
			for l in [nl,cl]: l.add_theme_color_override("font_color",Mol.MINT_TEXT if on else Color.WHITE)
			sfx_tone("ui_toggle", 660 if on else 520, 880 if on else 400, 0.05, 0.06))
		rows.add_child(b)
	# 입장 횟수
	var free_now := int(Save.d.get("prog", 0)) < 5 or not Save.stage_cap_on()      # 스위치 stage_daily_cap 이 꺼져 있으면 횟수 없이
	var left := Save.stage_left()
	var el := Mol.lbl("처음 5단계까지는 횟수 없이 들어가요" if free_now else "오늘 입장 %d/%d번 남음" % [left, Save.STAGE_DAILY], 24, Mol.AMBER if (free_now or left > 0) else Mol.ALERT, "b")
	el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if Save.stage_cap_on():
		v.add_child(el)
	else:
		el.free()
	if not free_now and left <= 0:
		var gb := Mol.btn("보석 %d개로 1번 더 (가진 보석 %d)" % [Save.STAGE_ENTRY_GEM, Save.gem()], "sec", 22)
		gb.custom_minimum_size.y = 72
		gb.visible = not Save.gem_off()
		gb.disabled = Save.gem() < Save.STAGE_ENTRY_GEM
		gb.pressed.connect(func():
			if Save.buy_stage_entry():
				toast("오늘 입장 +1")
				refresh_ui()
				open_stage_popup(cur, goal))
		v.add_child(gb)
		var mo = Save.monet
		if mo and mo.available() and Save.ad_stage_left() > 0:
			var ab := Mol.btn(("무료로 1번 더 · 광고 제거 혜택" if mo.has_no_ads() else "광고 보고 1번 더") + " (오늘 %d번)" % Save.ad_stage_left(), "sec", 22)
			ab.custom_minimum_size.y = 72
			ab.pressed.connect(func():
				mo.rewarded(func(ok: bool):
					if ok and Save.ad_stage_entry():
						toast("오늘 입장 +1")
						open_stage_popup(cur, goal)))
			v.add_child(ab)
	var go: Button
	if c13:
		go = StageCard.start_btn(minf(516.0, p.custom_minimum_size.x - 80))
	else:
		go = Mol.btn("스테이지 %d 입장" % (cur + 1), "glow", 30)
		go.custom_minimum_size = Vector2(minf(516.0, p.custom_minimum_size.x - 80), 96)
		go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	go.set_meta("coach", "stage_go")      # 처음 안내 화살표 (first_coach.gd)
	go.disabled = not free_now and left <= 0
	go.pressed.connect(func():
		var picks: Array = []
		for k in stage_pick:
			if stage_pick[k]:
				picks.append(k)
		Save.next_items = picks
		_close_stage_popup()
		_go_game("stage:%d" % cur))
	v.add_child(go)
	p.scale = Vector2.ONE * 0.9
	p.pivot_offset = p.custom_minimum_size / 2
	p.create_tween().tween_property(p, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _close_stage_popup() -> void:
	if stage_pop:
		hud_blocks.erase(stage_pop)
		stage_pop.queue_free()
		stage_pop = null


func add_blob_shadow(n: Node3D, radius: float, y_off := 0.035) -> MeshInstance3D:
	if _blob_mat == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var d := Vector2(x - 31.5, y - 31.5).length() / 31.5
				var a := clampf(1.0 - d, 0.0, 1.0)
				img.set_pixel(x, y, Color(0, 0, 0, pow(a, 1.6) * 0.55))
		_blob_mat = StandardMaterial3D.new()
		_blob_mat.albedo_texture = ImageTexture.create_from_image(img)
		_blob_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_blob_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_blob_mat.render_priority = -1
		_blob_mesh = QuadMesh.new()
		_blob_mesh.size = Vector2.ONE
		_blob_mesh.orientation = PlaneMesh.FACE_Y
	var mi := MeshInstance3D.new()
	mi.mesh = _blob_mesh
	mi.material_override = _blob_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sc := n.global_transform.basis.get_scale() if n.is_inside_tree() else n.scale
	var k := maxf(0.0001, sc.x)
	mi.scale = Vector3(radius * 2 / k, 1.0, radius * 2 / k)
	mi.position = Vector3(0, y_off / maxf(0.0001, sc.y), 0)
	n.add_child(mi)
	return mi


func _sky_now() -> Dictionary:
	var t := Time.get_unix_time_from_system() + 9 * 3600.0
	var hh := fmod(t / 3600.0, 24.0)
	if debug_hour >= 0:
		hh = debug_hour
	var i := 0
	while i < SKY.size() - 2 and SKY[i + 1][0] <= hh:
		i += 1
	var a = SKY[i]
	var b = SKY[i + 1]
	var k: float = (hh - a[0]) / (b[0] - a[0])
	var night := 1.0 if (hh < 5.5 or hh > 19.5) else (6.5 - hh if hh < 6.5 else (hh - 18.5 if hh > 18.5 else 0.0))
	# 노을(해 질 녘 17~19.5시, 해 뜰 녘 5.5~7.5시는 약하게): 집 안 창 빛을 주황으로 낮게
	var dusk := maxf(clampf(1.0 - absf(hh - 18.2) / 1.5, 0.0, 1.0), 0.6 * clampf(1.0 - absf(hh - 6.4) / 1.1, 0.0, 1.0))
	return {"top": Color(a[1]).lerp(Color(b[1]), k), "bot": Color(a[2]).lerp(Color(b[2]), k), "night": clampf(night, 0, 1), "dusk": dusk}


func _update_sky(now: float) -> void:
	var s := _sky_now()
	# 밤 하늘은 참고 이미지처럼 짙은 청록 쪽으로
	var nk: float = s["night"] * 0.7
	sky_grad.set_color(0, (s["top"] as Color).lerp(Color("#0b1c22"), nk))
	sky_grad.set_color(1, (s["bot"] as Color).lerp(Color("#123036"), nk))
	# 호수·가을숲: 그림 한 장짜리 원경 바깥(폴드·가로의 양옆, 세로 폰의 바닥 아래)이 남색 밤하늘로 비지 않게 그 섬의 안개 색으로 (스위치 isle_sky) [자동 결정 2026-12-20 05시]
	var look := _isle_sky()
	if not look.is_empty():
		sky_grad.set_color(0, look["fog_top"])
		sky_grad.set_color(1, look["fog_bottom"])
	if fog_band and not _fog_hold:
		if _d1_view_on():      # 새 홈 맵은 밤하늘 색 대신 배경 안개 색으로
			fog_band.set_sky(SHOW.D1_LOOK["fog_top"], SHOW.D1_LOOK["fog_bottom"])
		elif isle != "" and _show_kind(isle) == "lake_d2":
			fog_band.set_sky(SHOW.LAKE_LOOK["fog_top"], SHOW.LAKE_LOOK["fog_bottom"])
		elif isle != "" and _show_kind(isle) == "forest_e4":
			fog_band.set_sky(SHOW.FOREST_LOOK["fog_top"], SHOW.FOREST_LOOK["fog_bottom"])
		else:
			fog_band.set_sky(sky_grad.get_color(0), sky_grad.get_color(1))
	var vs := get_viewport().get_visible_rect().size
	var night: float = s["night"]
	if sky_pic:
		sky_pic.modulate.a = 1.0 if look.is_empty() else 0.0      # 배경은 화면 테마 그림 (홈 = 남색 Twilight Opal)
	if not look.is_empty():
		night = 0.0      # 물속·숲 속에는 별이 없어요
	if night <= 0.0 and _stars_off and vs == _stars_vs:
		return      # 낮: 별은 이미 다 꺼져 있어요 (매 프레임 40개를 다시 놓지 않음)
	_stars_off = night <= 0.0
	_stars_vs = vs
	for st in stars:
		var r: ColorRect = st[0]
		r.position = Vector2(st[1] * vs.x, st[2] * vs.y)
		r.modulate.a = night * (0.5 + 0.5 * sin(now * 1.4 + st[3]))


## 안개 색 하늘을 쓰는 섬의 색 묶음 (아니면 빈 것)
func _isle_sky() -> Dictionary:
	if isle == "" or not Save.feat("isle_sky", true):
		return {}
	match _show_kind(isle):
		"lake_d2": return SHOW.LAKE_LOOK
		"forest_e4": return SHOW.FOREST_LOOK
	return {}


func _vfov_for(hfov: float) -> float:
	var vs := get_viewport().get_visible_rect().size
	var asp := vs.x / maxf(1.0, vs.y)
	# 가로 시야를 맞추되, 폴드·태블릿처럼 덜 길쭉한 화면에선 세로 폰(9:18)만큼의 세로 시야는 지켜요
	# (안 그러면 넓은 화면일수록 확 확대돼서 집이 잘렸음)
	var v := rad_to_deg(2.0 * atan(tan(deg_to_rad(hfov) / 2.0) / asp))
	var v_ref := rad_to_deg(2.0 * atan(tan(deg_to_rad(hfov) / 2.0) / 0.5))
	return clampf(maxf(v, v_ref), 25.0 * hfov / 20.0, 75.0)


func _vfov() -> float:
	return _vfov_for(CAM_HFOV)


func _dist_k() -> float:
	return tan(deg_to_rad(_vfov_for(20.0)) * 0.5) / tan(deg_to_rad(_vfov()) * 0.5)


func _setup_pixel_art() -> void:
	pixel_mat = ShaderMaterial.new()
	pixel_mat.shader = load("res://shaders/pixel_art.gdshader")
	pixel_mat.render_priority = 127           # 다른 반투명(구름·빛기둥)까지 다 그린 뒤에
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	pixel_fx = MeshInstance3D.new()
	pixel_fx.mesh = q
	pixel_fx.material_override = pixel_mat
	pixel_fx.extra_cull_margin = 16384.0
	pixel_fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pixel_fx.position = Vector3(0, 0, -1)
	cam.add_child(pixel_fx)
	apply_pixel_art()


## 도트 화면: 저장에 고른 값이 있으면 그대로, 없으면 흰 산호 섬에선 꺼짐(부드러운 3D)·예전 블록 섬에선 켜짐
func pixel_on() -> bool:
	return bool(Save.d.get("pixel_art", not coral_on()))


func apply_pixel_art() -> void:
	var on := pixel_on()
	pixel_fx.visible = on
	var vs := get_viewport().get_visible_rect().size
	pixel_mat.set_shader_parameter("px", maxf(2.0, roundf(minf(vs.x, vs.y) / PIXEL_ROWS)))


func _pixel(n: Node) -> void:
	if n is MeshInstance3D and n.mesh:
		# [최적화 12-08] 섬 블록은 그림자를 받기만 해요. 드리우는 건 _land_shadow_rebuild 의 기둥 상자 한 묶음(그리기 1번)이 대신 — 블록마다 그림자용으로 한 번씩 더 그리던 것(약 320번)이 없어져요
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in n.mesh.get_surface_count():
			var m: Material = n.mesh.surface_get_material(s)
			if m is BaseMaterial3D:
				m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	for c in n.get_children():
		_pixel(c)


func _num_text(t: int) -> String:
	var n := 1 << t
	return _comma(n) if n < 100000 else "%dK" % (n / 1000)
