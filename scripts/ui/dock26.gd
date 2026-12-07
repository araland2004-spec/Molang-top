extends Control
## 아래 탭 4칸: 홈 · 도감 · 랭킹 · 상점 (디렉터 시안 2026-12-08, 홈과 페이지에서 같이 써요).
## 고른 탭은 민트색으로 조금 커지고 나머지는 살짝 작아지며 뽀잉 튀어요. 그림은 home_atlas.png (tools/make_home_atlas.py).
const Home = preload("res://scripts/ui/island_home.gd")
const UI = preload("res://scripts/ui/jelly.gd")
## 이름: [x, y, w, h] (시안 자리) — 다른 상태 그림은 아틀라스 y 460 줄에 있어요
const TILES := {"home":[10,1576,216,254],"dex":[226,1584,201,240],"rank":[428,1584,201,240],"shop":[630,1584,200,240]}
const ALT_DY := 460-1582
const BIG := 1.07
var main
var col := Control.new()
var btns := {}
var tab := "?"

func setup(m):
	main=m
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_IGNORE
	UI.place(self,col,0,0,Home.W,Home.H)
	for k in TILES:
		var t:Array=TILES[k]
		var b:=Button.new()
		b.accessibility_name={"home":"홈","dex":"도감","rank":"랭킹","shop":"상점"}[k]
		b.focus_mode=Control.FOCUS_NONE
		for st in ["normal","hover","pressed","disabled","focus","hover_pressed"]:
			b.add_theme_stylebox_override(st,StyleBoxEmpty.new())
		UI.place(col,b,t[0],t[1],t[2],t[3])
		b.mouse_filter=MOUSE_FILTER_STOP
		b.pivot_offset=Vector2(t[2]*0.5,t[3]*0.86)
		var sz:=Vector2(t[2],t[3])
		var a:=Home.part(b,Rect2(t[0],t[1],t[2],t[3]),Vector2.ZERO,sz)
		var c:=Home.part(b,Rect2(t[0],t[1]+ALT_DY,t[2],t[3]),Vector2.ZERO,sz)
		# 시안 그림은 홈 = 민트(고른 탭), 나머지 = 보라
		btns[k]={"b":b,"on":a if k=="home" else c,"off":c if k=="home" else a,"tw":null}
		b.pressed.connect(_press.bind(k))
	resized.connect(_fit)
	_fit()
	set_tab("",false)

func _fit():
	var f:=Home.fit_of(size)
	col.scale=Vector2.ONE*f[0]
	col.position=f[1]

## 탭 위쪽 y (화면 좌표) — 페이지가 여기까지만 내려오게
func top_y() -> float:
	return col.position.y+1576*col.scale.y

func _press(k:String):
	Snd.sfx("ui_tab")
	if k==tab:
		_bounce(k,true)
		return
	match k:
		"home": main.menus.close_sheet()
		"dex": main.menus.open_dex()
		"rank": main.menus.open_rank()
		"shop": main._open_shop()

## 지금 탭 표시 ("" = 홈, 퀘스트처럼 탭이 없는 페이지면 아무것도 안 고름)
func set_tab(t:String,animate:=true):
	var k2:="home" if t=="" else t
	if k2==tab: return
	tab=k2
	for k in btns:
		var e:Dictionary=btns[k]
		var on:bool=k==tab
		e["on"].visible=on
		e["off"].visible=not on
		_bounce(k,animate)

func _scale_for(k:String) -> float:
	var on:bool=k==tab
	if k=="home": return 1.0 if on else 1.0/BIG
	return BIG if on else 0.96

func _bounce(k:String,animate:bool):
	var e:Dictionary=btns[k]
	var b:Button=e["b"]
	var want:=Vector2.ONE*_scale_for(k)
	if e["tw"]: e["tw"].kill()
	if not animate or not is_inside_tree():
		b.scale=want
		return
	var on:bool=k==tab
	var tw:=b.create_tween()
	e["tw"]=tw
	# 꾹 눌렸다가(납작) → 통 튀어 오르며 출렁
	tw.tween_property(b,"scale",want*(Vector2(1.12,0.84) if on else Vector2(0.95,1.03)),0.07)
	tw.tween_property(b,"scale",want,0.62 if on else 0.42).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
