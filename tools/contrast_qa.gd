extends SceneTree
## 글자가 배경에 묻히는 곳 찾기 (2026-12-19, 밝은 카드로 바뀐 뒤 흰 글이 남은 곳을 찾으려고). 저장을 바꾸니 꼭 별도 저장 경로로:
## XDG_DATA_HOME=$(mktemp -d) QA_MODE=day QA_TAG=p QA_PART=<home|game|비움=둘 다> xvfb-run -a -s "-screen 0 1280x1280x24" godot --path . --rendering-method gl_compatibility --rendering-driver opengl3 --resolution 412x915 -s res://tools/contrast_qa.gd
## 출력: CT|꼬리표|화면|대비|글자색|배경색|글자 크기|테두리|글   (대비 3 아래만). 화면 그림은 /tmp/ct. 창 뒤에 가려진 글도 세니 그림과 같이 봐요
var Save
var mode := "day"
var tag := ""
func _init() -> void: _go()
func wait(n: int) -> void:
	for i in n: await process_frame
func lum(c: Color) -> float:
	var f := func(v: float): return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * f.call(c.r) + 0.7152 * f.call(c.g) + 0.0722 * f.call(c.b)
func shot(n: String, only: Node = null) -> void:
	await wait(2)
	var img: Image = root.get_texture().get_image()
	img.save_png("/tmp/ct/%s_%s.png" % [tag, n])
	_walk(only if only else root, img, n)
func _walk(nd: Node, img: Image, n: String) -> void:
	if nd is CanvasItem and not nd.visible: return
	var t := ""; var fc := Color.WHITE; var ol := 0
	if nd is Label:
		t = nd.text; fc = nd.label_settings.font_color if nd.label_settings else nd.get_theme_color("font_color"); ol = nd.get_theme_constant("outline_size")
	elif nd is Button:
		t = nd.text; fc = nd.get_theme_color("font_disabled_color" if nd.disabled else "font_color")
	if t.strip_edges() != "" and nd.is_visible_in_tree():
		var m := Color.WHITE
		var p = nd
		while p is CanvasItem:
			m *= p.modulate
			p = p.get_parent()
		m *= nd.self_modulate
		fc *= m
		var tf: Transform2D = root.get_final_transform() * nd.get_global_transform_with_canvas()
		var sz: Vector2 = nd.size
		# 글자 자리로 좁히기
		var r: Rect2 = tf * Rect2(Vector2.ZERO, sz)
		r = r.intersection(Rect2(Vector2.ZERO, img.get_size()))
		if r.size.x > 6 and r.size.y > 6:
			var fs: int = nd.get_theme_font_size("font_size")
			var f: Font = nd.get_theme_font("font")
			var tw: float = f.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * tf.get_scale().x
			if tw < r.size.x:
				var al: int = nd.horizontal_alignment if nd is Label else nd.alignment
				if al == 1: r = Rect2(r.position.x + (r.size.x - tw) * .5, r.position.y, tw, r.size.y)
				elif al == 0: r.size.x = tw
				else: r = Rect2(r.end.x - tw, r.position.y, tw, r.size.y)
			var hist := {}
			var cy := r.get_center().y
			var hh: float = minf(r.size.y * .5, fs * tf.get_scale().y * .7)
			for y in range(int(maxf(r.position.y, cy - hh)), int(minf(r.end.y, cy + hh))):
				for x in range(int(r.position.x), int(r.end.x)):
					var c := img.get_pixel(clampi(x, 0, img.get_width() - 1), clampi(y, 0, img.get_height() - 1))
					var k := Vector3i(int(c.r * 10), int(c.g * 10), int(c.b * 10))
					hist[k] = int(hist.get(k, 0)) + 1
			var bk := Vector3i.ZERO; var bn := 0
			for k in hist:
				if hist[k] > bn: bn = hist[k]; bk = k
			var bg := Color(bk.x / 10.0 + .05, bk.y / 10.0 + .05, bk.z / 10.0 + .05)
			var ef := bg.lerp(Color(fc, 1), clampf(fc.a, 0, 1))
			var a := lum(ef); var b := lum(bg)
			var cr: float = (maxf(a, b) + .05) / (minf(a, b) + .05)
			var px: float = fs * tf.get_scale().y
			if cr < 3.0 and fc.a > 0.15 and t != "●":
				print("CT|%s|%s|%.1f|%s|bg %s|fs %d (%.1fpx)|ol %d|%s" % [tag, n, cr, ef.to_html(false), bg.to_html(false), fs, px, ol, t.replace("\n", "/").left(40)])
	for c in nd.get_children(): _walk(c, img, n)
func clean(s) -> void:
	s.menus.close_sheet()
	if s.has_method("_close_stage_popup"): s._close_stage_popup()
func _go() -> void:
	await process_frame
	if current_scene: current_scene.queue_free()
	await process_frame
	DirAccess.make_dir_recursive_absolute("/tmp/ct")
	Save = root.get_node("/root/Save")
	mode = OS.get_environment("QA_MODE"); tag = OS.get_environment("QA_TAG")
	var Mol = load("res://scripts/ui/mol.gd")
	Mol.day_override = 1 if mode == "day" else 0
	Save.d["onb"] = "done"; Save.d["cine"] = 1; Save.d["quest"] = 99; Save.d["prog"] = 10
	Save.d["jelly"] = 2400; Save.d["best"] = 182340
	for t in range(1, 11): Save.dex()[str(t)] = {"n": 60, "s": 1 if t == 6 else 0, "lv": 2 if t < 5 else 0, "g": 1}
	for id in ["cat", "bunny", "king", "night", "gold", "sprout"]: Save.boxmol()[id] = 2
	for k in ["shake","undo","hammer","tilt","x2"]:
		if Save.d.has("bag"): Save.d["bag"][k] = 3
	Save.d["revive"] = 20
	Save.d["farm_t"] = Time.get_unix_time_from_system() - 1500
	if OS.get_environment("QA_PART") != "game":
		var s = load("res://scenes/main.tscn").instantiate()
		s.debug_hour = 12.0 if mode == "day" else 21.0
		root.add_child(s)
		await wait(60)
		clean(s)
		await shot("home")
		s.toast("섬이 자라고 있어요 · 젤리 +30"); await wait(12); await shot("toast"); await wait(100)
		if OS.get_environment("QA_PART") != "game":
			for tb in ["rec", "mol", "board", "item"]:
				s.shop_tab = tb; s._open_shop(); await wait(8); await shot("shop_" + tb, s)
			s.menus.close_sheet()
			for tb in ["num", "box", "lab", "research"]:
				s.menus.open_dex(tb); await wait(8); await shot("dex_" + tb, s)
			s.menus.open_dex_detail(6, Save.dex()["6"]); await wait(8); await shot("detail6", s)
			s.menus.show_box_character(Save.box_mol("cat"), 2); await wait(8); await shot("boxmol", s)
			s.menus.open_rank("daily"); await wait(8); await shot("rank", s)
			s.menus.open_friends(); await wait(8); await shot("friends", s)
			s.menus.open_profile(); await wait(8); await shot("profile", s)
			s.menus.open_titles(); await wait(8); await shot("titles", s)
			s.menus.open_quests(); await wait(8); await shot("quests", s)
			s.menus.open_settings(); await wait(8); await shot("settings", s)
			s.menus.open_music(); await wait(8); await shot("music", s)
			s.menus.open_dev(); await wait(8); await shot("dev", s)
			s.menus.close_sheet()
			s.open_daily_popup(); await wait(8); await shot("daily", s); clean(s)
			Save.d["revive"] = 3
			s.open_revive(); await wait(15); await shot("revive", s); clean(s)
			Save.d["revive"] = 20
			load("res://scripts/ui/jelly_short.gd").open(s, 9000, "레벨 업"); await wait(8); await shot("short", s); clean(s)
			Save.d["jelly"] = 90000
			load("res://scripts/ui/lvup_card.gd").open(s, 3, 1); await wait(30); await shot("lvup", s); clean(s)
			load("res://scripts/ui/big_start.gd").open(s); await wait(8); await shot("bigstart", s); clean(s)
			var B = load("res://scripts/ui/box10_card.gd")
			B.open(s, [{"id":"cat","new":true},{"id":"king","new":false},{"id":"gold","new":false}], 3, 0); await wait(8); await shot("box3", s); clean(s)
			var ten := []
			for i in 10: ten.append({"id":["cat","king","gold","night"][i % 4],"new":i < 2})
			B.open(s, ten, 10, 0); await wait(8); await shot("box10", s); clean(s)
			B.open1(s, {"id":"cat","new":true}, 1, 0); await wait(8); await shot("box1", s); clean(s)
			Save.d["farm_t"] = Time.get_unix_time_from_system() - 36000
			var O = load("res://scripts/ui/offline_popup.gd"); O.shown = false; O.try_show(s, s.menus); await wait(8); await shot("offline", s); clean(s)
			load("res://scripts/ui/isle_nav.gd").ask_open(s, {"id":"autumn","name":"가을숲"}); await wait(8); await shot("isleopen", s); clean(s)
			for i in [0, 4, 6, 9]:
				s.open_stage_popup(i, ""); await wait(8); await shot("stage%d" % (i + 1), s); clean(s)
			s.menus.say(["안녕! 같은 숫자를 던져서 합쳐 봐!", "둘째 줄", "셋째"], func(): pass, "하러 가기"); await wait(40); await shot("say", s); clean(s)
		s.queue_free()
		await wait(3)
	if OS.get_environment("QA_PART") == "home":
		print("DONE"); quit(); return
	Save.d["run"] = {}
	Save.next_mode = "endless"
	var g = load("res://scenes/game.tscn").instantiate()
	root.add_child(g)
	await wait(10)
	for i in [0, 2, 4, 6, 7, 9]:
		g.start_stage(i); await wait(25); await shot("g_stage%d" % (i + 1), g)
	g._toast("앗, 아무것도 안 합쳐졌어요!"); await wait(5); await shot("g_toast", g)
	for id in 14:
		if id == 11: continue
		if id > 12: break
		g.hud.show_dialog(id); await wait(4); await shot("g_dlg%d" % id, g); g.hud.close()
	g._stage_clear(); await wait(30); await shot("g_clear", g); g._close_overlays()
	g.core.over = false
	g.start_stage(4); await wait(5)
	g._show_card("게임 종료", "32", "목표 128 · 가장 큰 숫자 32", "", "다시 하기", true)
	await wait(30); await shot("g_fail", g); g._close_overlays()
	g.show_menu(); await wait(10); await shot("g_menu", g); g._close_overlays()
	for k in ["endless", "rock", "daily", "up", "shiny", "move"]:
		g.show_guide(k, func(): pass); await wait(8); await shot("g_guide_" + k, g); g._close_overlays()
	print("DONE"); quit()
