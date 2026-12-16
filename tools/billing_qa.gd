extends SceneTree
class Mock:
	extends RefCounted
	var used:=[]
	var ack:=[]
	func consume_purchase(t): used.append(t)
	func acknowledge_purchase(t): ack.append(t)
func _init():
	call_deferred("run")
func run():
	if OS.get_environment("MOLANG_BILLING_QA")!="1" or OS.has_feature("android") or FileAccess.file_exists("user://molang_save.json"):
		push_error("Use an empty XDG_DATA_HOME and MOLANG_BILLING_QA=1 on Linux.")
		quit(1)
		return
	var s=root.get_node("Save")
	var m=s.monet
	s.features["no_gem"]=false      # 예전 보석 지급 길 (스위치를 되돌렸을 때)
	var bc=Mock.new()
	m._bc=bc
	s.d.gem=90
	s.d.jelly=0
	s.save()
	m.buy("gems_100")
	assert(s.gem()==90)
	m._on_details({"response_code":0,"product_details":[{"product_id":"gems_100","one_time_purchase_offer_details_list":[{"formatted_price":"₩1,234"}]}]})
	assert(m.price("gems_100")=="₩1,234")
	var p={"purchase_state":2,"purchase_token":"t","product_ids":PackedStringArray(["gems_100"])}
	m._on_purchase(p)
	assert(s.gem()==90 and bc.used.is_empty())
	p.purchase_state=1
	m._on_purchase(p)
	m._on_purchase(p)
	assert(s.gem()==190 and bc.used.size()==2)
	var data=JSON.parse_string(FileAccess.get_file_as_string(s.PATH))
	assert(data.gem==190 and data.iap.has("receipt_"+"t".sha256_text()))
	p.purchase_token="t2"
	p.quantity=2
	m._on_purchase(p)
	assert(s.gem()==390)
	p.product_ids=["bogus"]
	m._on_purchase(p)
	assert(bc.ack.is_empty())
	p.product_ids=["no_ads"]
	p.quantity=1
	p.purchase_token="ad"
	m._on_purchase(p)
	assert(m.has_no_ads() and bc.ack==["ad"])
	for i in 3:
		var old=s.gem()
		var amount=s.gem_exchange_jelly(i)
		var j=s.d.jelly
		assert(s.gem_exchange(i)==amount and s.d.jelly==j+amount and s.gem()==old-[10,30,80][i])
	s.d.gem=0
	assert(s.gem_exchange(0)==0)
	# 보석을 없앤 지금: 스킨은 한 번 사면 계속(확인 처리만, 소모 안 함), 늦게 확인된 예전 보석은 젤리로
	s.features["no_gem"]=true
	var Sk=load("res://scripts/skins.gd")
	m.buy("skin_honey")
	assert(not m.owns("skin_honey") and not Sk.wear("mol","honey"))
	p.product_ids=["skin_honey"]
	p.quantity=1
	p.purchase_token="sk"
	p.purchase_state=2
	m._on_purchase(p)
	assert(not m.owns("skin_honey"))
	p.purchase_state=1
	m._on_purchase(p)
	assert(m.owns("skin_honey") and bc.ack==["ad","sk"] and Sk.wear("mol","honey") and Sk.ab("ejelly")==20.0)
	s.d.jelly=0
	p.product_ids=["gems_100"]
	p.purchase_token="late"
	m._on_purchase(p)
	assert(s.gem()==0 and s.d.jelly==1000 and bc.used.has("late"))
	print("BILLING TEST PASS")
	quit()
