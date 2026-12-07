extends Control
## Approved home illustration and independent controls. Atlas coordinates are 842 × 1868.
const UI = preload("res://scripts/ui/jelly.gd")
const ATLAS = preload("res://assets/ui/jelly26/home_atlas.png")
var main
var col := Control.new()
var title:Label
var sub:Label
var jelly:Label
var gems:Label
var stage:Label
var daily:Label
var daily_state:Label
var farm:Button
var farm_state:Label
var dot:Label
var nest_btn:Button     # 몰랑 둥지 (로드맵 F3, 스위치 nest)


func part(parent:Control,r:Rect2,pos:Vector2,dimensions:Vector2):
	var a:=AtlasTexture.new()
	a.atlas=ATLAS
	a.region=r
	a.filter_clip=true
	var img:=TextureRect.new()
	img.texture=a
	img.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	UI.place(parent,img,pos.x,pos.y,dimensions.x,dimensions.y)

func button(txt:String,x:int,y:int,w:int,h:int,cb:Callable) -> Button:
	var b:=UI.hit(col,txt,x,y,w,h,cb)
	part(b,Rect2(x,y,w,h),Vector2.ZERO,Vector2(w,h))
	return b

## Repeat a clean vertical slice of the glass surface beneath live data.
func value(b:Button,start:int,end:int,sample:int,y:int,h:int,sz:int,color:=Color.WHITE) -> Label:
	part(b,Rect2(b.position.x+sample,b.position.y+y,3,h),Vector2(start,y),Vector2(end-start,h))
	return UI.label(b,"",start,y,end-start,h,sz,color)

func setup(m):
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	main=m
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_IGNORE
	UI.place(self,col,0,0,842,1868)
	var profile:=button("프로필",18,14,558,145,func():main.menus.open_profile())
	part(profile,Rect2(162,35,5,97),Vector2(152,21),Vector2(348,97))
	title=UI.label(profile,"",164,18,332,62,47)
	sub=UI.label(profile,"",164,78,340,43,31,Color("#ffdc9d"))
	for l in [title,sub]: l.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	button("설정",712,26,116,122,func():main.menus.open_settings())
	jelly=value(button("젤리 상점",18,168,297,98,main._open_shop),98,224,100,19,57,36)
	gems=value(button("보석 퀘스트",316,168,281,98,func():main.menus.open_quests()),101,204,104,19,57,36)
	button("친구",606,166,106,104,func():main.menus.open_friends())
	button("공유",718,166,105,104,main.share_game)
	farm=button("젤리 모으기",12,1105,818,143,_collect)
	farm_state=value(farm,615,735,605,42,56,42,Color("#003439"))
	var d:=button("오늘의 판",12,1252,818,125,main.open_daily_or_rank)
	daily=value(d,139,557,551,30,65,40)
	daily_state=value(d,580,745,570,30,65,34,Color("#ffdaa2"))
	stage=value(button("스테이지",8,1384,414,200,_stage),141,388,140,62,75,44,Color("#062d3a"))
	button("무한 모드",424,1384,408,200,func():main._go_game("endless"))
	button("도감",8,1597,210,238,func():main.menus.open_dex())
	button("랭킹",219,1597,203,238,func():main.menus.open_rank())
	button("상점",423,1597,203,238,main._open_shop)
	var q:=button("퀘스트",628,1597,207,238,func():main.menus.open_quests())
	dot=UI.label(q,"●",146,0,52,58,41,Color("#ff506c"))
	# 몰랑 둥지 (로드맵 F3): 섬 왼쪽 위 — 스위치를 끄면 없어요
	if Save.feat("nest", false):
		nest_btn=preload("res://scripts/ui/nest_board.gd").nest_button(main)
		UI.place(col,nest_btn,20,290,168,176)
		nest_btn.mouse_filter=MOUSE_FILTER_STOP
		main.hud_blocks.append(nest_btn)
	resized.connect(_fit)
	_fit()
	refresh()

func _fit():
	var k:=minf(size.x/842,size.y/1868)
	col.scale=Vector2.ONE*k
	col.position=(size-col.size*k)*0.5
	queue_redraw()

func world_rect() -> Rect2:
	var k := col.scale.x
	return Rect2(col.global_position + Vector2(0,271)*k, Vector2(842,831)*k)

func _draw():
	# Keep the existing interactive 3D scene visible between the two HUD strips.
	var r := world_rect()
	var ink := Color("#15123f")
	draw_rect(Rect2(0,0,size.x,r.position.y),ink)
	draw_rect(Rect2(0,r.end.y,size.x,size.y-r.end.y),ink)
	draw_rect(Rect2(0,r.position.y,r.position.x,r.size.y),ink)
	draw_rect(Rect2(r.end.x,r.position.y,maxf(0,size.x-r.end.x),r.size.y),ink)

func _stage():
	main.open_stage_popup(mini(int(Save.d.get("prog",0)),Save.data["stages"].size()-1),"")

func _collect():
	if Save.farm_rate()<=0:
		main.menus.open_dex()
		return
	if is_instance_valid(main.farm_bar): main.farm_bar._collect()
	else: main.farm_btn.pressed.emit()
	refresh()

func refresh():
	UI.set_label(title,str(Save.home().get("name","몰랑이네")),47)
	UI.set_label(sub,"도감 %d/%d · %s 리그" % [Save.dex_count(),Save.DEX_TO-Save.DEX_FROM+1,Save.league.tier_name()],31)
	UI.set_label(jelly,main._cur_text(int(Save.d.get("jelly",0))),36)
	UI.set_label(gems,main._cur_text(Save.gem()),36)
	UI.set_label(stage,"스테이지 %d" % mini(int(Save.d.get("prog",0))+1,Save.data["stages"].size()),44)
	UI.set_label(daily,"오늘의 판 · "+str(Save.league.rule()["n"]),40)
	daily_state.text="랭킹 보기" if Save.league.played_today() else "하루 한 번"
	farm_state.text="도감" if Save.farm_rate()<=0 else ("받기" if Save.farm_pending()>0 else "모으는 중")
	UI.set_label(farm_state,farm_state.text,42)
	dot.visible=Save.quest_ready()
	if is_instance_valid(nest_btn):
		nest_btn.visible=str(Save.d.get("onb",""))=="done"
