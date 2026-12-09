extends Node3D
## 몰랑이 3D 모델 확인용 화면 — data/species.json 의 털 색·눈 색 20종을 한 번에 늘어놓아요.
## 에디터에서 scenes/mollang3d_test.tscn 을 F6 으로, 웹에서는 주소 뒤에 ?m3d=1 (가벼운 모델) · ?m3d=4 (디테일 모델)
const M3D := preload("res://scripts/mollang3d.gd")
var lod := 6

func _ready() -> void:
	if OS.has_feature("web"):
		var q := str(JavaScriptBridge.eval("location.search"))
		if q.contains("m3d=4"): lod = 4
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#8FB98A")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 1, 1)
	e.ambient_light_energy = 0.75
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 0.9
	add_child(sun)
	var list := []
	var f := FileAccess.open("res://data/species.json", FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text()) if f else null
	if d is Dictionary:
		for s in d.get("list", []): list.append([str(int(s.get("num", 0))) + " " + str(s.get("animal", "")), s.get("fur", "#FFFFFF"), s.get("eye", "#222222"), s.get("belly", "")])
		for s in d.get("box_furry", []): list.append([str(s.get("id", "")), s.get("fur", "#FFFFFF"), s.get("eye", "#222222"), s.get("belly", "")])
	var cols := 4
	var rows := int(ceil(list.size() / float(cols)))
	for i in list.size():
		var m := M3D.new()
		add_child(m)
		m.position = Vector3((i % cols - (cols - 1) / 2.0) * 1.35, 0, (i / cols - (rows - 1) / 2.0) * 2.0)
		m.setup(list[i][1], list[i][2], lod, list[i][3])
		var lb := Label3D.new()
		lb.text = list[i][0]
		lb.font_size = 40
		lb.pixel_size = 0.004
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.no_depth_test = true
		lb.modulate = Color("#2A2A2A")
		lb.outline_modulate = Color(1, 1, 1, 0.9)
		lb.position = m.position + Vector3(0, -0.05, 0.75)
		add_child(lb)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var vp := get_viewport().get_visible_rect().size
	cam.size = max(rows * 1.5 + 0.6, (cols * 1.35 + 0.3) * vp.y / vp.x)
	cam.position = Vector3(0, 9, 9)
	add_child(cam)
	cam.look_at(Vector3(0, 0.35, 0))
	cam.current = true
