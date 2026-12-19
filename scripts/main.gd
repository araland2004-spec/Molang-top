extends Node3D
## Flora Isle 프로토타입 메인.
## - 레벨: levels/start_settlement.tscn (에디터에서 GridMap 으로 직접 고치는 씬)
## - 탐험해서 종자·흙을 줍고 → 화단에 심고 돌보고 → 꽃이 피면 수확 (로드맵 Phase 2)
## - 달력·시간: 하루는 오전 6시~새벽 2시, 행동마다 시간이 들고, 밤엔 어두워져요. 잠들면 다음 날.
## - 수첩(Tab): 가방·마을·달력·도감. 열려 있으면 시간이 멈춰요.
## - 타이틀(새로 하기·이어하기·설정) → 이야기 시작 → 튜토리얼·이야기 퀘스트 (data/quests/quests.json)
## - 저장: 잠들 때 자동 저장, 일시정지(Esc) 메뉴에서 저장하고 타이틀로. user://save_slot1.json
##   (scripts/save_file.gd: 임시 파일에 다 쓴 뒤 바꿔 넣고, 한 번 전 저장 .bak 을 남겨 깨지면 그걸로)
## - 구름: 하늘 높이 떠서 그림자만 지나가요.

const LEVEL_SCENE := "res://levels/start_settlement.tscn"
const WORLD_SCALE := 2.13
const CLOUDS := ["Cloud_Small_01", "Cloud_Medium_01", "Cloud_Large_01"]
const INTERACT_RANGE := 1.5
const SAVE_PATH := "user://save_slot1.json"
const SAVE_VERSION := 1
## 꽃이 필 때 주변이 푸르러지는 정도 (수확 1번 = 1.0). 첫 꽃 한 송이로도 바로 옆 칸 색이 바뀌게 1.6 [임시값]
const BLOOM_GREEN_AMOUNT := 1.6
const PLOT_EVENTS := {"plant": "planted", "water": "watered", "weed": "weeded", "pest": "pest_removed", "harvest": "harvested", "soil": "soil_changed"}

var lib := NatureLibrary.new()
var rng := RandomNumberGenerator.new()
var level: Level
var verdance: Verdance
var state: GameState
var clock: GameClock
var notebook: Notebook
var _sun: DirectionalLight3D
var _env: Environment
var _sky_mat: ProceduralSkyMaterial
var _sleeping := false
var _restoring := false
var _loaded_from_backup := false
var companion: Node3D
const COMPANION_SCRIPT := preload("res://scripts/bloom_companion.gd")
var player: Player
var camera_rig: CameraRig
var hud: Hud
var _clouds: Array[Node3D] = []
var _focus: Node3D
var quests: QuestManager
var events: StoryEvents
var _event_hour := -1
var _place_check_t := 0.0
## 이야기 장소에 들어갔는지 살피는 간격 (초)
const PLACE_CHECK_INTERVAL := 0.25
var dialogue: DialogueBox
var menus: Menus
var mode := "title"
var _pause_reasons := {}
var _walk_acc := 0.0
var _last_pos := Vector3.ZERO
var _taken_seeds: Array = []
var ground_tools: GroundTools
var farm: FarmZone   # 집 옆 내 밭 — 심을 수 있는 구역 (2026-12-16 사용자 결정)
var interior: HomeInterior
var panel: ListPanel
var npc_lines := {}
var indoors := false
var _ground_pv := {}
var _done_queue: Array = []
## 잠든 사이(아침에 깨는 계산 중)에 일어난 소식 — 하나씩 알리면 아침 알림에 덮여서, 모아 아침 알림에 이어 붙여요
var _waking := false
var _night_blooms: Array = []   # [꽃 이름, 새 꽃 기록이면 등급 이름 아니면 ""]
var _night_news: Array = []     # 생명체 탄생·터전 단계 글
## 아침 자동 저장 때 아직 못 본 아침 이야기 {"summary": 새해 돌아보기 글, "event": 아침 이야기 id} — 저장돼요
var _morning := {}
var _plots_moved := false   # 이어하기에서 예전 화단을 정리했는지 (알림용)
var activities: Activities
var weather: Weather
var friendship: Friendship
var shop_stock: ShopStock   # 가게 늘리기 [제안 2026-12-10]
var orders: DeliveryOrders   # 주민 주문 배달 [제안 2026-12-10]
## 주인공 기운 (부드러운 전투 [제안 2026-12-08]) — 잠자면 다 차요
var hp := 5
var _invuln := 0.0
## 버튼을 누른 채 걸으면 같은 밭일을 이어서 해요 [제안 2026-12-17] — 지금 이어서 하는 일("" = 없음)과 그때 들고 있던 것
var _hold_act := ""
var _hold_sel: StringName = &""
const HOLD_ACTIONS := ["plant", "water", "weed", "pest", "harvest"]   # 비우면 이어서 하기 없음 (갈기는 _ground_action)
var _fainting := false
var _fish_pv := {}
var _purify_pv := {}
var pollution: Pollution   # 오염된 공기·물과 정화 [제안 2026-12-09]
## 집 안의 낮 빛 배율 (해·환경광) [제안 2026-12-20] — 지붕 없는 임시 방의 밝은 바닥·벽이 바깥 해를 그대로 받아
## 낮에 하얗게 날아갔어요. 집 안 에셋이 오면 다시 맞춰요
const INDOOR_LIGHT := 0.6
const INTERIOR_POS := Vector3(400, 0, 400)
const NPC_PATH := "res://data/npcs.json"


func _ready() -> void:
	add_to_group("main")
	rng.seed = 20261205
	Settings.load_settings()
	Settings.apply(get_window())
	var sfx := Sfx.new()
	sfx.name = "Sfx"
	add_child(sfx)
	_setup_input()
	_setup_environment()
	state = GameState.new()
	state.name = "GameState"
	add_child(state)
	clock = GameClock.new()
	clock.name = "GameClock"
	clock.add_to_group("game_clock")
	add_child(clock)
	clock.day_ended.connect(_on_day_ended)
	weather = Weather.new()
	weather.name = "Weather"
	add_child(weather)
	# 화단은 게임 속 시간으로 자라요 (실시간 흐름 + 행동에 든 시간)
	clock.time_advanced.connect(func(m: float):
		get_tree().call_group("flower_plot", "advance_time", m)
		get_tree().call_group("soil_source", "advance_time", m))

	var packed := load(LEVEL_SCENE) as PackedScene
	if packed == null:
		push_error("레벨을 불러오지 못했어요: " + LEVEL_SCENE)
		return
	level = packed.instantiate() as Level
	add_child(level)
	level.build_colliders()
	level.optimize_drawing()
	verdance = Verdance.new()
	verdance.name = "Verdance"
	add_child(verdance)
	verdance.setup(level.ground, level.decor)
	for n in get_tree().get_nodes_in_group("flower_plot"):
		n.call("setup", state)
	_build_ocean()
	interior = HomeInterior.new()
	interior.name = "HomeInterior"
	add_child(interior)
	interior.global_position = INTERIOR_POS
	var nf := FileAccess.open(NPC_PATH, FileAccess.READ)
	if nf:
		var nd = JSON.parse_string(nf.get_as_text())
		if typeof(nd) == TYPE_DICTIONARY:
			npc_lines = nd

	if lib.load_library():
		_spawn_clouds()
	shop_stock = ShopStock.new()
	friendship = Friendship.new()
	friendship.name = "Friendship"
	friendship.add_to_group("friendship")
	add_child(friendship)
	friendship.setup(state, npc_lines)
	_spawn_player()
	farm = get_tree().get_first_node_in_group("farm_zone") as FarmZone
	farm.setup(state)
	ground_tools = GroundTools.new()
	ground_tools.name = "GroundTools"
	add_child(ground_tools)
	ground_tools.setup(level, state, player)
	ground_tools.plot_created.connect(func(plot): plot.connect("stage_changed", _on_plot_stage))
	verdance.skip_cells = ground_tools.edits
	activities = Activities.new()
	activities.name = "Activities"
	add_child(activities)
	hud = Hud.new()
	hud.name = "Hud"
	add_child(hud)
	hud.setup(state, clock, player, camera_rig)
	hud.interact_pressed.connect(_on_interact)
	# 화면 속 수첩 버튼도 키(Tab)와 같은 조건으로 — 예전엔 잠드는 중에 누르면 수첩이 열려 '잠들 때 이야기' 글상자와 겹쳤어요 (2026-12-16)
	hud.notebook_pressed.connect(func():
		if not _input_locked():
			notebook.toggle())
	state.changed.connect(hud.refresh_inventory)
	hud.refresh_inventory()
	notebook = Notebook.new()
	notebook.name = "Notebook"
	add_child(notebook)
	notebook.setup(state, clock, level, player, hud)
	_apply_daylight()
	clock.minute_changed.connect(func(_m): _apply_daylight())

	quests = QuestManager.new()
	quests.name = "Quests"
	add_child(quests)
	notebook.quests = quests
	notebook.opened.connect(func(tab): quests.report("notebook_opened", {"tab": tab}))
	quests.changed.connect(func(): hud.refresh_quest(quests))
	quests.quest_completed.connect(_on_quest_completed)
	for plot in get_tree().get_nodes_in_group("flower_plot"):
		plot.connect("stage_changed", _on_plot_stage)
	dialogue = DialogueBox.new()
	dialogue.name = "Dialogue"
	add_child(dialogue)
	dialogue.finished.connect(func(): _hold_act = "")   # 글을 넘기던 버튼으로 밭일이 이어지지 않게
	# 날짜 이야기 이벤트 (data/events/*.tres)
	events = StoryEvents.new()
	events.name = "StoryEvents"
	events.state = state
	add_child(events)
	events.changed.connect(_refresh_event_marks)
	notebook.events = events
	notebook.friendship = friendship
	clock.minute_changed.connect(func(m):
		if int(m / 60) != _event_hour:
			_event_hour = int(m / 60)
			_refresh_event_marks())
	quests.changed.connect(_refresh_event_marks)
	# 마을 사람 하루 일과 (data/schedules/*.tres)
	clock.minute_changed.connect(func(_m): _update_npc_schedules())
	quests.changed.connect(func(): _update_npc_schedules())
	menus = Menus.new()
	menus.name = "Menus"
	add_child(menus)
	panel = ListPanel.new()
	panel.name = "ListPanel"
	add_child(panel)
	panel.closed.connect(func(): set_pause("panel", false))
	menus.new_game_pressed.connect(_start_new_game)
	menus.continue_pressed.connect(_continue_game)
	menus.resume_pressed.connect(_resume_from_pause)
	menus.save_and_title_pressed.connect(_save_and_title)
	activities.setup(self)
	activities.spawn_all()
	orders = DeliveryOrders.new()
	orders.setup(state, activities, friendship)
	notebook.orders = orders
	pollution = Pollution.new()
	pollution.name = "Pollution"
	add_child(pollution)
	pollution.setup(self, level, activities._town_pos(), activities._home_pos())
	var away := AwayPause.new()
	away.name = "AwayPause"
	add_child(away)
	away.setup(self)
	_enter_title()


# ---------------- 일시정지 (여러 이유를 겹쳐서 관리) ----------------

func set_pause(reason: String, on: bool) -> void:
	if on:
		_pause_reasons[reason] = true
	else:
		_pause_reasons.erase(reason)
	get_tree().paused = not _pause_reasons.is_empty()
	if hud:
		hud.covered = _pause_reasons.has("notebook") or _pause_reasons.has("menu")


# ---------------- 타이틀 · 시작 ----------------

func _enter_title() -> void:
	mode = "title"
	menus.has_save = SaveFile.exists(SAVE_PATH)
	menus.show_title()
	hud.set_hud_visible(false)
	player.visible = false
	player.process_mode = Node.PROCESS_MODE_DISABLED
	camera_rig.target = null
	camera_rig.orbit = true
	camera_rig.process_mode = Node.PROCESS_MODE_ALWAYS
	camera_rig.global_position = Vector3(-1, 0.6, -2)
	camera_rig.zoom_by(10.0)
	get_tree().call_group("npc", "set_name_tag_visible", false)
	set_pause("title", true)


func _enter_play() -> void:
	mode = "play"
	menus.hide_all()
	hud.set_hud_visible(true)
	player.visible = true
	player.process_mode = Node.PROCESS_MODE_INHERIT
	camera_rig.orbit = false
	# 타이틀에서 섬을 돌던 각도를 되돌려요 — 예전엔 타이틀에 머문 시간만큼 돌아간 채로 시작해서
	# '서쪽으로' 같은 안내·수첩 지도와 화면 방향이 어긋났어요 (2026-12-16)
	camera_rig.reset_yaw()
	camera_rig.process_mode = Node.PROCESS_MODE_INHERIT
	camera_rig.target = player
	camera_rig.global_position = player.global_position
	camera_rig.zoom_by(-10.0)
	get_tree().call_group("npc", "set_name_tag_visible", true)
	_last_pos = player.global_position
	hud.refresh_inventory()
	hud.refresh_quest(quests)
	set_pause("title", false)


func _start_new_game() -> void:
	SaveFile.remove(SAVE_PATH)
	_begin_new_game()


## 처음부터 시작 (새로 하기 · 저장을 하나도 못 읽었을 때 같은 출발점)
func _begin_new_game() -> void:
	quests.start_new()
	_remember_quests()
	events.start_new()
	state.coins = 30   # 처음 가진 돈 [임시값]
	if pollution:
		pollution.reset()
	weather.set_today(weather.roll(clock.year, clock.day_index, clock.season()))
	hp = _max_hp()
	hud.set_hp(hp, _max_hp())
	_update_npc_schedules(true)
	_enter_play()
	dialogue.show_lines(quests.intro, "", func():
		# 첫 할 일 그대로 — 예전엔 옛 안내 '빛나는 것을 찾아보세요' 라서 '어르신 만나기' 와 어긋났어요 (2026-12-19)
		hud.toast("%s — %s" % [clock.date_text(), quests.current_step().get("text", "")], 4.0))


func _continue_game() -> void:
	if not load_game():
		# 처음부터 시작하되 새로 하기와 똑같이 — 예전엔 처음 가진 돈 30 코인·시작 이야기 없이 시작했어요 (2026-12-16)
		_begin_new_game()
		hud.toast("저장된 진행을 불러오지 못했어요 — 처음부터 시작해요", 5.0)
		return
	_enter_play()
	if _loaded_from_backup:
		# 최근 저장이 깨져서 한 번 전 저장(보통 하루 전 아침)으로 이어함 [제안 문장]
		hud.toast("최근 저장을 못 읽어 한 번 전 저장(%s)으로 이어해요" % clock.date_text(), 5.0)
	elif _plots_moved:
		hud.toast("이제 꽃은 집 옆 내 밭에서 키워요 — 다른 곳에 심은 종자와 흙은 가방에 돌려놨어요", 7.0)
	else:
		hud.toast("이어서 — %s %s" % [clock.date_text(), clock.time_text()], 3.5)
	# 자동 저장은 막 깬 순간이라 그 아침의 이야기는 아직 '안 본 것' 으로 저장돼 있어요 → 이어하면 다시 보여 줘요.
	# 예전엔 그냥 지나가서 그 이야기가 영영 안 나오고, 그 뒤에 이어지는 이야기(requires_event)도 막혔어요 (2026-12-16)
	if clock.minutes == clock.rules.day_start_hour * 60:
		# 새해 돌아보기·마지막 밤의 화단 이야기는 올해 기록을 비운 뒤라 다시 고를 수 없어서 저장해 둔 것으로 (2026-12-16)
		var morning := events.get_def(StringName(String(_morning.get("event", ""))))
		if morning == null:
			morning = events.pick_wake(clock, quests)
		_play_morning(_morning.get("summary", []), morning)


## 아침 글: (새해면) 돌아보기 → 아침 이야기
func _play_morning(summary: Array, ev: StoryEventData) -> void:
	_morning = {}
	var then := func():
		if ev:
			_play_event(ev, clock.date_text())
	dialogue.show_lines(summary, "%d년차 돌아보기" % (clock.year - 1), then)   # 글이 없으면 바로 then


## 일시정지 메뉴 열기. reason: 저절로 멈췄을 때 까닭 한 줄 (away_pause.gd)
func open_pause_menu(reason := "") -> void:
	menus.show_pause(reason)
	set_pause("menu", true)


func _resume_from_pause() -> void:
	menus.hide_all()
	set_pause("menu", false)


func _save_and_title() -> void:
	if not save_game():
		# 저장 못 했는데 타이틀로 가면 진행이 사라지므로 그대로 머묾
		hud.toast("저장하지 못했어요 — 다시 해 보세요", 4.0)
		return
	_pause_reasons.clear()
	get_tree().paused = false
	get_tree().reload_current_scene()


# ---------------- 퀘스트 ----------------

func _on_quest_completed(q: Dictionary) -> void:
	Sfx.play("quest")
	Fx.burst(self, player.global_position + Vector3(0, 1.2, 0), "sparkle", 1.6)
	_done_queue.append(q)   # 글은 _process 의 _flush_done() 이 보여 줘요


## 끝난 퀘스트 글 보여 주기 — 놀이로 돌아온 뒤(글상자·목록 창·수첩이 다 닫히고, 잠들거나 화면이 어두운 중이 아닐 때)에.
## 예전엔 바로 띄워서 ① 게시판·조리대·판매대 창 뒤에 흐리게 가려진 채 Enter·Esc 를 가로채고
## ② 새벽 2시 직전에 끝나면 어두워지는 화면 위에 떴다가 아침 이야기에 덮여 사라졌어요 (2026-12-17)
func _flush_done() -> void:
	if not _done_queue.is_empty() and not dialogue.is_open() and not panel.is_open() and not _input_locked():
		_show_next_done()


## 여러 퀘스트가 한꺼번에 끝나도 하나씩 보여 줘요
func _show_next_done() -> void:
	if _done_queue.is_empty():
		_tell_new_quests()
		return
	var q: Dictionary = _done_queue.pop_front()
	dialogue.show_lines(q.get("on_complete", []), "%s — 완료" % q.get("title", ""), _show_next_done)


var _known_quests := {}   # 이미 알려 준(열려 있던) 할 일 id
var _told_quest := ""     # 화면 오른쪽 위에 보이던 할 일 id


## 새로 열린 할 일을 알려요. 예전엔 늘 화면에 보이는 첫 할 일을 '새 할 일' 이라고 해서, 잠을 자거나 낚시 할 일을 마치면
## 며칠째 하던 '첫 밭' 이 새 할 일이라고 뜨고, 정작 새로 열린 일은 안 알려 줬어요 (2026-12-20)
func _tell_new_quests() -> void:
	var fresh := quests.active().filter(func(q): return not _known_quests.has(String(q["id"])))
	var cur := quests.current()
	var cur_id := String(cur.get("id", ""))
	var text := ""
	var about := cur_id
	if not fresh.is_empty():
		about = String(fresh[0]["id"])
		text = "새 할 일: %s" % fresh[0].get("title", "")
		if fresh.size() > 1:
			text += " 외 %d개 — 수첩 '할 일'" % (fresh.size() - 1)
	elif cur_id != "" and cur_id != _told_quest:
		text = "다음 할 일: %s" % cur.get("title", "")
	_remember_quests()
	if text != "":
		# 방금 한 일의 알림 뒤에 — 예전엔 바로 덮어서 '삽과 괭이를 받았어요 — 핫바 1·2 번' 같은 글이 안 보였어요 (2026-12-18)
		hud.toast_news(text, 3.5, "quest", func(): return not quests.completed.has(about))


## 지금 열려 있는 할 일을 '알려 준 것' 으로. pending = 아직 완료 글을 못 본 할 일 → 그 뒤에 열린 것은 글을 본 다음 알려요
func _remember_quests(pending: Array = []) -> void:
	_known_quests = {}
	for q in quests.active():
		if not q.get("requires", []).any(func(r): return pending.has(r)):
			_known_quests[String(q["id"])] = true
	_told_quest = String(quests.current().get("id", ""))


func _on_plot_stage(plot: Node, stage: int) -> void:
	if stage != FlowerPlot.Stage.BLOOM:
		return
	var sd: SeedData = plot.get("planted")
	if sd == null:
		return
	if _restoring:
		# 저장한 꽃을 다시 놓는 것뿐이라 '올해 기록'엔 더하지 않아요 — 예전엔 해를 넘겨 피어 있던 꽃이
		# 이어하기만 하면 새해 개화도에 들어갔어요 (2026-12-16). 도감 기록은 예전 저장을 위해 채워 둬요
		state.bloomed[sd.id] = true
		state.discovered[sd.id] = true
		state.record_variant(sd.id, plot.call("soil_id"), plot.get("bloom_water"), int(plot.get("bloom_grade")))
		return
	var first := state.record_bloom(sd.id)
	# 흙 × 물 조합 기록 (같은 종자라도 다른 꽃) [제안 2026-12-09]
	var vgrade := int(plot.get("bloom_grade"))
	var new_variant := state.record_variant(sd.id, plot.call("soil_id"), plot.get("bloom_water"), vgrade)
	if farm.is_open(_cell_of(plot)):
		state.log_year("plots", StringName(plot.name))   # 올해 개화도 (연말 결산)
	# 꽃이 피면 주변 땅에 색이 돌아요 (수확하면 더 번져요) — 2026-12-06 사용자 결정
	var ups := verdance.add_harvest(plot.global_position, BLOOM_GREEN_AMOUNT)
	if ups > 0:
		quests.report("greened", {"count": ups})
		if not first and not new_variant and not _waking:
			hud.toast_if_idle("꽃이 피자 주변 땅에 색이 돌아요")
	if pollution:
		pollution.add_green_points(false, vgrade)   # 푸른 땅 점수 (아침마다 집 둘레부터 넓어져요)
	var grade_name: String = GameState.GRADE_NAMES[clampi(vgrade, 0, 3)]
	if _waking:
		_night_blooms.append([sd.display_name.split(" (")[0], grade_name if first or new_variant else ""])
	elif first or new_variant:
		hud.toast_news("새 꽃 기록! %s (%s)" % [plot.call("variant_label"), grade_name], 4.0)
	quests.report("bloomed", {"seed": String(sd.id)})
	# 공생체는 정해진 꽃이 맞는 환경에서 피면 처음 한 번만 태어나요 (조건은 data/creatures/*.tres)
	# 생명체는 최고 등급 꽃(흙·물 모두 맞음) 안에서만 태어나요 [2026-12-09 사용자 결정]
	var born := state.creature_born_from(sd.id, vgrade >= 3)
	if born and state.discover_creature(born.id):
		_spawn_companion(plot.global_position + Vector3(0, 0.5, 0), born)
		Fx.burst(self, plot.global_position + Vector3(0, 0.5, 0), "sparkle", 1.4)
		_tell("새 생명체 발견! %s — 도감에 기록했어요" % born.display_name, 4.0)
		quests.report("creature_born", {"creature": String(born.id)})
	_check_eco_stage()
	_refresh_event_marks()   # 화단 조건 이벤트를 기다리는 사람 머리 위 !


## 월드 성장 단계가 올랐는지 (꽃이 피거나 땅이 푸르러질 때). 오르면 알림 + 저장되는 단계 번호 갱신
func _check_eco_stage() -> void:
	if _restoring:
		return
	var reach := state.eco_reachable(verdance.green_cells())
	if reach <= state.eco_stage:
		return
	state.eco_stage = reach
	Sfx.play("quest")
	Fx.burst(self, player.global_position + Vector3(0, 1.4, 0), "sparkle", 2.0)
	_tell("터전이 '%s' 단계가 되었어요 (%d/%d단계)" % [state.eco_stage_name(), reach + 1, state.eco_rules.stages.size()], 4.5)
	quests.report("eco_stage", {"stage": reach})


## 알림 — 잠든 사이에 일어난 일이면 모아 뒀다가 아침 알림에 이어 붙여요.
## 예전엔 밤사이 핀 꽃·새로 태어난 생명체·터전 단계 알림이 바로 뒤의 아침 알림에 덮여 아예 안 보였어요 (2026-12-16)
func _tell(text: String, seconds: float) -> void:
	if _waking:
		_night_news.append(text)
	else:
		hud.toast_news(text, seconds)


## 밤사이 핀 꽃 한 줄 ("" = 없음)
func _night_bloom_text() -> String:
	if _night_blooms.is_empty():
		return ""
	var fresh := _night_blooms.filter(func(b): return String(b[1]) != "")
	if _night_blooms.size() == 1:
		var one: Array = _night_blooms[0]
		return "밤사이 %s 피었어요%s" % [Josa.i(String(one[0])), " — 새 꽃 기록! (%s)" % one[1] if one[1] != "" else ""]
	return "밤사이 꽃 %d송이가 피었어요%s" % [_night_blooms.size(), " — 새 꽃 기록 %d가지!" % fresh.size() if not fresh.is_empty() else ""]


## 따라다니는 생명체 (지금은 한 마리만 — 여러 마리 동행은 [미정])
func _spawn_companion(at: Vector3, data: CreatureData) -> void:
	if is_instance_valid(companion) or data == null:
		return
	companion = COMPANION_SCRIPT.new()
	companion.set("data", data)
	add_child(companion)
	companion.global_position = at
	companion.call("setup", player)


func _exit_tree() -> void:
	lib.dispose()


func _process(delta: float) -> void:
	for cloud in _clouds:
		cloud.position.x += delta * 0.8
		if cloud.position.x > 45.0:
			cloud.position.x -= 90.0
	if mode != "play":
		return
	var pp := player.global_position
	var step := Vector2(pp.x - _last_pos.x, pp.z - _last_pos.z).length()
	_last_pos = pp
	if step < 2.0:
		_walk_acc += step
		while _walk_acc >= 1.0:
			_walk_acc -= 1.0
			quests.report("walked")
	_flush_done()
	_update_focus()
	_update_hold()
	_invuln = maxf(0.0, _invuln - delta)
	_place_check_t -= delta
	if _place_check_t <= 0.0:
		_place_check_t = PLACE_CHECK_INTERVAL
		_check_place_events()


## 잠드는 중이거나 화면이 어두워지는 동안(문 드나들기·쓰러짐)엔 상호작용·수첩·메뉴를 받지 않아요.
## 예전엔 문 앞에서 버튼을 여러 번 누르면 집을 들락날락했고, 쓰러지는 중에 게시판·상점 창이 열려
## 집 앞에서 깬 뒤에도 그 창이 열린 채 멈춰 있었어요 (2026-12-16)
func _input_locked() -> bool:
	return _sleeping or _fainting or mode != "play" or (hud != null and hud.is_dark())


func _unhandled_input(event: InputEvent) -> void:
	if _input_locked():
		return
	if event.is_action_pressed("pause_menu"):
		open_pause_menu()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("notebook"):
		notebook.toggle()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact"):
		_on_interact()
	elif event.is_action_pressed("next_seed"):
		state.select_cycle()
	elif event.is_action_pressed("prev_seed"):
		var keys := state.owned_keys()
		if not keys.is_empty():
			var i := maxi(0, keys.find(state.selected))   # 손이 비었으면(마지막 비료를 쓴 뒤) 맨 뒤 것부터
			state.select(keys[(i - 1 + keys.size()) % keys.size()])
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).physical_keycode
		if k >= KEY_1 and k <= KEY_8:
			var keys := state.owned_keys()
			var i := k - KEY_1
			if i < keys.size():
				state.select(keys[i])


func _cell_of(n: Node3D) -> Vector2i:
	return Vector2i(floori(n.global_position.x), floori(n.global_position.z))


## 가장 가까운 상호작용 대상(밭·종자) 고르기
func _update_focus() -> void:
	if player == null:
		return
	var best: Node3D = null
	var best_score := INF
	var p := player.global_position
	var fwd := player.facing()
	# 밭이 다닥다닥 붙어 있어도 바라보는 칸이 먼저 (2026-12-16 — 예전엔 옆 칸에 심거나 흙을 깔기도 했어요)
	var aim = ground_tools.target_cell() if ground_tools and not indoors else null
	for n in get_tree().get_nodes_in_group("interactable"):
		var node := n as Node3D
		if node == null or not node.is_inside_tree():
			continue
		var off := Vector2(node.global_position.x - p.x, node.global_position.z - p.z)
		var d := off.length()
		if d >= INTERACT_RANGE:
			continue
		# 가까울수록 + 바라보는 쪽일수록 + 할 일이 있는(지금 할 수 있는) 대상일수록 우선
		var score := d
		if d > 0.05:
			score -= 0.35 * fwd.dot(off / d)
		if bool(node.call("can_interact", state)):
			score -= 0.3
		elif not (node is FlowerPlot):
			# 지금 할 수 없는 대상(잠긴 상점 문·도구가 없는 바위 등)은 할 수 있는 대상이 곁에 없을 때만 —
			# 예전엔 상점 앞에서 문 쪽을 보고 서면 바로 옆 상점 주인에게 말을 못 걸었어요 (2026-12-19)
			score += 1.5
		if node is FlowerPlot and (node as FlowerPlot).stage == FlowerPlot.Stage.BLOOM:
			score -= 0.25
		if node is FlowerPlot and aim != null and _cell_of(node) == aim:
			score -= 0.7
		if score < best_score:
			best_score = score
			best = node
	_focus = best
	# 곁에 있지만 지금은 할 일이 없는 대상(가득 찬 물뿌리개로 온 물 뜨는 곳 등)은 낚시·땅 다루기를 막지 않아요 —
	# 예전엔 물 뜨는 곳 둘레에선 낚시도, 젖은 이끼 흙 퍼 담기도 안 되는 칸이 있었어요 (2026-12-18)
	var idle := best != null and not (best is FlowerPlot) and not bool(best.call("can_interact", state))
	# 도구·흙을 들고 있으면 앞 칸에 할 수 있는 일 (사람·종자·문 같은 대상이 우선)
	_ground_pv = {}
	if ground_tools and not indoors:
		var pv := ground_tools.preview()
		if not pv.is_empty() and (best == null or (idle and bool(pv.get("ok", false))) or (best is FlowerPlot and _cell_of(best) != pv["cell"] and (pv.get("ok", false) or not bool(best.call("can_interact", state))))):
			_ground_pv = pv
			_focus = null
			best = null
		ground_tools.update_highlight(_ground_pv)
	_fish_pv = {}
	if (best == null or idle) and _ground_pv.is_empty() and activities:
		_fish_pv = activities.fish_preview()
		if not _fish_pv.is_empty():
			_focus = null
			best = null
	# 둘레가 탁하면 '맑게 하기' (도구로 못 하는 칸 안내보다 먼저)
	# 곁의 대상에게 지금 할 일이 없을 때도(곡괭이 없이 선 광석·도구 없이 만난 포자뭉치·가득 찬 채 온 물 뜨는 곳) —
	# 예전엔 그 안내만 떠서 '맑게 하려면 Space' 라는 글과 달리 아무리 눌러도 맑게 할 수 없었어요 (2026-12-19)
	_purify_pv = {}
	if (best == null or idle) and _fish_pv.is_empty() and not indoors and pollution and (_ground_pv.is_empty() or not bool(_ground_pv.get("ok", false))) \
			and not (activities and activities.is_fishing()):
		_purify_pv = pollution.prompt_at(player.global_position, state.selected_item() == pollution.rules.incense_item)
		if best != null and not _purify_pv.is_empty():
			if bool(_purify_pv.get("deep", false)):
				_purify_pv = {}   # 혼자 못 맑히는 짙은 탁기뿐이면 대상 안내가 더 쓸모 있어요
			else:
				_focus = null
				best = null
	if activities and activities.is_fishing():
		hud.set_prompt("릴 감기 (「!」 가 뜨면)", true)
	elif not _fish_pv.is_empty():
		hud.set_prompt(String(_fish_pv["text"]), true)
		hud.set_marker(Vector3(_fish_pv["cell"].x + 0.5, -0.6, _fish_pv["cell"].y + 0.5))
	elif not _purify_pv.is_empty():
		hud.set_prompt(String(_purify_pv["text"]), not bool(_purify_pv.get("deep", false)))
	elif best is FlowerPlot and state.selected_item() != "" and (best as FlowerPlot).can_use_item(state.selected_item()):
		hud.set_prompt("쓰기: %s%s" % [state.item_name(state.selected_item()), (best as FlowerPlot).item_note(state.selected_item())], true)
		hud.set_marker(best.global_position)
	elif not _ground_pv.is_empty() and bool(_ground_pv.get("ok", false)):
		hud.set_prompt(String(_ground_pv["text"]), true)
		hud.set_marker(Vector3(_ground_pv["cell"].x + 0.5, player.global_position.y, _ground_pv["cell"].y + 0.5))
	elif best == null:
		hud.set_prompt("", false)   # 못 하는 칸은 붉은 테두리만 (누르면 이유를 알려줘요)
	else:
		var prog := -1.0
		if best is FlowerPlot and best.planted != null and best.stage != FlowerPlot.Stage.BLOOM and best.stage != FlowerPlot.Stage.EMPTY:
			prog = best.progress()
		hud.set_prompt(best.call("interact_label", state), best.call("can_interact", state), prog)
		# 마을 사람은 이름표(있으면 '!' 도) 위에 — 예전엔 세모가 이름을 가렸어요 (2026-12-19)
		var up := 0.0 if not (best is Npc) else (1.5 if (best as Npc).has_event_mark() else 0.85)
		hud.set_marker(best.global_position + Vector3(0, up, 0))


## 상호작용 버튼을 누른 채면, 앞에 온 밭에 **처음 누른 것과 같은 일**만 이어서 해요 (물 주기를 누른 채 걸으면 목마른 밭마다 물 주기).
## 밭이 35칸이면 하루에 버튼을 백 번 넘게 눌러야 했어요. 드는 게임 속 시간은 한 번씩 누를 때와 같아요 (2026-12-17)
func _update_hold() -> void:
	if _hold_act == "":
		return
	if not Input.is_action_pressed("interact") or _input_locked() or state.selected != _hold_sel:
		_hold_act = ""
		return
	if player.is_acting():
		return
	if _hold_act == "till":
		if _focus == null and String(_ground_pv.get("do", "")) == "till":
			_ground_action()
	elif _focus is FlowerPlot and _focus.call("_action", state) == _hold_act and bool(_focus.call("can_interact", state)) \
			and not (_focus as FlowerPlot).can_use_item(state.selected_item()):
		_on_interact()


## 방금 한 일을 버튼을 누른 채 이어서 할 수 있게 기억해요 (폰 버튼은 누름 상태가 없어서 해당 없음)
func _start_hold(act: String, held: StringName) -> void:
	if Input.is_action_pressed("interact") and (act == "till" or HOLD_ACTIONS.has(act)):
		_hold_act = act
		_hold_sel = held


func _on_interact() -> void:
	_hold_act = ""
	# 화면 속 동그란 버튼(폰)은 게임이 멈춘 동안에도 눌려요 — 예전엔 글상자가 막 뜰 때 누르면 그 위에 말 걸기 창이 겹쳤어요 (2026-12-17)
	if _input_locked() or get_tree().paused:
		return
	if activities and activities.is_fishing():
		activities.reel()
		return
	if (_focus == null or not is_instance_valid(_focus)) and not _fish_pv.is_empty():
		hud.toast(activities.start_fishing(_fish_pv))
		return
	if (_focus == null or not is_instance_valid(_focus)) and not _purify_pv.is_empty():
		_purify()
		return
	if (_focus == null or not is_instance_valid(_focus)) and not _ground_pv.is_empty():
		_ground_action()
		return
	if _focus == null or not is_instance_valid(_focus):
		return
	if _focus is Npc:
		_talk(_focus as Npc)
		return
	if _focus is Door:
		_use_door(_focus as Door)
		return
	if _focus is Station:
		_use_station(_focus as Station)
		return
	if _focus is RequestBoard:
		_open_panel(activities.board_builder)
		return
	if _focus is FarmSign:
		_open_farm_panel()
		return
	if _focus is BuildSite:
		_open_build_panel(_focus as BuildSite)
		return
	if _focus is ResourceNode:
		_hit_resource(_focus as ResourceNode)
		return
	if _focus is RestSpot and clock.minutes < clock.rules.sleep_confirm_before_hour * 60:
		_open_sleep_panel()
		return
	if _focus is FlowerPlot and state.selected_item() != "" and (_focus as FlowerPlot).can_use_item(state.selected_item()):
		var iid := state.selected_item()
		var um := (_focus as FlowerPlot).use_item(iid)
		if um != "":
			state.take_item(iid)
			hud.toast(um)
			player.play_action("water", _focus.global_position)
			clock.advance_minutes(5)
			quests.report("used_item", {"item": iid})
		return
	if not _focus.call("can_interact", state):
		return
	# 행동에 드는 시간 (플로레처럼 무엇을 하든 시간이 흘러요)
	var mins := 0
	if _focus.has_method("action_minutes"):
		mins = _focus.call("action_minutes", state, clock.rules)
	# 퀘스트에 알릴 일 (행동하기 전에 무엇을 하는지 알아둬요)
	var event := ""
	var data := {}
	var target := _focus
	var plot_act := ""
	var held := state.selected   # 마지막 종자를 심으면 손에 든 것이 바뀌어요 → 다른 종자로 이어 심지 않게 하기 전 것을 기억
	if target is FlowerPlot:
		var act: String = target.call("_action", state)
		plot_act = act
		event = PLOT_EVENTS.get(act, "")
		if act == "plant":
			data["seed"] = String(state.selected_seed_id())
		elif act == "harvest":
			var pd: SeedData = target.get("planted")
			data["seed"] = String(pd.id) if pd else ""
			data["grade"] = int(target.get("bloom_grade"))
	elif target is SeedSpot:
		event = "seed_picked"
		data["seed"] = String(target.get("seed_id"))
		_taken_seeds.append(String(target.name))
	elif target is WildCritter:
		event = "critter_hit"
		if int(target.get("hits_left")) <= 1:
			event = "critter_scattered"
	elif target is CreatureCrossing:
		event = "crossing_opened"
	elif target is WaterSource:
		event = "water_refilled"
	var act_kind := _anim_kind(event)
	var tpos: Vector3 = target.global_position
	var seeds_before := _count_all(state.seeds)
	var flowers_before := _count_all(state.flowers)
	var prime_before := state.item_count(FlowerPlot.PRIME_ITEM)
	var msg: String = target.call("interact", state)
	if msg == "" and not _sleeping:   # 잠자리는 글 없이 바로 잠들어요 — 예전엔 잠드는 소리에 '안 돼요' 소리가 겹쳤어요 (2026-12-16)
		Sfx.play("deny")
	if msg != "":
		hud.toast(msg)
		clock.advance_minutes(mins)
		player.play_action(act_kind, tpos)
		_action_fx(event, tpos, _count_all(state.seeds) - seeds_before, _count_all(state.flowers) - flowers_before,
			state.item_count(FlowerPlot.PRIME_ITEM) - prime_before, msg)
		if event == "soil_changed":   # 빈 밭에 흙을 바꿔 깐 것도 '흙 깔기' 로 쳐요 (퀘스트 '초록 흙 옮기기')
			var ns: SoilData = target.get("soil")
			quests.report("placed", {"soil": String(ns.id), "green": ns.plantable})
		if event == "planted":
			data["soil_match"] = bool(target.call("soil_matches"))
		if event in ["planted", "harvested"]:
			state.log_year(event)   # 연말 결산용
		if event == "harvested" and pollution:
			pollution.add_green_points(true, int(data.get("grade", 1)))
		_start_hold(plot_act, held)
		if event != "":
			quests.report(event, data)


# ---------------- 채집 · 개간 · 광석 ----------------

func _hit_resource(node: ResourceNode) -> void:
	if not node.can_interact(state):
		hud.toast(node.interact_label(state))
		Sfx.play("deny")
		return
	var kind := node.kind
	var tpos := node.global_position
	var mins := node.action_minutes(state)
	var res := node.hit(state)
	player.play_action("harvest" if kind == "forage" else "reach", tpos)
	clock.advance_minutes(mins)
	if not bool(res.get("done", false)):
		return
	hud.toast(String(res.get("msg", "")))
	activities.on_node_done(node)
	var drops: Dictionary = res.get("drops", {})
	var ev: String = {"forage": "foraged", "debris": "cleared", "ore": "mined"}[kind]
	quests.report(ev, {"item": String(drops.keys()[0]) if not drops.is_empty() else ""})
	var pod := open_seedpod() if drops.has("seedpod") else ""
	if pod != "":
		# 얻은 것 글 아래에 이어서 — 예전엔 덮어서, 잔해에서 같이 나온 조약돌·섬유·옛 조각이 안 보였어요 (2026-12-19)
		hud.toast("%s\n%s" % [String(res.get("msg", "")), pod], 4.5)


## 막 얻은 마른 꼬투리 하나를 열어 봐요 — 가끔 종자가 들어 있어요(꼬투리 대신 종자). 없으면 ""
## 낚시로 건진 꼬투리도 같이 (예전엔 줍거나 잔해에서 나온 것만 열어 봐서, 낚은 꼬투리엔 종자가 들어 있는 일이 없었어요 2026-12-19)
func open_seedpod() -> String:
	if randf() >= 0.4 or not state.take_item("seedpod"):
		return ""
	var pool := [&"basic_a", &"basic_b", &"basic_c"]
	var sid: StringName = pool[randi() % pool.size()]
	state.add_seeds(sid, 1)
	quests.report("seed_got", {"seed": String(sid)})
	var sd := state.get_def(sid)
	return "꼬투리 안에 종자가 있었어요 — %s" % (sd.display_name.split(" (")[0] if sd else String(sid))


# ---------------- 맑게 하기 (주민 모두의 능력 — 2026-12-09 사용자 요청) ----------------

func _purify() -> void:
	if bool(_purify_pv.get("deep", false)):
		hud.toast("짙은 탁기는 혼자서 맑힐 수 없어요 — 둘레에 꽃을 피우거나, 푸른 땅을 넓히거나, 맑음의 향을 피워요", 4.5)
		Sfx.play("deny")
		return
	var incense := bool(_purify_pv.get("incense", false))
	if incense and not state.take_item(pollution.rules.incense_item):
		return
	var msg := pollution.purify_player(player.global_position, incense)
	var f := player.facing()
	player.play_action("water", player.global_position + Vector3(f.x, 0, f.y))
	Fx.burst(self, player.global_position + Vector3(0, 0.8, 0), "sparkle", 2.4 if incense else 1.3)
	Sfx.play("bloom", 1.1)
	hud.toast(msg)
	clock.advance_minutes(pollution.rules.player_purify_minutes)
	quests.report("purified", {})
	_purify_pv = {}


# ---------------- 도구로 땅 · 마을 사람 · 문 · 집 안 ----------------

func _ground_action() -> void:
	var pv := _ground_pv
	var res := ground_tools.act(pv)
	var msg := String(res.get("msg", ""))
	if not res.has("event"):
		if msg != "":
			hud.toast(msg)
		Sfx.play("deny")
		return
	hud.toast(msg)
	var k: Vector2i = pv["cell"]
	var tpos := Vector3(k.x + 0.5, player.global_position.y, k.y + 0.5)
	player.play_action("reach", tpos)
	clock.advance_minutes(10)
	if res["event"] == "dug":
		Sfx.play("gather")
	if res["event"] == "tilled":
		_start_hold("till", state.selected)
	quests.report(String(res["event"]), res.get("data", {}))


func _npc_text(id: String, key: String) -> Array:
	var d: Dictionary = npc_lines.get(id, {})
	return d.get(key, [])


func _talk(npc: Npc) -> void:
	player.play_action("reach", npc.global_position)
	quests.report("talked", {"npc": npc.npc_id})
	if _play_npc_event(npc):
		return
	match npc.npc_id:
		"elder":
			if not state.tools.has("shovel"):
				dialogue.show_lines(_npc_text("elder", "first"), npc.display_name, func():
					state.give_tool("shovel")
					state.give_tool("hoe")
					state.selected = &"tool:hoe"
					state.changed.emit()
					Sfx.play("quest")
					hud.toast("삽과 괭이를 받았어요 — 핫바 1·2 번", 4.0)
					quests.report("got_tool", {"tool": "shovel"})
					quests.report("got_tool", {"tool": "hoe"}))
			elif not state.tools.has("pickaxe") and quests.completed.has("q_farm"):
				# 첫 밭을 일구면 곡괭이 (돌 언덕의 광석 캐기)
				_give_tool_talk(npc, "pickaxe", _npc_text("elder", "pickaxe"), "곡괭이를 받았어요 — 회색 돌 언덕의 광석을 캐요")
			else:
				_open_talk_menu(npc)
		"neighbor":
			if not state.tools.has("rod") and state.tools.has("shovel"):
				_give_tool_talk(npc, "rod", _npc_text("neighbor", "rod"), "낚싯대를 받았어요 — 물가에서 들고 %s" % InputHints.key("interact"))
			else:
				_open_talk_menu(npc)
		_:
			_open_talk_menu(npc)


# ---------------- 기운 · 쓰러짐 (부드러운 전투 [제안 2026-12-08]) ----------------

func _max_hp() -> int:
	return activities.combat.player_max_hp if activities and activities.combat else 5


## 생물 장애물에 부딪혔어요 (WildCritter 가 불러요)
func hurt_player(dmg: int, from: Vector3) -> void:
	if dmg <= 0 or _invuln > 0.0 or _sleeping or _fainting or indoors or mode != "play":
		return
	var rules := activities.combat
	_invuln = rules.invulnerable_seconds if rules else 1.2
	hp = maxi(0, hp - dmg)
	hud.set_hp(hp, _max_hp())
	hud.hurt_flash()
	Sfx.play("deny")
	var away := player.global_position - from
	away.y = 0
	if away.length() > 0.01:
		var kb := away.normalized() * (rules.knockback_speed if rules else 6.0)
		player.velocity.x = kb.x
		player.velocity.z = kb.z
	quests.report("hurt", {})
	if hp <= 0:
		_faint()
	elif hp == 1:
		hud.toast("기운이 거의 없어요 — 마을로 돌아가 쉬어요", 3.0)


func _faint() -> void:
	_fainting = true
	# 쓰러지면 낚싯줄을 그냥 거둬요 (예전엔 릴을 감아서 「!」 때면 쓰러지면서 물고기를 얻음)
	if activities:
		activities.cancel_fishing()
	var rules := activities.combat
	var lost := int(state.coins * (rules.faint_coin_loss if rules else 0.0))
	var faint_min := rules.faint_minutes if rules else 180
	# 쓰러져 있는 동안 새벽 2시가 지나면: 집 앞에서 깬 화면이 다 밝아진 뒤에 '그 자리에서 잠들기' 로
	# (예전엔 화면 전환 두 개가 겹쳐 깜빡이고 '쓰러졌어요' 알림이 바로 덮였음)
	var late := faint_min >= clock.minutes_left()
	var tw := hud.sleep_transition(func():
		var bed := get_tree().get_first_node_in_group("rest_spot") as Node3D
		var door := level.get_node_or_null("Doors/Door_home") as Node3D
		var at := door.global_position + door.global_transform.basis.z * 0.9 if door else (bed.global_position if bed else level.get_spawn())
		player.global_position = at + Vector3(0, 0.2, 0)
		player.velocity = Vector3.ZERO
		camera_rig.global_position = player.global_position
		hp = _max_hp()
		hud.set_hp(hp, _max_hp())
		state.coins -= lost
		state.changed.emit()
		_fainting = false
		hud.toast("기운이 다해 쓰러졌어요… 집 앞에서 눈을 떴어요" + (" (%d 코인을 잃었어요)" % lost if lost > 0 else ""), 4.5)
		quests.report("fainted", {})
		if not late:
			clock.advance_minutes(faint_min))
	if late:
		tw.finished.connect(func(): clock.advance_minutes(faint_min), CONNECT_ONE_SHOT)


# ---------------- 호감도 · 이야기 대화 [제안 2026-12-08] ----------------

const TASTE_TEXT := {"love": "아주 좋아해요!", "like": "좋아해요", "neutral": "그럭저럭", "dislike": "별로래요"}


## 마을 사람에게 말 걸면: 이야기하기 · (상점) 가게 보기 · 선물하기 를 고르는 창
func _open_talk_menu(npc: Npc) -> void:
	var id := npc.npc_id
	_open_panel(func():
		var day := StoryEvents.abs_day(clock)
		var rows := []
		var story := friendship.next_story(id, quests)
		var sub := ""
		if not story.is_empty():
			sub = "♥ 들려줄 이야기가 있대요"
		elif friendship.talked_today(id, day):
			sub = "오늘은 이미 이야기했어요"
		elif friendship.is_full(id):
			sub = "더없이 친한 사이예요"   # 예전엔 ♥ 이 꽉 찬 뒤에도 '조금씩 친해져요' 라고 했어요 (2026-12-20) [제안 임시 글]
		else:
			sub = "하루 한 번 이야기하면 조금씩 친해져요"
		rows.append({"text": "이야기하기", "sub": sub, "button": "이야기", "enabled": true,
			"do": func():
				panel.close()
				_npc_chat.call_deferred(npc)})
		_order_rows(npc, rows, day)
		if id == "shop":
			rows.append({"text": "가게 보기", "sub": "종자 사기 · 주운 것 팔기", "button": "가게", "enabled": true,
				"do": func():
					panel.close()
					_open_store.call_deferred()})
		if friendship.gifted_today(id, day):
			rows.append({"text": "선물하기", "sub": "오늘은 이미 선물했어요 — 내일 또 줄 수 있어요"})
		else:
			var known := friendship.known_tastes(id)
			var gs := friendship.giftables()
			if gs.is_empty():
				rows.append({"text": "선물하기", "sub": "줄 만한 것이 없어요 — 꽃·재료·만든 것을 줄 수 있어요"})
			for g: Dictionary in gs:
				var key := String(g["key"])
				var t := String(known.get(key, ""))
				rows.append({"text": "선물하기: %s ×%d" % [g["name"], int(g["count"])],
					"sub": (("전에 줬을 때: %s" % TASTE_TEXT.get(t, t)) if t != "" else "하루에 하나") + orders.use_note({key: 1}),
					"button": "주기", "enabled": true,
					"do": func():
						panel.close()
						_give_gift.call_deferred(npc, key)})
		var pts := friendship.points(id)
		var h := friendship.hearts(id)
		var next_txt := "" if h >= friendship.max_hearts() else " · 다음 ♥까지 %d" % ((h + 1) * friendship.per_heart() - pts)
		return {"title": "%s  %s" % [npc.display_name, friendship.hearts_text(id)], "sub": "호감 %d%s" % [pts, next_txt], "rows": rows})


# ---------------- 주민 주문 배달 [제안 2026-12-10] ----------------

## 말 걸기 창에 주문 줄: 새 주문이 있으면 '주문 듣기', 받아 둔 주문은 '주문 건네기'
func _order_rows(npc: Npc, rows: Array, day: int) -> void:
	if orders == null:
		return
	for o: DeliveryOrderData in orders.open_for(npc.npc_id):
		var have := orders.have(o)
		var left := orders.days_left(o, day)
		var when := "오늘까지" if left <= 0 else "%d일 남음" % (left + 1)
		var ok := have >= o.count
		var oc := o
		rows.append({"text": "주문 건네기: %s" % o.title,
			"sub": "%s (가진 것 %d) · %s → %s%s" % [orders.want_text(o), have, when, orders.reward_text(o), activities.prime_note(o.want, o.count)],
			"button": "건네기" if ok else "모자라요", "enabled": ok,
			"do": func():
				panel.close()
				_deliver_order.call_deferred(npc, oc)})
	var offer := orders.offer_for(npc.npc_id, day, _quests_done())
	if offer:
		var of := offer
		rows.append({"text": "주문 듣기: %s" % offer.title,
			"sub": "부탁이 있대요 — %s, %d일 안에" % [orders.want_text(offer), offer.days],
			"button": "듣기", "enabled": true,
			"do": func():
				panel.close()
				_hear_order.call_deferred(npc, of)})


func _hear_order(npc: Npc, o: DeliveryOrderData) -> void:
	var lines: Array = []
	for l in o.request_lines:
		lines.append(InputHints.fill(String(l)))
	if lines.is_empty():
		lines = ["%s %d개 부탁해도 될까?" % [Josa.eul(orders.want_name(o)), o.count]]
	dialogue.show_lines(lines, "%s · 주문" % npc.display_name, func():
		orders.accept(o, StoryEvents.abs_day(clock))
		Sfx.play("quest")
		hud.toast("주문을 받았어요 — %s, %d일 안에 %s에게 · 수첩 '할 일'" % [orders.want_text(o), o.days, npc.display_name], 4.5)
		quests.report("order_accepted", {"npc": npc.npc_id, "order": String(o.id)})
		_refresh_event_marks())


func _deliver_order(npc: Npc, o: DeliveryOrderData) -> void:
	var up := orders.deliver(o, StoryEvents.abs_day(clock))
	if up < 0:
		return
	player.play_action("reach", npc.global_position)
	Sfx.play("quest")
	Fx.burst(self, npc.global_position + Vector3(0, 1.2, 0), "sparkle", 1.0)
	var lines: Array = []
	for l in o.thanks_lines:
		lines.append(InputHints.fill(String(l)))
	if lines.is_empty():
		lines = ["고마워!"]
	quests.report("order_delivered", {"npc": npc.npc_id, "order": String(o.id)})
	dialogue.show_lines(lines, npc.display_name, func():
		var rt := orders.reward_text(o)
		_hearts_toast(npc, up, "주문을 건넸어요" + ((" · 답례: " + rt) if rt != "" else ""))
		_refresh_event_marks())


func _npc_chat(npc: Npc) -> void:
	var id := npc.npc_id
	var up := friendship.mark_talk(id, StoryEvents.abs_day(clock))
	var story := friendship.next_story(id, quests)
	if not story.is_empty():
		var lines: Array = []
		for l in story.get("lines", []):
			lines.append(InputHints.fill(String(l)))
		dialogue.show_lines(lines, "%s · %s" % [npc.display_name, story.get("title", "")], func():
			friendship.mark_heard(id, story)
			var rt := friendship.reward_text(story)
			Sfx.play("quest")
			quests.report("story_heard", {"npc": id, "story": String(story.get("id", ""))})
			_hearts_toast(npc, up, "이야기를 들었어요 — 수첩 '사람' 탭에서 다시 볼 수 있어요" + ((" · 받은 것: " + rt) if rt != "" else ""))
			_refresh_event_marks())
		return
	dialogue.show_lines([_chat_line(id)], npc.display_name, func(): _hearts_toast(npc, up))


## 평소 대사 하나. 줄이 {"text", "until_tool"} 이면 그 도구를 받은 뒤엔 안 해요 —
## 예전엔 어르신이 곡괭이를 준 뒤에도 '곡괭이? 그건 아직 이르다' 라고 했어요 (2026-12-18)
func _chat_line(id: String) -> String:
	var pool: Array = []
	for l in _npc_text(id, "chat"):
		if typeof(l) != TYPE_DICTIONARY:
			pool.append(String(l))
		elif not state.tools.has(String(l.get("until_tool", ""))):
			pool.append(String(l.get("text", "")))
	return pool[randi() % pool.size()] if not pool.is_empty() else "…"


func _give_gift(npc: Npc, key: String) -> void:
	var res := friendship.give(npc.npc_id, key, StoryEvents.abs_day(clock))
	if not bool(res.get("ok", false)):
		return
	player.play_action("reach", npc.global_position)
	var tier := String(res["tier"])
	Sfx.play("quest" if tier in ["love", "like"] else "click")
	if tier == "love":
		Fx.burst(self, npc.global_position + Vector3(0, 1.2, 0), "sparkle", 1.2)
	quests.report("gifted", {"npc": npc.npc_id, "tier": tier})
	dialogue.show_lines([String(res["line"])], npc.display_name, func():
		_hearts_toast(npc, int(res["hearts_up"]))
		_refresh_event_marks())


## ♥ 이 바뀐 알림. before = 같은 때 알릴 글(주문 답례·이야기에서 받은 것) — 윗줄에 같이 보여 줘요.
## 예전엔 ♥ 이 오르면 그 알림이 바로 덮어서 무엇을 받았는지 안 보였어요 (2026-12-18)
func _hearts_toast(npc: Npc, up: int, before := "") -> void:
	var parts := PackedStringArray()
	if before != "":
		parts.append(before)
	if up > 0:
		Sfx.play("bloom", 0.9)
		parts.append("%s 더 친해졌어요 %s" % [Josa.wa(npc.display_name), friendship.hearts_text(npc.npc_id)])
	elif up < 0:
		parts.append("%s의 호감이 조금 내려갔어요" % npc.display_name)
	if not parts.is_empty():
		hud.toast("\n".join(parts), 3.5 if before == "" else 4.5 + 1.5 * (parts.size() - 1))


func _give_tool_talk(npc: Npc, tool: String, lines: Array, toast: String) -> void:
	dialogue.show_lines(lines, npc.display_name, func():
		state.give_tool(tool)
		state.selected = StringName(GameState.TOOL_PREFIX + tool)
		state.changed.emit()
		Sfx.play("quest")
		hud.toast(toast, 4.0)
		quests.report("got_tool", {"tool": tool}))


## 지금 이 사람에게 날짜 이야기 이벤트가 있으면 평소 대사 대신 보여 줘요.
## 단 어르신이 아직 삽·괭이를 주지 않았으면 그게 먼저예요
func _play_npc_event(npc: Npc) -> bool:
	if npc.npc_id == "elder" and not state.tools.has("shovel"):
		return false
	var ev := events.pick_npc(StringName(npc.npc_id), clock, quests)
	if ev == null:
		return false
	_play_event(ev, npc.display_name)
	return true


func _play_event(ev: StoryEventData, default_title := "", on_done := Callable()) -> void:
	events.mark_seen(ev, clock)
	quests.report("story_event", {"event": String(ev.id)})
	var title := ev.speaker if ev.speaker != "" else default_title
	if ev.title != "" and ev.speaker == "":
		title = ev.title
	dialogue.show_lines(StoryEvents.lines_of(ev), title, on_done)


## 그 시각에 이야기 장소(레벨 EventPlaces)에 들어가면 저절로 이야기가 일어나요 (꽃밭의 플로레처럼).
## 글상자·수첩·메뉴가 열려 있거나, 행동(심기·물 주기…) 중이거나, 잠드는 중·집 안이면 기다렸다가 나중에.
func _check_place_events() -> void:
	if events == null or _input_locked() or indoors or get_tree().paused or dialogue.is_open():
		return
	if player == null or player.is_acting():
		return
	var pos := player.global_position
	for place: EventPlace in get_tree().get_nodes_in_group("event_place"):
		if place.place_id == &"" or not place.contains(pos):
			continue
		var ev := events.pick_place(place.place_id, clock, quests)
		if ev:
			_play_event(ev, place.display_name)
			return


## 이야기가 기다리는 마을 사람 머리 위에 '!' 표시
func _refresh_event_marks() -> void:
	if events == null or quests == null:
		return
	var waiting := events.waiting_npcs(clock, quests)
	for n in get_tree().get_nodes_in_group("npc"):
		var on: bool = waiting.has(StringName(n.npc_id))
		# 호감이 올라 들려줄 이야기가 생긴 사람도 '!' (2026-12-08)
		if friendship and not friendship.next_story(n.npc_id, quests).is_empty():
			on = true
		# 새 주문을 부탁하려는 사람도 '!' [제안 2026-12-10]
		if orders and orders.offer_for(n.npc_id, StoryEvents.abs_day(clock), _quests_done()) != null:
			on = true
		if n.npc_id == "elder" and not state.tools.has("shovel"):
			on = false
		n.call("set_event_mark", on)


## 마을 사람을 지금 시각의 일과 자리로 (snap = 걸어가지 않고 바로 — 잠에서 깸·불러오기·새로 하기)
func _update_npc_schedules(snap := false) -> void:
	if quests == null:
		return
	get_tree().call_group("npc", "update_schedule", clock.minutes, quests.completed, snap)


func _open_panel(builder: Callable) -> void:
	set_pause("panel", true)
	panel.open(builder)


func _open_store() -> void:
	_open_panel(func():
		var rows := []
		var season := clock.season()
		for item in shop_stock.seed_stock(state, npc_lines.get("shop", {}).get("sells", [])):
			var id := String(item["seed"])
			var price := int(item["price"])
			var d := state.get_def(StringName(id))
			# 계절 한정 꽃: 지금 못 심는 종자는 언제 심는지 알려 줘요 (사는 건 언제든)
			var when := ""
			if d and not d.can_plant_in(season):
				when = " · %s에 심어요" % FlowerPlot.season_names_text(d.plant_seasons)
			rows.append({"text": "%s 종자" % (d.display_name.split(" (")[0] if d else id),
				"sub": "%d 코인 · 가진 것 %d%s" % [price, int(state.seeds.get(StringName(id), 0)), when],
				"button": "사기", "enabled": state.coins >= price,
				"do": func():
					if state.spend(price):
						state.add_seeds(StringName(id), 1)
						Sfx.play("pickup")
						quests.report("bought", {"seed": id})})
		# 희귀 종자 소진 시 재도전 가능. 새로운 종자는 첫 탐험에서만 발견한다.
		if state.discovered.has(&"special_a"):
			var can_swap := int(state.flowers.get(&"basic_a", 0)) >= 1 and int(state.flowers.get(&"basic_b", 0)) >= 1
			rows.append({"text": "낯선 청록 종자 교환",
				"sub": "기본 꽃 A 1송이 + 기본 꽃 B 1송이" + (orders.use_note({"f:basic_a": 1, "f:basic_b": 1}) if can_swap else ""),
				"button": "교환", "enabled": can_swap,
				"do": func():
					if int(state.flowers.get(&"basic_a", 0)) >= 1 and int(state.flowers.get(&"basic_b", 0)) >= 1:
						state._take_flowers(&"basic_a", 1)
						state._take_flowers(&"basic_b", 1)
						state.add_seeds(&"special_a", 1)
						Sfx.play("pickup")})
		# 가게를 늘려 새로 파는 아이템 [제안 2026-12-10]
		for it in shop_stock.item_stock(state):
			var iid := String(it["item"])
			var iprice := int(it["price"])
			rows.append({"text": "%s 사기" % state.item_name(iid),
				"sub": "%d 코인 · 가진 것 %d" % [iprice, state.item_count(iid)],
				"button": "사기", "enabled": state.coins >= iprice,
				"do": func():
					if state.spend(iprice):
						state.add_item(iid, 1)
						Sfx.play("pickup")
						quests.report("bought_item", {"item": iid})})
		# 주운 것·낚은 것·캔 것 팔기
		var ids := state.sorted_item_ids(state.items.keys())
		for iid in ids:
			var def := state.item_def(String(iid))
			var price := int(def.get("price", 0))
			if price <= 0:
				continue
			var cnt := state.item_count(String(iid))
			var sid := String(iid)
			rows.append({"text": "팔기: %s ×%d" % [state.item_name(sid), cnt], "sub": "개당 %d 코인 · 모두 %d 코인%s" % [price, price * cnt, orders.sell_note(["m:" + sid])],
				"button": "모두 팔기", "enabled": cnt > 0,
				"do": func():
					var c := state.item_count(sid)
					if state.take_item(sid, c):
						state.coins += price * c
						state.changed.emit()
						Sfx.play("harvest")
						quests.report("sold_item", {"item": sid})})
		_shop_upgrade_rows(rows)
		return {"title": "상점", "sub": "가진 돈 %d 코인 · 종자 사기 / 주운 것 팔기 / 가게 늘리기" % state.coins, "rows": rows})


## 가게 목록 맨 아래: '가게 늘리기' 줄 (코인·재료를 내고 부탁 → 며칠 뒤 아침부터 새 물건) [제안 2026-12-10]
func _shop_upgrade_rows(rows: Array) -> void:
	var done := _quests_done()
	var today := StoryEvents.abs_day(clock)
	for up: ShopUpgradeData in shop_stock.defs:
		if shop_stock.is_done(state, up.id):
			continue
		if up.hidden_until_unlocked and not shop_stock.unlocked(state, up, done):
			continue
		if shop_stock.is_ordered(state, up.id):
			var left := shop_stock.days_left(state, up, today)
			rows.append({"text": "가게 늘리기: %s" % up.display_name,
				"sub": "들여오는 중 — %s" % ("내일 아침부터 팔아요" if left <= 1 else "%d일 뒤 아침부터 팔아요" % left)})
			continue
		var cost := "%d 코인" % up.coins
		var mids := up.materials.keys()
		mids.sort()
		for iid in mids:
			cost += " + %s %d" % [state.item_name(String(iid)), int(up.materials[iid])]
		var why := shop_stock.block_reason(state, up, done)
		rows.append({"text": "가게 늘리기: %s" % up.display_name,
			"sub": "%s · %s%s" % [up.description, cost, (" — " + why) if why != "" else orders.use_note(_material_uses(up.materials))],
			"button": "부탁", "enabled": why == "",
			"do": func():
				if shop_stock.place_order(state, up, StoryEvents.abs_day(clock), _quests_done()):
					Sfx.play("quest")
					hud.toast("%s — %s" % [up.ordered_text, "내일 아침부터 팔아요" if up.days <= 1 else "%d일 뒤 아침부터 팔아요" % up.days], 4.0)
					quests.report("shop_upgraded", {"upgrade": String(up.id)})})


# ---------------- 내 밭 넓히기 (2026-12-16 사용자 결정, 값은 [제안]) ----------------

func _open_farm_panel() -> void:
	_open_panel(func():
		var rows := []
		rows.append({"text": "지금 내 밭 %d칸" % farm.open_count(),
			"sub": "올해 꽃 피운 칸 %d%% (목표 %d%%)" % [state.year_bloom_percent(farm.open_count()), clock.rules.year_goal_bloom_percent]})
		var st := farm.next_stage()
		if st:
			var cost := PackedStringArray(["코인 %d/%d" % [state.coins, st.coins]])
			var ids := st.materials.keys()
			ids.sort()
			for id in ids:
				cost.append("%s %d/%d" % [state.item_name(String(id)), state.item_count(String(id)), int(st.materials[id])])
			var why := farm.block_reason()
			rows.append({"text": "%d칸으로 넓히기" % st.cell_count(),
				"sub": "%s — %s" % [", ".join(cost), why if why != "" else "바로 넓어져요. 올해 목표 칸도 같이 늘어요" + orders.use_note(_material_uses(st.materials))],
				"button": "넓히기", "enabled": why == "",
				"do": func():
					if farm.expand():
						panel.close()
						Sfx.play("quest")
						hud.toast("밭이 %d칸으로 넓어졌어요 — 괭이로 갈아요%s" % [farm.open_count(),
							"" if hud.is_touch() else " · %s 누른 채 걸으면 이어서 해요" % Josa.eul(InputHints.key("interact"))], 5.0)
						quests.report("farm_expanded", {})})
			# 모자란 재료는 어디서 얻는지 — 섬유·석탄은 아무 데서나 안 나와서 무엇을 해야 할지 몰랐어요 [제안 2026-12-17]
			for id in ids:
				var from := String(state.item_def(String(id)).get("from", ""))
				if from != "" and state.item_count(String(id)) < int(st.materials[id]):
					rows.append({"text": "%s 얻는 곳" % state.item_name(String(id)), "sub": from})
		else:
			rows.append({"text": "밭을 끝까지 넓혔어요", "sub": "이제 어떤 흙을 깔지 골라 봐요"})
		return {"title": "내 밭", "sub": "꽃은 울타리 안에서만 심을 수 있어요", "rows": rows})


# ---------------- 마을 짓기 의뢰 (코인 쓰임 첫 조각) [제안 2026-12-10] ----------------

## 짓기 터에서: 무엇을 짓는지 · 드는 코인·재료 · 의뢰하기
func _open_build_panel(site: BuildSite) -> void:
	_open_panel(func():
		var pj := site.project
		var rows := []
		if pj == null:
			return {"title": "짓기 터", "sub": "", "rows": rows, "empty": "무엇을 지을지 정해지지 않았어요"}
		var today := StoryEvents.abs_day(clock)
		if site.ordered:
			var left := site.days_left(today)
			rows.append({"text": "짓는 중", "sub": ("내일 아침이면 완성돼요" if left <= 1 else "%d일 뒤 아침에 완성돼요" % left)})
			return {"title": "마을 짓기 · %s" % pj.display_name, "sub": pj.description, "rows": rows}
		rows.append({"text": "코인 %d" % pj.coins, "sub": "가진 돈 %d 코인" % state.coins})
		var mids := pj.materials.keys()
		mids.sort()
		for iid in mids:
			var need := int(pj.materials[iid])
			var have := state.item_count(String(iid))
			rows.append({"text": "%s %d" % [state.item_name(String(iid)), need], "sub": "가진 것 %d%s" % [have, "" if have >= need else " — 모자라요"]})
		rows.append({"text": "걸리는 날", "sub": "의뢰하고 %d일 뒤 아침에 완성" % pj.days})
		var why := site.order_block_reason(state, _quests_done())
		rows.append({"text": "의뢰하기", "sub": why if why != "" else "코인과 재료를 내고 마을 사람들에게 부탁해요" + orders.use_note(_material_uses(pj.materials)),
			"button": "의뢰", "enabled": why == "",
			"do": func():
				if site.place_order(state, StoryEvents.abs_day(clock)):
					panel.close()
					Sfx.play("quest")
					player.play_action("reach", site.global_position)
					hud.toast("%s — %d일 뒤 아침에 완성돼요" % [pj.ordered_text, pj.days], 4.0)
					quests.report("build_ordered", {"site": String(site.site_id)})})
		return {"title": "마을 짓기 의뢰 · %s" % pj.display_name, "sub": pj.description, "rows": rows})


## 재료 {아이템 id: 개수} → 주문 안내(DeliveryOrders.use_note)가 쓰는 적는 법 {"m:id": 개수}
func _material_uses(mats: Dictionary) -> Dictionary:
	var out := {}
	for k in mats:
		out["m:" + String(k)] = int(mats[k])
	return out


func _quests_done() -> Dictionary:
	var d := {}
	for q in quests.completed:
		d[String(q)] = true
	return d


## 아침마다: 날이 다 찬 의뢰를 완성하고 알림 글을 돌려줘요
func _finish_builds() -> Array:
	var msgs := []
	var today := StoryEvents.abs_day(clock)
	for site in get_tree().get_nodes_in_group("build_site"):
		var bs := site as BuildSite
		if bs.on_new_day(state, today):
			_setup_built_plots(bs)
			msgs.append(bs.project.done_text if bs.project else "%s 완성" % bs.display_name())
			quests.report("build_done", {"site": String(bs.site_id)})
	return msgs


## 완성으로 나타난 화단을 다른 화단처럼 이어 줘요 (규칙·흙·성장 신호·삽/괭이 점유 칸·푸른 땅 막는 칸)
func _setup_built_plots(site: BuildSite) -> void:
	for p in site.built_plots():
		var plot := p as FlowerPlot
		if plot.get_meta("build_ready", false):
			continue
		plot.set_meta("build_ready", true)
		plot.setup(state)
		if not plot.stage_changed.is_connected(_on_plot_stage):
			plot.stage_changed.connect(_on_plot_stage)
		var pos := plot.global_position
		if ground_tools:
			ground_tools.tilled[Vector2i(floori(pos.x), floori(pos.z))] = plot
		if verdance:
			verdance.block_cell(pos)


func _use_station(st: Station) -> void:
	if st.kind == "craft":
		_open_panel(func():
			var rows := []
			for r in state.recipes:
				var needs: Dictionary = r.get("needs", {})
				var parts := PackedStringArray()
				var uses := {}    # 받아 둔 주문에 쓸 것이 들어가면 미리 알려요 (2026-12-19)
				var prime := ""   # 보통 꽃이 모자라 최고 등급 꽃이 쓰이면 미리 알려요
				for k in needs:
					uses["f:any" if k == "any" else (String(k) if String(k).begins_with("m:") else "f:" + String(k))] = int(needs[k])
					# 꽃도 재료처럼 '가진 것/드는 것' 으로 (2026-12-11 — 예전엔 꽃만 드는 수뿐이라 몇 송이 있는지 몰랐어요)
					if k == "any":
						parts.append("아무 꽃 %d/%d" % [state.any_flowers(), int(needs[k])])
						prime = activities.prime_note("f:any", int(needs[k]))
					elif String(k).begins_with("m:"):
						var mid := String(k).substr(2)
						parts.append("%s %d/%d" % [state.item_name(mid), state.item_count(mid), int(needs[k])])
					else:
						var d := state.get_def(StringName(k))
						parts.append("%s %d/%d" % [d.display_name.split(" (")[0] if d else k, int(state.flowers.get(StringName(k), 0)), int(needs[k])])
				var rr: Dictionary = r
				var price_txt := ("가방에 %d개" % int(r.get("makes", 1))) if r.has("item") or r.has("soil") else ("%d 코인" % int(r.get("price", 0)))
				rows.append({"text": "%s  (%s)" % [r.get("name", ""), price_txt],
					"sub": "%s — %s%s" % [", ".join(parts), r.get("desc", ""), prime + (orders.use_note(uses) if state.can_craft(r) else "")],
					"button": "만들기", "enabled": state.can_craft(r),
					"do": func():
						if state.craft(rr):
							Sfx.play("bloom")
							hud.toast("%s 만들었어요" % Josa.eul(String(rr.get("name", ""))))
							clock.advance_minutes(20)
							quests.report("crafted", {"item": String(rr.get("id", ""))})})
			return {"title": "조리대", "sub": "가진 꽃 %d송이" % state.any_flowers(), "rows": rows})
	else:
		_open_panel(func():
			var rows := []
			var total := 0
			for pid in state.products:
				var r := state.recipe(pid)
				var n := int(state.products[pid])
				total += n * int(r.get("price", 10))
				rows.append({"text": "%s ×%d" % [r.get("name", pid), n], "sub": "개당 %d 코인" % int(r.get("price", 10))})
			if total > 0:
				rows.append({"text": "모두 진열하기", "sub": "마을 사람들이 사 가요 — %d 코인%s" % [total, orders.sell_note(state.products.keys().map(func(p): return "p:" + String(p)))], "button": "팔기", "enabled": true,
					"do": func():
						var what := {}   # 무엇을 팔았는지 — 할 일 '꽃으로 만든 것' 은 꽃으로 만든 것을 팔아야 끝나요
						for pid in state.products:
							what[String(pid)] = true
						var earned := state.sell_all_products()
						Sfx.play("harvest")
						Fx.float_text(self, player.global_position + Vector3(0, 1.4, 0), "+%d 코인" % earned, Color(1, 0.9, 0.5))
						hud.toast("손님들이 사 갔어요 — +%d 코인" % earned)
						quests.report("sold", what)})
			return {"title": "판매대", "sub": "가진 돈 %d 코인" % state.coins, "rows": rows, "empty": "팔 물건이 없어요 — 조리대에서 만들어요"})


func _use_door(door: Door) -> void:
	match door.door_id:
		"home":
			Sfx.play("click")
			hud.sleep_transition(func():
				indoors = true
				weather.set_indoors(true)
				_apply_daylight()
				player.global_position = interior.spawn_point()
				player.velocity = Vector3.ZERO
				camera_rig.global_position = player.global_position
				quests.report("entered_home", {}))
		"home_exit":
			Sfx.play("click")
			var outside := level.get_node_or_null("Doors/Door_home") as Node3D
			hud.sleep_transition(func():
				indoors = false
				weather.set_indoors(false)
				_apply_daylight()
				if outside:
					var fwd := outside.global_transform.basis.z
					player.global_position = outside.global_position + fwd * 0.9 + Vector3(0, 0.1, 0)
				player.velocity = Vector3.ZERO
				camera_rig.global_position = player.global_position)
		_:
			hud.toast("문이 잠겨 있어요")


func _count_all(d: Dictionary) -> int:
	var n := 0
	for k in d:
		n += int(d[k])
	return n


func _anim_kind(event: String) -> String:
	match event:
		"watered", "water_refilled":
			return "water"
		"harvested":
			return "harvest"
	return "reach"


## 행동마다 파티클·소리·떠오르는 글자
func _action_fx(event: String, pos: Vector3, seeds_gain: int, flowers_gain: int, prime_gain := 0, msg := "") -> void:
	var top := pos + Vector3(0, 0.9, 0)
	match event:
		"seed_picked":
			Sfx.play("pickup")
		"planted":
			Fx.burst(self, pos + Vector3(0, 0.05, 0), "dirt", 0.7)
			Sfx.play("plant")
		"watered":
			Fx.burst(self, pos + Vector3(0, 0.6, 0), "water")
			Sfx.play("water")
		"weeded":
			Fx.burst(self, pos + Vector3(0, 0.15, 0), "leaf")
			Sfx.play("weed")
		"pest_removed":
			Fx.burst(self, pos + Vector3(0, 0.3, 0), "bugs")
			Sfx.play("pest")
		"harvested":
			Fx.burst(self, pos + Vector3(0, 0.5, 0), "sparkle", 1.4)
			Fx.burst(self, pos + Vector3(0, 0.05, 0), "pop")
			Sfx.play("harvest")
			# 최고 등급 꽃은 꽃 대신 따로 들어와요 — 예전엔 '+0 꽃' 으로 보였어요
			var got := "+%d 최고 등급 꽃" % prime_gain if prime_gain > 0 else "+%d 꽃" % flowers_gain
			Fx.float_text(self, top, "%s · +%d 종자" % [got, seeds_gain], Color(1.0, 0.86, 0.9))
			var ups := verdance.add_harvest(pos)
			if ups > 0:
				Sfx.play("bloom", 0.8)
				# 수확 알림(어떤 꽃·몇 등급) 뒤에 이어 붙여요 — 예전엔 이 알림이 수확 알림을 덮어 무엇을 거뒀는지 안 보였어요
				var green := "밭 둘레 땅이 조금 푸르러졌어요 — 푸른 땅에선 꽃이 더 잘 자라요"
				hud.toast("%s · 밭 둘레 땅이 조금 푸르러졌어요" % msg if msg != "" else green, 4.0)
				quests.report("greened", {"count": ups})
				_check_eco_stage()
		"soil_gathered":
			Fx.burst(self, pos + Vector3(0, 0.15, 0), "dirt")
			Sfx.play("gather")
			Fx.float_text(self, top, "+%d 흙" % state.rules.soil_per_gather, Color(0.95, 0.88, 0.75))
		"water_refilled":
			Fx.burst(self, pos + Vector3(0, 0.1, 0), "water", 1.3)
			Sfx.play("refill")
			Fx.float_text(self, top, "물 가득", Color(0.75, 0.9, 1.0))
		"soil_changed":
			pass  # 화단이 또잉 할 때 따로 연출
		_:
			Sfx.play("click")


# ---------------- 하루 · 잠 ----------------

## 아직 낮인데 잠자리를 누르면 한 번 물어봐요. 아침엔 잠자리 바로 옆에서 깨서, 예전엔 아침 글을 넘기던 버튼을
## 한 번 더 누르면 그대로 하루가 지나가고(저장까지) 되돌릴 수 없었어요 (2026-12-20). 첫 줄이 '안 자기' 라 연타해도 괜찮아요
func _open_sleep_panel() -> void:
	_open_panel(func():
		return {"title": "벌써 잘까요?", "sub": "지금 %s · 자면 내일 아침이 되고 저장돼요" % clock.time_text(), "rows": [
			{"text": "조금 더 깨어 있기", "button": "돌아가기", "enabled": true, "do": func(): panel.close()},
			{"text": "오늘은 이만 자기", "button": "잠자기", "enabled": true, "do": func():
				panel.close()
				clock.request_sleep.call_deferred()}]})


func _on_day_ended(forced: bool) -> void:
	if _sleeping:
		return
	_sleeping = true
	# 낚시 중에 잠들면(새벽 2시) 낚싯줄을 거둬요 — 예전엔 깬 뒤 '낚싯줄을 거뒀어요' 가 아침 알림을 덮음
	if activities:
		activities.cancel_fishing()
	# 조리대에서 만들다(20분) 새벽 2시가 되면 창을 닫고 잠들어요 — 예전엔 창이 어두워지는 화면 위에 남고,
	# 다음 날 아침 집 안에서 깨어도 어제 조리대 창이 열린 채 게임이 멈춰 있었음 (2026-12-12)
	if panel and panel.is_open():
		panel.close()
	Sfx.play("sleep")
	if forced:
		# 하던 일(줍기·캐기·낚시·수확)의 알림이 같은 순간 바로 뒤에 떠서 왜 잠드는지 안 보였어요 → 그 뒤에 (2026-12-17)
		hud.toast.call_deferred("너무 늦었어요… 그 자리에서 잠들었어요", 3.0)
	# 잠들 때 이야기 (플로레의 '잠들 때' 이벤트) — 보고 나서 잠들어요
	var ev := events.pick_sleep(clock, quests)
	if ev:
		_play_event(ev, clock.date_text(), func(): hud.sleep_transition(_wake_up))
		return
	hud.sleep_transition(_wake_up)


func _wake_up() -> void:
	_waking = true
	_night_blooms = []
	_night_news = []
	var skipped := clock.start_next_day()   # 게임 속 분
	hp = _max_hp()   # 자고 나면 기운이 다 차요
	hud.set_hp(hp, _max_hp())
	# 오늘 날씨 (비면 밤새 내린 비로 화단이 젖어 있어요)
	weather.set_today(weather.roll(clock.year, clock.day_index, clock.season()))
	activities.on_new_day()
	var new_year := clock.day_index == 0 and clock.year > 1
	# 잠든 동안 꽃이 자라요 (시들거나 죽지는 않아요)
	for p in get_tree().get_nodes_in_group("flower_plot"):
		p.call("skip_time", skipped)
	get_tree().call_group("soil_source", "skip_time", skipped)
	# 밤사이 한계까지 간 화단은 아침에 시든 것으로 — 알림은 아침 알림에 이어 붙여요 (2026-12-12)
	var withered: Array = []
	for p in get_tree().get_nodes_in_group("flower_plot"):
		var wr := String(p.call("settle_after_sleep"))
		if wr != "":
			withered.append(wr.split("|"))
	# 마을 짓기 의뢰가 다 찼으면 아침에 완성 [제안 2026-12-10] — 잠든 시간이 지난 뒤라 새 화단은 깨끗한 채로
	var built_msgs := _finish_builds()
	built_msgs.append_array(shop_stock.on_new_day(state, StoryEvents.abs_day(clock)))   # 가게 늘리기 [제안 2026-12-10]
	if orders:
		built_msgs.append_array(orders.on_new_day(StoryEvents.abs_day(clock)))   # 주민 주문 기한 [제안 2026-12-10]
	# 밤사이 집 둘레부터 푸른 땅이 넓어지고, 푸른 땅 둘레가 맑아져요 [제안 2026-12-09]
	var grown := pollution.on_new_day(verdance) if pollution else 0
	if grown > 0:
		_check_eco_stage()
	_waking = false
	# 아침엔 잠자리 옆에서 깨어나요
	var bed := get_tree().get_first_node_in_group("rest_spot") as Node3D
	if bed:
		player.global_position = bed.global_position + Vector3(0, 0.2, 1.2)
		player.velocity = Vector3.ZERO
		camera_rig.global_position = player.global_position
		# 잠자리는 집 안에 있어요 — 바깥에서 새벽 2시에 잠들어도 집 안에서 깨니 '집 안' 으로
		# (예전엔 바깥 상태 그대로라 집 안에 빗줄기가 내리고 도구 칸 표시가 떴음)
		var in_home := interior != null and interior.is_ancestor_of(bed)
		if in_home != indoors:
			indoors = in_home
			weather.set_indoors(indoors)
	_sleeping = false
	_update_npc_schedules(true)
	_apply_daylight()
	var msg := "%s 아침" % clock.date_text()
	if new_year:
		msg = "%s — 새해가 밝았어요" % clock.date_text()
	elif clock.day_of_season() == 1 and clock.day_index > 0:
		msg = "%s — %s이 왔어요" % [clock.date_text(), clock.season_name()]
	var news: Array = [msg]
	if weather.is_raining():
		news.append("비가 와요 — 오늘은 밭에 물을 안 줘도 돼요")
	var bloom_text := _night_bloom_text()
	if bloom_text != "":
		news.append(bloom_text)
	news.append_array(_night_news)
	if withered.size() == 1:
		news.append("밤사이 %s %s 시들었어요" % [Josa.i(String(withered[0][0])), String(withered[0][1])])
	elif withered.size() > 1:
		news.append("밤사이 밭 %d칸의 꽃이 시들었어요" % withered.size())
	if grown > 0:
		news.append("밤사이 집 둘레 푸른 땅이 %d칸 넓어졌어요" % grown)
	for bm in built_msgs:
		news.append(bm)
	# 소식이 셋 넘게 겹치면 한 줄에 하나씩 — 한 덩어리로 이으면 네 줄짜리 글이 낱말 가운데서 잘려 읽기 어려워요 (2026-12-16)
	msg = ("\n" if news.size() > 3 else " · ").join(PackedStringArray(news))
	# 소식이 많을수록 오래 (짧으면 3.5초, 길어도 9초)
	var secs := clampf(msg.length() * 0.09, 3.5, 9.0)
	hud.toast(msg, secs)
	# 저장보다 먼저 — 예전엔 '잠자기' 기록이 저장된 뒤에 올라서, 자고 나서 껐다가 이어하면
	# 할 일 '하루의 끝' 이 다시 안 한 것으로 돌아가 있었어요 (2026-12-16)
	quests.report("slept")
	# 아침 이야기는 올해 기록을 비우기 전에 골라요 — 예전엔 한 해의 마지막 밤에 화단이 다 피어도
	# 새해 아침에 '화단 조건' 이야기가 안 나왔어요 (2026-12-16)
	var morning := events.pick_wake(clock, quests)
	var summary: Array = []
	if new_year:
		var pct := state.year_bloom_percent(farm.open_count())
		summary = _year_summary(clock.year - 1, state.take_year_log(), pct)
	# 자동 저장에 '아직 못 본 아침 글' 을 같이 넣어요 — 예전엔 새해 아침에 껐다 이어하면 돌아보기가 영영 안 나왔어요
	_morning = {"summary": summary, "event": String(morning.id) if morning else ""}
	if not save_game():
		hud.toast("%s — 자동 저장을 하지 못했어요" % msg, secs)
	_play_morning(summary, morning)
	_refresh_event_marks()


## 연말 결산 글 [제안 임시 문장·항목] — 지난 한 해 기록으로 몇 줄
## 기준은 꽃밭의 플로레: 마지막 날 '화단을 80% 이상 꽃으로 채웠는가' 하나로 판정 (못 채워도 끝나지 않고 다음 해에 다시)
func _year_summary(year: int, ylog: Dictionary, bloom_percent: int) -> Array:
	var lines: Array = ["%d년차가 지나고 새해 아침이에요. 지난 한 해를 돌아봐요." % year]
	var goal := clock.rules.year_goal_bloom_percent
	var done := (ylog.get("plots", []) as Array).size()
	# 새해 아침에 보여 주는 글이라 '올해' 라고 하면 막 시작한 해로 읽혀요 → 'n년차 개화도' (2026-12-12)
	lines.append("%d년차 개화도 %d%% — 내 밭 %d칸 중 %d칸에 꽃을 피웠어요. (목표 %d%%)" % [year, bloom_percent, farm.open_count(), done, goal])
	if bloom_percent >= goal:
		lines.append("터전이 꽃으로 가득한 한 해였어요. 이 땅에 생명이 자리를 잡아 가요.")
	else:
		lines.append("아직 빈 칸이 많았어요. 괜찮아요 — 놓친 것은 올해 다시 해 볼 수 있어요.")
	lines.append("꽃을 심은 횟수 %d번 · 거둔 횟수 %d번." % [int(ylog.get("planted", 0)), int(ylog.get("harvested", 0))])
	var names: Array = []
	for id in ylog.get("bloomed", []):
		var d := state.get_def(StringName(id))
		names.append(d.display_name.split(" (")[0] if d else String(id))
	if names.is_empty():
		lines.append("지난해엔 꽃을 피우지 못했어요. 올해는 꼭 피워 봐요.")
	else:
		var new_n := (ylog.get("new_bloom", []) as Array).size()
		lines.append("피운 꽃: %s%s" % [", ".join(names), (" — 처음 피운 꽃 %d종" % new_n) if new_n > 0 else ""])
	if not (ylog.get("creature", []) as Array).is_empty():
		lines.append("새로 만난 생명체가 있었어요. 지금도 곁에 있어요.")
	var missing := 0
	for id in state.seed_defs:
		if not state.bloomed.has(id):
			missing += 1
	if missing > 0:
		lines.append("아직 피워 보지 못한 꽃이 %d종 남았어요." % missing)
	else:
		lines.append("알고 있는 꽃을 모두 피웠어요. 올해는 어떤 생명이 찾아올까요.")
	return lines


# ---------------- 저장 · 불러오기 ----------------

func save_game() -> bool:
	var plots := {}
	for p in get_tree().get_nodes_in_group("flower_plot"):
		plots[String(p.name)] = p.call("to_dict")
	var data := {
		"version": SAVE_VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"state": state.to_dict(),
		"clock": clock.to_dict(),
		"quests": quests.to_dict(),
		"events": events.to_dict(),
		"player": [player.global_position.x, player.global_position.y, player.global_position.z],
		"plots": plots,
		"taken_seeds": _taken_seeds,
		"verdance": verdance.to_dict(),
		"ground": ground_tools.to_dict(),
		"activities": activities.to_dict(),
		"indoors": indoors,
		"weather": weather.today,
		"hp": hp,
		"morning": _morning,
		# 끝났지만 아직 못 본 할 일의 완료 글 — 예전엔 자고 일어난 아침에 껐다 이어하면 '하루의 끝' 완료 글이 영영 안 나왔어요 (2026-12-19)
		"done_unseen": _done_queue.map(func(q): return String(q.get("id", ""))),
		"pollution": pollution.to_dict() if pollution else {},
	}
	return SaveFile.write(SAVE_PATH, data)


func load_game() -> bool:
	var res := SaveFile.read(SAVE_PATH)
	var data: Dictionary = res.data
	_loaded_from_backup = bool(res.from_backup)
	if data.is_empty():
		return false
	_restoring = true
	state.from_dict(data.get("state", {}))
	clock.from_dict(data.get("clock", {}))
	quests.from_dict(data.get("quests", {}))
	events.from_dict(data.get("events", {}))   # 예전 저장엔 없음 → 아무것도 안 본 상태
	_taken_seeds = data.get("taken_seeds", [])
	for nm in _taken_seeds:
		var spot := level.get_node_or_null("SeedSpots/" + String(nm))
		if spot:
			spot.free()
	# 완성된 짓기 터의 화단을 먼저 붙여야 아래에서 그 화단도 불러와요 (예전 저장엔 없음 → 아직 안 지음).
	# 괭이 밭(ground)보다 먼저: 저장의 밭 자리 목록엔 지은 화단 칸도 들어 있어서, 늦게 붙이면
	# 그 칸에 빈 밭이 하나 더 생겨 겹쳤어요 (2026-12-11 고침).
	for site in get_tree().get_nodes_in_group("build_site"):
		if (site as BuildSite).restore(state):
			_setup_built_plots(site as BuildSite)
	farm.refresh()
	# 열린 물길의 땅길을 흙·푸른 땅보다 먼저 놓아요 — 예전엔 맨 나중이라, 땅길에 깔아 둔 흙은 이어하기 때마다
	# 사라지고(가방으로도 안 돌아옴) 푸르러진 땅길은 맨흙으로 돌아갔어요 (2026-12-18)
	for cr in get_tree().get_nodes_in_group("creature_crossing"):
		cr.call("restore", state)
	ground_tools.from_dict(data.get("ground", {}))
	activities.from_dict(data.get("activities", {}))
	var plots: Dictionary = data.get("plots", {})
	for p in get_tree().get_nodes_in_group("flower_plot"):
		if plots.has(String(p.name)):
			p.call("from_dict", plots[String(p.name)])
	_refund_old_plots(plots)
	verdance.from_dict(data.get("verdance", {}))
	if pollution:
		pollution.from_dict(data.get("pollution", {}))   # 예전 저장엔 없음 → 처음 오염
	for qid in data.get("done_unseen", []):   # 예전 저장엔 없음 → 보여 줄 것 없음
		if quests.quests.has(qid) and quests.completed.has(qid) and not _done_queue.has(quests.quests[qid]):
			_done_queue.append(quests.quests[qid])
	_remember_quests(_done_queue.map(func(q): return q["id"]))
	_morning = data.get("morning", {})   # 예전 저장엔 없음 → 아침 이야기를 다시 골라요
	indoors = bool(data.get("indoors", false))
	hp = clampi(int(data.get("hp", _max_hp())), 1, _max_hp())
	hud.set_hp(hp, _max_hp())
	# 날씨 (예전 저장엔 없음 → 그날 시드로)
	weather.set_today(String(data.get("weather", weather.roll(clock.year, clock.day_index, clock.season()))))
	weather.set_indoors(indoors)
	var pp: Array = data.get("player", [])
	if pp.size() == 3:
		player.global_position = Vector3(pp[0], pp[1], pp[2])
	_restoring = false
	_update_npc_schedules(true)
	# 예전 저장(단계 기록 없음)도 지금 기록에 맞는 단계로 (알림 없이)
	state.eco_stage = maxi(state.eco_stage, state.eco_reachable(verdance.green_cells()))
	for cid in state.creatures:
		_spawn_companion(player.global_position + Vector3(0.6, 0.4, 0.6), state.creature_defs.get(StringName(cid)))
		break
	_apply_daylight()
	hud.refresh_inventory()
	return true


## 2026-12-16 전 저장: 마을 곳곳의 화단·내 밭 밖의 밭이 없어졌어요 → 심은 종자와 깔아 둔 흙, 광장 화단 지은 값을 돌려줘요
func _refund_old_plots(plots: Dictionary) -> void:
	var live := {}
	for p in get_tree().get_nodes_in_group("flower_plot"):
		live[String(p.name)] = true
	var gone := false
	for nm in plots:
		if live.has(nm):
			continue
		gone = true
		var d: Dictionary = plots[nm]
		var seed_id := StringName(String(d.get("seed", "")))
		if state.get_def(seed_id):
			state.add_seeds(seed_id, 1)
		var parts := String(nm).trim_prefix("Plot_").split("_")
		var sd := state.get_soil(StringName(String(d.get("soil", "barren"))))
		if sd == null or sd.element == &"none":
			continue
		# 땅 자체가 그 흙이면(초록 땅을 간 밭) 그 자리에 남아 있으니 삽으로 퍼 가면 돼요
		var left := parts.size() == 2 and parts[0].is_valid_int() and ground_tools._top_name(Vector2i(int(parts[0]), int(parts[1]))).begins_with(sd.match_prefix if sd.match_prefix != "" else sd.ground_item)
		if not left:
			state.add_soil(sd.id, 1)
	state.year_log["plots"] = (state.year_log.get("plots", []) as Array).filter(func(n): return live.has(String(n)))
	var bed := load("res://data/builds/plaza_bed.tres") as BuildProjectData
	if state.builds.has("plaza_bed") and level.get_node_or_null("BuildSites/Site_plaza_bed") == null:
		gone = true
		state.builds.erase("plaza_bed")
		state.coins += bed.coins
		for id in bed.materials:
			state.add_item(String(id), int(bed.materials[id]))
	_plots_moved = gone


## 시간에 따라 빛·하늘·안개 바꾸기
func _apply_daylight() -> void:
	if _sun == null:
		return
	var day := clock.daylight()
	var dusk := clampf(clock.dusk(), 0.0, 1.0)
	var wl := weather.light_factor() if weather else 1.0
	if wl < 1.0:
		dusk *= wl   # 비·흐림이면 노을도 옅게
	_sun.light_energy = lerpf(0.05, 0.4, day) * wl
	_sun.light_color = Color(1.0, 0.96, 0.9).lerp(Color(1.0, 0.68, 0.45), dusk * 0.8)
	_sun.rotation_degrees = Vector3(lerpf(-20.0, -55.0, day), -35, 0)
	_env.ambient_light_energy = lerpf(0.1, 0.24, day) * lerpf(1.0, wl, 0.5)
	_env.fog_density = 0.012 if wl >= 1.0 else lerpf(0.03, 0.012, wl)
	_env.ambient_light_color = Color(0.88, 0.88, 0.9).lerp(Color(0.55, 0.62, 0.85), 1.0 - day)
	var night_top := Color(0.08, 0.1, 0.2)
	var night_hor := Color(0.2, 0.22, 0.32)
	_sky_mat.sky_top_color = night_top.lerp(Color(0.6, 0.72, 0.84).lerp(Color(0.62, 0.65, 0.7), 1.0 - wl), day)
	_sky_mat.sky_horizon_color = night_hor.lerp(Color(0.88, 0.9, 0.9), day).lerp(Color(0.98, 0.75, 0.6), dusk * 0.5)
	_sky_mat.ground_horizon_color = _sky_mat.sky_horizon_color
	_env.fog_light_color = Color(0.25, 0.28, 0.38).lerp(Color(0.86, 0.88, 0.88), day).lerp(Color(0.95, 0.78, 0.66), dusk * 0.4)
	# 비·흐림엔 안개 빛도 같이 어둡게 (밤엔 이미 어두워 그대로) — 예전엔 흰 안개만 짙어져서 비 오는 날이 맑은 날보다 하얗게 떠 보였어요 (2026-12-20)
	var fog_dim := lerpf(1.0, wl, day)
	_env.fog_light_color *= Color(fog_dim, fog_dim, fog_dim)
	if indoors:
		var inl := lerpf(1.0, INDOOR_LIGHT, day)   # 밤엔 그대로
		_sun.light_energy *= inl
		_env.ambient_light_energy *= inl
	for n in get_tree().get_nodes_in_group("night_light"):
		n.call("set_night", clampf(1.0 - day * 1.4, 0.0, 1.0))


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
	_add_keys("notebook", [KEY_TAB, KEY_I])
	_add_keys("next_seed", [KEY_R])
	_add_keys("prev_seed", [])
	_add_keys("pause_menu", [KEY_ESCAPE, KEY_P])
	_add_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_add_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_add_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_add_axis("move_back", JOY_AXIS_LEFT_Y, 1.0)
	_add_button("interact", JOY_BUTTON_A)
	_add_button("notebook", JOY_BUTTON_BACK)
	_add_button("next_seed", JOY_BUTTON_DPAD_RIGHT)
	_add_button("prev_seed", JOY_BUTTON_DPAD_LEFT)
	_add_button("pause_menu", JOY_BUTTON_START)
	# Godot 기본 ui_accept·ui_cancel 에는 게임패드 버튼이 없어요 → 메뉴·상점 목록을 A 로 고르고 B 로 닫게
	# 카메라: LB/RB 45도 돌리기, 오른쪽 스틱 위아래 줌 (마우스 휠·Q/E 와 같은 일)
	_add_button("cam_left", JOY_BUTTON_LEFT_SHOULDER)
	_add_button("cam_right", JOY_BUTTON_RIGHT_SHOULDER)
	# 달리기: RT 를 누르고 있는 동안 — 예전엔 Shift 뿐이라 게임패드로는 달릴 수 없었어요 [제안 2026-12-17]
	_add_axis("sprint", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_add_axis("zoom_in", JOY_AXIS_RIGHT_Y, -1.0)
	_add_axis("zoom_out", JOY_AXIS_RIGHT_Y, 1.0)
	_add_button("ui_accept", JOY_BUTTON_A)
	_add_button("ui_cancel", JOY_BUTTON_B)
	# 키보드: 걷던 손 그대로 메뉴·상점 목록을 W/A/S/D 로 고르고 F(상호작용 키)로 누르게 —
	# 예전엔 방향키·Enter 로 손을 옮겨야 했어요 [제안 2026-12-19]
	_add_keys("ui_up", [KEY_W])
	_add_keys("ui_down", [KEY_S])
	_add_keys("ui_left", [KEY_A])
	_add_keys("ui_right", [KEY_D])
	_add_keys("ui_accept", [KEY_F])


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
	_sky_mat = sky_mat
	sky_mat.sky_top_color = Color(0.6, 0.72, 0.84)
	sky_mat.sky_horizon_color = Color(0.88, 0.9, 0.9)
	sky_mat.ground_horizon_color = Color(0.88, 0.9, 0.9)
	sky_mat.ground_bottom_color = Color(0.55, 0.65, 0.7)
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	_env = env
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
	_sun = sun
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_color = Color(1.0, 0.96, 0.9)
	sun.light_energy = 0.4
	sun.shadow_enabled = true
	# 그림자는 한 장으로 48m 까지 — 위에서 내려다보는 카메라라 가로 화면에선 가장 멀리 당겨도 땅이 40m 안이에요 (폰 세로는 먼 끝만 안개 속).
	# 예전(4장 나눔·60m)과 화면은 같고, 그림자 그리기가 절반 넘게 줄어요 (2026-12-16)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 48.0
	sun.directional_shadow_fade_start = 0.95
	sun.shadow_opacity = 0.7
	add_child(sun)


func _build_ocean() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	# 맵 밖 바다: 셰이더 없이 물 블록과 비슷한 단색 (맵 안 물은 에셋 물 블록)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.56, 0.8, 0.84)
	mat.roughness = 0.35
	var mi := MeshInstance3D.new()
	mi.name = "Ocean"
	mi.mesh = plane
	mi.material_override = mat
	mi.position.y = -0.36   # 물 블록 수면(-1/3) 바로 아래 — 맵 밖 바다도 같은 높이로 보여요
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
