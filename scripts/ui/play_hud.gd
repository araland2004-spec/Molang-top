extends "res://scripts/ui/jelly.gd"
const Cool = preload("res://scripts/ui/cool.gd")
const Pop=preload("res://scripts/ui/social_art.gd")
var game
var bonus:Label
var mode:Label
var title:Label
var fields:=[ ]
var slots:={}
var modal:Control
var help_return:=-1
var tilt:=[]
const GameCore=preload("res://scripts/game_core.gd")
var dialog_id:=-1
var pill:Label      # 피그마 06 위 줄 모드 알약 (스위치 `play_top06`)

var header:=Control.new()
const LAND_H:=150.0  # 가로 화면 정보 판 대략 높이(가운데 맞춤용)
var rim:=1.0

func fit():
	if size.y<=0: return
	var ratio:=size.x/size.y
	var landscape:=ratio>=1.15
	var inset:=14.0 if ratio<0.49 else (16.0 if ratio<0.7 else 18.0)
	rim=0.86 if ratio<0.49 else (1.0 if ratio<0.7 else 1.12)
	var k:=minf(size.x/(384+2*inset),size.y/(828+2*inset))
	if landscape:
		k=minf(size.x/888.0,size.y/548.0)
	canvas.scale=Vector2.ONE*k
	canvas.position=size/2-Vector2(206,472 if landscape else 419)*k
	header.scale=Vector2.ONE*(0.56 if landscape else 1.0)
	header.position=Vector2(-233,412) if landscape else Vector2.ZERO
	# [자동 결정 2026-12-14 06시] 가로 화면: 판 왼쪽 빈자리만큼 정보 판을 키움(0.56 고정이면 폰 가로에서 「현재 점수」가 약 7px).
	# 오른쪽 끝(-2)·세로 가운데는 예전과 같게. 스위치 `play_land_fit` 끄면 예전 0.56
	if landscape and Save.feat("play_land_fit"):
		var s:=clampf((canvas.position.x-12.0)/(412.0*k),0.56,1.0)
		header.scale=Vector2.ONE*s
		header.position=Vector2(-412.0*s-2.0,412.0-(s-0.56)*LAND_H*0.5)
	var i:=0
	for slot in slots.values():
		slot[0].position=Vector2(432,244+i*94) if landscape else Vector2(15+i*78,737)
		i+=1
	queue_redraw()

const WHITE_INK := Color("#eff5ff")
const QUIET := Color("#a0aec5")
const MINT := Color("#68efd2")
var night := false

func _draw():
	if night:
		draw_rect(Rect2(Vector2.ZERO,size), Color("#10131e"))
	else:
		super._draw()


func _button_style(button: Button, rounded: int) -> void:
	if not night:
		Cool.mount(button, rounded)
		return
	for state in ["normal","hover","pressed","disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("#202637") if state != "pressed" else Color("#343e54")
		box.set_corner_radius_all(rounded)
		box.corner_detail = 12
		button.add_theme_stylebox_override(state,box)


func setup(g):
	game=g
	night = game.board_look == ""
	queue_redraw()
	header.mouse_filter=Control.MOUSE_FILTER_IGNORE
	canvas.add_child(header)
	var pause:=hit(header,"일시정지",10,14,62,62,show_dialog.bind(0))
	_button_style(pause,31)
	for x in [20,35]:
		var bar := Panel.new()
		bar.add_theme_stylebox_override("panel",Mol.sb(WHITE_INK if night else Cool.INK,Color.TRANSPARENT,4,Vector2.ZERO,0))
		place(pause,bar,x,17,7,28)
	# [사용자 요청 2026-12-08] 맨 위 제목 = 지금 모드 (무한 모드 · 스테이지 N · 오늘의 판)
	title=label(header,"무한 모드",80,12,252,62,40)
	title.add_theme_color_override("font_color",Cool.INK if game.board_look=="" else Color.WHITE)
	mode=title
	var help := hit(header,"도움말",340,14,62,62,show_dialog.bind(4))
	_button_style(help,31)
	var question := label(help,"?",0,0,62,62,38,Cool.INK)
	if night:
		question.add_theme_color_override("font_color",WHITE_INK)
		title.add_theme_color_override("font_color",WHITE_INK)
	if night:
		fields = [label(header,"",18,80,186,24,16),label(header,"",18,100,186,52,40),
			label(header,"",208,80,186,24,16),label(header,"",208,100,186,52,40)]
		for i in [0,2]: fields[i].add_theme_color_override("font_color",QUIET)
		bonus = label(header,"",20,158,372,27,17)
		var divider := ColorRect.new()
		divider.color = Color("#343b50")
		place(header,divider,205,88,2,55)
	elif Save.feat("play_top06"):
		_top06()
	else:
		_top_old()
	for i in 5:
		var k:String=game.ITEM_NAMES.keys()[i]
		var b:=hit(canvas,game.ITEM_NAMES[k],15+i*78,737,70,86,use.bind(k))
		_button_style(b,19)
		var icon:=preload("res://scripts/ui/store_art.gd").item_picture(k)
		place(b,icon,10,9,50,45)
		var desc:=label(b,game.ITEM_NAMES[k],0,53,70,26,16)
		var badge:=label(b,"",40,-7,30,23,15,Color.WHITE)
		var sb:=StyleBoxFlat.new()
		sb.bg_color=Color("#333e56") if night else Cool.SHEET
		sb.border_color=Color("#414c65") if night else Cool.ICE
		if night: badge.add_theme_color_override("font_color",WHITE_INK)
		sb.set_border_width_all(1)
		sb.corner_detail=12
		sb.set_corner_radius_all(10)
		badge.add_theme_stylebox_override("normal",sb)
		slots[k]=[b,desc,badge,icon]
	for sign_ in [-1,1]:
		var b:=action(canvas,"◀" if sign_<0 else "▶","violet",18 if sign_<0 else 338,681,56,48,func():pass)
		b.button_down.connect(func(): game.core.tilt_btn=sign_)
		b.button_up.connect(func(): game.core.tilt_btn=0)
		tilt.append(b)
		b.hide()
	fit()

## 예전 정보 판 두 줄: 윗줄 점수 | 최고 기록 (가로), 아랫줄 가운데 연속·기세 (스위치 `play_top06` 끔)
func _top_old():
	art(header,"toolbar",14,80,384,76)
	fields=[label(header,"",22,88,87,34,16,Color("#d5d1ff")),label(header,"",117,86,88,38,27),
		label(header,"",207,88,87,34,16,Color("#fbd4ae")),label(header,"",302,86,88,38,25)]
	for i in [0,2]: fields[i].horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	for i in [1,3]: fields[i].horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	var sep:=ColorRect.new()
	sep.color=Color(1,1,1,0.18)
	place(header,sep,205,92,2,28)
	bonus=label(header,"",22,122,368,28,18,Color("#fff18a"))

## [자동 결정 2026-12-14 03시, 로드맵 F9] 피그마 「06 · 몰랑팝 플레이 · 편집본」 02 무한 모드 · 03 스테이지 · 04 오늘의 판 위 줄:
## 정보 판(384x72) 왼쪽에 민트 모드 알약(132x52, 진청록 글 23) + 오른쪽 두 칸(작은 이름 16 위 · 큰 숫자 26 아래, 가운데 맞춤).
## 연속·기세 줄은 피그마에 없지만 판 손맛 정보라 정보 판 바로 아래에 남겨요(보너스가 없으면 옅은 안내).
func _top06():
	var strip := Panel.new()
	strip.add_theme_stylebox_override("panel",Cool.surface(24))
	place(header,strip,14,84,384,72)
	var tag := Panel.new()
	tag.add_theme_stylebox_override("panel",Cool.surface(18,Vector2.ZERO,Cool.SELECT))
	place(header,tag,21,94,132,52)
	pill=label(header,"무한 모드",21,94,132,52,23,Color("#153e46"))
	fields=[label(header,"",155,90,128,23,16,Cool.SUB),label(header,"",155,111,128,41,26),
		label(header,"",282,90,108,23,16,Cool.SUB),label(header,"",282,111,108,41,26)]
	bonus=label(header,"",22,160,368,26,18,Color("#fff18a"))

func refresh():
	bonus.add_theme_color_override("font_color",MINT if night else Color("#fff18a"))
	var c=game.core
	var values:=["무한 모드","현재 점수",GameCore.score_text(c.score),"최고 기록",GameCore.score_text(c.best)]
	if c.mode=="stage":
		values=["스테이지 %d" % (c.stage_idx+1),game.goal_name.trim_prefix("목표 · "),game.goal_val.replace(" ",""),"남은 던지기" if c.limited() else "현재 점수",str(c.throws_left) if c.limited() else GameCore.score_text(c.score)]
	elif c.mode=="daily":
		values=["오늘의 판","오늘의 규칙",str(Save.league.rule()["n"]),"현재 점수",GameCore.score_text(c.score)]
		if c.limited():
			values[1]="남은 던지기"
			values[2]="%d회" % c.throws_left
	# [사용자 요청 2026-12-08] 맨 위 제목 = 지금 모드 — 피그마 06 은 제목 「몰랑팝」 + 알약에 모드라서, 제목은 스위치 `play_top06_title` 을 켤 때만 「몰랑팝」
	set_label(title,"몰랑팝" if pill and Save.feat("play_top06_title") else values[0],29 if night else 40)
	if pill:
		if c.mode=="stage" and not Save.feat("play_top06_title"):
			set_label(pill,values[1],22)
			values[1]="목표 진행"
		else:
			set_label(pill,values[0],23)
	var low:bool=c.mode in ["stage","daily"] and c.limited() and c.throws_left<=3
	var normal := Cool.INK if pill else Color.WHITE
	var warning := Color("#ae234b") if pill else Color("#ffcb76")
	fields[3].add_theme_color_override("font_color",warning if low and c.mode=="stage" else normal)
	fields[1].add_theme_color_override("font_color",warning if low and c.mode=="daily" else normal)
	if night:
		fields[1].add_theme_color_override("font_color",warning if low and c.mode=="daily" else MINT)
		fields[3].add_theme_color_override("font_color",warning if low and c.mode=="stage" else WHITE_INK)
	var sizes := [16,41,16,41] if night else ([16,26,16,26] if pill else [16,27,16,25])
	for i in 4: set_label(fields[i],values[i+1],sizes[i])
	refresh_items()

func refresh_items():
	var c=game.core
	if not is_instance_valid(bonus): return
	var b:String=game._bonus_str().trim_prefix(" · ")
	var hint:="숫자를 당겼다 놓아 같은 숫자를 합쳐요" if c.mode=="stage" and c.stage_idx==0 else "연속으로 합치면 보너스 점수를 받아요"
	if c.mode=="daily": hint="오늘의 규칙 · "+str(Save.league.rule()["n"])
	if c.hammer_armed: hint="없앨 숫자를 누르세요 · 망치를 다시 누르면 취소"
	elif c.x2_armed: hint="다음 숫자에 별 적용 · 별을 다시 누르면 취소"
	var armed:bool=c.hammer_armed or c.x2_armed
	var line:String=hint if armed or b.is_empty() else b
	if bonus.text!=line: set_label(bonus,line,18)
	bonus.modulate.a=1.0 if armed or not b.is_empty() else .86
	for k in slots:
		var left:int=c.get(k+"_left")
		var active:bool=(k=="hammer" and c.hammer_armed) or (k=="x2" and c.x2_armed) or (k=="tilt" and c.tilt_t>0)
		var a=slots[k]
		a[0].disabled=c.mode=="daily" and not c.item_open(k)
		var locked:bool=not c.item_open(k) and left<=0 and not active
		a[3].modulate=Color(1,1,1,.56) if left<=0 and not active else Color.WHITE
		a[1].text=("%d초" % ceili(c.tilt_t) if k=="tilt" else "선택 중") if active else game.ITEM_NAMES[k]
		a[1].add_theme_color_override("font_color",(MINT if active else WHITE_INK) if night else (Color("#006052") if active else Cool.INK))
		a[2].visible=not active
		a[2].text="잠김" if locked else str(left)
		if a[2].get_theme_font_size("font_size")!=(14 if locked else 15):
			a[2].add_theme_font_size_override("font_size",14 if locked else 15)
		a[2].position.x=14 if locked else 40
		a[2].size.x=42 if locked else 30
		a[0].accessibility_name=game.ITEM_NAMES[k]+(" 선택 중" if active else (" 잠김" if locked else " %d개"%left))
	for tilt_button in tilt: tilt_button.visible=c.tilt_t>0

func use(k:String):
	var c=game.core
	if modal or c.over: return
	if game.tut.blocking(): return
	if c.mode=="daily" and not c.item_open(k): return
	if c.clear_t>0: return
	if k=="tilt" and c.tilt_t>0:
		game._toast("양쪽 화살표를 눌러 기울이세요")
		return
	if k=="shake" and c.shake_t>0: return
	if c.get(k+"_left")<=0:
		if not c.item_open(k) and c.mode=="stage":
			show_dialog(7,"스테이지 %d부터\n%s 아이템을 쓸 수 있어요"%[int(c.item_at[k]),game.ITEM_NAMES[k]])
		elif not c.item_open(k) and c.mode=="endless":
			if Save.Revive.on() and Save.Revive.item_step(k)>0:      # 아이템은 섬 살리기로 열려요 (endless_at 은 열림 0 / 잠김 9999 라서 글에 쓰면 「스테이지 9999」)
				show_dialog(7,"홈에서 섬 살리기 %d단계를 채우면\n무한 모드에서 %s 사용 가능"%[Save.Revive.item_step(k),game.ITEM_NAMES[k]])
			else:
				show_dialog(7,"스테이지 %d 클리어 후\n무한 모드에서 %s 사용 가능"%[int(c.endless_at[k]),game.ITEM_NAMES[k]])
		else:
			show_dialog(5,"%s 아이템을 모두 썼어요."%game.ITEM_NAMES[k],k)
		return
	if k=="undo" and c.undo_snap==null:
		game._toast("되돌릴 던지기가 없어요")
		return
	game._use_item(k)

func close():
	if modal:
		modal.hide()
		modal.queue_free()
		modal=null
	dialog_id=-1
	game.input_guard=0.4 if game.card.visible else 0.18      # 결과 카드 위 창이면 조금 더 (같은 자리 두 번 누르기)

func _action(p:Control,title:String,x:int,y:int,w:int,h:int,cb:Callable,mint:bool,sz:int):
	var b:=hit(p,title,x,y,w,h,cb)
	Pop.S.plate(b,mint,h*.5)
	label(b,title,6,0,w-12,h,sz,DARK if mint else Color.WHITE)

func show_dialog(id:int,body:="",icon:="hammer"):
	if game.ad_wait: return      # 전면 광고를 기다리는 1초
	if game.dragging or game.core.sel:
		game.core.release(false)
		game.dragging=false
	game.core.tilt_btn=0
	close()
	dialog_id=id
	modal=Control.new()
	game.add_child(modal)
	modal.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	modal.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var dim:=ColorRect.new()
	dim.color=Color.TRANSPARENT
	place(modal,dim,0,0,game.size.x,game.size.y)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var p:=Control.new()
	place(modal,p,0,0,412,915)
	var align:=func():
		p.scale=Vector2.ONE*minf(modal.size.x/412.0,modal.size.y/848.0)
		p.position=(modal.size-p.size*p.scale)*0.5
	align.call()
	modal.resized.connect(align)
	if id==12:
		settings(p)
		return
	if id==0:
		var paused:=Pop.panel(p,34,267,344,381,40)
		art(paused,"pause",139,-26,66,62)
		label(paused,"일시정지",12,37,320,53,35)
		var daily:bool=game.core.mode=="daily"
		var n:=0
		for title in ["계속하기","다시 시작","설정","홈으로"]:
			if daily and title=="다시 시작": continue
			_action(paused,title,43,94+n*(86 if daily else 68),258,58,choose.bind(0,title),n==0,27)
			n+=1
		return
	if id==4:
		var help:=Pop.panel(p,24,239,364,437,39)
		label(help,"도움말",10,9,344,54,35)
		for x in [32,96,225]:
			var v:="4" if x==225 else "2"
			_help_piece(help,x,70,88 if x==225 else 70,v=="4")
			label(help,v,x,70,88 if x==225 else 70,78,36)
		label(help,"→",175,77,49,62,36)
		label(help,"같은 숫자를 합쳐요",12,151,340,40,25)
		_help_piece(help,58,201,81,false)
		var arrow:=Control.new()
		place(help,arrow,0,0,364,437)
		arrow.draw.connect(func():
			for k in 14:
				arrow.draw_arc(Vector2(278,242),33,k*TAU/14,(k+.57)*TAU/14,8,Color.WHITE,3,true)
			var curve:=Curve2D.new()
			curve.add_point(Vector2(121,251),Vector2.ZERO,Vector2(46,-51))
			curve.add_point(Vector2(232,226),Vector2(-32,-14))
			arrow.draw_polyline(curve.get_baked_points(),Pop.MINT,9,true)
			arrow.draw_polyline(PackedVector2Array([Vector2(223,208),Vector2(234,226),Vector2(214,233)]),Pop.MINT,7,true))
		Pop.pic(help,Pop.glyph(8),106,232,58,58)
		label(help,"당겨서 던져요",10,285,344,38,25)
		label(help,"대기줄에서도 합칠 수 있어요 · 양쪽 반원이 눌리면 끝!",8,321,348,26,14)
		_action(help,"확인",55,356,254,61,choose.bind(4,"확인"),true,29)
		return
	var d=Layout.DIALOGS[id]
	var box:=Pop.panel(p,31,roundi((915-d[1])*.5),350,d[1],36)
	label(box,d[0],10,9,330,48,29)
	var tc:=Color.WHITE
	if id in [5,6]:
		art(box,"crown" if id==6 else icon,105,53,141,117)
	label(box,body if body!="" else d[2][0],12,171 if id in [5,6] else 56,326,101,d[2][1],tc)
	for a in d[3]:
		_action(box,a[0],a[1],a[2],a[3],a[4],choose.bind(id,a[0]),a[5]!="violet",a[6])

func _help_piece(p:Control,x:int,y:int,w:int,purple:bool):
	var piece:=Pop.pic(p,Mol.reward(8),x-5,y-8,w+10,91)
	if purple:
		var mat:=ShaderMaterial.new()
		mat.shader=Shader.new()
		mat.shader.code="shader_type canvas_item; void fragment(){vec3 c=COLOR.rgb; COLOR.rgb=vec3(mix(c.g,c.r,.42),c.g,c.r);}"
		piece.material=mat

func choose(id:int,txt:String):
	if dialog_id!=id: return
	if id==0:
		match txt:
			"계속하기": close()
			"다시 시작": show_dialog(1)
			"설정": show_dialog(12)
			"홈으로":
				match game.core.mode:
					"daily": show_dialog(3)
					"stage": show_dialog(10)
					_:
						if int(Save.d.get("erew_rid",-1))==game.core.run_id: show_dialog(10,"이미 보상을 받아 저장할 수 없어요.\n홈으로 갈까요?")
						else: show_dialog(2)
	elif txt=="취소" and id==1: show_dialog(0)
	elif txt=="다시 시작":
		close()
		game._restart_same()
	elif txt in ["기록하고 종료","저장 후 홈","홈으로"]:
		close()
		game.go_home()
	elif id==4 and help_return==12:
		help_return=-1
		show_dialog(12)
	else: close()

func settings(p:Control):
	var box:=Pop.panel(p,26,205,360,505,38)
	Pop.pic(box,Pop.glyph(0),112,22,53,53)
	label(box,"설정",168,18,86,60,32)
	round_button(box,"닫기","×",298,8,show_dialog.bind(0))
	var inner:=Control.new()
	place(box,inner,0,88,640,580)
	inner.scale=Vector2.ONE*.5625
	Pop.sound_row(inner,0,1,"효과음",not bool(Save.d.get("muted",false)),toggle.bind(1),"vol_sfx")
	Pop.sound_row(inner,177,2,"진동",bool(Save.d.get("vibe",true)),toggle.bind(2))
	Pop.sound_row(inner,290,3,"배경 음악",Bgm.is_on(),toggle.bind(0),"vol_bgm")
	_action(box,"게임 도움말",23,354,314,56,func(): help_return=12; show_dialog(4),false,24)
	_action(box,"돌아가기",23,424,314,56,show_dialog.bind(0),true,24)

func toggle(i:int):
	if i==0: Bgm.toggle()
	if i==1:
		game.synth.muted=not game.synth.muted
		Save.d["muted"]=game.synth.muted
	if i==2:
		Save.d["vibe"]=not bool(Save.d.get("vibe",true))
		Save.buzz(20)
	Save.save()
	show_dialog(12)
