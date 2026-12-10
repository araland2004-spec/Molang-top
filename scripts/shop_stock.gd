class_name ShopStock
extends RefCounted
## 마을 사람 가게 늘리기 [제안 2026-12-10] — 로드맵 「코인 쓰임」 두 번째 조각.
## data/shop_upgrades/*.tres(ShopUpgradeData)를 읽고, 저장 `GameState.shop_upgrades`
## (id → {"start": 부탁한 날, "done": 들어왔는지})로 상태를 기억해요.
## 기본 물건은 지금처럼 data/npcs.json 의 shop.sells, 늘린 물건은 여기서 더해요.

var defs: Array = []   # ShopUpgradeData, order → id 순


func _init() -> void:
	var dir := DirAccess.open(ShopUpgradeData.DIR)
	if dir == null:
		return
	for f in dir.get_files():
		var file := f.trim_suffix(".remap")   # 웹·내보내기에선 .tres.remap 으로 보일 수 있어요
		if not file.ends_with(".tres"):
			continue
		var res := load(ShopUpgradeData.DIR + "/" + file) as ShopUpgradeData
		if res and res.id != &"":
			defs.append(res)
	defs.sort_custom(func(a: ShopUpgradeData, b: ShopUpgradeData):
		return a.order < b.order if a.order != b.order else String(a.id) < String(b.id))


func get_def(id: StringName) -> ShopUpgradeData:
	for d: ShopUpgradeData in defs:
		if d.id == id:
			return d
	return null


func is_done(state: GameState, id: StringName) -> bool:
	var rec = state.shop_upgrades.get(String(id))
	return typeof(rec) == TYPE_DICTIONARY and bool(rec.get("done", false))


func is_ordered(state: GameState, id: StringName) -> bool:
	return state.shop_upgrades.has(String(id))


## 조건(퀘스트·발견)을 채웠나요
func unlocked(state: GameState, up: ShopUpgradeData, quests_done: Dictionary) -> bool:
	if up.requires_quest != &"" and not quests_done.has(String(up.requires_quest)):
		return false
	if up.requires_discovered != &"" and not state.discovered.has(up.requires_discovered):
		return false
	return true


## 부탁할 수 있는지와 못 하는 까닭 ("" = 됨)
func block_reason(state: GameState, up: ShopUpgradeData, quests_done: Dictionary) -> String:
	if is_ordered(state, up.id):
		return "이미 부탁했어요"
	if not unlocked(state, up, quests_done):
		return up.locked_text if up.locked_text != "" else "아직 부탁할 수 없어요"
	if state.coins < up.coins:
		return "코인이 모자라요 (%d / %d)" % [state.coins, up.coins]
	var mids := up.materials.keys()
	mids.sort()
	for iid in mids:
		var need := int(up.materials[iid])
		var have := state.item_count(String(iid))
		if have < need:
			return "%s 모자라요 (%d / %d)" % [Josa.i(state.item_name(String(iid))), have, need]
	return ""


## 코인·재료를 내고 부탁해요. 성공하면 true
func place_order(state: GameState, up: ShopUpgradeData, today: int, quests_done: Dictionary) -> bool:
	if block_reason(state, up, quests_done) != "":
		return false
	for iid in up.materials:
		state.take_item(String(iid), int(up.materials[iid]))
	state.spend(up.coins)
	state.shop_upgrades[String(up.id)] = {"start": today, "done": false}
	state.changed.emit()
	return true


## 며칠 뒤 아침에 들어오나요 (1 = 내일 아침). 이미 들어왔거나 안 부탁했으면 0
func days_left(state: GameState, up: ShopUpgradeData, today: int) -> int:
	var rec = state.shop_upgrades.get(String(up.id))
	if typeof(rec) != TYPE_DICTIONARY or bool(rec.get("done", false)):
		return 0
	return maxi(1, int(rec.get("start", 0)) + up.days - today)


## 아침마다: 날이 다 찬 것을 들여오고 알림 글을 돌려줘요
func on_new_day(state: GameState, today: int) -> Array:
	var msgs := []
	for up: ShopUpgradeData in defs:
		var rec = state.shop_upgrades.get(String(up.id))
		if typeof(rec) != TYPE_DICTIONARY or bool(rec.get("done", false)):
			continue
		if today >= int(rec.get("start", 0)) + up.days:
			state.shop_upgrades[String(up.id)] = {"start": int(rec.get("start", 0)), "done": true}
			msgs.append(up.done_text)
	return msgs


## 지금 파는 종자 전부: [{seed, price}] — 기본(npcs.json) 뒤에 늘린 것. 같은 종자는 처음 값
func seed_stock(state: GameState, base: Array) -> Array:
	var out := []
	var seen := {}
	for item in base:
		var sid := String(item.get("seed", ""))
		if sid == "" or seen.has(sid):
			continue
		seen[sid] = true
		out.append({"seed": sid, "price": int(item.get("price", 0))})
	for up: ShopUpgradeData in defs:
		if not is_done(state, up.id):
			continue
		var keys := up.adds_seeds.keys()
		keys.sort()
		for k in keys:
			var sid := String(k)
			if seen.has(sid):
				continue
			seen[sid] = true
			out.append({"seed": sid, "price": int(up.adds_seeds[k])})
	return out


## 늘려서 새로 파는 아이템: [{item, price}]
func item_stock(state: GameState) -> Array:
	var out := []
	var seen := {}
	for up: ShopUpgradeData in defs:
		if not is_done(state, up.id):
			continue
		var keys := up.adds_items.keys()
		keys.sort()
		for k in keys:
			var iid := String(k)
			if seen.has(iid):
				continue
			seen[iid] = true
			out.append({"item": iid, "price": int(up.adds_items[k])})
	return out
