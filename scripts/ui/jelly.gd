extends Control
## UI units follow the editable Figma page at 412 × 915.
const Layout = preload("res://scripts/ui/jelly_layout.gd")
const FONT = preload("res://assets/fonts/Jua-Regular.ttf")
const INK = Color("#302566")
const DARK = Color("#004854")
const ROOT = "res://assets/ui/jelly26/"
var canvas := Control.new()

func _ready():
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	canvas.mouse_filter = MOUSE_FILTER_IGNORE
	canvas.size = Vector2(412,915)
	add_child(canvas)
	resized.connect(fit)
	fit()

func fit():
	canvas.scale = Vector2.ONE * minf(size.x/412, size.y/915)
	canvas.position = (size - canvas.size * canvas.scale)/2

var sky: GradientTexture2D
func _draw():
	var g := Gradient.new()
	g.set_colors(PackedColorArray([Color("#111039"),Color("#282368"),Color("#462c98")]))
	g.offsets = PackedFloat32Array([0,0.5,1])
	sky = GradientTexture2D.new()
	var t := sky
	t.gradient = g
	t.fill_to = Vector2(0,1)
	t.height = 1024
	draw_texture_rect(t,Rect2(Vector2.ZERO,size),false)
	for a in Layout.STARS:
		draw_circle(canvas.position+canvas.scale*Vector2(a[0]+a[2]/2.0,a[1]+a[2]/2.0),a[2]*canvas.scale.x/2,Color(0.89,0.85,1,a[3]),true,-1,true)

static func place(p:Node, c:Control, x:float,y:float,w:float,h:float):
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(c)
	c.position = Vector2(x,y)
	c.size = Vector2(w,h)
	return c

static func art(p:Node,key:String,x:float,y:float,w:float,h:float) -> Control:
	var tex:Texture2D = load(ROOT+key+".png")
	if key in ["toolbar","field","slot","mint","violet","apricot","popup","disabled","selected","pressed","track","progress"]:
		var patch := NinePatchRect.new()
		patch.texture = tex
		var edge := 16 if key in ["track","progress"] else (64 if key == "popup" else (42 if w<=48 else 46))
		patch.patch_margin_left = edge+14
		patch.patch_margin_right = edge+14
		patch.patch_margin_top = edge+6
		patch.patch_margin_bottom = edge+22
		place(p,patch,x-7,y-3,(w+14)*2,(h+14)*2)
		patch.scale = Vector2.ONE * 0.5
		return patch
	var sprite := TextureRect.new()
	sprite.texture = tex
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if key in ["pause","switch_on","switch_off","gauge"]:
		return place(p,sprite,x-7,y-3,w+14,h+14)
	return place(p,sprite,x,y,w,h)

static func label(p:Node,txt:String,x:float,y:float,w:float,h:float,sz:int,col:=Color.WHITE) -> Label:
	var l := Label.new()
	l.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	l.add_theme_font_override("font",FONT)
	l.add_theme_color_override("font_color",col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	place(p,l,x,y,w,h)
	set_label(l,txt,sz)
	return l

static func set_label(l:Label,txt:String,sz:int):
	while sz > 10 and FONT.get_multiline_string_size(txt,HORIZONTAL_ALIGNMENT_CENTER,-1,sz).x > l.size.x-2:
		sz -= 1
	l.add_theme_font_size_override("font_size",sz)
	l.text = txt

static func hit(p:Node,txt:String,x:float,y:float,w:float,h:float,cb:Callable) -> Button:
	var b := Button.new()
	b.accessibility_name = txt
	for k in ["normal","hover","pressed","disabled","focus","hover_pressed"]:
		b.add_theme_stylebox_override(k,StyleBoxEmpty.new())
	place(p,b,x,y,w,h)
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.pivot_offset = b.size/2
	b.button_down.connect(func(): b.scale=Vector2.ONE*0.965; b.modulate=Color(0.88,0.88,0.94))
	b.button_up.connect(func(): b.scale=Vector2.ONE; b.modulate=Color.WHITE)
	b.pressed.connect(cb)
	return b

static func action(p:Node,txt:String,key:String,x:float,y:float,w:float,h:float,cb:Callable,sz:=23) -> Button:
	var b := hit(p,txt,x,y,w,h,cb)
	var normal := art(b,key,0,0,w,h)
	if key == "mint":
		var down := art(b,"pressed",0,0,w,h)
		down.hide()
		b.button_down.connect(func(): normal.hide(); down.show())
		b.button_up.connect(func(): normal.show(); down.hide())
	label(b,txt,0,0,w,h,sz,DARK if key=="mint" else (INK if key=="apricot" else Color.WHITE))
	return b

static func panel(p:Node,title:String,h:int) -> Control:
	var box := Control.new()
	place(p,box,31,round((915-h)*0.5),350,h)
	art(box,"popup",0,0,350,h)
	art(box,"violet",41,-24,268,58)
	label(box,title,41,-24,268,58,23)
	return box
