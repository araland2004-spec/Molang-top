extends Node2D
## Render in the same units as the simulation. Static glass only redraws when the map changes.
var rim:=1.0
var width := 0.0
var height := 0.0
var cut := -1.0
var levels:=Vector2(-1,-1)
var sensor:=0.0
var safe_mode:=false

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
	var outer := contour(11)
	var inner := contour(0)
	var pts := inner.slice(0,8)
	var colors := PackedColorArray()
	for p in pts: colors.append(Color("#0d0c38").lerp(Color("#29206c"),p.y/height))
	draw_polygon(pts,colors)
	draw_polyline(contour(7),Color("#ae97ff",0.18),17*rim,true)
	draw_polyline(contour(5),Color("#3e338b"),10*rim,true)
	for j in 8:
		var hi := Color(["#dfdbff","#9382fa","#b2a6ff","#7568d2","#e3dfff","#9985fa","#cebcff","#f5f1ff"][j])
		var face := PackedVector2Array([outer[j],outer[j+1],inner[j+1],inner[j]])
		draw_polygon(face,PackedColorArray([hi,hi.darkened(0.12),Color("#504694"),Color("#7566c9")]))
		draw_line(outer[j],inner[j],Color.WHITE,0.65,true)
	for layer in [[10.8,"#eeeaff",1.2],[9.2,"#bfbaff",1.0],[4.0,"#9183df",1.4],[0.3,"#d9d4ff",0.85]]:
		draw_polyline(contour(layer[0]),Color(layer[1]),layer[2]*rim,true)

	for i in 2:
		meter(self,-5.0 if i==0 else width+5.0,sensor,levels[i],safe_mode)

## Clipped ellipse matches x²/a² + y²/b² = 1 after the membrane travels into the wall.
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
	capsule(n,x,y,10,39,Color("#dbd4ff"))
	capsule(n,x,y,9,39,Color("#7964c7"))
	capsule(n,x,y,7.4,39,Color("#100e36"))
	capsule(n,x,y,5.4,38,Color("#302454"))
	for j in 3:
		var cy:=y+28-j*28
		var col:=Color("#4ffbd1") if safe else Color(["#ff385b","#ff842a","#ffe34b"][j])
		var f:=clampf(value*3-j,0,1)
		capsule(n,x,cy,4.65,8.2,col.darkened(0.12 if f==0 else 0.04))
		if f>0:
			capsule(n,x,cy+8.2*(1-f),4.6,8.2*f,col.lightened(0.25))
		capsule(n,x-1.65,cy-2,0.9,6,Color(1,1,1,0.70))
	if value>0.01:
		var line:=y+40-80*value
		n.draw_line(Vector2(x-6,line),Vector2(x+6,line),Color.WHITE,1.6,true)
