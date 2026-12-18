extends Node2D
## Render in the same units as the simulation. Static glass only redraws when the map changes.
var rim:=1.0
var width := 0.0
var height := 0.0
var cut := -1.0
var levels:=Vector2(-1,-1)
var sensor:=0.0
var safe_mode:=false
var theme:=""      # 플레이 화면 (scripts/ui/skin_art.gd BOARD, "" = 기본)
const SkinArt=preload("res://scripts/ui/skin_art.gd")

func sync(c):
	configure(c.W,c.H,c.chamfer)
	var v:=Vector2(c.gauge[0],c.gauge[1])
	if v!=levels or sensor!=c.sensor_y or safe_mode!=(c.shake_safe>0):
		levels=v
		sensor=c.sensor_y
		safe_mode=c.shake_safe>0
		queue_redraw()


func configure(w:float,h:float,c:float):
	if width==w and height==h and cut==c: return
	width=w
	height=h
	cut=c
	queue_redraw()

func contour(d:float) -> PackedVector2Array:
	d*=rim
	var a := 12.0 - d*0.41421356
	var b := cut - d*0.41421356
	var w := width
	var h := height
	return PackedVector2Array([Vector2(a,-d),Vector2(w-a,-d),Vector2(w+d,a),Vector2(w+d,h-b),
		Vector2(w-b,h+d),Vector2(b,h+d),Vector2(-d,h-b),Vector2(-d,a),Vector2(a,-d)])

func _draw():
	if cut<0: return
	var inner := contour(0)
	var pts := inner.slice(0,8)
	if theme == "":
		draw_colored_polygon(pts, Color("#05070e"))
		draw_polyline(inner,Color("#384159"),2.2*rim,true)
		for i in 2:
			var level := clampf(levels[i],0.0,1.0)
			var direction := 1.0 if i == 0 else -1.0
			var center := Vector2(width * i, sensor)
			var hue := Color("#6beda9") if safe_mode else Color("#9e94ef").lerp(Color("#ff526e"),level)
			var arch := PackedVector2Array()
			for j in 33:
				var angle := acos(10.0*level/21.0) * (float(j)/16.0 - 1.0)
				arch.append(center + Vector2(direction * maxf(0.0,21.0*cos(angle)-10.0*level),(32.0 + 4.0*sin(level*PI))*sin(angle)))
			draw_colored_polygon(arch,hue.darkened(0.56))
			draw_polyline(arch,hue,1.6,true)
			capsule(self,center.x,sensor,3.4,37,Color("#3b425e"))
			if level > 0.0: capsule(self,center.x,sensor+37.0*(1.0-level),3.4,37.0*level,hue)
		return
	var colors := PackedColorArray()
	var look:=SkinArt.board(theme)
	for p in pts: colors.append(Color(look["top"]).lerp(Color(look["bot"]),p.y/height))
	draw_polygon(pts,colors)
	if theme!="": SkinArt.decor(self,theme,width,height,cut)
	# Keep the membrane behind the continuous glass edge and the meter.
	for i in 2:
		var pressure:=clampf(levels[i],0.0,1.0)
		var bulge:=sin(pressure*PI)
		dome(self,0 if i==0 else width,sensor,1 if i==0 else -1,
			21.0,32.0+4*bulge,10.0*pressure,safe_mode)
	draw_polyline(inner,Color(look["line"]),1.65*rim,true)
	for i in 2:
		meter(self,0 if i==0 else width,sensor,levels[i],safe_mode)

static func dome(n:Node2D,x:float,y:float,side:float,a:float,b:float,travel:float,safe:bool):
	if travel>=a: return
	var angle:=acos(clampf(travel/a,0,1))
	var edge:=PackedVector2Array()
	var colors:=PackedColorArray()
	var base:=Color("#42efcc") if safe else Color("#9d84ff").lerp(Color("#ff699a"),travel/a)
	for j in 33:
		var t:float=lerpf(-angle,angle,j/32.0)
		edge.append(Vector2(x+side*(cos(t)*a-travel),y+b*sin(t)))
		colors.append(base.lightened(0.24-0.26*sin(t)))
	var center:=Vector2(x,y)

	for j in 32:
		n.draw_polygon(PackedVector2Array([center,edge[j],edge[j+1]]),PackedColorArray([base.darkened(0.46),colors[j],colors[j+1]]))
	n.draw_polyline(edge,Color("#f0eaff"),0.95,true)
	if a-travel>5:
		var glint:=edge.slice(5,11)
		for j in glint.size(): glint[j].x-=side*2.8
		n.draw_polyline(glint,Color(1,1,1,0.9),2.1,true)
		n.draw_circle(glint[-1],1.05,Color.WHITE,true,-1,true)

static func capsule(n:Node2D,x:float,y:float,r:float,span:float,col:Color):
	n.draw_line(Vector2(x,y-span),Vector2(x,y+span),col,2*r,true)
	for sign_ in [-1.0,1.0]:
		n.draw_circle(Vector2(x,y+span*sign_),r,col,true,-1,true)

static func meter(n:Node2D,x:float,y:float,value:float,safe:bool):
	capsule(n,x,y,6.2,40,Color("#e6dfff"))
	capsule(n,x,y,4.9,40,Color("#637994"))
	var fill:=clampf(value,0.0,1.0)
	if fill<=0: return
	var low:=Color("#4efadc") if safe else Color("#ffec72")
	var high:=Color("#54c6ff") if safe else Color("#ff5757")
	var bottom:=y+40.0
	var top:=bottom-80.0*fill
	var cap:=low.lerp(high,fill)
	n.draw_polygon(PackedVector2Array([Vector2(x-4.7,bottom),Vector2(x+4.7,bottom),
		Vector2(x+4.7,top),Vector2(x-4.7,top)]),PackedColorArray([low,low,cap,cap]))
	for cy in [top,bottom]:
		n.draw_circle(Vector2(x,cy),4.7,cap if cy==top else low,true,-1,true)
