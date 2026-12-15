extends RefCounted
const S=preload("res://scripts/ui/store_art.gd")
const D=preload("res://scripts/ui/dex_art.gd")
const R=preload("res://scripts/ui/rank_art.gd")
const SHEET=preload("res://assets/ui/jelly26/social.png")
const MINT=Color("#51ffd2")
const GOLD=Color("#ffe68d")
const INK=Color("#062934")
const BOXES=[
	Rect2(34,80,368,280),Rect2(440,102,372,222),Rect2(847,60,395,305),
	Rect2(30,426,357,389),Rect2(463,423,320,395),Rect2(891,450,309,350),
	Rect2(31,896,361,304),Rect2(454,875,354,351),Rect2(886,875,338,348)]

static func tex(i:int)->Texture2D:
	var t:=AtlasTexture.new()
	t.atlas=SHEET
	t.region=BOXES[i]
	t.filter_clip=true
	return t

static func place(p:Control,c:Control,x:float,y:float,w:float,h:float):
	p.add_child(c)
	c.position=Vector2(x,y)
	c.size=Vector2(w,h)
	if not (c is BaseButton or c is LineEdit):
		c.mouse_filter=Control.MOUSE_FILTER_IGNORE

static func pic(p:Control,t:Texture2D,x:float,y:float,w:float,h:float)->TextureRect:
	var ic:=S.picture(0,0,0)
	ic.texture=t
	place(p,ic,x,y,w,h)
	return ic

static func label(p:Control,title:String,x:float,y:float,w:float,h:float,sz:int,col:=Color.WHITE)->Label:
	var l:=D.caption(title,sz,col)
	while sz>17 and l.get_theme_font("font").get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x>w-3:
		sz-=1
	l.add_theme_font_size_override("font_size",sz)
	l.clip_text=true
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	if col==Color.WHITE or col==GOLD:
		l.add_theme_constant_override("shadow_offset_y",3)
		l.add_theme_color_override("font_shadow_color",Color("#1c0f55aa"))
	place(p,l,x,y,w,h)
	return l

static func panel(p:Control,x:int,y:int,w:int,h:int,r:=36,mint:=false)->Control:
	var a:=Control.new()
	place(p,a,x,y,w,h)
	S.plate(a,mint,r)
	return a

static func button(p:Control,title:String,x:int,y:int,w:int,h:int,cb:Callable,mint:=true,sz:=38,icon:Texture2D=null)->Button:
	var b:=D.button("",mint,h,sz)
	b.accessibility_name=title
	place(p,b,x,y,w,h)
	if icon:
		var icon_size:=mini(h-12,sz+23)
		var tw:=minf(w-16-icon_size,Mol.font("b").get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x+10)
		var left:=(w-icon_size-tw-6)*.5
		var glyph:=pic(b,icon,left,(h-icon_size)*.5,icon_size,icon_size)
		if mint and icon==Mol.icon("share",true): glyph.modulate=Color("#10474a")
		label(b,title,left+icon_size+6,0,tw,h,sz,INK if mint else Color.WHITE)
	else:
		label(b,title,8,0,w-16,h,sz,INK if mint else Color.WHITE)
	if cb.is_valid(): b.pressed.connect(cb)
	return b

static func spark(p:Control,x:int,y:int,r:=15):
	var a:=Control.new()
	place(p,a,x,y,1,1)
	a.draw.connect(func():
		for k in 8: a.draw_circle(Vector2.ZERO,r+k*2,Color(1,.78,.54,.024),true,-1,true)
		var pts:=PackedVector2Array()
		for j in 8: pts.append(Vector2(r if j%2==0 else r*.36,0).rotated(j*PI/4)*Vector2(.82,1))
		a.draw_colored_polygon(pts,GOLD))

static func card(parent:Control,exit:Callable)->Control:
	var c:=panel(parent,20,32,640,848,65)
	if exit.is_valid():
		var x:=button(c,"",564,-13,82,82,exit,false)
		x.accessibility_name="닫기"
		x.z_index=3
		x.draw.connect(func():
			for i in [-1,1]:
				var d:=Vector2(14,i*14)
				x.draw_line(Vector2(41,41)-d,Vector2(41,41)+d,Color.WHITE,8,true)
				for sign_x in [-1,1]: x.draw_circle(Vector2(41,41)+sign_x*d,4,Color.WHITE,true,-1,true))
	return c

static func page(menus,tab:String,exit:=Callable())->Control:
	var v:VBoxContainer=menus._page(tab)
	var stage:=Control.new()
	stage.custom_minimum_size.y=890
	v.add_child(stage)
	var wrap:=Control.new()
	place(stage,wrap,0,0,680,890)
	stage.resized.connect(func(): wrap.position.x=(stage.size.x-680)*.5)
	return card(wrap,exit if exit.is_valid() else menus.close_sheet)

static func popup(menus,leave:=Callable())->Control:
	menus.close_sheet()
	var dim:=ColorRect.new()
	dim.color=Color("#070629ab")
	menus.ui.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.offset_left=-2000
	dim.offset_right=2000
	menus.sheet=dim
	menus.main.hud_blocks.append(dim)
	var wrap:=Control.new()
	place(dim,wrap,0,0,680,890)
	var fit:=func():
		var zoom:=minf(1.13,minf((dim.size.x-4000)/680.0,dim.size.y/940.0))
		wrap.scale=Vector2.ONE*zoom
		wrap.position=(dim.size-wrap.size*zoom)*.5+Vector2(0,dim.size.y*.032)
	dim.resized.connect(fit)
	fit.call()
	var c:=card(wrap,leave if leave.is_valid() else menus.close_sheet)
	c.pivot_offset=c.size*.5
	c.scale=Vector2.ONE*.94
	c.create_tween().tween_property(c,"scale",Vector2.ONE,.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return c

static func laurels(p:Control,y:int,gap:int):
	pic(p,R.icon(7),320-gap-70,y,70,76).flip_h=true
	pic(p,R.icon(7),320+gap,y,70,76)

static func shine(p:Control,x:int,y:int,w:int,h:int):
	var area:=Control.new()
	place(p,area,x,y,w,h)
	area.clip_contents=true
	R.rays(area)

static func badge(p:Control,title:String,x:int,y:int,w:int,h:int,fresh:bool):
	var a:=Panel.new()
	var style:=Mol.sb(Color("#ffd251" if fresh else "#c3a1ff"),Color("#fff3bc" if fresh else "#ebdbff"),h/2,Vector2.ZERO,3)
	style.shadow_color=Color("#ffaf42a0" if fresh else "#8b42ff77")
	style.shadow_size=10 if fresh else 5
	a.add_theme_stylebox_override("panel",style)
	place(p,a,x,y,w,h)
	label(a,title,2,0,w-4,h,43 if h>55 else 24,Color("#2b164f"))

static func popup_list(menus,title:String,back:Callable)->VBoxContainer:
	var c:=popup(menus,back)
	label(c,title,58,29,524,79,42)
	var v:=VBoxContainer.new()
	v.add_theme_constant_override("separation",13)
	place(c,v,30,114,580,700)
	menus._pass_later.call_deferred()
	return v
