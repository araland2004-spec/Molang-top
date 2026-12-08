extends Control
const UI = preload("res://scripts/ui/jelly.gd")
const NEXT := "res://scenes/main.tscn"
const STATES = [
	["load",54,316,304,235,"불러오는 중"],
	["update",74,294,264,280,"업데이트 준비 중"],
	["delay",54,308,304,252,"조금만 기다려 주세요"],
	["offline",67,294,279,280,"연결을 확인해 주세요"]
]
var ui := UI.new()
var bar: TextureProgressBar
var pct:Label
var shown := 0.0
var t := 0.0
var done:PackedScene
var state := -1
var dots := []
var content:Control

func _ready():
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(ui)
	var logo := UI.label(ui.canvas,"몰랑탑",0,106,412,124,83)
	logo.add_theme_color_override("font_shadow_color",Color("#6851c8"))
	logo.add_theme_constant_override("shadow_offset_y",7)
	UI.label(ui.canvas,"v"+str(ProjectSettings.get_setting("application/config/version")),0,840,412,32,17,Color("#dfdaff"))
	_start()
	if OS.has_feature("web") and bool(JavaScriptBridge.eval("(()=>{try{return Number(sessionStorage.getItem('mlupd'))>0}catch(e){return false}})()")):
		if state==0: _show_state(1)

func _start():
	t = 0
	shown = 0
	_show_state(0)
	if ResourceLoader.load_threaded_request(NEXT) != OK:
		_show_state(3)
	set_process(state!=3)

func _show_state(i:int):
	if state==i: return
	state=i
	if content:
		content.hide()
		content.queue_free()
	content=Control.new()
	UI.place(ui.canvas,content,0,0,412,915)
	var a=STATES[i]
	UI.art(content,a[0],a[1],a[2],a[3],a[4])
	pct=UI.label(content,a[5],0,590,412,60,30)
	dots.clear()
	if i==0:
		UI.art(content,"track",76,679,260,18)
		bar=TextureProgressBar.new()
		bar.texture_progress=load(UI.ROOT+"progress.png")
		bar.nine_patch_stretch=true
		bar.stretch_margin_left=32
		bar.stretch_margin_right=32
		UI.place(content,bar,69,676,548,64)
		bar.scale=Vector2.ONE*0.5
	elif i==3:
		UI.action(content,"다시 시도","mint",64,680,284,54,_start)
	else:
		for x in [180,202,224]:
			dots.append(UI.label(content,"•",x-5,666,20,38,24))

func _process(delta:float):
	t+=delta
	var prog:Array=[]
	# 이미 받아 둔 뒤엔 상태를 다시 묻지 않아요 — load_threaded_get 뒤엔 상태가 INVALID_RESOURCE 로 바뀌어
	# 빨리 불러온 기기(0.7초 안)에서 「연결을 확인해 주세요」가 떴어요
	var st:=ResourceLoader.THREAD_LOAD_LOADED if done else ResourceLoader.load_threaded_get_status(NEXT,prog)
	var real:=100.0*(float(prog[0]) if prog.size() else 0.0)
	if st==ResourceLoader.THREAD_LOAD_LOADED:
		real=100
		if not done: done=ResourceLoader.load_threaded_get(NEXT)
	elif st==ResourceLoader.THREAD_LOAD_FAILED or st==ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		set_process(false)
		_show_state(3)
		return
	elif t>6: _show_state(2)
	shown=move_toward(shown,minf(real,30+t*90),delta*140)
	if state==0:
		bar.value=shown
		bar.visible=shown>1
	for i in dots.size(): dots[i].modulate.a=1.0 if int(t*4)%3==i else 0.35
	if done and shown>=99.5 and t>0.9:
		set_process(false)
		get_tree().change_scene_to_packed(done)
