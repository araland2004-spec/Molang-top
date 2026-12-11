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
var quest:Button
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
	var profile:=button("프로필",18,14,558,145,func():main.menus.open_profile())
	part(profile,Rect2(162,35,5,97),Vector2(152,21),Vector2(348,97))
	title=UI.label(profile,"",164,18,332,62,47)
	sub=UI.label(profile,"",164,78,340,43,31,Color("#ffdc9d"))
	for l in [title,sub]: l.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	var gear:=button("설정",712,26,116,122,func():main.menus.open_settings())
	var pink:=button("젤리 상점",18,168,297,98,main._open_shop)
	jelly=value(pink,98,224,100,19,57,36)
	var gem:=button("보석 퀘스트",316,168,281,98,func():main.menus.open_quests())
	gems=value(gem,101,204,104,19,57,36)
	var friends:=button("친구",606,166,106,104,func():main.menus.open_friends())
	var share:=button("공유",718,166,105,104,main.share_game)
	var specs:=[[pink,10,10,260],[gem,272,10,250],[share,524,8,100],[friends,626,8,100],[gear,728,8,104],[profile,12,112,548]]
	var compact:=top_compact()
	if compact:
		# [사용자 요청 2026-12-09] 위 줄 작게: 프로필(작게) 왼쪽 맨 위 · 재화 오른쪽 · 그 아래 친구·공유 아이콘 · 설정은 프로필 안 오른쪽 아이콘
		specs=[[profile,8,6,436,114],[pink,450,14,188,68],[gem,644,14,188,68],[friends,680,92,72,72],[share,760,92,72,72],[gear,-400,0,10,10]]
		if prof_split():
			# [사용자 요청 2026-12-09] 이름 칸만 작게(사진은 그대로, 칸 테두리 밖으로) · 재화와 위아래 가운데 · 친구·공유·설정(동그란 버튼, 맨 오른쪽) 한 줄
			specs=[[profile,8,2,360,92],[pink,450,14,188,68],[gem,644,14,188,68],[friends,600,92,72,72],[share,680,92,72,72],[gear,760,92,72,72]]
	for spec in specs:
		var b:Button=spec[0]
		var art:=Control.new()
		art.mouse_filter=Control.MOUSE_FILTER_IGNORE
		for c in b.get_children():
			b.remove_child(c)
			art.add_child(c)
		b.add_child(art)
		b.reparent(main.shared_top,false)
		b.position=Vector2(spec[1],spec[2])
		var dims:=Vector2(spec[3],spec[4] if spec.size()>4 else (144 if b==profile else 98))
		art.scale=dims/b.size
		b.size=dims
		b.pivot_offset=dims/2
	if compact and prof_split():
		_split_profile(profile)
		share.show()
		friends.show()
	elif compact:
		gear.hide()
		# 설정: 프로필 판 안 오른쪽에 아이콘만 (누르면 설정 창)
		var gb:=UI.hit(main.shared_top,"설정",374,31,64,64,func():main.menus.open_settings())
		var gi:=TextureRect.new()
		gi.texture=load("res://assets/ui/hd/ic_gear.png")
		gi.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		gi.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		gi.modulate=Color(1,1,1,0.92)
		UI.place(gb,gi,8,8,48,48)
		gb.move_to_front()
		# 이름·리그 글자는 설정 아이콘 앞에서 끝나게 (프로필 그림 좌표)
		title.size.x=290
		sub.size.x=290
		share.show()
		friends.show()
	quest=UI.hit(main.shared_top,"퀘스트",570,118,256,132,func():main.menus.open_quests())
	var card:=TextureRect.new()
	card.texture=preload("res://assets/ui/jelly26/home_review.png")
	card.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	var shader:=Shader.new()
	shader.code="""
shader_type canvas_item;
uniform bool selected;
void fragment(){
	vec2 uv=UV;
	// Reflect the clean left corner so the live notification can turn off.
	if(uv.x>.85 && uv.y<.30){uv.x=1.-uv.x;}
	vec4 c=texture(TEXTURE,(vec2(564.,177.)+uv*vec2(257.,117.))*TEXTURE_PIXEL_SIZE);
	float mask=smoothstep(.045,.20,c.b-max(c.r,c.g));
	if(selected){c.rgb=mix(c.rgb,vec3(.04,.75,.64)*(.38+.57*c.b),mask);}
	vec2 p=abs((UV-.5)*vec2(256.,117.))-vec2(89.,19.5);
	c.a*=1.-smoothstep(37.,39.,length(max(p,vec2(0.))));
	COLOR=c;
}
"""
	var mat:=ShaderMaterial.new()
	mat.shader=shader
	card.material=mat
	quest_bg=UI.place(quest,card,0,4,256,124)
	dot=UI.label(quest,"●",211,-16,52,58,41,Color("#ff506c"))
	if row3() and main.dock_quest() and main.dock_btns.has("quests"):
		# [사용자 요청 2026-12-09] 퀘스트는 아래 탭으로 — 위 줄은 비워서 깔끔하게. 빨간 점은 퀘스트 탭 위에
		quest.queue_free()
		quest=Button.new()
		quest.visible=false
		main.shared_top.add_child(quest)
		quest_bg=null
		var qt:Control=main.dock_btns["quests"]
		dot=UI.label(qt,"●",0,0,52,58,41,Color("#ff506c"))
		dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		dot.offset_left=-50; dot.offset_right=2; dot.offset_top=-14; dot.offset_bottom=44
		dot.visible=false
	elif row3():
		# [사용자 요청 2026-12-09] 퀘스트 = 작은 아이콘 버튼 (그림 조각의 오른쪽 위가 잘려 보이던 것 대신 깨끗하게 그림)
		# 누르면 퀘스트 창 (스위치 quest_popup 을 끄면 예전: 홈에선 아래 미션 줄 숨김/보임)
		quest.queue_free()
		quest=UI.hit(main.shared_top,"퀘스트",712,120,120,120,func():
			if v2 and main.menus.page_tab=="": v2.toggle_tracker()
			else: main.menus.open_quests())
		UI.art(quest,"violet",0,0,120,120)
		var qi:=TextureRect.new()
		qi.texture=load("res://assets/ui/art/quests.png")
		qi.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		qi.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		UI.place(quest,qi,18,14,84,84)
		quest_bg=null
		dot=UI.label(quest,"●",84,-18,52,58,41,Color("#ff506c"))
	# 분화 섬 넘기기 (화살표·점·이름) — 섬이 둘 이상일 때만 보여요
	nav=preload("res://scripts/ui/isle_nav.gd").new()
	col.add_child(nav)
	nav.setup(main,Rect2(0,271,842,831))
	if Save.feat("home_v2", true):
		# [사용자 승인 2026-12-09] 홈 v2: 공유·친구는 프로필 창으로(위 줄에서 숨김), 퀘스트는 목표 알약으로, 나머지는 home_v2.gd 가 화면에 맞춰 배치
		if not top_compact(): share.hide()
		# [사용자 요청 2026-12-09] 친구는 다시 위 줄 설정 옆에 (섬 위 동그란 친구 버튼 없앰) — 스위치 friend_top, 끄면 v2 처음 모양
		if not Save.feat("friend_top", true) and not top_compact():
			friends.hide()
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

## 프로필 사진 + 작은 이름 칸 (data/features.json `prof_split`, top_compact 위에서만)
func prof_split() -> bool:
	return top_compact() and Save.feat("prof_split", true)

## 위 줄 프로필을 [사진(그대로 크기, 칸 밖으로 나옴)] + [작은 이름 칸] 으로 다시 그려요. 사진은 home_atlas 의 그 그림을 동그랗게 오려 써요.
func _split_profile(profile:Button) -> void:
	for c in profile.get_children():
		if c is Control: c.visible=false      # 예전 통째 그림(사진+긴 칸)
	var plate:=Panel.new()
	plate.add_theme_stylebox_override("panel",Mol.tw("pill",Vector2(10,6)))
	plate.mouse_filter=Control.MOUSE_FILTER_IGNORE
	UI.place(profile,plate,46,13,314,66)
	var a:=AtlasTexture.new()
	a.atlas=ATLAS
	a.region=Rect2(36,28,118,118)
	a.filter_clip=true
	var av:=TextureRect.new()
	av.texture=a
	av.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	var sh:=Shader.new()
	sh.code="""
shader_type canvas_item;
uniform vec2 origin;
uniform vec2 span;
void fragment(){
	vec2 px=UV/TEXTURE_PIXEL_SIZE-origin;
	float d=length(px-span*0.5)-span.x*0.5+1.0;
	COLOR=texture(TEXTURE,UV);
	COLOR.a*=1.0-smoothstep(-1.5,0.0,d);
}
"""
	var mat:=ShaderMaterial.new()
	mat.shader=sh
	mat.set_shader_parameter("origin",a.region.position)
	mat.set_shader_parameter("span",a.region.size)
	av.material=mat
	UI.place(profile,av,0,0,92,92)
	if Save.feat("hud_avatar", true):
		# 고른 프로필 사진을 보여 줘요 (예전엔 디자인 그림 얼굴만 그대로라 프로필에서 사진을 골라도 안 바뀌었음 · 야간 QA 2026-12-12)
		av.visible=false
		var ring:=Panel.new()
		ring.add_theme_stylebox_override("panel",Mol.sb(Mol.CREAM,Color(1,1,1,0.9),999,Vector2.ZERO,4))
		ring.mouse_filter=Control.MOUSE_FILTER_IGNORE
		UI.place(profile,ring,2,2,88,88)
		avatar_icon=preload("res://scripts/ui/mol_icon.gd").new()
		avatar_icon.show_num=false
		UI.place(ring,avatar_icon,8,8,72,72)
		avatar_icon.set_who(Save.avatar())
	# 이름·리그 글자: 예전 글자 크기(47·31) 그대로 쓰고 칸에 맞게 줄인 상자 안에
	var k:=0.66
	var tw:=246.0
	var holder:=Control.new()
	holder.mouse_filter=Control.MOUSE_FILTER_IGNORE
	holder.scale=Vector2(k,k)
	UI.place(profile,holder,100,13,tw/k,66/k)
	holder.scale=Vector2(k,k)
	title=UI.label(holder,"",0,6,tw/k,52,47)
	sub=UI.label(holder,"",0,54,tw/k,42,31,Color("#ffdc9d"))
	for l in [title,sub]: l.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT

## 위 줄 작게 (data/features.json `top_compact`, 홈 v2 위에서만)
func top_compact() -> bool:
	return Save.feat("home_v2", true) and Save.feat("top_compact", true)

## 홈 v3 버튼 줄 + 퀘스트 미션 줄 (data/features.json `home_row3`, 홈 v2 위에서만)
func row3() -> bool:
	return Save.feat("home_v2", true) and Save.feat("home_row3", true)

func select_page(tab:String):
	if quest_bg: quest_bg.material.set_shader_parameter("selected",tab=="quests")
	dot.visible=Save.quest_dot() and tab!="quests"
	if row3():
		quest.visible=not main.dock_quest()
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
	if is_instance_valid(main.farm_bar): main.farm_bar._collect()
	else: main.farm_btn.pressed.emit()
	refresh()

func refresh():
	if avatar_icon:
		avatar_icon.set_who(Save.avatar())
	if v2:
		v2.refresh()
		UI.set_label(title,str(Save.home().get("name","몰랑이네")),47)
		var tt2:String=preload("res://scripts/titles.gd").current_name(Save)
		if tt2!="": UI.set_label(sub,"「%s」 · %s 리그" % [tt2,Save.league.tier_name()],31)
		else: UI.set_label(sub,"도감 %d/%d · %s 리그" % [Save.dex_count(),Save.DEX_TO-Save.DEX_FROM+1,Save.league.tier_name()],31)
		UI.set_label(jelly,main._cur_text(int(Save.d.get("jelly",0))),36)
		UI.set_label(gems,main._cur_text(Save.gem()),36)
		if nav: nav.refresh()
		return
	UI.set_label(title,str(Save.home().get("name","몰랑이네")),47)
	var tt:String=preload("res://scripts/titles.gd").current_name(Save)
	if tt!="": UI.set_label(sub,"「%s」 · %s 리그" % [tt,Save.league.tier_name()],31)      # 단 타이틀 (스위치 titles)
	else: UI.set_label(sub,"도감 %d/%d · %s 리그" % [Save.dex_count(),Save.DEX_TO-Save.DEX_FROM+1,Save.league.tier_name()],31)
	UI.set_label(jelly,main._cur_text(int(Save.d.get("jelly",0))),36)
	UI.set_label(gems,main._cur_text(Save.gem()),36)
	UI.set_label(stage,"스테이지 %d" % mini(int(Save.d.get("prog",0))+1,Save.data["stages"].size()),44)
	UI.set_label(daily,"오늘의 판 · "+str(Save.league.rule()["n"]),40)
	daily_state.text="오늘 완료" if Save.league.played_today() else "하루 한 번"
	farm_state.text="도감" if Save.farm_rate()<=0 else ("받기" if Save.farm_pending()>0 else "모으는 중")
	UI.set_label(farm_state,farm_state.text,42)
	dot.visible=Save.quest_dot() and main.page_tab!="quests"
	if nav: nav.refresh()
