extends Control
const Cool = preload("res://scripts/ui/cool.gd")
## Approved home illustration and independent controls. Atlas coordinates are 842 × 1868.
const UI = preload("res://scripts/ui/jelly.gd")
const ATLAS = preload("res://assets/ui/jelly26/home_atlas.png")
var main
var col := Control.new()
var title:Label
var jelly:Label
var jelly_icon: TextureRect
var stage:Label
var daily:Label
var daily_state:Label
var farm:Button
var farm_state:Label
var dot:Label
var quest:Button
var ads      # 광고 아이콘 (scripts/ui/ad_icons.gd)
var quest_bg:Control
var nav
var avatar_icon:Control  # 고른 프로필 사진 (스위치 hud_avatar)
var v2  # 홈 v2 (스위치 home_v2) — scripts/ui/home_v2.gd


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
	if Save.feat("hud_cut_bg", true):
		_cut_bg(b.get_child(b.get_child_count()-1),Rect2(x,y,w,h))
	return b

## 위 줄 칩·프로필·톱니는 home_atlas.png(남색 바탕 그림)에서 네모로 오린 조각이에요.
## 홈 v2 는 하늘이 화면 전체로 이어져서 그 남색 네모가 칩 뒤에 짙은 상자로 보였어요(12-09 06시 QA).
## → 조각 둥근 모양 바깥의 남색 바탕만 투명하게(빛 번짐은 반투명으로 남김). 스위치 data/features.json `hud_cut_bg`.
## [자동 결정 2026-12-09 06시]
static var _cut_shader:Shader
func _cut_bg(img:TextureRect,r:Rect2):
	if _cut_shader==null:
		_cut_shader=Shader.new()
		_cut_shader.code="""
shader_type canvas_item;
uniform vec2 origin;
uniform vec2 span;
uniform float inset=10.0;
const vec3 BG=vec3(20.0,19.0,65.0)/255.0;
void fragment(){
	vec4 c=texture(TEXTURE,UV);
	vec2 px=UV/TEXTURE_PIXEL_SIZE-origin;
	float rad=min(span.x,span.y)*0.5-inset;
	vec2 q=abs(px-span*0.5)-(span*0.5-vec2(inset+rad));
	float dist=length(max(q,vec2(0.0)))+min(max(q.x,q.y),0.0)-rad;
	float key=smoothstep(0.035,0.16,distance(c.rgb,BG));
	float inside=1.0-smoothstep(-2.0,0.0,dist);
	COLOR=vec4(c.rgb,c.a*max(inside,key));
}
"""
	var mat:=ShaderMaterial.new()
	mat.shader=_cut_shader
	mat.set_shader_parameter("origin",r.position)
	mat.set_shader_parameter("span",r.size)
	img.material=mat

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
	var top: Control = main.shared_top
	var profile := UI.hit(top,"프로필",12,12,234,94,func(): main.menus.open_profile())
	Cool.mount(profile,52)
	var left := 30
	if Save.feat("hud_avatar",true):
		avatar_icon = preload("res://scripts/ui/dex_art.gd").pic(Save.avatar(),0,0)
		UI.place(profile,avatar_icon,6,8,78,78)
		left = 86
	title = UI.label(profile,"",left,0,222-left,94,32,Cool.INK)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var pink := UI.hit(top,"젤리 상점",256,12,196,94,main._open_shop)
	Cool.mount(pink,52)
	var icon := TextureRect.new()
	jelly_icon = icon
	icon.texture = Mol.art("cur_jelly",72)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	UI.place(pink,icon,8,22,50,50)
	jelly = UI.label(pink,"",58,0,102,94,32,Cool.INK)
	UI.label(pink,"+",157,0,34,94,38,Cool.SUB)
	var actions := [
		["친구",preload("res://assets/ui/cool/friend.svg"),func(): main.menus.open_friends()],
		["공유",preload("res://assets/ui/cool/share.svg"),main.share_game],
		["설정",preload("res://assets/ui/cool/settings.svg"),func(): main.menus.open_settings()]
	]
	for i in actions.size():
		var action := UI.hit(top,actions[i][0],556+i*94,12,86,94,actions[i][2])
		Cool.mount(action,32)
		var glyph := TextureRect.new()
		glyph.texture = actions[i][1]
		glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		UI.place(action,glyph,18,22,50,50)
	quest=UI.hit(top,"퀘스트",462,12,84,94,func():main.menus.open_quests())
	quest.set_meta("coach","quests")
	var store=preload("res://scripts/ui/store_art.gd")
	quest_bg=store.plate(quest,false,36,true)
	UI.place(quest,store.picture(5,0,0),10,12,64,70)
	dot=UI.label(quest,"●",54,-12,36,40,30,Color("#ed416d"))
	if preload("res://scripts/ui/ad_icons.gd").on():      # 광고 보상 · 광고 제거 아이콘 (퀘스트 아래, 스위치 ad_icons)
		ads=preload("res://scripts/ui/ad_icons.gd").new()
		ads.build(main,main.shared_top)
	# 분화 섬 넘기기 (화살표·점·이름) — 섬이 둘 이상일 때만 보여요
	nav=preload("res://scripts/ui/isle_nav.gd").new()
	col.add_child(nav)
	nav.setup(main,Rect2(0,271,842,831))
	if Save.feat("home_v2", true):
		v2=preload("res://scripts/ui/home_v2.gd").new()
		add_child(v2)
		v2.setup(main,self)
		resized.connect(_fit)
		_fit()
		refresh()
		return
	farm=button("젤리 모으기",12,1105,818,143,_collect)
	farm_state=value(farm,615,735,605,42,56,42,Color("#003439"))
	var d:=button("오늘의 판",12,1252,818,125,main.open_daily_or_rank)
	daily=value(d,139,557,551,30,65,40)
	daily_state=value(d,580,745,570,30,65,34,Color("#ffdaa2"))
	stage=value(button("스테이지",8,1384,414,200,_stage),141,388,140,62,75,44,Color("#062d3a"))
	button("무한 모드",424,1384,408,200,func():main._go_game("endless"))
	resized.connect(_fit)
	_fit()
	refresh()

## 위 줄 작게 (data/features.json `top_compact`, 홈 v2 위에서만)
func top_compact() -> bool:
	return false

## 홈 v3 버튼 줄 + 퀘스트 미션 줄 (data/features.json `home_row3`, 홈 v2 위에서만)
func row3() -> bool:
	return Save.feat("home_v2", true) and Save.feat("home_row3", true)

func select_page(tab:String):
	if ads: ads.show_for(tab)
	if quest_bg: quest_bg.material.set_shader_parameter("active",float(tab=="quests"))
	dot.visible=v2.quest_btn_dot(tab) if v2 and row3() else (Save.quest_dot() and tab!="quests")
	if row3():
		quest.visible=true
		return
	if v2: quest.visible=tab!=""      # 홈 v2: 홈에선 목표 알약이 퀘스트 (위 퀘스트 버튼은 페이지에서만)

func _fit():
	var ratio:=size.x/maxf(size.y,1)
	var gutter:=8.0 if ratio<0.49 else (16.0 if ratio<0.7 else 28.0)
	var k:=minf(size.x/(842+2*gutter),(size.y-474.0)/1310.0)
	col.scale=Vector2.ONE*k
	col.position=Vector2((size.x-842*k)/2,252+(size.y-474-1310*k)/2-271*k)
	queue_redraw()

func world_rect() -> Rect2:
	if v2: return Rect2(v2.global_position+v2.area.position, v2.area.size)
	var k := col.scale.x
	return Rect2(col.global_position + Vector2(0,271)*k, Vector2(842,831)*k)

func _draw():
	if v2: return      # 홈 v2: 띠 없이 하늘이 화면 전체에 이어져요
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
	# 수령할 것이 없을 때 누르면 기존 수집 시작 시각을 보존해요.
	if Save.farm_pending() <= 0:
		main._toast("젤리를 모으고 있어요 · " + Save.farm_rate_label(main._cur_text(Save.farm_rate())))
		return
	if is_instance_valid(main.farm_bar): main.farm_bar._collect()
	else: main.farm_btn.pressed.emit()
	refresh()

func refresh():
	if avatar_icon:
		avatar_icon.texture=preload("res://scripts/ui/dex_art.gd").texture(Save.avatar())
	if v2:
		v2.refresh()
		UI.set_label(title,str(Save.home().get("name","몰랑이네")),32)
		UI.set_label(jelly,main._cur_text(int(Save.d.get("jelly",0))),32)
		if nav: nav.refresh()
		return
	UI.set_label(title,str(Save.home().get("name","몰랑이네")),32)
	UI.set_label(jelly,main._cur_text(int(Save.d.get("jelly",0))),32)
	UI.set_label(stage,"스테이지 %d" % mini(int(Save.d.get("prog",0))+1,Save.data["stages"].size()),44)
	UI.set_label(daily,"오늘의 판 · "+str(Save.league.rule()["n"]),40)
	daily_state.text="오늘 완료" if Save.league.played_today() else "하루 한 번"
	farm_state.text="도감" if Save.farm_rate()<=0 else ("받기" if Save.farm_pending()>0 else "모으는 중")
	UI.set_label(farm_state,farm_state.text,42)
	dot.visible=Save.quest_dot() and main.page_tab!="quests"
	if nav: nav.refresh()
