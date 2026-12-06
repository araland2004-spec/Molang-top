extends Node3D
## 몰랑탑 홈 화면: 하늘에 뜬 작은 블록 섬 하나 + 도감에 모은 몰랑이들이 통통 돌아다녀요.
## 아래: 스테이지 · 무한 모드 · 오늘의 판, 메뉴(도감 · 랭킹 · 상점 · 퀘스트 · 음악). 집·꾸미기는 뺐어요.
## 섬을 한 손가락으로 밀면 빙글 돌고, 두 손가락으로 벌리면 커져요. 몰랑이를 누르면 폴짝.

const Synth := preload("res://scripts/synth.gd")
const HomeMolang := preload("res://scripts/home_molang.gd")
const HomeMenus := preload("res://scripts/home_menus.gd")
const GameCore := preload("res://scripts/game_core.gd")

const FLOOR_TOP := 1.0
const ZOOM_MIN := 16.0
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
const STAGE_ITEMS := [["shake", "흔들기", "item_shake"], ["undo", "되돌리기", "item_undo"], ["hammer", "뿅망치", "item_hammer"],
	["tilt", "기울이기", "tilt_right"], ["x2", "×2", "item_x2star"]]

var blocks := {}           # 블록 이름 → 모델 (복제해서 씀)
var land_root: Node3D
var mol_root: Node3D
var molangs: Array = []
var sun: DirectionalLight3D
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
var snow: CPUParticles2D
var pixel_fx: MeshInstance3D
var pixel_mat: ShaderMaterial
static var _blob_mat: StandardMaterial3D
static var _blob_mesh: QuadMesh

var synth: Node
var menus: HomeMenus
var ui_root: Control
var hud_blocks: Array[Control] = []
var hud_groups: Array = []
var hud_bot: Control
var name_label: Label
var dex_label: Label
var jelly_btn: Button
var gem_btn: Button
var quest_dot: Control
var daily_btn: Button
var daily_title: Label
var daily_sub: Label
var empty_hint: Label
var toast_label: Label
var toast_t := 0.0
var hud_t := 0.0
var shop_panel: Control
# 시안 구조: 도감·랭킹·상점·퀘스트는 아래 탭으로 바뀌는 「페이지」 (홈 가운데가 페이지로 바뀌고 탭은 그대로)
var page_tab := ""
var dock_btns := {}
var logo_node: Control
var farm_btn: Button
var crow_node: Control
var stage_pop: Control
var stage_pick := {}
var _gem_tex: Texture2D
var avatar_icon: Control
const MolIcon := preload("res://scripts/ui/mol_icon.gd")


func _ready() -> void:
	get_viewport().gui_disable_input = true
	get_tree().create_timer(0.35).timeout.connect(func(): get_viewport().gui_disable_input = false)
	input_guard = 0.35
	Bgm.unlocked.connect(func(nm: String): _toast("새 음악이 열렸어요: " + nm))
	if OS.has_feature("web") and str(JavaScriptBridge.eval("location.hash")) == "#bench":
		_go_game.call_deferred("endless")
		return
	_build_world()
	# 지난번에 본 칸까지는 바로 놓고, 그 뒤로 늘어난 칸은 홈에서 쏙 올라오게
	var seen := int(Save.d.get("land_seen", 0))
	var want := _land_count_for(_mol_list_count())
	_grow_land_to(mini(seen, want) if seen > 0 else want)
	zoom = _cam_zoom_for_land()
	_build_sky()
	_build_hud()
	synth = Synth.new()
	add_child(synth)
	menus = HomeMenus.new()
	add_child(menus)
	menus.setup(self, ui_root)
	spawn_molangs()
	refresh_names()
	_restore_view()
	_update_camera()
	_update_mood()
	refresh_ui()
	_check_update()
	if Save.home_popup == "stage":
		Save.home_popup = ""
		open_stage_popup.call_deferred(mini(int(Save.d.get("prog", 0)), 199), "")
	else:
		_greet.call_deferred()


func _greet() -> void:
	await get_tree().create_timer(0.4).timeout
	var fm: String = await Save.league.process_pending()      # 친구 초대 링크로 들어왔으면 친구 추가
	if fm != "":
		_toast(fm)
	if menus.run_onboarding():
		return
	if menus.show_shiny_news():
		return
	if menus.show_league_result():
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
	apply_gfx()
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
	return sqrt(float(land_cells.size()) / PI)


func _in_island(x: int, z: int) -> bool:
	return land_set.has(Vector2i(x, z))


func _land_noise() -> FastNoiseLite:
	var n1 := FastNoiseLite.new()
	n1.seed = 7
	n1.frequency = 0.3
	return n1


func _mol_list_count() -> int:
	var n := 0
	for t in range(Save.DEX_FROM, Save.DEX_TO + 1):
		var e: Dictionary = Save.dex().get(str(t), {})
		if int(e.get("n", 0)) > 0:
			n += 2 if int(e.get("s", 0)) > 0 else 1
	return n + Save.boxmol_count()


func _cam_zoom_for_land() -> float:
	return clampf(27.0 * (_land_radius() + 0.8) / 3.6, ZOOM_MIN, ZOOM_MAX)


## 칸 수를 맞춰요. 늘어난 칸만 새로 놓고(쏙 올라오는 연출), 줄면(처음부터 새로 등) 다시 지어요. 늘어난 칸 수를 돌려줘요
func _grow_land(animate: bool) -> int:
	var want := _land_count_for(_mol_list_count())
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
	return added.size()


## 칸 하나: 위 잔디 + 아래로 흙(늘) · 돌(이웃 4칸이 다 땅) · 돌(두 칸 안쪽)
func _put_column(c: Vector2i, n1: FastNoiseLite, fresh: bool, idx: int) -> void:
	var v := n1.get_noise_2d(c.x, c.y)
	var top: String = GRASS[0]
	if v > 0.25:
		top = GRASS[1]
	elif absi(hash(c)) % 9 == 0:
		top = GRASS[2]
	var nodes: Array = []
	nodes.append(_put(top, c.x, 0, c.y))
	nodes.append(_put(UNDER[0], c.x, -1, c.y))
	var inner := 0
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if land_set.has(c + d):
			inner += 1
	if inner >= 4:
		nodes.append(_put(UNDER[1], c.x, -2, c.y))
		var deep := true
		for d in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
			if not land_set.has(c + d):
				deep = false
		if deep:
			nodes.append(_put(UNDER[2], c.x, -3, c.y))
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
	var order := _order()
	var n1 := _land_noise()
	land_cells.clear()
	land_set.clear()
	for i in k:
		land_cells.append(order[i])
		land_set[order[i]] = true
	for c in land_cells:
		_put_column(c, n1, false, 0)


func spawn_molangs() -> void:
	var added := _grow_land(true)
	if added > 0:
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
		if int(e.get("n", 0)) > 0:
			list.append(["t:%d" % t, false, int(e["n"])])
			if int(e.get("s", 0)) > 0:
				list.append(["t:%d" % t, true, int(e["s"])])
	for bm in Save.BOX_MOLS:
		var n := int(Save.boxmol().get(bm["id"], 0))
		if n > 0:
			list.append(["b:" + str(bm["id"]), false, n])
	if list.is_empty():
		list.append(["t:1", false, 0])
	if list.size() > 26:
		list = list.slice(list.size() - 26)       # 너무 많으면 큰 숫자·상자 몰랑이 쪽으로 (가벼움)
	for it in list:
		var m := HomeMolang.new()
		mol_root.add_child(m)
		m.setup(str(it[0]), bool(it[1]), int(it[2]), land_cells, FLOOR_TOP)
		# 섬 안에 서로 떨어지게 자리 잡기 (예전엔 한쪽에 뭉쳐 있었음)
		var best_p := Vector2.ZERO
		var best_d := -1.0
		for tries in 24:
			var cc: Vector2i = land_cells[randi() % land_cells.size()]
			var p := Vector2(cc.x, cc.y) + Vector2(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3))
			var dmin := 99.0
			for o in molangs:
				dmin = minf(dmin, p.distance_to(Vector2(o.position.x, o.position.z)) - o.r)
			if dmin > best_d:
				best_d = dmin
				best_p = p
		m.position = Vector3(best_p.x, FLOOR_TOP, best_p.y)
		molangs.append(m)
	if empty_hint:
		empty_hint.visible = Save.dex_count() <= 1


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
	# 섬은 다시 3D (픽셀 블록 섬 + 돌아다니는 3D 몰랑이). HD 섬 그림(_build_island2d)은 안 써요
	var front := CanvasLayer.new()
	front.layer = 1
	add_child(front)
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


## 시안 홈: HD 공중섬 일러스트 + 모은 몰랑이(HD) 둥실둥실. 3D 섬은 그리지 않아요(뷰포트 3D 끔)
var island2d: TextureRect
var island_mols: Array = []


func _build_island2d(layer: CanvasLayer) -> void:
	get_viewport().disable_3d = true
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	island2d = TextureRect.new()
	island2d.texture = load("res://assets/ui/hd/island.png")
	island2d.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	island2d.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	island2d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(island2d)
	# 가장 큰 숫자 몰랑이 2마리가 섬 위에 놀러 와요
	var tiers: Array = []
	for k in Save.dex():
		if int(Save.dex()[k].get("n", 0)) > 0:
			tiers.append(int(k))
	tiers.sort()
	tiers.reverse()
	for i in 0:      # 섬 그림에 몰랑이가 이미 그려져 있어서 겹치지 않게 따로 올리지 않아요
		var m := MolIcon.new()
		m.show_num = false
		m.set_who("t:%d" % tiers[i], int(Save.dex()[str(tiers[i])].get("s", 0)) > 0)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(m)
		island_mols.append(m)
	var lay := func():
		var vs := get_viewport().get_visible_rect().size
		var w := minf(vs.x * 0.98, 760.0)
		var h := w * 749.0 / 820.0
		island2d.size = Vector2(w, h)
		island2d.position = Vector2((vs.x - w) / 2, vs.y * 0.235)
		var spots := [Vector2(0.62, 0.50), Vector2(0.30, 0.56)]
		for i in island_mols.size():
			var m: Control = island_mols[i]
			var s := w * (0.15 if i == 0 else 0.12)
			m.size = Vector2(s, s)
			m.position = island2d.position + Vector2(w, h) * spots[i] - Vector2(s, s) / 2
	get_viewport().size_changed.connect(lay)
	lay.call()
	var tw := island2d.create_tween().set_loops()
	tw.tween_property(island2d, "position:y", island2d.position.y - 10, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(island2d, "position:y", island2d.position.y, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for i in island_mols.size():
		var m: Control = island_mols[i]
		var t2 := m.create_tween().set_loops()
		t2.tween_interval(0.4 * i)
		t2.tween_property(m, "position:y", m.position.y - 16, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t2.tween_property(m, "position:y", m.position.y, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t2.tween_interval(1.2)


# ───────────────────────── 카메라 ─────────────────────────

func _update_camera() -> void:
	var dir := Vector3(0, 0, 1).rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, yaw)
	var look := pivot + Vector3(0, -0.4, 0)
	var dist := zoom * _dist_k()
	cam.global_transform = Transform3D(Basis(), look + dir * dist).looking_at(look, Vector3.UP)
	cam.fov = _vfov()
	# 섬이 위 프로필과 아래 버튼 묶음 사이(화면 위쪽 1/3쯤)에 오게 시선을 내려요
	cam.v_offset = -dist * 0.14
	fill.rotation_degrees = Vector3(-18, rad_to_deg(yaw) + 20.0, 0)


const CAM_HFOV := 32.0


func _zoom_to(z: float) -> void:
	zoom = clampf(z, ZOOM_MIN, ZOOM_MAX)
	_update_camera()


func _restore_view() -> void:
	var v: Dictionary = Save.home_view
	Save.home_view = {}
	if v.is_empty():
		return
	yaw = float(v.get("yaw", yaw))
	zoom = float(v.get("zoom", zoom))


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
		return
	if v == "" or tried >= 2:
		return
	JavaScriptBridge.eval(UPD_JS)


## 공유: 웹은 폰 공유 창(안 되면 링크 복사), 앱은 링크 복사. 서버가 있으면 내 친구 코드를 붙여요 (받은 사람이 열면 친구 추가)
func share_game() -> void:
	var url := "https://araland2004-spec.github.io/Molang-top/"
	var code: String = Save.league.friend_code()
	if code != "":
		url += "?f=" + code
	var best := int(Save.d.get("best", 0))
	var txt := "몰랑탑에서 같이 놀자! 내 최고 점수 %s · 몰랑이 %d마리 모았어" % [_comma(best), Save.dex_count() + Save.boxmol_count()]
	if OS.has_feature("web"):
		var js := "(function(){var d={title:'몰랑탑',text:%s,url:%s};if(navigator.share){navigator.share(d).catch(function(){});return 'share';}navigator.clipboard&&navigator.clipboard.writeText(d.text+' '+d.url);return 'copy';})()" % [JSON.stringify(txt), JSON.stringify(url)]
		var r = JavaScriptBridge.eval(js)
		if str(r) == "copy":
			_toast("링크를 복사했어요 · 친구에게 붙여 넣어 보내요")
		return
	DisplayServer.clipboard_set(txt + " " + url)
	_toast("링크를 복사했어요 · 친구에게 붙여 넣어 보내요")


func open_daily_or_rank() -> void:
	if Save.league.played_today():
		menus.open_rank("daily")
	else:
		_go_game("daily")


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
	# 가만히 두면 섬이 천천히 돌아요
	idle_t += delta
	if idle_t > 6.0 and touches.is_empty():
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
				if a.hop_t < 0.0:
					a.position.x -= push.x
					a.position.z -= push.y
				if b.hop_t < 0.0:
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
	if clouds.is_empty():
		return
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
			yaw -= e.relative.x * 0.006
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
		if c.is_visible_in_tree() and c.get_global_rect().has_point(pos):
			return true
	return false


## 몰랑이 누르기: 화면에서 가장 가까운 몰랑이가 폴짝 + 이름
func _on_tap(pos: Vector2) -> void:
	var best: Node3D = null
	var best_d := 90.0
	for m in molangs:
		if not is_instance_valid(m):
			continue
		var w: Vector3 = m.head_pos()
		if cam.is_position_behind(w):
			continue
		var d := cam.unproject_position(w).distance_to(pos)
		if d < best_d:
			best_d = d
			best = m
	if best == null:
		return
	best.poke()
	Save.buzz(10)
	synth_tone(700 + best.t * 30, 980 + best.t * 30, 0.08, 0.06)
	var nm := GameCore.num_text(best.t)
	if not best.look.is_empty():
		_toast("%s · %s · %d마리" % [best.look["n"], Save.RARITY[int(best.look["r"])], best.made])
	elif best.made <= 0:
		_toast("나는 몰랑이! 게임에서 새 숫자를 만들면 친구들이 놀러 와요")
	elif best.shiny:
		_toast("반짝이 %s 몰랑이 · 만난 %d번" % [nm, best.made])
	else:
		_toast("%s 몰랑이 · 만든 %d번" % [nm, best.made])


# ───────────────────────── HUD ─────────────────────────

func refresh_ui() -> void:
	for c in hud_groups:
		c.visible = true
	if empty_hint:
		empty_hint.visible = Save.dex_count() <= 1
	_paint_hud()
	_apply_page()


func _paint_farm() -> void:
	if not is_instance_valid(farm_btn):
		return
	var rate := Save.farm_rate()
	farm_btn.visible = rate > 0 and page_tab == "" and Save.farm_pending() > 0
	if rate <= 0:
		return
	if not Save.d.has("farm_t"):
		Save.d["farm_t"] = Time.get_unix_time_from_system()
	var p := Save.farm_pending()
	farm_btn.text = ("몰랑이 농장 · 젤리 %d 받기" % p) if p > 0 else ("몰랑이 농장 · 시간당 %d" % rate)


func set_page(tab: String) -> void:
	page_tab = tab
	_apply_page()


func _apply_page() -> void:
	var home := page_tab == ""
	for n in [logo_node, daily_btn, crow_node]:
		if is_instance_valid(n):
			n.visible = home
	if empty_hint and not home:
		empty_hint.visible = false
	_paint_farm()
	for k in dock_btns:
		var b: Control = dock_btns[k]
		if not is_instance_valid(b):
			continue
		var on: bool = (k == page_tab) or (k == "home" and home)
		b.pivot_offset = b.size / 2
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2.ONE * (1.06 if on else 1.0), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_dock_style(b, on)


func _dock_style(b: Button, on: bool) -> void:
	var st := Mol.panel_tex("cream", Vector2(4, 10))
	if on:
		st.modulate_color = Color(1.0, 0.86, 0.52)
	for k in ["normal", "hover", "focus", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(k, st)


## 페이지 영역: 위 프로필·재화 줄 아래부터 아래 탭 바로 위까지 (ui_root 기준)
func page_rect() -> Rect2:
	var top := 300.0
	var bottom := ui_root.size.y - 200.0
	if dock_btns.has("dex") and is_instance_valid(dock_btns["dex"]):
		var d: Control = dock_btns["dex"]
		bottom = d.global_position.y - ui_root.global_position.y - 18
	return Rect2(16, top, ui_root.size.x - 32, maxf(400, bottom - top))


func refresh_names() -> void:
	if name_label:
		name_label.text = str(Save.home().get("name", "몰랑이네"))
	if avatar_icon:
		avatar_icon.set_who(Save.avatar())


func toast(text: String) -> void:
	_toast(text)


func _toast(text: String) -> void:
	toast_label.text = text
	toast_t = 2.4


func synth_tone(f0: float, f1: float, dur: float, vol: float) -> void:
	if synth:
		synth.muted = bool(Save.d.get("muted", false))
		synth.tone(f0, f1, dur, vol)


func _paint_hud() -> void:
	gem_btn.text = _comma(Save.gem())
	quest_dot.visible = Save.quest_ready()
	var jn := int(Save.d.get("jelly", 0))
	if Save.jelly_seen >= 0 and jn >= Save.jelly_seen + 10:
		_jelly_gain(Save.jelly_seen, jn)
	else:
		jelly_btn.text = _comma(jn)
	Save.jelly_seen = jn
	dex_label.text = "몰랑이 %d/%d · %s 리그" % [Save.dex_count(), Save.DEX_TO - Save.DEX_FROM + 1, Save.league.tier_name()]
	var L = Save.league
	daily_title.text = "오늘의 판 · " + str(L.rule()["n"])
	if L.played_today():
		daily_sub.text = "오늘 기록 %s · 랭킹 보기" % GameCore.score_text(L.today_score())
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
	add_child(layer)
	ui_root = Control.new()
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui_root)
	# 폴더블(펼친 화면)처럼 넓으면 가운데 780 폭으로 모아요
	var fit := func():
		var w := get_viewport().get_visible_rect().size.x
		var m := maxf(0.0, (w - 780.0) / 2.0)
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
	ui_root.add_child(gear)
	hud_groups.append(gear)
	hud_blocks.append(gear)

	# 둘째 줄: 젤리(상점) · 보석(퀘스트) ··· 친구 · 공유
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
		return c
	jelly_btn = mk_chip.call(_jelly_icon(), "", _open_shop)
	gem_btn = mk_chip.call(gem_icon(), "", func(): menus.open_quests())
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cur_row.add_child(sp)
	var fc: Button = mk_chip.call(Mol.icon("friend", true), "", func(): menus.open_friends(), false)
	var sc2: Button = mk_chip.call(Mol.icon("share", true), "", share_game, false)
	for c in [fc, sc2]:
		c.custom_minimum_size = Vector2(92, 68)
		c.expand_icon = false
		c.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.add_theme_constant_override("icon_max_width", 40)

	# 몰랑이 농장: 각성한 몰랑이들이 시간마다 젤리를 벌어 와요
	farm_btn = Mol.btn("", "glow", 22)
	farm_btn.icon = _jelly_icon()
	farm_btn.add_theme_constant_override("icon_max_width", 34)
	farm_btn.custom_minimum_size = Vector2(380, 66)
	farm_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	farm_btn.pressed.connect(func():
		var n := Save.farm_collect()
		if n > 0:
			_toast("몰랑이들이 젤리 %d개를 벌어 왔어요!" % n)
			Save.buzz(30)
		else:
			_toast("아직 모인 젤리가 없어요 · 시간당 %d개" % Save.farm_rate())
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
	empty_hint = Mol.lbl("게임에서 새 숫자를 만들면\n몰랑이 친구들이 놀러 와요", 24, txt, "m")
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
	# 오늘의 판 띠
	daily_btn = Button.new()
	daily_btn.focus_mode = Control.FOCUS_NONE
	var dsb := Mol.bevel(Mol.sb(Color("#DCCBF7"), Color(0, 0, 0, 0), 30, Vector2(20, 12)), Color("#B39BDF"), Color.WHITE)
	for k in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
		daily_btn.add_theme_stylebox_override(k, dsb)
	daily_btn.custom_minimum_size.y = 104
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
	daily_title = Mol.lbl("", 30, Color("#2E2440"), "b")
	daily_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dv.add_child(daily_title)
	daily_sub = Mol.lbl("", 21, Color("#4A3D60"), "m")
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
	var sc_btn := _big_play("gold", "flag", "스테이지\n플레이", Color("#4A2A08"))
	sc_btn.pressed.connect(func(): open_stage_popup(cur, ""))
	crow.add_child(sc_btn)
	var run: Dictionary = Save.d.get("run", {})
	var going: bool = run.get("blobs", []).size() > 0 and not run.get("over", false)
	var en_btn := _big_play("mint", "infinity", "무한 모드", Color("#0F3A33"))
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
	var dock := HBoxContainer.new()
	dock.add_theme_constant_override("separation", 12)
	bot.add_child(dock)
	dock.add_theme_constant_override("separation", 6)
	dock.add_theme_constant_override("separation", 14)
	for d in [["book", "도감"], ["rank", "랭킹"], ["shop", "상점"], ["list", "퀘스트"]]:
		# 시작 리소스의 독 카드 그림 (글자 포함)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		# 시안 독: HD 크림 판 + HD 선 아이콘 + 이름 (지금 탭은 금빛)
		_dock_style(b, false)
		b.custom_minimum_size = Vector2(0, 116)
		dock_btns[{"home": "home", "book": "dex", "rank": "rank", "shop": "shop", "list": "quests"}[d[0]]] = b
		var dkv := VBoxContainer.new()
		dkv.alignment = BoxContainer.ALIGNMENT_CENTER
		dkv.set_anchors_preset(Control.PRESET_FULL_RECT)
		dkv.add_theme_constant_override("separation", 0)
		dkv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(dkv)
		var dki := TextureRect.new()
		dki.texture = load("res://assets/ui/hd/ic_%s.png" % {"home": "home", "book": "book", "rank": "trophy", "shop": "shop", "list": "quest"}[d[0]])
		dki.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		dki.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		dki.custom_minimum_size = Vector2(0, 54)
		dki.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dkv.add_child(dki)
		var dkl := Mol.lbl(d[1], 23, Mol.CREAM_TEXT, "b")
		dkl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dkv.add_child(dkl)
		Mol.press(b, "icon")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		match d[0]:
			"home": b.pressed.connect(func(): menus.close_sheet())
			# 지금 열린 탭을 한 번 더 누르면 홈으로 (피그마 페이지엔 닫기 X 가 없어요)
			"book": b.pressed.connect(func(): menus.close_sheet() if menus.page_tab == "dex" else menus.open_dex())
			"rank": b.pressed.connect(func(): menus.close_sheet() if menus.page_tab == "rank" else menus.open_rank())
			"shop": b.pressed.connect(func(): menus.close_sheet() if menus.page_tab == "shop" else _open_shop())
			"list":
				b.pressed.connect(func(): menus.close_sheet() if menus.page_tab == "quests" else menus.open_quests())
				var dot := Panel.new()
				dot.add_theme_stylebox_override("panel", Mol.sb(Mol.ALERT, Color(0, 0, 0, 0), 999, Vector2.ZERO))
				dot.size = Vector2(20, 20)
				dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
				dot.position = Vector2(-26, 6)
				dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
				b.add_child(dot)
				quest_dot = dot
		dock.add_child(b)
		hud_blocks.append(b)
		Mol.pop_in(b, 0.05 * dock.get_child_count())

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
	_layout_hud()


## 넓은 화면(가로): 아래 묶음은 폰 폭 그대로 오른쪽 아래에
func _layout_hud() -> void:
	if hud_bot == null:
		return
	var vs := get_viewport().get_visible_rect().size
	var wide := vs.x > HUD_COL_W + 112 + 260 and vs.x > vs.y * 1.1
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
	_gem_tex = Mol.art("cur_gem", 36)
	return _gem_tex


func _jelly_icon() -> Texture2D:
	return Mol.art("cur_jelly", 40)


func _jelly_gain(a: int, b: int) -> void:
	jelly_btn.pivot_offset = jelly_btn.size / 2
	jelly_btn.scale = Vector2.ONE * 1.1
	jelly_btn.create_tween().tween_property(jelly_btn, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	jelly_btn.create_tween().tween_method(func(v: float): jelly_btn.text = _comma(int(v)), float(a), float(b), 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var f := Mol.lbl("+%s" % _comma(b - a), 30, Mol.JELLY, "num")
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(f)
	f.position = jelly_btn.global_position + Vector2(jelly_btn.size.x * 0.4, jelly_btn.size.y + 6)
	var tw := f.create_tween().set_parallel(true)
	tw.tween_property(f, "position:y", f.position.y - 70, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(f, "modulate:a", 0.0, 0.6).set_delay(0.3)
	tw.chain().tween_callback(f.queue_free)


## 상점 (피그마 06): 화면 가득 딥틸 판 · 아이콘+「상점」· 닫기 X · 젤리/보석 칩 · 탭(아이템 · 꾸미기 · 패키지)
func _open_shop() -> void:
	if shop_tab == "rec":
		shop_tab = "item"
	var v: VBoxContainer = menus._page("상점", "shop", "art:shop", "s_panel", true)
	shop_panel = menus.sheet
	v.add_theme_constant_override("separation", 22)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	v.add_child(head)
	head.add_child(Mol.fig_img("s_icshop", Vector2(64, 64)))
	var tl := Mol.lbl("상점", 48, Color(1, 1, 1), "b")
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tl)
	var x := Mol.fig_x(76)
	x.pressed.connect(menus.close_sheet)
	head.add_child(x)
	# 젤리(분홍) · 보석(파랑) 칩
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 14)
	v.add_child(chips)
	for c in [["s_gemp", int(Save.d["jelly"])], ["s_gemb", Save.gem()]]:
		var cp := PanelContainer.new()
		cp.add_theme_stylebox_override("panel", Mol.fig_sb("s_chip", 44, Vector2(10, 4)))
		cp.custom_minimum_size = Vector2(270, 95)
		chips.add_child(cp)
		var ch := HBoxContainer.new()
		ch.add_theme_constant_override("separation", 8)
		cp.add_child(ch)
		ch.add_child(Mol.fig_img(str(c[0]), Vector2(72, 72)))
		var nl := Mol.lbl(_comma(int(c[1])), 34, Color("#2B2622"), "b")
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ch.add_child(nl)
	v.add_child(Mol.fig_tabs([["item", "아이템"], ["deco", "꾸미기"], ["pay", "패키지"]], shop_tab, "s_tabon", "s_taboff", 90, func(k: String):
		shop_tab = k
		_open_shop(), 30))
	var prog := int(Save.d.get("prog", 0))
	var list: Array = Save.data.get("shop", []).duplicate()
	list.sort_custom(func(x1, y1): return int(x1["at"]) < int(y1["at"]))
	if shop_tab == "item":
		for it in list:
			v.add_child(_shop_tile(it, prog))
		_shop_deco(v)
	elif shop_tab == "deco":
		_shop_deco(v)
	else:
		v.add_child(_shop_banner())
		v.add_child(_skin_card("jelly"))
		_shop_paid(v)
		if not Save.monet.available():
			var nl2 := Mol.lbl("이 기기에선 결제를 쓸 수 없어요 (앱에서 열려요)", 20, Color(1, 1, 1, 0.7), "r")
			nl2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(nl2)


## 섬 꾸미기 (피그마 06 아래): 풍차 · 벚나무 · 분수. 아직 섬에 놓는 기능이 없어서 누르면 「준비 중」
const SHOP_DECO := [["s_decor0", "풍차", 100], ["s_decor1", "벚나무", 120], ["s_decor2", "분수", 150]]


func _shop_deco(v: VBoxContainer) -> void:
	var t := Mol.title_lbl("섬 꾸미기", 40)
	t.custom_minimum_size.y = 90
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	v.add_child(t)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	for d in SHOP_DECO:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		var st := Mol.fig_sb("s_decorcard", 40, Vector2(16, 16), 48)
		for k in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(k, st)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 337
		var c := VBoxContainer.new()
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.offset_left = 16
		c.offset_right = -16
		c.offset_top = 30
		c.offset_bottom = -26
		c.add_theme_constant_override("separation", 10)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(c)
		var img := Mol.fig_img(str(d[0]), Vector2(0, 190))
		c.add_child(img)
		var sp := Control.new()
		sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(sp)
		var pr := HBoxContainer.new()
		pr.add_theme_constant_override("separation", 6)
		pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(pr)
		pr.add_child(Mol.fig_img("s_gemsm", Vector2(48, 62)))
		var pl := Mol.lbl(str(d[2]), 32, Color("#2B2622"), "b")
		pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pr.add_child(pl)
		var nm: String = d[1]
		b.pressed.connect(func(): _toast("섬 꾸미기(%s)는 준비 중이에요! 곧 섬에 놓을 수 있어요" % nm))
		Mol.press(b, "soft")
		row.add_child(b)


var shop_tab := "item"
const SHOP_ART := {"shake": "it_bolt", "hammer": "it_hammer", "x2": "it_star", "undo": "", "tilt": ""}
const SHOP_LINE := {"shake": "item_shake", "undo": "item_undo", "hammer": "item_hammer", "tilt": "tilt_right", "x2": "item_x2star"}


## 판 스킨 카드: 보석으로 사고, 산 뒤엔 켜고 끄기
func _skin_card(k: String) -> Control:
	var sk: Dictionary = Save.SKINS[k]
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Mol.panel_tex("blush", Vector2(22, 18)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	var pic := MolIcon.new()
	pic.custom_minimum_size = Vector2(120, 120)
	pic.set_who("t:5")
	h.add_child(pic)
	var c := VBoxContainer.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_theme_constant_override("separation", 6)
	h.add_child(c)
	c.add_child(Mol.lbl(str(sk["n"]), 28, Color("#C2386E"), "b"))
	var dl := Mol.lbl(str(sk["d"]), 18, Color("#7a4a5a"), "m")
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.add_child(dl)
	var b: Button
	if not Save.skin_owned(k):
		b = Mol.btn("보석 %d" % int(sk["gem"]), "primary", 22)
		b.icon = gem_icon()
		b.add_theme_constant_override("icon_max_width", 28)
		b.disabled = Save.gem() < int(sk["gem"])
		b.pressed.connect(func():
			if Save.skin_buy(k):
				_toast(str(sk["n"]) + "을(를) 샀어요! 다음 판부터 바뀌어요")
				hud_t = 0
				_open_shop())
	else:
		var on := Save.skin_on() == k
		b = Mol.btn("사용 중 · 끄기" if on else "사용하기", "sec" if on else "glow", 22)
		b.pressed.connect(func():
			Save.d["skin"] = "basic" if on else k
			Save.save()
			_toast("기본 몰랑이로 바꿨어요" if on else str(sk["n"]) + " 사용!")
			_open_shop())
	b.custom_minimum_size.y = 72
	c.add_child(b)
	return p


## 추천 배너: 몰랑이 상자 (분홍 젤리 카드 + 캐릭터)
func _shop_banner() -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Mol.panel_tex("blush", Vector2(24, 20)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	var ch := TextureRect.new()
	ch.texture = load("res://assets/ui/hd/chr_opal.png")
	ch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ch.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ch.custom_minimum_size = Vector2(170, 150)
	h.add_child(ch)
	(func(): Mol.bob(ch, 5.0, 1.6)).call_deferred()
	var c := VBoxContainer.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_theme_constant_override("separation", 6)
	h.add_child(c)
	c.add_child(Mol.lbl("몰랑이 상자", 34, Color("#C2386E"), "b"))
	c.add_child(Mol.lbl("상자 몰랑이 %d/%d 모음 · 희귀 25%% · 전설 5%%" % [Save.boxmol_count(), Save.BOX_MOLS.size()], 18, Color("#7a4a5a"), "m"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	c.add_child(row)
	for pk in [[1, Save.BOX_PRICE, "1개"], [10, Save.BOX10_PRICE, "10개"]]:
		var bb := Mol.btn("%s · %s" % [pk[2], _comma(int(pk[1]))], "primary" if pk[0] == 1 else "sec", 20)
		bb.icon = _jelly_icon()
		bb.add_theme_constant_override("icon_max_width", 28)
		bb.custom_minimum_size = Vector2(0, 72)
		bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bb.disabled = int(Save.d["jelly"]) < int(pk[1])
		var cnt: int = pk[0]
		bb.pressed.connect(func():
			menus.close_sheet()
			menus.open_box(cnt))
		row.add_child(bb)
	return p


## 아이템 카드 (피그마 06): s_itemcard · 왼쪽 그림 · 이름 + 설명 · 오른쪽 젤리 가격. 카드를 누르면 1개 사서 가방에
const SHOP_FIG := {"shake": "s_item0", "hammer": "s_item1", "x2": "s_item2"}


func _shop_tile(it: Dictionary, prog: int) -> Control:
	var open: bool = prog >= int(it["at"]) - 1
	var k := str(it["k"])
	var price := int(it["p"])
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	var st := Mol.fig_sb("s_itemcard", 40, Vector2(20, 20), 48)
	if not open:
		st.modulate_color = Color(0.86, 0.84, 0.8)
	for kk in ["normal", "hover", "focus", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(kk, st)
	b.custom_minimum_size.y = 162
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 20
	h.offset_right = -24
	h.offset_top = 14
	h.offset_bottom = -20
	h.add_theme_constant_override("separation", 22)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var ic: Control
	if SHOP_FIG.has(k):
		ic = Mol.fig_img(SHOP_FIG[k], Vector2(119, 114))
	else:
		var sq := PanelContainer.new()
		sq.add_theme_stylebox_override("panel", Mol.sb(Color("#F6E9D6"), Color(0, 0, 0, 0), 26, Vector2(14, 14)))
		sq.custom_minimum_size = Vector2(119, 114)
		sq.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tr := TextureRect.new()
		tr.texture = Mol.icon(SHOP_LINE.get(k, "shop"), true)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sq.add_child(tr)
		ic = sq
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.modulate.a = 1.0 if open else 0.4
	h.add_child(ic)
	var c := VBoxContainer.new()
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_theme_constant_override("separation", 2)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(c)
	c.add_child(Mol.lbl(str(it["n"]), 36, Color("#2B2622"), "b"))
	var dl := Mol.lbl(str(it.get("d", "")) if open else "%d단계를 깨면 열려요" % (int(it["at"]) - 1), 21, Color("#5B5148"), "m")
	dl.clip_text = true
	dl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	c.add_child(dl)
	if open:
		c.add_child(Mol.lbl("가방 %d개" % Save.bag_count(k), 18, Color("#B06A10"), "b"))
		var pr := HBoxContainer.new()
		pr.add_theme_constant_override("separation", 6)
		pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(pr)
		var gi := Mol.fig_img("s_gemp", Vector2(48, 48))
		gi.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pr.add_child(gi)
		var pl := Mol.lbl(_comma(price), 32, Color("#2B2622") if int(Save.d["jelly"]) >= price else Color("#B0503F"), "b")
		pl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pr.add_child(pl)
		var item: Dictionary = it
		b.pressed.connect(func():
			if int(Save.d["jelly"]) < int(item["p"]):
				_toast("젤리가 모자라요")
				return
			Save.d["jelly"] = int(Save.d["jelly"]) - int(item["p"])
			Save.d["bag"][item["k"]] = Save.bag_count(str(item["k"])) + 1
			Save.save()
			_toast(str(item["n"]) + " 1개를 가방에 넣었어요")
			hud_t = 0
			_open_shop())
	else:
		b.disabled = true
	Mol.press(b, "soft")
	return b


func _shop_paid(v: VBoxContainer) -> void:
	var mo = Save.monet
	if not mo.available():
		return
	if not mo.changed.is_connected(_shop_refresh):
		mo.changed.connect(_shop_refresh)
	if not mo.notice.is_connected(_toast):
		mo.notice.connect(_toast)
	v.add_child(Mol.DashLine.new())
	var rows := [[mo.NO_ADS, "광고 제거", "판 사이 광고가 사라지고, 광고 보고 받는 보상은 광고 없이 바로 받아요. 한 번 사면 계속.", mo.price(mo.NO_ADS)]]
	for pid in mo.PACKS:
		var pk: Dictionary = mo.PACKS[pid]
		if bool(pk["on"]) or mo.owns(pid):
			rows.append([pid, str(pk["n"]), str(pk["d"]), mo.price(pid)])
	for r in rows:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		row.custom_minimum_size.y = 88
		v.add_child(row)
		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		col.add_child(Mol.lbl(str(r[1]), 28, Mol.TEXT, "b"))
		var dl := Mol.lbl(str(r[2]), 20, Mol.TEXT_SUB, "r")
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(dl)
		var pid: String = r[0]
		if mo.owns(pid):
			var ok := Mol.lbl("구매함", 24, Mol.AMBER, "b")
			ok.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(ok)
		else:
			var b := _px_btn(str(r[3]), C_VIOLET, 24)
			b.custom_minimum_size = Vector2(150, 76)
			b.disabled = pid != mo.NO_ADS and (mo.PACKS[pid]["items"] as Array).is_empty()     # 에셋이 아직 없는 팩은 못 사요
			b.pressed.connect(func(): mo.buy(pid))
			row.add_child(b)
	var rb := _px_btn("구매 복원", C_CREAM, 18)
	rb.pressed.connect(func():
		mo.restore()
		_toast("구매 내역을 다시 불러왔어요"))
	v.add_child(rb)


func _shop_refresh() -> void:
	if shop_panel and is_instance_valid(shop_panel):
		_open_shop()


func open_stage_popup(cur: int, goal := "") -> void:
	if stage_pop:
		stage_pop.queue_free()
	if goal == "":
		var stg: Array = Save.data.get("stages", [])
		if cur < stg.size():
			var st: Dictionary = stg[cur]
			match str(st["goal"]):
				"tier": goal = "%s 만들기" % _num_text(int(st["t"]))
				"score": goal = "점수 %s" % _comma(int(st["v"]))
				"up": goal = "위로 %d번 합치기" % int(st["v"])
				_: goal = "대기줄에서 %s" % _num_text(int(st["t"]))
	var day := Mol.is_day()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.offset_left = -2000      # 폴더블: 가운데 780 폭 밖까지 어둡게
	dim.offset_right = 2000
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			_close_stage_popup())
	ui_root.add_child(dim)
	stage_pop = dim
	hud_blocks.append(dim)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Mol.card(40))
	p.anchor_left = 0.5; p.anchor_right = 0.5; p.anchor_top = 0.5; p.anchor_bottom = 0.5
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.custom_minimum_size.x = minf(640.0, ui_root.get_viewport_rect().size.x - 48)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	p.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var t := Mol.lbl("스테이지 %d" % (cur + 1), 44, Mol.AMBER, "b")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var x := Mol.close_btn(68)
	x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	x.pressed.connect(_close_stage_popup)
	head.add_child(x)
	if goal != "":
		v.add_child(Mol.lbl("목표 · " + goal, 26, Mol.TEXT, "m"))
	# 아이템 고르기
	v.add_child(Mol.lbl("가방에서 아이템 들고 가기 (이번 판만 +1)", 20, Mol.TEXT_SUB, "r"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	stage_pick = {}
	for it in STAGE_ITEMS:
		var k: String = it[0]
		var n := Save.bag_count(k)
		# 창은 늘 어두운 판이라 아이콘·글씨도 밤 모양으로 (낮엔 밝은 칸이 떠 보였음) · 글씨가 칸 밖으로 넘치지 않게 작게
		var b := Mol.icon_btn(it[2], "", false, 136)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bv: VBoxContainer = null
		for c in b.get_children():
			if c is VBoxContainer:
				bv = c
		if bv:
			bv.add_theme_constant_override("separation", 2)
			var nl := Mol.lbl(str(it[1]), 19, Mol.CREAM_TEXT, "m")
			nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bv.add_child(nl)
			var cl := Mol.lbl("%d개" % n, Mol.T_CAPTION, Color("#c26a12") if n > 0 else Color(Mol.CREAM_TEXT, 0.4), "num_m")
			cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bv.add_child(cl)
		b.toggle_mode = true
		b.disabled = n <= 0
		var on_sb := Mol.mint_btn(24)
		b.toggled.connect(func(on: bool):
			for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
				if on:
					b.add_theme_stylebox_override(st, on_sb)
				else:
					b.remove_theme_stylebox_override(st)
			if not on:
				var base := Mol.btn("", "sec", 24, false)
				for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
					b.add_theme_stylebox_override(st, base.get_theme_stylebox(st))
				base.free()
			stage_pick[k] = on
			synth_tone(660 if on else 520, 880 if on else 400, 0.05, 0.06))
		row.add_child(b)
	# 입장 횟수
	var free_now := int(Save.d.get("prog", 0)) < 5
	var left := Save.stage_left()
	v.add_child(Mol.lbl("처음 5단계까지는 횟수 없이 들어가요" if free_now else "오늘 입장 %d/%d번 남음" % [left, Save.STAGE_DAILY], 22, Mol.AMBER if (free_now or left > 0) else Mol.ALERT, "m"))
	if not free_now and left <= 0:
		var gb := Mol.btn("보석 %d개로 1번 더 (가진 보석 %d)" % [Save.STAGE_ENTRY_GEM, Save.gem()], "sec", 22)
		gb.custom_minimum_size.y = 72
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
	var go := Mol.btn("스테이지 %d 입장" % (cur + 1), "primary_solid" if false else "primary", 30)
	go.custom_minimum_size.y = 96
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
	var vs := get_viewport().get_visible_rect().size
	for st in stars:
		var r: ColorRect = st[0]
		r.position = Vector2(st[1] * vs.x, st[2] * vs.y)
		r.modulate.a = s["night"] * (0.5 + 0.5 * sin(now * 1.4 + st[3]))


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


## 그래픽 품질 (설정 · 피그마 08): 낮음 0 · 보통 1 · 높음 2 → 3D 섬 해상도 · 계단 현상 줄이기
func apply_gfx() -> void:
	var q := int(Save.d.get("gfx", 1))
	var vp := get_viewport()
	vp.scaling_3d_scale = 0.7 if q <= 0 else 1.0
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][clampi(q, 0, 2)]     # 보통 = 지금까지와 같음


func apply_pixel_art() -> void:
	var on := bool(Save.d.get("pixel_art", true))
	pixel_fx.visible = on
	var vs := get_viewport().get_visible_rect().size
	pixel_mat.set_shader_parameter("px", maxf(2.0, roundf(minf(vs.x, vs.y) / PIXEL_ROWS)))


func _pixel(n: Node) -> void:
	if n is MeshInstance3D and n.mesh:
		for s in n.mesh.get_surface_count():
			var m: Material = n.mesh.surface_get_material(s)
			if m is BaseMaterial3D:
				m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	for c in n.get_children():
		_pixel(c)


func _num_text(t: int) -> String:
	var n := 1 << t
	return _comma(n) if n < 100000 else "%dK" % (n / 1000)
