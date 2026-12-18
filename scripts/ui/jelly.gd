extends Control
## UI units follow the editable Figma page at 412 × 915.
const Layout = preload("res://scripts/ui/jelly_layout.gd")
const FONT = preload("res://assets/fonts/Jua-Regular.ttf")
static var symbol_font: Font
const INK = Color("#302566")
const DARK = Color("#004854")
const ROOT = "res://assets/ui/jelly26/"
var canvas := Control.new()

func _ready():
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if not symbol_font:
		var fallback := FontVariation.new()
		fallback.base_font=FONT
		fallback.fallbacks=[preload("res://assets/fonts/Poppins-Regular.ttf"),preload("res://assets/fonts/NotoSansKR-Medium-ui.otf")]
		symbol_font=fallback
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
	queue_redraw()

var sky: GradientTexture2D
var sky_cols := ["#edf2f7","#d6e0eb","#b6c7dc"]
func _draw():
	var g := Gradient.new()
	g.set_colors(PackedColorArray([Color(sky_cols[0]),Color(sky_cols[1]),Color(sky_cols[2])]))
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
	l.add_theme_font_override("font",symbol_font if symbol_font else FONT)
	l.add_theme_color_override("font_color",Mol.Cool.ink(col))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	place(p,l,x,y,w,h)
	set_label(l,txt,sz)
	return l

static func set_label(l:Label,txt:String,sz:int):
	# 글자 폭은 그 글자가 실제로 쓰는 글꼴로 재요 (게임 화면을 한 번 다녀오면 symbol_font(대체 글꼴 포함)로 바뀌어
	# 「」·같은 글자가 더 넓게 그려지는데 Jua 로만 재서 홈 위 줄 「타이틀 · 리그」 끝이 잘렸음 · 야간 QA 2026-12-12)
	var f:Font = l.get_theme_font("font") if l.has_theme_font_override("font") else FONT
	while sz > 10 and f.get_multiline_string_size(txt,HORIZONTAL_ALIGNMENT_CENTER,-1,sz).x > l.size.x-2:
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
	var sheet:=Panel.new()
	var style:=StyleBoxFlat.new()
	style.bg_color=Mol.Cool.SHEET
	style.border_color=Color.WHITE
	style.set_border_width_all(2)
	style.set_corner_radius_all(24)
	style.shadow_color=Color("#0b042e",0.52)
	style.shadow_size=10
	style.shadow_offset=Vector2(0,5)
	sheet.add_theme_stylebox_override("panel",style)
	place(box,sheet,0,0,350,h)
	var head:=Panel.new()
	head.add_theme_stylebox_override("panel",Mol.Cool.surface(22))
	place(box,head,41,-24,268,58)
	label(box,title,41,-24,268,58,23)
	return box


class Orb extends Control:
	var help_mark:=true
	func _draw():
		var c:=size*0.5
		var r:=minf(c.x,c.y)-2
		draw_circle(c+Vector2(0,2),r+1,Color("#29205f"),true,-1,true)
		draw_circle(c,r,Color("#e6dcff"),true,-1,true)
		for j in 20:
			var t:=j/20.0
			draw_circle(c-Vector2(0,7*t),(r-1)*(1-t),Color("#5741b2").lerp(Color("#b4a6ff"),t),true,-1,true)
		draw_arc(c,r-3,3.75,5.28,24,Color(1,1,1,0.70),1.4,true)

		if help_mark:
			var path:=PackedVector2Array()
			for j in 25:
				var t:=lerpf(PI*1.04,TAU+1.12,j/24.0)
				path.append(c+Vector2(6*cos(t),5.6*sin(t)-5))
			path.append(c+Vector2(0,2))
			path.append(c+Vector2(0,4))
			draw_polyline(path,Color.WHITE,3.5,true)
			draw_circle(path[0],1.75,Color.WHITE,true,-1,true)
			draw_circle(path[-1],1.75,Color.WHITE,true,-1,true)
			draw_circle(c+Vector2(0,10),2.25,Color.WHITE,true,-1,true)
		else:
			for sign_ in [-1,1]:
				var v:=Vector2(6,6*sign_)
				draw_line(c-v,c+v,Color.WHITE,3.4,true)

static func round_button(p:Node,description:String,mark:String,x:float,y:float,cb:Callable):
	var b:=hit(p,description,x-5,y-5,58,58,cb)
	var orb:=Orb.new()
	orb.help_mark=mark=="?"
	place(b,orb,5,5,48,48)
	return b
