extends RefCounted
const Art=preload("res://scripts/ui/store_art.gd")
const BOX_IDS=["cat","bunny","bear","sprout","flower","ribbon","cloud","dot","king","tiger","night","berry","devil","santa","rainbow","gold","ghost","dragon","opal","starlight","crystal","holo"]
static var cache:Dictionary={}

static func texture(who:String)->Texture2D:
	var key:="t1"
	if who.begins_with("t:") and who.substr(2).to_int() in range(1,15):
		key="t%d"%who.substr(2).to_int()
	elif who.begins_with("b:") and (BOX_IDS.has(who.substr(2)) or ResourceLoader.exists("res://assets/ui/dex/%s.png" % who.substr(2))):
		key=who.substr(2)
	if not cache.has(key): cache[key]=load("res://assets/ui/dex/%s.png"%key)
	return cache[key]

static func pic(who:String,w:int,h:int)->TextureRect:
	var ic:=Art.picture(0,w,h)
	ic.texture=texture(who)
	return ic

static func caption(txt:String,sz:int,color:=Color.WHITE)->Label:
	var l:=Mol.lbl(txt,sz,color,"b")
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return l

## 카드 밖(섬 그림 바로 위)에 놓이는 안내 글: 밝은 판을 깔아서 지나가는 몰랑이·잠꼬대 「zZ」와 글이 안 섞이게
## (스위치 map_note, 끄면 글만 바로) [자동 결정 2026-12-19 06시]
static func map_note(v:Control,lines:Array)->void:
	if not (Engine.get_main_loop() as SceneTree).root.get_node("Save").feat("map_note",true):
		for l in lines: v.add_child(l)
		return
	var p:=PanelContainer.new()
	p.name="MapNote"
	p.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	p.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var sb:=StyleBoxFlat.new()
	sb.bg_color=Color("#f1f5fc",0.92)
	sb.set_corner_radius_all(26)
	sb.content_margin_left=26; sb.content_margin_right=26
	sb.content_margin_top=7; sb.content_margin_bottom=8
	p.add_theme_stylebox_override("panel",sb)
	var box:=VBoxContainer.new()
	box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation",2)
	p.add_child(box)
	for l in lines:
		l.mouse_filter=Control.MOUSE_FILTER_IGNORE      # 글 위를 끌어도 페이지가 스크롤되게
		box.add_child(l)
	v.add_child(p)

static func button(txt:String,on:bool,h:int,sz:int)->Button:
	var b:=Button.new()
	b.text=txt
	b.focus_mode=Control.FOCUS_NONE
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	Art.skin(b,on,not txt.is_empty())
	b.custom_minimum_size.y=h
	b.add_theme_font_size_override("font_size",sz)
	for state in ["normal","hover","pressed","focus","hover_pressed","disabled"]:
		var st:=b.get_theme_stylebox(state)
		st.content_margin_left=6
		st.content_margin_right=6
	return b

static func tabs(items:Array,current:String,cb:Callable,league:=false)->HBoxContainer:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",6 if league else 8)
	for item in items:
		var key:String=item[0]
		var on:=current==key
		var small:=items.size()>=4
		var b:=button(item[1],on,62 if small else 86,24 if small else (27 if league else 29))
		b.pressed.connect(cb.bind(key))
		row.add_child(b)
		if items.size()==2 or league:
			var icons:={"week":2,"daily":5,"num":11,"box":12}
			b.icon=Art.icon(icons[key]) if icons.has(key) else Mol.reward(3)
			b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_constant_override("icon_max_width",42 if league else 66)
			b.get_theme_stylebox("normal").content_margin_left=13
		if league:
			var icon_id:int={"week":12,"friends":8,"daily":9}[key]
			b.icon=null
			b.accessibility_name=item[1]
			b.text=""
			var pair:=HBoxContainer.new()
			pair.mouse_filter=Control.MOUSE_FILTER_IGNORE
			pair.alignment=BoxContainer.ALIGNMENT_CENTER
			b.add_child(pair)
			pair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			var glyph:=preload("res://scripts/ui/rank_art.gd").pic(icon_id,46,46)
			if on and key!="week": glyph.modulate=Color("#06534f")
			pair.add_child(glyph)
			pair.add_child(caption(item[1],28,Mol.MINT_TEXT if on else Color("#192942")))
			b.add_theme_constant_override("icon_max_width",44)
			b.add_theme_constant_override("h_separation",4)
			b.get_child(0).material.set_shader_parameter("radius",30.0)
			b.size_flags_stretch_ratio=1.0
			b.resized.connect(func(): b.pivot_offset=b.size/2)
			b.scale=Vector2.ONE*(.88 if on else 1.0)
			var tw:=b.create_tween().set_parallel()
			tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(b,"size_flags_stretch_ratio",1.19 if on else .97,.33)
			tw.tween_property(b,"scale",Vector2.ONE*(1.025 if on else .96),.33)
			if on:
				var mat:ShaderMaterial=b.get_child(0).material
				mat.set_shader_parameter("active",0.0)
				tw.tween_property(mat,"shader_parameter/active",1.0,.19)
	return row

static func tile(who:String,owned:bool,box:bool,badge:String)->Button:
	var b:=button("",false,111 if box else 138,20)
	var art:Control=b.get_child(0)
	art.material.set_shader_parameter("radius",28.0)
	var ic:=pic(who,0,0)
	b.add_child(ic)
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ic.offset_left=12
	ic.offset_right=-12
	ic.offset_top=12
	ic.offset_bottom=-12 if badge=="" else -33
	if not owned:
		var mask:=ShaderMaterial.new()
		mask.shader=Shader.new()
		mask.shader.code="shader_type canvas_item; void fragment(){COLOR=vec4(.61,.68,.77,COLOR.a);}"
		ic.material=mask
		b.disabled=true
		var lock:=Control.new()
		lock.mouse_filter=Control.MOUSE_FILTER_IGNORE
		b.add_child(lock)
		lock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lock.draw.connect(func():
			var c:=lock.size/2
			lock.draw_arc(c+Vector2(0,-4),8,PI,TAU,24,Mol.Cool.INK,4,true)
			var style:=Mol.sb(Color.WHITE,Color.WHITE,4,Vector2.ZERO,0)
			lock.draw_style_box(style,Rect2(c-Vector2(13,5),Vector2(26,20)))
			lock.draw_circle(c+Vector2(0,4),4,Color("#24194f")))
	if badge!="":
		var l:=caption(badge,20,Color("#ffe592") if badge.contains("▲") else Color.WHITE)
		b.add_child(l)
		l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		l.offset_top=-35
		l.offset_bottom=-5
	return b

static func podium(who:String,h:int)->Control:
	var stage:=preload("res://scripts/ui/boxmol_view.gd").Sparkle.new()
	stage.rare=2
	stage.soft=true
	stage.col=Color("#e7a5ff")
	stage.custom_minimum_size.y=h
	stage.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stage.draw.connect(func():
		stage.draw_set_transform(Vector2(stage.size.x*.5,stage.size.y-48),0,Vector2(1,.19))
		for i in 12:
			stage.draw_circle(Vector2.ZERO,215-i*4,Color(.65,.34,1,.08),true,-1,true)
		stage.draw_circle(Vector2.ZERO,180,Color("#efd4ff"),false,5,true)
		stage.draw_set_transform(Vector2.ZERO))
	var ic:=pic(who,0,0)
	stage.add_child(ic)
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ic.offset_left=94
	ic.offset_right=-94
	ic.offset_top=25
	ic.offset_bottom=-45
	return stage
