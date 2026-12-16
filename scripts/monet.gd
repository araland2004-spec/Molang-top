extends Node
## Google Play Billing 3.3.0. TEST affects ads only. Never simulate paid grants.
const TEST := true
const Billing = preload("res://addons/GodotGooglePlayBilling/BillingClient.gd")
# Pack size and preview-only KRW prices. Live purchases require Play product details.
const GEMS := {"gems_100":[100,"1,100원"], "gems_550":[550,"5,500원"], "gems_1200":[1200,"11,000원"]}
const AD_STAGE_MAX := 3             # 하루에 광고로 늘릴 수 있는 스테이지 입장
const AD_UNIT := {"rewarded": "", "interstitial": ""}    # AdMob 광고 단위 id (등록 후 채우기)

const NO_ADS := "no_ads"
const Skins := preload("res://scripts/skins.gd")      # 능력 스킨 · 플레이 화면 (한 번 사면 계속, data/skins.json pid)
## 시즌 팩: 상품 id → 이름·설명·묶인 아이템 id(꾸미기 아이템)·판매 중인지·표시 가격(실제 가격은 플레이 콘솔 값을 받아서 씀)
const PACKS := {}     # 예전 겨울 시즌 팩(꾸미기 장식)은 꾸미기를 빼면서 없앴어요. 새 팩은 여기에 (예: 반짝이 몰랑이 스킨)
const NO_ADS_PRICE := "4,900원"     # 표시용 기본값. 실제 기기에선 플레이 콘솔에 등록한 가격(현지 통화)을 받아서 보여 줘요

signal changed      # 구매·복원 뒤 (상점·목록 다시 그리기)
signal notice(text: String)     # 결제 결과 안내 (대기 중·실패 등) → main 이 토스트로 보여 줘요

var _overlay: CanvasLayer
var _bc: Object             # 결제 클라이언트 (BillingClient.gd 래퍼 또는 플러그인 싱글턴)
var _ready_bc := false
var _prices := {}           # 상품 id → 플레이에서 받은 표시 가격 ("4,900원")
var _options:={}
var _want_restore := false


func iap() -> Dictionary:
	if not (Save.d.get("iap") is Dictionary):
		Save.d["iap"] = {}
	return Save.d["iap"]


func has_no_ads() -> bool:
	return bool(iap().get(NO_ADS, false))


func owns(pid: String) -> bool:
	return bool(iap().get(pid, false))


## 플러그인이 있는 진짜 기기인지 (안드로이드 + GodotGooglePlayBilling 플러그인)
func real() -> bool:
	return OS.has_feature("android") and Engine.has_singleton("GodotGooglePlayBilling")


## 상점에 보여 줄 가격: 플레이에서 받은 값이 있으면 그걸, 없으면 기본값
func price(pid: String) -> String:
	if _prices.has(pid):
		return str(_prices[pid])
	if GEMS.has(pid):
		return "조회 중" if real() else GEMS[pid][1]
	if pid == NO_ADS:
		return NO_ADS_PRICE
	var sk := Skins.product(pid)
	if not sk.is_empty():
		return str(sk.get("price", ""))
	return str(PACKS.get(pid, {}).get("price", ""))


## 광고 버튼을 보여 줄지
func available() -> bool:
	return real() or TEST


# ───────────────────────── 광고 ─────────────────────────

## 보상형: 다 보면 on_done(true). 광고 제거를 샀으면 광고 없이 바로 보상.
func rewarded(on_done: Callable) -> void:
	if has_no_ads():
		on_done.call(true)
		return
	_ad_seen()
	if not TEST and real():
		_real_rewarded(on_done)
	elif TEST:
		_fake_ad("보상형 광고 (테스트)", func(): on_done.call(true))
	else:
		on_done.call(false)


## ── 전면 광고 [사용자 요청 2026-12-16 「너무 자주 뜨지 않게」] 수치 economy.json ad_full, 저장 키 ad_full {n 마지막 광고 뒤 끝낸 판, sec 그때 플레이 시간, day·c 오늘 본 수} ──
## 자리는 하나: 판이 끝나고 결과 카드가 나오기 전(game_screen._on_finished). 조건을 다 지켜야 떠요 —
##   처음 start_games 판 · start_min 분은 없음 / 광고(보상형 포함) 뒤 gap_min 분 + games 판 / 하루 per_day 번 / good = 떠도 되는 판인지(부르는 쪽이 정함)
func _full() -> Dictionary:
	if not (Save.d.get("ad_full") is Dictionary):
		Save.d["ad_full"] = {"n": 0, "sec": 0.0, "day": "", "c": 0}
	return Save.d["ad_full"]


## 판 하나 끝. 지금 전면 광고를 보여 줄 차례면 true
func full_due(good: bool) -> bool:
	Save.d["ad_games"] = int(Save.d.get("ad_games", 0)) + 1
	var f := _full()
	f["n"] = int(f.get("n", 0)) + 1
	if not good or has_no_ads() or not available() or _overlay != null:
		return false
	var played := float(Save.d.get("play_sec", 0.0))
	if int(Save.d["ad_games"]) <= Save.econ_i("ad_full", "start_games", 10) or played < Save.econ_f("ad_full", "start_min", 30) * 60.0:
		return false
	if int(f["n"]) < Save.econ_i("ad_full", "games", 3) or played - float(f.get("sec", 0.0)) < Save.econ_f("ad_full", "gap_min", 5) * 60.0:
		return false
	return str(f.get("day", "")) != Save.kst_day() or int(f.get("c", 0)) < Save.econ_i("ad_full", "per_day", 6)


## 전면 광고. 닫히면(또는 못 띄우면) 꼭 done 을 불러요
func full_show(done: Callable) -> void:
	var f := _full()
	if str(f.get("day", "")) != Save.kst_day():
		f["day"] = Save.kst_day()
		f["c"] = 0
	f["c"] = int(f.get("c", 0)) + 1
	_ad_seen()
	if _overlay != null or (not TEST and not real()):
		done.call()
	elif not TEST:
		_real_interstitial(done)
	else:
		_fake_ad("전면 광고 (테스트)", done)


## 광고를 하나 봤으면(보상형도) 전면 광고 간격을 처음부터 다시
func _ad_seen() -> void:
	var f := _full()
	f["n"] = 0
	f["sec"] = float(Save.d.get("play_sec", 0.0))


# ───────────────────────── 결제 ─────────────────────────

func buy(pid: String) -> void:
	if not real():
		notice.emit("Google Play 앱에서만 구매할 수 있어요")
		return
	if owns(pid) or not ((GEMS.has(pid) and not Save.gem_off()) or pid==NO_ADS or PACKS.has(pid) or Skins.pids().has(pid)):
		return
	if not _ready_bc or not _prices.has(pid):
		notice.emit("스토어 상품 정보를 확인할 수 없어요")
		restore()
		if _ready_bc: _query_products()
		return
	var result:Dictionary=_bc.purchase(pid,_options.get(pid,""))
	if result.get("response_code",-1)!=0:
		_purchase_fail(result.get("response_code",-1))


func restore(manual:=false) -> void:
	if not real():
		if manual: notice.emit("Google Play 앱에서 구매를 복원할 수 있어요")
		return
	_want_restore = _want_restore or manual
	if not _bc:
		_bc=Billing.new()
		add_child(_bc)
		_bc.connected.connect(_on_connected)
		_bc.disconnected.connect(func(): _ready_bc=false; _prices.clear())
		_bc.connect_error.connect(func(_code,_msg):
			_ready_bc=false
			_want_restore=false
			notice.emit("스토어에 연결할 수 없어요"))
		_bc.query_purchases_response.connect(_on_restore)
		_bc.on_purchase_updated.connect(_on_purchases_updated)
		_bc.query_product_details_response.connect(_on_details)
		_bc.consume_purchase_response.connect(_on_finish)
		_bc.acknowledge_purchase_response.connect(_on_finish)
	if _ready_bc:
		_bc.query_purchases(Billing.ProductType.INAPP)
	elif _bc.get_connection_state()!=Billing.ConnectionState.CONNECTING:
		_bc.start_connection()


func _notification(what:int):
	if what==NOTIFICATION_APPLICATION_RESUMED and _bc:
		restore()


## TODO: AdMob 플러그인 — 보상형 광고 불러와서 보여 주고, 보상 신호에서 on_done(true), 닫히거나 실패하면 on_done(false)
func _real_rewarded(on_done: Callable) -> void:
	on_done.call(false)


## TODO: AdMob 플러그인 — 전면 광고 (미리 불러 두고, 준비됐을 때만 보여 주기)
func _real_interstitial(done: Callable) -> void:
	done.call()


func _on_connected():
	_ready_bc=true
	_query_products()
	_bc.query_purchases(Billing.ProductType.INAPP)


func _query_products():
	var ids:=[NO_ADS]
	ids.append_array(PACKS.keys())
	ids.append_array(Skins.pids())
	if not Save.gem_off(): ids.append_array(GEMS.keys())
	_bc.query_product_details(PackedStringArray(ids),Billing.ProductType.INAPP)


func _on_details(result:Dictionary):
	if result.get("response_code",-1)!=0: return
	_prices.clear()
	for product in result.get("product_details",[]):
		var offers=product.get("one_time_purchase_offer_details_list")
		if not offers is Array or offers.size()!=1: continue
		var price_text:=str(offers[0].get("formatted_price",""))
		if price_text!="" and not offers[0].get("offer_id"):
			_prices[product.product_id]=price_text
			_options[product.product_id]=offers[0].get("purchase_option_id") if offers[0].get("purchase_option_id") else ""
	changed.emit()


func _on_restore(result:Dictionary):
	var manual:=_want_restore
	_want_restore=false
	_on_purchases_updated(result)
	if manual and result.get("response_code",-1)==0 and result.get("purchases",[]).is_empty():
		notice.emit("복원할 구매 내역이 없어요")


func _on_purchases_updated(result:Dictionary):
	var code:=int(result.get("response_code",-1))
	if code!=0:
		_purchase_fail(code)
		return
	for purchase in result.get("purchases",[]):
		_on_purchase(purchase)


func _on_purchase(p: Dictionary):
	var state:=int(p.get("purchase_state",0))
	if state==Billing.PurchaseState.PENDING:
		notice.emit("결제가 확인되면 지급돼요")
		return
	var ids=p.get("product_ids",[])
	var token:=str(p.get("purchase_token",""))
	if state!=Billing.PurchaseState.PURCHASED or ids.size()!=1 or token.is_empty(): return
	var pid:=str(ids[0])
	var qty:=int(p.get("quantity",1))
	if qty<1: return
	var consumable:=GEMS.has(pid)
	if not consumable and pid!=NO_ADS and not PACKS.has(pid) and Skins.product(pid).is_empty(): return
	var key:="receipt_"+token.sha256_text() if consumable else pid
	if not owns(key):
		var balance:=Save.gem()
		var count:=int(GEMS[pid][0])*qty if consumable else 0
		var purse:="jelly" if Save.gem_off() else "gem"      # 예전에 사 둔 보석이 늦게 확인되면 젤리로
		balance=int(Save.d.get(purse,0))
		if consumable and Save.gem_off(): count=Save.gem_jelly(count,"held_hours")      # 돈 주고 산 보석은 보상 값이 아니라 예전 교환 값으로
		if consumable: Save.d[purse]=balance+count
		iap()[key]=true
		if not Save.commit_purchase():
			iap().erase(key)
			if consumable: Save.d[purse]=balance
			notice.emit("저장 공간을 확인한 뒤 구매 복원을 눌러 주세요")
			return
		changed.emit()
		notice.emit("%s %d개를 받았어요"%[Save.rw_name(),count] if consumable else "구매한 상품을 적용했어요")
	if consumable:
		_bc.consume_purchase(token)
	elif not p.get("is_acknowledged",false):
		_bc.acknowledge_purchase(token)


func _on_finish(result:Dictionary):
	if result.get("response_code",-1)!=0:
		notice.emit("스토어 확인이 지연돼요. 구매 복원으로 다시 시도해 주세요")


func _purchase_fail(code:int):
	if code==7: restore()
	elif code!=1: notice.emit("결제를 확인할 수 없어요 (코드 %d)"%code)


# ───────────────────────── 테스트용 가짜 화면 ─────────────────────────

func _fake_ad(text: String, done: Callable) -> void:
	if _overlay:
		return
	_overlay = CanvasLayer.new()
	_overlay.layer = 120
	add_child(_overlay)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.05, 0.06, 0.92)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.add_child(bg)
	var l := Label.new()
	l.text = text + "\n\n잠시 뒤 닫혀요"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.add_theme_font_size_override("font_size", 34)
	bg.add_child(l)
	await get_tree().create_timer(1.6).timeout
	_overlay.queue_free()
	_overlay = null
	done.call()
