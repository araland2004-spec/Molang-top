extends "res://scripts/ui/jelly.gd"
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

func setup(g):
	game=g
	header.mouse_filter=Control.MOUSE_FILTER_IGNORE
	canvas.add_child(header)
	var pause:=hit(header,"일시정지",10,14,62,62,show_dialog.bind(0))
	art(pause,"pause",7,7,48,48)
	# [사용자 요청 2026-12-08] 맨 위 제목 = 지금 모드 (무한 모드 · 스테이지 N · 오늘의 판)
	title=label(header,"무한 모드",80,12,252,62,40)
	mode=title
	round_button(header,"도움말","?",347,21,show_dialog.bind(4))
	if Save.feat("play_top06"):
		_top06()
	else:
		_top_old()
	for i in 5:
		var k:String=game.ITEM_NAMES.keys()[i]
		var b:=hit(canvas,game.ITEM_NAMES[k],15+i*78,737,70,86,use.bind(k))
		art(b,"slot",0,0,70,86)
		art(b,k,10,6,50,47)
		var desc:=label(b,game.ITEM_NAMES[k],0,53,70,26,16)
		var badge:=label(b,"",46,-5,26,22,15,INK)
		var sb:=StyleBoxFlat.new()
		sb.bg_color=Color("#fff4ce")
		sb.set_corner_radius_all(10)
		badge.add_theme_stylebox_override("normal",sb)
		slots[k]=[b,desc,badge]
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

## [자동 결정 2026-12-14 03시, 로드맵 F9] 피그마 「06 · 몰랑탑 플레이 · 편집본」 02 무한 모드 · 03 스테이지 · 04 오늘의 판 위 줄:
## 정보 판(384x72) 왼쪽에 민트 모드 알약(132x52, 진청록 글 23) + 오른쪽 두 칸(작은 이름 16 위 · 큰 숫자 26 아래, 가운데 맞춤).
## 연속·기세 줄은 피그마에 없지만 판 손맛 정보라 정보 판 바로 아래에 남겨요(보너스가 없으면 옅은 안내).
func _top06():
	art(header,"toolbar",14,84,384,72)
	art(header,"mint",21,94,132,52)
	pill=label(header,"무한 모드",21,94,132,52,23,Color("#153e46"))
	fields=[label(header,"",155,90,128,23,16,Color("#d5d1ff")),label(header,"",155,111,128,41,26),
		label(header,"",282,90,108,23,16,Color("#fbd4ae")),label(header,"",282,111,108,41,26)]
	bonus=label(header,"",22,160,368,26,18,Color("#fff18a"))

func refresh():
	var c=game.core
	var values:=["무한 모드","현재 점수",GameCore.score_text(c.score),"최고 기록",GameCore.score_text(c.best)]
	if c.mode=="stage":
		values=["스테이지 %d" % (c.stage_idx+1),game.goal_name.trim_prefix("목표 · "),game.goal_val.replace(" ",""),"남은 발사" if c.limited() else "현재 점수",str(c.throws_left) if c.limited() else GameCore.score_text(c.score)]
	elif c.mode=="daily":
		values=["오늘의 판","오늘의 규칙",str(Save.league.rule()["n"]),"현재 점수",GameCore.score_text(c.score)]
		if c.limited(): values[2]="남은 발사 %d" % c.throws_left
	# [사용자 요청 2026-12-08] 맨 위 제목 = 지금 모드 — 피그마 06 은 제목 「몰랑탑」 + 알약에 모드라서, 제목은 스위치 `play_top06_title` 을 켤 때만 「몰랑탑」
	set_label(title,"몰랑탑" if pill and Save.feat("play_top06_title") else values[0],40)
	if pill: set_label(pill,values[0],23)
	var b:String=game._bonus_str().trim_prefix(" · ")
	set_label(bonus,b if b!="" else "합치면 연속 · 기세 보너스",18)
	bonus.modulate.a=1.0 if b!="" else 0.45
	for i in 4: set_label(fields[i],values[i+1],([16,26,16,26] if pill else [16,27,16,25])[i])
	refresh_items()

func refresh_items():
	var c=game.core
	for k in slots:
		var left:int=c.get(k+"_left")
		var active:bool=(k=="hammer" and c.hammer_armed) or (k=="x2" and c.x2_armed) or (k=="tilt" and c.tilt_t>0)
		var a=slots[k]
		a[0].disabled=c.mode=="daily" and not c.item_open(k)
		a[0].modulate=Color(1,1,1,0.44) if left<=0 and not active else Color.WHITE
		a[1].text=("%d초" % ceili(c.tilt_t) if k=="tilt" else "선택 중") if active else game.ITEM_NAMES[k]
		a[1].add_theme_color_override("font_color",Color("#fff18a") if active else Color.WHITE)
		a[2].visible=left>0
		a[2].text=str(left)
	for b in tilt: b.visible=c.tilt_t>0

func use(k:String):
	var c=game.core
	if modal or c.over: return
	if game.tut.blocking(): return
	if c.mode=="daily" and not c.item_open(k): return
	if c.get(k+"_left")<=0:
		if not c.item_open(k) and not (c.mode=="endless" and c.prog+1>=c.item_at[k]):
			show_dialog(7,"스테이지 %d단계를 깨면\n%s 아이템이 열려요" % [int(c.endless_at[k]),game.ITEM_NAMES[k]])
		else:
			show_dialog(5,game.ITEM_NAMES[k]+" 잔량이 없어요.",k)
		return
	game._use_item(k)

func close():
	if modal:
		modal.hide()
		modal.queue_free()
		modal=null
	dialog_id=-1
	game.input_guard=0.18

func show_dialog(id:int,body:="",icon:="hammer"):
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
	dim.color=Color("#070421",0.72)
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
		var bg:=preload("res://scripts/ui/jelly.gd").new()
		modal.add_child(bg)
		settings(bg.canvas)
		return
	var d=Layout.DIALOGS[id]
	var box:=panel(p,d[0],d[1])
	var tc:=Color.WHITE
	if Save.feat("play_dlg06"):      # [자동 결정 2026-12-13 05시, 로드맵 F9] 피그마 06 편집본 「05.1~05.12」: 크림 카드 + 진보라 글
		tc=INK
		cream_sheet(box)
	if id==4:
		for x in [46,143,241]:
			var v:="4" if x==241 else "2"
			art(box,"jelly_"+v,x,61,66,66)
			label(box,v,x,62,66,66,32)
		label(box,"+",110,72,34,42,25,tc)
		label(box,"→",207,72,34,42,25,tc)
	elif id in [5,6]:
		art(box,"crown" if id==6 else icon,105,53,141,117)
	if id!=0:
		label(box,body if body!="" else d[2][0],12,140 if id==4 else (171 if id in [5,6] else 49),326,130 if id==4 else 107,d[2][1],tc)
	for a in d[3]:
		if id==0 and a[0]=="다시 시작" and game.core.mode=="daily": continue
		var y:int=a[2]
		if id==0 and game.core.mode=="daily": y={"계속하기":88,"설정":173,"홈으로":258}[a[0]]
		action(box,a[0],a[5],a[1],y,a[3],a[4],choose.bind(id,a[0]),a[6])

## 판 안 창 카드를 피그마 06 편집본 모양으로: 크림 바탕 · 흰 테두리 · 따뜻한 그림자 (스위치 `play_dlg06`)
static func cream_sheet(box:Control):
	var sheet:=box.get_child(0) as Panel
	if sheet==null: return
	var st:=StyleBoxFlat.new()
	st.bg_color=Color("#fdf8f2")
	st.border_color=Color("#ffffff")
	st.set_border_width_all(3)
	st.set_corner_radius_all(26)
	st.shadow_color=Color("#140838",0.55)
	st.shadow_size=14
	st.shadow_offset=Vector2(0,6)
	sheet.add_theme_stylebox_override("panel",st)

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
	var box:=panel(p,"설정",650)
	var tc:=Color.WHITE
	var sub:=Color("#d6ceff")
	if Save.feat("play_dlg06"):      # [자동 결정 2026-12-13 06시, 로드맵 F9] 피그마 06 편집본 「06 · 설정」: 크림 카드 + 진보라 글
		tc=INK
		sub=Color("#7a70b8")
		cream_sheet(box)
	round_button(box,"닫기","×",292,10,show_dialog.bind(0))
	var states:=[Bgm.is_on(),not bool(Save.d.get("muted",false)),bool(Save.d.get("vibe",true))]
	for i in 3:
		var y:int=[72,200,332][i]
		var name_:String=["배경 음악","효과음","진동"][i]
		var nl:=label(box,name_,30,y-2,200,40,23,tc)
		nl.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT      # 세 줄 글자 왼쪽 시작을 맞춰요 (예전엔 폭이 다른 칸 가운데 정렬이라 어긋났음 · 야간 QA 2026-12-12 남김)
		var b:=hit(box,name_,248,y-6,70,46,toggle.bind(i))
		art(b,"switch_on" if states[i] else "switch_off",4,6,62,34)
		if i==2: continue
		var s:=HSlider.new()
		s.min_value=0
		s.max_value=100
		s.step=1
		s.value=round(100*(Snd.vol_bgm() if i==0 else Snd.vol_sfx()))
		var pct:=label(box,"%d%%" % s.value,257,y+44,70,46,21,tc)
		art(box,"track",30,y+59,224,18)
		var fill:=art(box,"progress",30,y+59,224,18)
		var knob:=Panel.new()
		var style:=StyleBoxFlat.new()
		style.set_corner_radius_all(14)
		style.bg_color=Color.WHITE
		style.border_color=Color("#afa6ff")
		style.set_border_width_all(1)
		style.shadow_size=3
		style.shadow_offset=Vector2(0,2)
		knob.add_theme_stylebox_override("panel",style)
		place(box,knob,16,y+54,28,28)
		var paint:=func(v):
			fill.visible=v>0
			fill.size.x=28+448*v/100.0
			knob.position.x=16+224*v/100.0
		paint.call(s.value)
		s.value_changed.connect(paint)
		s.modulate.a=0
		place(box,s,23,y+46,238,46)
		s.mouse_filter=MOUSE_FILTER_STOP
		s.value_changed.connect(func(v):
			pct.text="%d%%" % v
			Save.d["vol_bgm" if i==0 else "vol_sfx"]=v/100.0
			if i==0: Bgm.apply_volume()
			Save.save())
	action(box,"게임 도움말","violet",33,405,284,54,func(): help_return=12; show_dialog(4))
	label(box,"몰랑팝",20,503,310,56,34,tc)
	label(box,"v"+str(ProjectSettings.get_setting("application/config/version")),20,560,310,36,18,sub)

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
