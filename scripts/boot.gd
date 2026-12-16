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
var base := 0.0      # 막대 시작 % — 웹은 첫 화면 막대(0→85%)에 이어서 (스위치 load_bar_continue)
var logo_art: TextureRect      # 로고 그림 (가로 화면에선 왼쪽으로, _logo_place)
var bg_art: TextureRect      # 로딩 배경 그림 (boot_art)
var lb      # 공용 로딩 막대 (scripts/ui/load_bar.gd, 스위치 load_bar_new)

func _ready():
	# 물 큐브 확인 화면: 주소 뒤에 ?water=1 (스위치 water_cube_test) — docs/물-큐브.md
	if OS.has_feature("web") and str(JavaScriptBridge.eval("location.search")).contains("water=") and bool(Save.features.get("water_cube_test", true)):
		get_tree().change_scene_to_file.call_deferred("res://scenes/water_cube_test.tscn")
		return
	# 몰랑이 3D 모델 확인 화면: 주소 뒤에 ?m3d=1 (스위치 data/features.json mollang3d_test) — docs/몰랑이-3D-모델.md
	if OS.has_feature("web") and str(JavaScriptBridge.eval("location.search")).contains("m3d=") and bool(Save.features.get("mollang3d_test", true)):
		get_tree().change_scene_to_file.call_deferred("res://scenes/mollang3d_test.tscn")
		return
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(ui)
	if art_on():
		# [사용자 요청 2026-12-09] 로딩 화면: 배경 그림(왕관 털뭉치 몰랑이·섬이 그려진 밤하늘, 화면 꽉 채움) + 몰랑팝 로고 (디렉터 시안)
		var bg:=TextureRect.new()
		bg.texture=load(UI.ROOT+"load_bg.jpg")
		bg.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
		ui.add_child(bg)
		ui.move_child(bg,0)
		bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		bg_art=bg
		logo_art=_img(ui.canvas,"load_logo",90,72,232,175)      # 시안 비율(폭 56%) · 시안보다 살짝 아래
		ui.resized.connect(_logo_place)
		_logo_place()
	else:
		var logo := UI.label(ui.canvas,"몰랑팝",0,106,412,124,83)
		logo.add_theme_color_override("font_shadow_color",Color("#6851c8"))
		logo.add_theme_constant_override("shadow_offset_y",7)
	UI.label(ui.canvas,"v"+str(ProjectSettings.get_setting("application/config/version")),0,892 if art_on() else 840,412,22,13,Color("#dfdaff"))
	_start()
	if OS.has_feature("web") and bool(JavaScriptBridge.eval("(()=>{try{return Number(sessionStorage.getItem('mlupd'))>0}catch(e){return false}})()")):
		if state==0: _show_state(1)

## 가로 화면: 배경 그림이 폭에 맞춰 커져 로고가 몰랑이 이마를 덮었어요 → 몰랑이 왼쪽 빈 하늘로 (스위치 boot_land) [자동 결정 2026-12-17 05시]
func _logo_place() -> void:
	if not is_instance_valid(logo_art): return
	var sz:=ui.size
	var k:float=ui.canvas.scale.x
	if k<=0.0: return
	if sz.x<sz.y*1.25 or not bool(Save.features.get("boot_land", true)):
		logo_art.position=Vector2(90,72)
		logo_art.size=Vector2(232,175)
		return
	var w:=minf(sz.x*0.25,sz.y*0.5*232.0/175.0)
	var at:=Vector2(sz.x*0.15-w*0.5,sz.y*0.1)      # 그림에서 몰랑이는 폭의 29~72%
	logo_art.position=(at-ui.canvas.position)/k
	logo_art.size=Vector2(w,w*175.0/232.0)/k

func _start():
	t = 0
	# [사용자 요청 2026-12-10] 웹은 브라우저 첫 화면 막대가 이미 85%까지 찼어요 → 0%부터 다시 차면 로딩이 두 번 반복돼 보여서 이어서 채워요
	base = 85.0 if OS.has_feature("web") and bool(Save.features.get("load_bar_continue", true)) else 0.0
	shown = base
	_show_state(0)
	done = null
	set_process(false)
	# 첫 프레임에 로딩 UI를 그린 뒤 메인 스레드에서 씬과 공유 리소스를 함께 읽는다.
	await get_tree().process_frame
	await get_tree().process_frame
	done = ResourceLoader.load(NEXT) as PackedScene
	if not done:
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
	var ly:=0.0      # 로딩 그림을 쓰면 글자·막대를 몰랑이 아래로 내려요
	# [자동 결정 2026-12-14 05시] 업데이트·기다림·연결 확인(1~3)은 피그마 「06 · 편집본」 07.2~07.4 처럼 밤하늘+별 바탕(jelly.gd _draw)에 그림 하나만.
	# 로딩 배경 그림에는 왕관 털뭉치 몰랑이가 그려져 있어 그 위에 상태 그림을 얹으면 몰랑이 둘이 겹쳐 보였어요. 스위치 boot_state07 (끄면 예전처럼 겹침)
	if bg_art:
		bg_art.visible = i==0 or not bool(Save.features.get("boot_state07", true))
	if art_on() and i==0:
		ly=44.0      # 몰랑이는 배경 그림에 있어요
	else:
		UI.art(content,a[0],a[1],a[2],a[3],a[4])
	dots.clear()
	lb=null
	if i==0 and bool(Save.features.get("load_bar_new", true)):
		# [사용자 요청 2026-12-09] 로딩바 시트 그림으로 · 화면 가운데 정렬
		lb=preload("res://scripts/ui/load_bar.gd").new()
		content.add_child(lb)
		lb.setup(332.0)
		lb.center_in(412.0, 772.0 if art_on() else 640.0)      # 시안(막대 가운데 91%)보다 살짝 위
		pct=lb.title
		bar=null
		lb.set_ratio(shown/100.0)      # 씬을 읽는 동안(멈춘 프레임)에도 웹 막대가 멈춘 자리부터 보이게
		return
	pct=UI.label(content,a[5],0,590+ly,412,60,30)
	if i==0:
		UI.art(content,"track",76,679+ly,260,18)
		bar=TextureProgressBar.new()
		bar.texture_progress=load(UI.ROOT+"progress.png")
		bar.nine_patch_stretch=true
		bar.stretch_margin_left=32
		bar.stretch_margin_right=32
		UI.place(content,bar,69,676+ly,548,64)
		bar.scale=Vector2.ONE*0.5
		bar.value=shown
		bar.visible=shown>1
	elif i==3:
		UI.action(content,"다시 시도","mint",64,680,284,54,_start)
	else:
		for x in [180,202,224]:
			dots.append(UI.label(content,"•",x-5,666,20,38,24))

## 로딩 그림 쓰기 (data/features.json `boot_art`, 끄면 글자 로고 + 예전 그림)
func art_on() -> bool:
	return bool(Save.features.get("boot_art", true))


func _img(parent:Control,key:String,x:float,y:float,w:float,h:float) -> TextureRect:
	var r:=TextureRect.new()
	r.texture=load(UI.ROOT+key+".png")
	r.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	UI.place(parent,r,x,y,w,h)
	return r


func _process(delta:float):
	t+=delta
	var real := 100.0
	shown=move_toward(shown,minf(real,maxf(base,30)+t*90),delta*140)
	if state==0 and lb:
		lb.set_ratio(shown/100.0)
	elif state==0 and bar:
		bar.value=shown
		bar.visible=shown>1
	for i in dots.size(): dots[i].modulate.a=1.0 if int(t*4)%3==i else 0.35
	if done and shown>=99.5 and t>(0.3 if base>0 else 0.9):
		set_process(false)
		get_tree().change_scene_to_packed(done)
