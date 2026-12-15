extends RefCounted
const Store=preload("res://scripts/ui/store_art.gd")
const Atlas=preload("res://assets/ui/jelly26/ranks.png")

static func icon(i:int)->AtlasTexture:
	var t:=AtlasTexture.new()
	t.atlas=Atlas
	var box:=Rect2((i%4)*313.5,floori(i/4.0)*313.5,313.5,313.5)
	t.region=box.grow(-10 if i>=12 else -22)
	t.filter_clip=true
	return t

static func pic(i:int,w:int,h:int)->TextureRect:
	var a:=Store.picture(0,w,h)
	a.texture=icon(i)
	return a

static func action(title:String,id:int)->Button:
	var b:=Button.new()
	b.accessibility_name=title
	Store.skin(b)
	b.custom_minimum_size=Vector2(488,102)
	b.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	var row:=HBoxContainer.new()
	row.alignment=BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",14)
	b.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_child(pic(id,70,68))
	var label:=Mol.lbl(title,42,Color("#06292b"),"b")
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	return b

static func rays(area:Control):
	var art:=Control.new()
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	area.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.draw.connect(func():
		var pos:=art.size*Vector2(.5,.58)
		for i in 16:
			var angle:=i*TAU/16
			var pts:=PackedVector2Array([pos,pos+Vector2(205,0).rotated(angle),pos+Vector2(205,0).rotated(angle+.19)])
			art.draw_polygon(pts,PackedColorArray([Color(1,.84,.57,.36),Color(1,.82,.81,0),Color(1,.82,.81,0)]))
		for d in [Vector2(.07,.35),Vector2(.2,.12),Vector2(.76,.16),Vector2(.9,.48),Vector2(.1,.65),Vector2(.95,.22)]:
			var points:=PackedVector2Array()
			for j in 8: points.append(art.size*d+Vector2(11 if j%2==0 else 3,0).rotated(j*PI/4)*Vector2(1,1.4))
			art.draw_colored_polygon(points,Color("#fff8df")))

static func pedestal(n:int)->Control:
	var p:=Control.new()
	var base:Color=[Color("#ffad18"),Color("#8893ce"),Color("#cb6444")][n-1]
	p.custom_minimum_size=Vector2(158,[104,78,68][n-1])
	p.draw.connect(func():
		var style:=StyleBoxFlat.new()
		style.set_corner_radius_all(14)
		style.set_border_width_all(2)
		style.border_color=base.lightened(.55)
		style.shadow_size=7
		style.shadow_offset=Vector2(0,5)
		style.shadow_color=Color(0,0,0,.32)
		style.bg_color=base
		p.draw_style_box(style,Rect2(Vector2.ZERO,p.size))
		for side in [0.23,0.9]:
			var x:float=p.size.x*side
			var width:=29.0 if side<0.5 else 12.0
			for sign_x in [-1,1]:
				var x2:float=x+sign_x*width
				var y:=p.size.y-5
				var light:=Color(1,1,.88,.38)
				var edge:=Color(1,1,.88,0)
				p.draw_polygon(PackedVector2Array([Vector2(x,6),Vector2(x2,6),Vector2(x2,y),Vector2(x,y)]),PackedColorArray([light,edge,edge,light]))
		p.draw_set_transform(Vector2(p.size.x/2,6),0,Vector2(1,.10))
		p.draw_circle(Vector2.ZERO,p.size.x*.48,base.lightened(.66),true,-1,true))
	var label:=Mol.lbl(str(n),62,Color.WHITE,"b")
	label.add_theme_color_override("font_outline_color",base.darkened(.38))
	label.add_theme_constant_override("outline_size",5)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	p.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return p
