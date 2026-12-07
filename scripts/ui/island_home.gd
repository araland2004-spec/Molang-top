extends Control
## 홈 화면 (디렉터 시안 2026-12-08). 그림 좌표는 841 × 1870 — 리소스는 tools/make_home_atlas.py 가 시안에서 오려 만들어요.
## 위: 젤리·보석·공유·친구·설정 → 프로필 + 퀘스트 / 가운데: 3D 섬 / 아래: 젤리 모으기·오늘의 판·스테이지·무한 모드.
## 아래 탭(홈·도감·랭킹·상점)은 scripts/ui/dock26.gd (페이지에서도 같이 써요). 배경은 버튼 사이로 하늘이 이어져 보여요.
const UI = preload("res://scripts/ui/jelly.gd")
const ATLAS = preload("res://assets/ui/jelly26/home_atlas.png")
const W := 841.0
const H := 1870.0
var main
var col := Control.new()
var title:Label
var sub:Label
var jelly:Label
var gems:Label
var stage:Label
var daily:Label
var daily_state:Label
var farm:Button
var farm_state:Label
var dot:Control


static func part(parent:Control,r:Rect2,pos:Vector2,dimensions:Vector2) -> TextureRect:
	var a:=AtlasTexture.new()
	a.atlas=ATLAS
	a.region=r
	a.filter_clip=true
	var img:=TextureRect.new()
	img.texture=a
	img.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	UI.place(parent,img,pos.x,pos.y,dimensions.x,dimensions.y)
	return img

## 화면 비율에 맞춰 841 × 1870 그림을 놓는 배율과 자리 (dock26 도 같은 값을 써요)
static func fit_of(sz:Vector2) -> Array:
	var ratio:=sz.x/maxf(sz.y,1)
	var gutter:=8.0 if ratio<0.49 else (16.0 if ratio<0.7 else 28.0)
	var k:=minf(sz.x/(W+2*gutter),sz.y/(H+2*gutter))
	return [k,(sz-Vector2(W,H)*k)*0.5]

func button(txt:String,x:int,y:int,w:int,h:int,cb:Callable) -> Button:
	var b:=UI.hit(col,txt,x,y,w,h,cb)
	part(b,Rect2(x,y,w,h),Vector2.ZERO,Vector2(w,h))
	return b

## 버튼 안 글자 (자리 = 화면 좌표, 리소스에서 그 자리는 이미 비워 둠)
func value(b:Button,x0:int,x1:int,y0:int,y1:int,sz:int,color:=Color.WHITE) -> Label:
	return UI.label(b,"",x0-b.position.x,y0-b.position.y,x1-x0,y1-y0,sz,color)

func setup(m):
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	main=m
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_IGNORE
	UI.place(self,col,0,0,W,H)
	# 맨 위 줄: 젤리 · 보석 · 공유 · 친구 · 설정
	jelly=value(button("젤리 상점",20,54,262,90,main._open_shop),104,222,70,128,36)
	gems=value(button("보석 퀘스트",284,54,248,90,func():main.menus.open_quests()),368,468,70,128,36)
	button("공유",537,53,92,92,main.share_game)
	button("친구",636,53,92,92,func():main.menus.open_friends())
	button("설정",735,53,92,92,func():main.menus.open_settings())
	# 둘째 줄: 프로필 + 퀘스트
	var profile:=button("프로필",12,156,546,158,func():main.menus.open_profile())
	title=value(profile,176,536,178,236,45)
	sub=value(profile,176,536,236,286,30,Color("#ffdc9d"))
	for l in [title,sub]: l.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	var q:=button("퀘스트",556,160,274,146,func():main.menus.open_quests())
	dot=part(q,Rect2(20,340,44,44),Vector2(228,8),Vector2(44,44))
	# 아래: 젤리 모으기 · 오늘의 판 · 스테이지 · 무한 모드
	farm=button("젤리 모으기",14,1094,814,152,_collect)
	farm_state=value(farm,588,786,1136,1200,40,Color("#003439"))
	var d:=button("오늘의 판",14,1243,814,131,main.open_daily_or_rank)
	daily=value(d,150,574,1272,1348,38)
	daily_state=value(d,580,762,1272,1348,33,Color("#ffdaa2"))
	stage=value(button("스테이지",12,1374,411,190,_stage),166,404,1424,1514,44,Color("#062d3a"))
	button("무한 모드",423,1374,407,190,func():main._go_game("endless"))
	resized.connect(_fit)
	_fit()
	refresh()

func _fit():
	var f:=fit_of(size)
	col.scale=Vector2.ONE*f[0]
	col.position=f[1]

## 3D 섬을 만질 수 있는 가운데 영역 (위 HUD 와 아래 버튼 사이)
func world_rect() -> Rect2:
	var k := col.scale.x
	return Rect2(Vector2(0,col.global_position.y+314*k), Vector2(size.x,780*k))

func _stage():
	main.open_stage_popup(mini(int(Save.d.get("prog",0)),Save.data["stages"].size()-1),"")

func _collect():
	if Save.farm_rate()<=0:
		main.menus.open_dex()
		return
	if is_instance_valid(main.farm_bar): main.farm_bar._collect()
	else: main.farm_btn.pressed.emit()
	refresh()

func refresh():
	UI.set_label(title,str(Save.home().get("name","몰랑이네")),45)
	UI.set_label(sub,"도감 %d/%d · %s 리그" % [Save.dex_count(),Save.DEX_TO-Save.DEX_FROM+1,Save.league.tier_name()],30)
	UI.set_label(jelly,main._cur_text(int(Save.d.get("jelly",0))),36)
	UI.set_label(gems,main._cur_text(Save.gem()),36)
	UI.set_label(stage,"스테이지 %d" % mini(int(Save.d.get("prog",0))+1,Save.data["stages"].size()),44)
	UI.set_label(daily,"오늘의 판 · "+str(Save.league.rule()["n"]),38)
	daily_state.text="랭킹 보기" if Save.league.played_today() else "하루 한 번"
	farm_state.text="도감" if Save.farm_rate()<=0 else ("받기" if Save.farm_pending()>0 else "모으는 중")
	UI.set_label(farm_state,farm_state.text,40)
	dot.visible=Save.quest_ready()
