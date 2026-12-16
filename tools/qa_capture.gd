extends SceneTree
## 아트 QA 캡처 (docs/아트-UI-가이드.md 12). QA_MODE=day|night → /tmp/qa/<mode>_<화면>.png. 저장은 끝나면 되돌려요.
var Save
func _init() -> void:
	_go()
func shot(n: String) -> void:
	root.get_texture().get_image().save_png("/tmp/qa/%s.png" % n)
func wait(n: int) -> void:
	for i in n: await process_frame
func _go() -> void:
	await process_frame
	# -s 로 돌려도 기본 씬(boot → main)이 같이 떠서 캡처에 겹쳐요 → 치워요
	if current_scene:
		current_scene.queue_free()
	await process_frame
	DirAccess.make_dir_recursive_absolute("/tmp/qa")
	Save = root.get_node("/root/Save")
	var bak = Save.d.duplicate(true)
	Save.d["onb"] = "done"
	Save.d["quest"] = 5
	Save.d["prog"] = 6
	Save.d["jelly"] = 2400
	Save.d["gem"] = 120
	Save.d["best"] = 182340
	Save.d["shiny_on"] = true
	for t in range(1, 11):
		Save.dex()[str(t)] = {"n": 3, "s": 1 if t == 6 else 0}
	for id in ["cat", "bunny", "king", "night", "gold", "sprout"]:
		Save.boxmol()[id] = 1
	Save.home()["avatar"] = "b:bunny"
	if OS.get_environment("QA_FRESH") == "1":
		Save.reset_all()
		Save.d["onb"] = "done"
	var mode = OS.get_environment("QA_MODE")
	var Mol = load("res://scripts/ui/mol.gd")
	Mol.day_override = 1 if mode.begins_with("day") else 0
	var bt = load("res://scenes/boot.tscn").instantiate()
	root.add_child(bt)
	await wait(3)
	bt.set_process(false)
	bt.shown = 62.0
	if bt.lb:      # 공용 로딩 막대 (load_bar_new)
		bt.lb.set_ratio(0.62)
	elif bt.bar:
		bt.bar.value = 62.0
		bt.bar.visible = true
		bt.pct.text = "몰랑이들을 깨우는 중... 62%"
	await wait(3)
	shot(mode + "_boot")
	bt.queue_free()
	await wait(2)
	if Save.dex().has("6"):
		Save.dex()["6"]["lv"] = 1
	if Save.dex().has("3"):
		Save.dex()["3"]["lv"] = 2
	Save.d["farm_t"] = Time.get_unix_time_from_system() - 1500      # 30분 넘게 비우면 「다녀왔어요」 창이 홈·스테이지 창을 가려요
	var qbak = Save.d.get("quest", 0)
	Save.d["quest"] = 99      # 홈 캡처: 퀘스트 말풍선이 가리지 않게
	var s = load("res://scenes/main.tscn").instantiate()
	if not mode.begins_with("day"): s.debug_hour = 21.0
	else: s.debug_hour = 12.0
	root.add_child(s)
	await wait(40)
	shot(mode + "_home")
	Save.d["quest"] = qbak
	if mode == "day" or mode == "night":
		s.open_stage_popup(mini(int(Save.d["prog"]), 9), ""); await wait(8); shot(mode + "_stage"); s._close_stage_popup()
		s._open_shop(); await wait(8); shot(mode + "_shop")
		s.shop_tab = "item"; s._open_shop(); await wait(8); shot(mode + "_shopitem")
		s.shop_tab = "mol"; s._open_shop(); await wait(8); shot(mode + "_shopmol")
		s.shop_tab = "board"; s._open_shop(); await wait(8); shot(mode + "_shopboard")
		s.shop_tab = "rec"
		s.menus.open_friends(); await wait(8); shot(mode + "_friends")
		s.menus.close_sheet()
		s.menus.open_dex("num"); await wait(8); shot(mode + "_dex")
		if Save.dex().has("6"): s.menus.open_dex_detail(6, Save.dex()["6"]); await wait(8); shot(mode + "_dexdetail")
		s.menus.open_rank("daily"); await wait(8); shot(mode + "_rankdaily")
		s.menus.open_dex("box"); await wait(8); shot(mode + "_dexbox")
		s.menus.open_rank("week"); await wait(8); shot(mode + "_rank")
		s.menus.open_profile(); await wait(8); shot(mode + "_profile")
		s.menus.open_quests(); await wait(8); shot(mode + "_quests")
		s.menus.open_settings(); await wait(8); shot(mode + "_settings")
		s.menus.open_music(); await wait(8); shot(mode + "_music")
		s.open_daily_popup(); await wait(8); shot(mode + "_daily")
		s.menus._ask_reset(); await wait(8); shot(mode + "_reset")
		s.menus.open_dev(); await wait(8); shot(mode + "_dev")
		s.menus.open_rank("friends"); await wait(8); shot(mode + "_rankfriends")
		Save.league.st()["result"] = {"from": 0, "to": 1, "rank": 2, "size": 20, "best": 182340, "moved": "up", "gem": 30, "jelly": 90}
		s.menus.show_league_result(); await wait(8); shot(mode + "_league")
		s.menus.close_sheet()
		Save.d["jelly"] = 2400
		s.menus.open_box(10); await wait(12); shot(mode + "_boxspin")
		if s.menus.box_stage: s.menus.box_stage.start_whirl(1.0)      # 손으로 휙 돌린 것처럼
		for i in 240:
			if not s.menus.box_stage or s.menus.box_stage.phase == "open": break
			await process_frame
		await wait(40); shot(mode + "_box10")
		s.menus.close_sheet()
		s.menus.say(["안녕! 나는 몰랑이야. 같은 숫자를 던져서 합쳐 봐!"], func(): pass); await wait(30); shot(mode + "_say")
		s.menus.close_sheet()
	s.queue_free()
	await wait(2)
	# 게임 판
	Save.d["run"] = {}
	if not Save.d["guides"].has("endless"): Save.d["guides"].append("endless")
	Save.next_mode = "endless"
	var g = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	await wait(10)
	seed(3)
	var c = g.core
	for k in 14:
		var b = c.make_blob([1,2,3,4,5,6,3,2,7,1,4,5,8,9][k], randf_range(60, 300), randf_range(120, 260))
		b.age = 1.0
		if k == 9: b.shiny = true
		c.blobs.append(b)
		await wait(6)
	await wait(60)
	shot(mode + "_game")
	c.end_game()
	await wait(20)
	shot(mode + "_over")
	g._close_overlays()
	# 스테이지 깸 카드 (2단계 → 흔들기 열림 안내)
	c.mode = "stage"
	c.stage_idx = 1
	Save.d["prog"] = 1
	g._stage_clear()
	await wait(20)
	shot(mode + "_clear")
	g._close_overlays()
	g.show_guide("rock", func(): pass); await wait(12); shot(mode + "_guide")
	g._close_overlays()
	Save.d["prog"] = 6
	g.start_stage(4); await wait(30); shot(mode + "_stagegame")
	Save.d = bak
	Save.save()
	quit()
