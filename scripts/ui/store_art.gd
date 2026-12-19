extends RefCounted
const Cool = preload("res://scripts/ui/cool.gd")

const SHEET = preload("res://assets/ui/jelly26/store.png")
const BOXES = [
	Rect2(37,54,247,228),Rect2(332,70,276,204),Rect2(642,55,275,227),Rect2(965,55,260,227),
	Rect2(66,372,202,213),Rect2(346,345,233,252),Rect2(687,350,191,241),Rect2(973,340,242,253),
	Rect2(23,666,270,244),Rect2(348,674,229,224),Rect2(645,660,270,246),Rect2(960,690,267,206),
	Rect2(18,950,293,275),Rect2(334,985,278,222),Rect2(641,955,278,268),Rect2(944,984,292,224)]
static var shader:Shader

static func icon(i:int) -> AtlasTexture:
	var t:=AtlasTexture.new()
	t.atlas=SHEET
	t.region=BOXES[i]
	t.filter_clip=true
	return t

static func plate(parent:Control, mint:=false, radius:=40.0, light:=false) -> ColorRect:
	if not shader:
		shader=Shader.new()
		shader.code="""
shader_type canvas_item;
uniform vec2 dims;
uniform float active;
uniform float light;
uniform float danger = 0.0;
uniform float lavender = 0.0;
uniform float radius;
uniform float raised = 0.;
void fragment(){
	vec2 h=dims*.5;
	float r=min(radius,min(h.x,h.y)-1.);
	vec2 q=abs((UV-.5)*dims)-h+r+2.;
	float d=length(max(q,vec2(0.)))+min(max(q.x,q.y),0.)-r;
	float y=UV.y;
	float rim=exp(min(d,0.)*.12);
	vec3 sheet=mix(vec3(.973,.985,1.),vec3(.843,.882,.93),y);
	vec3 ice=mix(vec3(.946,.966,.99),vec3(.788,.829,.88),y);
	vec3 mint=mix(vec3(.76,.97,.94),vec3(.46,.83,.78),y);
	vec3 c=mix(mix(sheet,ice,light),mint,active);
	c=mix(c,vec3(.84,.86,.95),lavender);
	c=mix(c,mix(vec3(1.,.89,.9),vec3(1.,.72,.78),y),danger);
	c+=vec3(.095)*rim+vec3(.085)*exp(-14.*y);
	c+=vec3(.19)*exp(-abs(d+1.8)*.9);
	c-=vec3(.08)*smoothstep(.88,1.,y);
	if (raised > .5) {
		float edge = max(fwidth(d), 1.);
		float bevel = smoothstep(-8., -2., d);
		c += vec3(.07,.095,.105) * (1.-smoothstep(.12,.55,y));
		c += vec3(.11) * exp(-abs(d+5.)*.36) * (1.-y);
		c -= vec3(.19,.16,.11) * bevel * smoothstep(.47,.95,y);
		c -= vec3(.085,.07,.04) * smoothstep(.84,.98,y);
		COLOR *= vec4(c,1.-smoothstep(-edge*.65,edge*.65,d));
	} else {
		COLOR *= vec4(c,1.-smoothstep(-1.4,.8,d));
	}
}"""
	var a:=ColorRect.new()
	a.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var m:=ShaderMaterial.new()
	m.shader=shader
	m.set_shader_parameter("active",float(mint))
	m.set_shader_parameter("radius",radius)
	m.set_shader_parameter("light",float(light))
	a.material=m
	parent.add_child(a)
	parent.move_child(a,0)
	a.resized.connect(func(): m.set_shader_parameter("dims",a.size))
	a.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.set_shader_parameter("dims",a.size)
	return a

## 홈의 눌리는 버튼만 위쪽 반사광과 아래쪽 두께를 줘요.
static func raised(parent:Control, radius:float, mint:=false) -> ColorRect:
	var face := plate(parent,mint,radius,true)
	face.material.set_shader_parameter("raised",1.0)
	return face

static func item_picture(key:String) -> TextureRect:
	var idx:int = {"shake":3,"hammer":4,"tilt":5}.get(key,-1)
	if idx >= 0: return shop_pic(idx,0,0)
	return picture({"undo":9,"x2":10}.get(key,11),0,0)

static func picture(i:int,w:float,h:float)->TextureRect:
	var t:=TextureRect.new()
	t.texture=icon(i)
	t.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size=Vector2(w,h)
	t.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return t

static func dock(b:Button,i:int,title:String)->Control:
	var a:=raised(b,36)
	var pic:=picture(i,0,0)
	a.add_child(pic)
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pic.offset_top=14
	pic.offset_bottom=-54
	pic.offset_left=13
	pic.offset_right=-13
	var l:=Mol.lbl(title,28,Cool.INK,"b")
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	a.add_child(l)
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top=-54
	l.offset_bottom=-6
	a.resized.connect(func(): a.pivot_offset=a.size/2)
	return a

static func skin(b:Button, mint:=true, light:=false):
	for state in ["normal","hover","pressed","focus","hover_pressed","disabled"]:
		var st:=StyleBoxEmpty.new()
		st.content_margin_left=22
		st.content_margin_right=22
		b.add_theme_stylebox_override(state,st)
	var bg:=plate(b,mint,34,light)
	bg.show_behind_parent=true
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color","font_disabled_color"]:
		b.add_theme_color_override(state,Cool.INK)
	b.add_theme_font_override("font",Mol.font("b"))
	b.add_theme_font_size_override("font_size",32)
	b.custom_minimum_size.y=86
	b.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.add_theme_constant_override("icon_max_width",54)
	b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("h_separation",9)
	b.button_down.connect(func(): bg.modulate=Color(.82,.86,.93))
	b.button_up.connect(func(): bg.modulate=Color.WHITE)

static func panel(height:int)->PanelContainer:
	var p:=PanelContainer.new()
	var st:=StyleBoxEmpty.new()
	for side in 4: st.set_content_margin(side,18)
	p.add_theme_stylebox_override("panel",st)
	p.custom_minimum_size.y=height
	p.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var layer:=Control.new()
	layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	p.add_child(layer)
	var bg:=plate(layer,false,44)
	bg.offset_left=-18
	bg.offset_right=18
	bg.offset_top=-18
	bg.offset_bottom=18
	return p

# Keep the price glyph and live amount together even on multiline chest buttons.
static func price(b:Button, font_size:int, image_size:int,prefix:=""):
	var lines:=b.text.split("\n")
	b.accessibility_name=b.text
	var col:=VBoxContainer.new()
	col.mouse_filter=Control.MOUSE_FILTER_IGNORE
	col.alignment=BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation",0)
	b.add_child(col)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if lines.size()>1:
		var amount:=Mol.lbl(lines[0],font_size,Color("#032027"),"b")
		amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		amount.mouse_filter=Control.MOUSE_FILTER_IGNORE
		col.add_child(amount)
	var row:=HBoxContainer.new()
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.alignment=BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",9)
	col.add_child(row)
	if prefix!="":
		var qty:=Mol.lbl(prefix,font_size,Color("#032027"),"b")
		qty.mouse_filter=Control.MOUSE_FILTER_IGNORE
		row.add_child(qty)
		b.accessibility_name=prefix+" 젤리 "+b.accessibility_name
	var ic:=picture(11,image_size,image_size*.76)
	ic.texture=b.icon
	row.add_child(ic)
	var label:=Mol.lbl(lines[-1],font_size,Color("#032027"),"b")
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	b.text=""
	b.icon=null

static func lock_badge(p:PanelContainer):
	var layer:=Control.new()
	layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	p.add_child(layer)
	layer.draw.connect(func():
		var center:=Vector2(layer.size.x-20,25)
		var bright:=Cool.SUB
		layer.draw_arc(center+Vector2(0,-6),12,PI,TAU,32,bright,6,true)
		var box:=StyleBoxFlat.new()
		box.bg_color=bright
		box.set_corner_radius_all(6)
		layer.draw_style_box(box,Rect2(center-Vector2(19,7),Vector2(38,30)))
		layer.draw_circle(center+Vector2(0,5),5,Cool.ICE,true,-1,true)
		layer.draw_line(center+Vector2(0,5),center+Vector2(0,16),Cool.ICE,5,true))

static func shop_texture(i:int)->AtlasTexture:
	var tex:=AtlasTexture.new()
	tex.atlas=preload("res://assets/ui/jelly26/shop2.png")
	tex.region=Rect2((i%3)*418+5,floori(i/3.0)*418+5,408,408)
	tex.filter_clip=true
	return tex

static func shop_pic(i:int,w:float,h:float)->TextureRect:
	var pic:=picture(0,w,h)
	pic.texture=shop_texture(i)
	return pic
