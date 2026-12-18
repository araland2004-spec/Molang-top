class_name DeliveryOrders
extends RefCounted
## 주민 주문 배달 [제안 2026-12-10] — 로드맵 「코인 쓰임」 세 번째 조각.
## data/orders/*.tres(DeliveryOrderData)를 읽고, 저장 `GameState.orders`
## (id → {"start": 부탁을 들은 날, "status": "open"·"done"·"missed", "day": 끝난 날})로 상태를 기억해요.
## 원하는 것의 개수 세기·가져가기는 의뢰 게시판(Activities)과 같은 적는 법(f:·m:·p:)을 써요.

var defs: Array = []   # DeliveryOrderData, 사람 → order → id 순
var state: GameState
var activities: Activities
var friendship: Friendship


func _init() -> void:
	var dir := DirAccess.open(DeliveryOrderData.DIR)
	if dir == null:
		return
	for f in dir.get_files():
		var file := f.trim_suffix(".remap")   # 웹·내보내기에선 .tres.remap 으로 보일 수 있어요
		if not file.ends_with(".tres"):
			continue
		var res := load(DeliveryOrderData.DIR + "/" + file) as DeliveryOrderData
		if res and res.id != &"" and res.npc_id != &"":
			defs.append(res)
	defs.sort_custom(func(a: DeliveryOrderData, b: DeliveryOrderData):
		if a.order != b.order:
			return a.order < b.order
		return String(a.id) < String(b.id))


func setup(st: GameState, act: Activities, fr: Friendship) -> void:
	state = st
	activities = act
	friendship = fr


func get_def(id: StringName) -> DeliveryOrderData:
	for d: DeliveryOrderData in defs:
		if d.id == id:
			return d
	return null


func _rec(id: StringName) -> Dictionary:
	var r = state.orders.get(String(id))
	return r if typeof(r) == TYPE_DICTIONARY else {}


func status(id: StringName) -> String:
	return String(_rec(id).get("status", ""))


## 지금 부탁할 수 있나요 (아직 안 들었거나, 놓친 뒤 다시 부탁할 날이 됨)
func can_offer(o: DeliveryOrderData, today: int, quests_done: Dictionary) -> bool:
	var st := status(o.id)
	if st == "open" or st == "done":
		return false
	if st == "missed":
		if o.retry_after_days <= 0 or today < int(_rec(o.id).get("day", 0)) + o.retry_after_days:
			return false
	if today < o.first_day:
		return false
	if o.requires_quest != &"" and not quests_done.has(String(o.requires_quest)):
		return false
	if o.requires_order != &"" and status(o.requires_order) != "done":
		return false
	if o.requires_hearts > 0 and friendship and friendship.hearts(String(o.npc_id)) < o.requires_hearts:
		return false
	return true


## 이 사람이 지금 새로 부탁할 주문 (없으면 null) — 한 사람에게 한 번에 하나만 열려요
func offer_for(npc_id: String, today: int, quests_done: Dictionary) -> DeliveryOrderData:
	if not open_for(npc_id).is_empty():
		return null
	for o: DeliveryOrderData in defs:
		if String(o.npc_id) == npc_id and can_offer(o, today, quests_done):
			return o
	return null


## 이 사람에게 받아 둔(아직 안 건넨) 주문들
func open_for(npc_id: String) -> Array:
	var out := []
	for o: DeliveryOrderData in defs:
		if String(o.npc_id) == npc_id and status(o.id) == "open":
			out.append(o)
	return out


## 받아 둔 주문 전부 (수첩 '할 일')
func open_orders() -> Array:
	var out := []
	for o: DeliveryOrderData in defs:
		if status(o.id) == "open":
			out.append(o)
	return out


## 이만큼 쓰면(uses: "p:petal_tea" · "m:pebble" · "f:basic_a" · "f:any" → 개수) 모자라지는, 받아 둔 주문들 이름 [제안 2026-12-19]
func _short_after(uses: Dictionary) -> String:
	var names := PackedStringArray()
	for o: DeliveryOrderData in open_orders():
		var used := int(uses.get(o.want, 0))
		if o.want == "f:any":
			# '아무 꽃' 주문엔 어느 꽃이든, 최고 등급 꽃도 쓸 수 있어요 — 예전엔 하나뿐인 최고 등급 꽃을 팔 때 안내가 없었어요
			for k in uses:
				if (String(k).begins_with("f:") and k != "f:any") or k == "m:" + FlowerPlot.PRIME_ITEM:
					used += int(uses[k])
		if used > 0 and have(o) - used < o.count:
			names.append("%s ×%d" % [want_name(o), o.count])
	return ", ".join(names)


## 한꺼번에 팔기 전에 알려 줄 글 ("" = 없음). wants 의 것을 가진 만큼 모두 팔 때
func sell_note(wants: Array) -> String:
	var uses := {}
	for w in wants:
		uses[w] = activities.have_want(String(w)) if activities else 0
	var t := _short_after(uses)
	return "" if t == "" else " · 받아 둔 주문에 쓸 것도 같이 팔려요 (%s)" % t


## 선물·만들기·게시판 의뢰에 쓰기 전에 알려 줄 글 ("" = 없음) [제안 2026-12-19]
func use_note(uses: Dictionary) -> String:
	var t := _short_after(uses)
	return "" if t == "" else " · 받아 둔 주문에 쓸 것이에요 (%s)" % t


func accept(o: DeliveryOrderData, today: int) -> void:
	state.orders[String(o.id)] = {"start": today, "status": "open"}
	state.changed.emit()


## 기한까지 남은 날 (0 = 오늘이 마지막 날)
func days_left(o: DeliveryOrderData, today: int) -> int:
	return int(_rec(o.id).get("start", today)) + o.days - 1 - today


func have(o: DeliveryOrderData) -> int:
	return activities.have_want(o.want) if activities else 0


func want_text(o: DeliveryOrderData) -> String:
	return "%s ×%d" % [want_name(o), o.count]


func want_name(o: DeliveryOrderData) -> String:
	return activities.want_name(o.want) if activities else o.want


func reward_text(o: DeliveryOrderData) -> String:
	var parts := PackedStringArray()
	if o.reward_coins > 0:
		parts.append("%d 코인" % o.reward_coins)
	var ks := o.reward_seeds.keys()
	ks.sort()
	for k in ks:
		var sd := state.get_def(StringName(k))
		parts.append("%s 종자 ×%d" % [sd.display_name.split(" (")[0] if sd else String(k), int(o.reward_seeds[k])])
	ks = o.reward_items.keys()
	ks.sort()
	for k in ks:
		parts.append("%s ×%d" % [state.item_name(String(k)), int(o.reward_items[k])])
	return ", ".join(parts)


## 건네요: 원하는 것을 가져가고 답례를 줘요 → 오른 ♥ 수 (못 건네면 -1)
func deliver(o: DeliveryOrderData, today: int) -> int:
	if status(o.id) != "open" or have(o) < o.count:
		return -1
	activities.take_want(o.want, o.count)
	state.coins += o.reward_coins
	for k in o.reward_seeds:
		state.add_seeds(StringName(k), int(o.reward_seeds[k]))
	for k in o.reward_items:
		state.add_item(String(k), int(o.reward_items[k]))
	state.orders[String(o.id)] = {"start": int(_rec(o.id).get("start", today)), "status": "done", "day": today}
	var up := 0
	if friendship and o.friendship > 0:
		up = friendship._add(String(o.npc_id), o.friendship)
	state.changed.emit()
	return up


## 아침마다: 기한이 지난 주문을 놓친 것으로 → 알림 글
func on_new_day(today: int) -> Array:
	var msgs := []
	for o: DeliveryOrderData in defs:
		if status(o.id) == "open" and days_left(o, today) < 0:
			state.orders[String(o.id)] = {"start": int(_rec(o.id).get("start", 0)), "status": "missed", "day": today}
			msgs.append(o.missed_text)
	return msgs
