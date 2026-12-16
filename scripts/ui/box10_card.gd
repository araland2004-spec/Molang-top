extends RefCounted
## These cards only present completed Save.box_open transactions.
const A=preload("res://scripts/ui/social_art.gd")

static func on()->bool:
	return Save.feat("box10_card",true)

static func on1()->bool:
	return Save.feat("box1_card",true)

static func _actions(main:Node,c:Control,n:int,price:int):
	price=Save.box_price(n)      # 새로 만났으면 다음 상자 값이 올랐을 수 있어요
	var menus=main.menus
	var opened:=Time.get_ticks_msec()
	A.button(c,"좋아요" if n==1 else "확인",53,666,534,108,func():
		if Time.get_ticks_msec()-opened>=450 and menus.sheet and menus.sheet.is_ancestor_of(c):
			menus.close_sheet(),true,48)
	var repeat:=A.button(c,"한 번 더  ·  젤리 "+main._comma(price),118,785,404,51,func():
		if Time.get_ticks_msec()-opened<450 or menus.sheet==null or not menus.sheet.is_ancestor_of(c): return
		menus.open_box(n),false,24)
	if int(Save.d.jelly)<price:
		repeat.disabled=true
		repeat.modulate.a=.58

static func open(main:Node,res:Array,n:int,price:int):
	var c:=A.popup(main.menus)
	A.panel(c,89,50,462,96,48)
	A.pic(c,A.S.shop_texture(0),90,31,118,123)
	A.label(c,"상자 %d개 결과"%res.size(),206,53,320,90,44)
	var dups:=0
	for i in res.size():
		var entry:Dictionary=res[i]
		var fresh:=bool(entry.new)
		if not fresh: dups+=1
		var x:=27+(i%5)*119
		var y:=210+int(i/5.0)*212
		var cell:=A.panel(c,x,y,109,113,34)
		A.pic(cell,A.D.texture("b:"+str(entry.id)),5,3,99,105)
		A.badge(c,"새 발견" if fresh else "중복",x+2,y+119,105,44,fresh)
		if fresh: A.spark(c,x+11,y-9,12)
		cell.pivot_offset=cell.size*.5
		cell.scale=Vector2.ONE*.7
		cell.create_tween().tween_property(cell,"scale",Vector2.ONE,.24).set_delay(i*.025).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if dups: A.label(c,"중복 %d마리  ·  젤리 +%d"%[dups,res.reduce(func(a,x): return a+int(x.get("back",0)),0)],30,602,580,45,25,A.GOLD)
	_actions(main,c,n,price)

static func open1(main:Node,r:Dictionary,n:int,price:int):
	var c:=A.popup(main.menus)
	var m:=Save.box_mol(r.id)
	var fresh:=bool(r.new)
	A.shine(c,16,94,608,438)
	A.panel(c,90,45,460,88,37)
	A.label(c,"몰랑이 상자",107,44,426,88,49)
	A.spark(c,140,87)
	A.spark(c,500,87)
	A.pic(c,A.tex(3),104,126,432,374)
	var icon:=A.pic(c,A.D.texture("b:"+str(r.id)),214,211,212,178)
	icon.pivot_offset=icon.size*.5
	icon.scale=Vector2.ONE*.35
	icon.create_tween().tween_property(icon,"scale",Vector2.ONE,.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	A.laurels(c,493,131)
	A.badge(c,"첫 발견!" if fresh else "중복",199,496,242,69,fresh)
	A.label(c,str(m.get("n","몰랑이")),20,561,600,72,52)
	A.label(c,Save.RARITY[int(m.get("r",0))]+(" · 섬에 놀러 와요" if fresh else " · 젤리 +%d"%int(r.get("back",0))),25,621,590,41,24,A.GOLD)
	_actions(main,c,n,price)
