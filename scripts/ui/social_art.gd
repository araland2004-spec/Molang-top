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
	l.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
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
	var chevron:=title.ends_with("›")
	if chevron: title=title.trim_suffix("›").strip_edges()
	b.accessibility_name=title
	place(p,b,x,y,w,h)
	if chevron:
		var arrow:=Control.new()
		place(b,arrow,w-56,(h-38)*.5,38,38)
		arrow.draw.connect(func():
			var pts:=PackedVector2Array([Vector2(9,3),Vector2(25,19),Vector2(9,35)])
			arrow.draw_polyline(pts,Color.WHITE,6,true)
			for point in pts: arrow.draw_circle(point,3,Color.WHITE,true,-1,true))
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
		a.draw_colored_polygon(pts,GOLD)
		pts.append(pts[0])
		a.draw_polyline(pts,GOLD,1.1,true))

static func card(parent:Control,exit:Callable,height:=848)->Control:
	var c:=panel(parent,20,32,640,height,65)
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

static func popup(menus,leave:=Callable(),height:=848,closable:=true)->Control:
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
	place(dim,wrap,0,0,680,height+42)
	var fit:=func():
		var available:=dim.size.y*float(dim.get_meta("visible_fraction",1.0))
		var cap:=1.13
		var usable_width:=dim.size.x-4000.0
		if dim.has_meta("name_input"):
			# 짧은 화면에서 저장·취소 버튼의 터치 영역을 가능한 한 48px 이상 확보.
			var view:=dim.get_viewport_rect().size
			var pixels:=float(dim.get_window().size.y)
			if OS.has_feature("web"):
				pixels=float(JavaScriptBridge.eval("window.innerHeight"))
			cap=maxf(cap,.48*view.y/maxf(1.0,pixels))
			usable_width=view.x
		var zoom:=minf(cap,minf(usable_width/680.0,available/(height+92.0)))
		wrap.scale=Vector2.ONE*zoom
		wrap.position=(Vector2(dim.size.x,available)-wrap.size*zoom)*.5+Vector2(0,minf(available*.032,(available-wrap.size.y*zoom)*.35))
	dim.resized.connect(fit)
	dim.set_meta("refit",fit)
	fit.call()
	var c:=card(wrap,(leave if leave.is_valid() else menus.close_sheet) if closable else Callable(),height)
	c.pivot_offset=c.size*.5
	c.scale=Vector2.ONE*.94
	c.create_tween().tween_property(c,"scale",Vector2.ONE,.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return c

# 웹 키보드는 캔버스 크기를 유지한 채 화면 일부만 가릴 수 있다.
static func follow_keyboard(card_node:Control,edit:LineEdit):
	var dim:=card_node.get_parent().get_parent() as Control
	dim.set_meta("name_input",true)
	var initial_fit:Callable=dim.get_meta("refit")
	initial_fit.call()
	# 화면 회전으로 창의 실제 픽셀만 변해도 다시 계산한다.
	var after_resize:=func():
		if is_instance_valid(edit) and edit.is_inside_tree(): initial_fit.call()
	edit.get_viewport().size_changed.connect(after_resize,CONNECT_DEFERRED)
	edit.tree_exiting.connect(func(): edit.get_viewport().size_changed.disconnect(after_resize))
	var timer:=Timer.new()
	timer.wait_time=.12
	edit.add_child(timer)
	var adjust:=func():
		var fraction:=1.0
		if edit.has_focus():
			if OS.has_feature("web"):
				fraction=float(JavaScriptBridge.eval("window.visualViewport ? Math.min(1, (window.visualViewport.height + window.visualViewport.offsetTop) / Math.max(1,window.innerHeight)) : 1"))
			elif DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
				fraction-=float(DisplayServer.virtual_keyboard_get_height())/maxf(1.0,edit.get_window().size.y)
		fraction=clampf(fraction,.28,1.0)
		if absf(fraction-float(dim.get_meta("visible_fraction",1.0)))>.002:
			dim.set_meta("visible_fraction",fraction)
			var refit:Callable=dim.get_meta("refit")
			refit.call()
	timer.timeout.connect(adjust)
	edit.focus_entered.connect(func(): timer.start())
	edit.focus_exited.connect(func():
		timer.stop()
		adjust.call())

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

const TOOLS=preload("res://assets/ui/jelly26/popup_icons.png")
const REGIONS=[
	Rect2(55,50,332,349),Rect2(433,49,365,351),Rect2(851,48,364,353),
	Rect2(42,464,322,327),Rect2(405,446,411,361),Rect2(840,462,373,338),
	Rect2(36,851,366,367),Rect2(450,848,355,370),Rect2(866,867,350,354)]

static func glyph(i:int)->AtlasTexture:
	var t:=AtlasTexture.new()
	t.atlas=TOOLS
	t.region=REGIONS[i]
	t.filter_clip=true
	return t

static func option(c:Control,y:int,ic:int,title:String,cb:Callable)->Button:
	var b:=button(c,"",32,y,576,87,cb,false)
	b.accessibility_name=title
	pic(b,glyph(ic) if ic>=0 else tex(8),30,9,69,69)
	label(b,title,120,0,390,87,35).horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	if ic==3: return b
	b.draw.connect(func():
		b.draw_polyline(PackedVector2Array([Vector2(514,28),Vector2(530,44),Vector2(514,60)]),Color.WHITE,6,true))
	return b

static func sound_row(c:Control,y:int,ic:int,title:String,on:bool,toggle:Callable,key:="",changed:=Callable()):
	var a:=panel(c,32,y,576,90 if key=="" else 154,42)
	pic(a,glyph(ic),28,8,70,70)
	label(a,title,121,0,300,85,36).horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	var b:=button(a,"",438,13,112,60,toggle,on)
	b.accessibility_name=title+(" 켜짐" if on else " 꺼짐")
	var knob:=Panel.new()
	knob.add_theme_stylebox_override("panel",Mol.sb(Color.WHITE,Color("#e3dfff"),26,Vector2.ZERO,2))
	place(b,knob,57 if on else 5,5,50,50)
	if key=="": return
	var s:=HSlider.new()
	s.accessibility_name=title+" 크기"
	var percent:=label(a,"",321,0,108,85,27,MINT)
	percent.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	s.max_value=100
	s.value=round(100*(Snd.vol_bgm() if key=="vol_bgm" else Snd.vol_sfx()))
	for state in ["slider","grabber_area","grabber_area_highlight"]:
		s.add_theme_stylebox_override(state,Mol.sb(Color("#564293" if state=="slider" else "#26f5bf"),Color("#ad94ef" if state=="slider" else "#baffec"),12,Vector2(8,11),2))
	place(a,s,45,80,476,62)
	s.mouse_filter=Control.MOUSE_FILTER_STOP
	var thumb:=Panel.new()
	var thumb_style:=Mol.sb(Color("#fffaff"),Color("#d9d5ff"),20,Vector2.ZERO,2)
	thumb_style.shadow_color=Color("#19084385")
	thumb_style.shadow_size=5
	thumb_style.shadow_offset=Vector2(0,3)
	thumb.add_theme_stylebox_override("panel",thumb_style)
	place(s,thumb,0,6,36,50)
	var paint:=func(value:float):
		percent.text="%d%%"%roundi(value)
		thumb.position.x=roundf((s.size.x-16)*value/100.0)-10
	s.value_changed.connect(paint)
	paint.call(s.value)
	s.value_changed.connect(func(v):
		Save.d[key]=v/100.0
		if key=="vol_bgm": Bgm.apply_volume()
		Save.save())
	s.drag_ended.connect(func(moved):
		if moved and changed.is_valid(): changed.call())

static func frame(container:PanelContainer,pad:Vector2,radius:float):
	var empty:=StyleBoxEmpty.new()
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		empty.set_content_margin(side,pad.x if side in [SIDE_LEFT,SIDE_RIGHT] else pad.y)
	container.add_theme_stylebox_override("panel",empty)
	var layer:=Control.new()
	layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	container.add_child(layer)
	layer.show_behind_parent=true
	var surface:=S.plate(layer,false,radius)
	surface.offset_left=-pad.x
	surface.offset_top=-pad.y
	surface.offset_right=pad.x
	surface.offset_bottom=pad.y
