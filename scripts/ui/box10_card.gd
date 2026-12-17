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
	var next_n:=n
	if Save.econ2():      # 선물 상자가 남았으면 남은 만큼(최대 10), 없으면 젤리로 하루 몇 개
		next_n=mini(10,maxi(1,Save.box_stock())) if n>1 else 1
		price=Save.box_price(next_n)
	var repeat_txt:String="한 번 더  ·  젤리 "+main._comma(price)
	if Save.econ2(): repeat_txt="남은 상자 %d개 열기"%next_n if Save.box_stock()>=next_n else ("한 번 더  ·  젤리 "+main._comma(price) if Save.box_buy_left()>0 else "오늘 상자를 다 열었어요")
	var repeat:=A.button(c,repeat_txt,118,785,404,51,func():
		if Time.get_ticks_msec()-opened<450 or menus.sheet==null or not menus.sheet.is_ancestor_of(c): return
		menus.open_box(next_n),false,24)
	if not Save.box_can(next_n):
		repeat.disabled=true
		repeat.modulate.a=.58

static func open(main:Node,res:Array,n:int,price:int):
	var c:=A.popup(main.menus)
	A.panel(c,89,50,462,96,48)
	A.pic(c,A.S.shop_texture(0),90,31,118,123)
	A.label(c,"상자 %d개 결과"%res.size(),206,53,320,90,44)
	var dups:=0
	var few:=res.size()<=6 and Save.feat("box_few",true)
	for i in res.size():
		var entry:Dictionary=res[i]
		var fresh:=bool(entry.new)
		if not fresh: dups+=1
		if few:
			_big_cell(c,entry,i,res.size())
			continue
		var x:=27+(i%5)*119
		var y:=210+int(i/5.0)*212
		var cell:=A.panel(c,x,y,109,113,34)
		A.pic(cell,A.D.texture("b:"+str(entry.id)),5,3,99,105)
		A.badge(c,"새 발견" if fresh else ("솜털이" if int(entry.get("fam",0))>0 else "중복"),x+2,y+119,105,44,fresh)
		if fresh: A.spark(c,x+11,y-9,12)
		cell.pivot_offset=cell.size*.5
		cell.scale=Vector2.ONE*.7
		cell.create_tween().tween_property(cell,"scale",Vector2.ONE,.24).set_delay(i*.025).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var back:int=res.reduce(func(a,x): return a+int(x.get("back",0)),0)
	if dups and Save.econ2(): A.label(c,"솜털이 %d마리가 가족이 됐어요"%dups if back==0 else "가족이 다 찼어요  ·  젤리 +%d"%back,30,602,580,45,25,A.GOLD)
	elif dups: A.label(c,"중복 %d마리  ·  젤리 +%d"%[dups,res.reduce(func(a,x): return a+int(x.get("back",0)),0)],30,602,580,45,25,A.GOLD)
	_actions(main,c,n,price)

## 2~6개일 때: 칸을 크게, 줄마다 가운데로, 이름까지 (하루 선물 상자는 보통 이만큼) [자동 결정 2026-12-18 · 스위치 box_few]
static func _big_cell(c:Control,entry:Dictionary,i:int,n:int):
	var cols:=2 if n in [2,4] else 3
	var rows:=ceili(float(n)/cols)
	var row:=i/cols
	var in_row:=mini(cols,n-row*cols)
	var sz:=Vector2(168,168) if rows==1 else Vector2(150,118)
	var step:=sz.x+(34.0 if cols==2 else 24.0)
	var x:=320.0-(in_row*step-(step-sz.x))*.5+(i%cols)*step
	var y:=246.0 if rows==1 else 174.0+row*213.0
	var fresh:=bool(entry.new)
	var cell:=A.panel(c,x,y,sz.x,sz.y,34)
	A.pic(cell,A.D.texture("b:"+str(entry.id)),8,5,sz.x-16,sz.y-10)
	var m:=Save.box_mol(entry.id)
	A.label(c,str(m.get("n","몰랑이")),x-12,y+sz.y+2,sz.x+24,36,24)
	A.badge(c,"새 발견" if fresh else ("솜털이 +1" if int(entry.get("fam",0))>0 else "중복"),x+sz.x*.5-66,y+sz.y+38,132,42,fresh)
	if fresh: A.spark(c,x+12,y-4,13)
	cell.pivot_offset=cell.size*.5
	cell.scale=Vector2.ONE*.7
	cell.create_tween().tween_property(cell,"scale",Vector2.ONE,.26).set_delay(i*.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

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
	var fam:=int(r.get("fam",0))
	A.badge(c,"첫 발견!" if fresh else ("솜털이 +1" if fam>0 else "중복"),199,496,242,69,fresh)
	A.label(c,str(m.get("n","몰랑이")),20,561,600,72,52)
	A.label(c,Save.RARITY[int(m.get("r",0))]+(" · 섬에 놀러 와요" if fresh else " · 가족 %d/%d · 버는 젤리가 늘어요"%[fam,int(Save._gv("family_max"))] if fam>0 else " · 젤리 +%d"%int(r.get("back",0))),25,621,590,41,24,A.GOLD)
	_actions(main,c,n,price)
