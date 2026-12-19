class_name Friendship
extends Node
## 마을 사람과의 호감도 · 이야기 대화 [제안 2026-12-08 — 사용자 요청 "NPC 스토리랑 호감도"]
## 스타듀 밸리처럼: 하루 한 번 이야기하면 조금, 하루 한 번 선물하면 취향만큼 호감이 올라요.
## 호감 ♥ 이 오르면 그 사람의 '이야기 대화'(세계관을 조금씩 알려 주는 대화)를 들을 수 있어요.
## 들은 이야기는 수첩 '사람' 탭에서 다시 볼 수 있어요.
## 데이터: data/npcs.json — "_friendship"(수치), 사람마다 "gifts"(취향)·"gift_lines"(반응)·"stories"(이야기 대화).
## 저장: GameState.friends {npc_id: {"pts", "talk_day", "gift_day", "heard": [], "known": []}} (예전 저장엔 없음 → 0)
## 이야기 글은 모두 [제안] 임시 문장 — 실제 스토리·이름은 사용자가 정해요.

var state: GameState
var data := {}       # npcs.json 전체
var rules := {}      # "_friendship"


func setup(st: GameState, npc_data: Dictionary) -> void:
	state = st
	data = npc_data
	rules = data.get("_friendship", {})


func _r(key: String, fallback: int) -> int:
	return int(rules.get(key, fallback))


func per_heart() -> int:
	return maxi(1, _r("per_heart", 100))


func max_hearts() -> int:
	return _r("max_hearts", 5)


func _rec(id: String) -> Dictionary:
	if not state.friends.has(id):
		state.friends[id] = {"pts": 0, "talk_day": -1, "gift_day": -1, "heard": [], "known": []}
	return state.friends[id]


func points(id: String) -> int:
	return int(_rec(id).get("pts", 0))


func hearts(id: String) -> int:
	return mini(max_hearts(), int(points(id) / per_heart()))


## 호감이 끝까지 찼나요 (더 오를 수 없음)
func is_full(id: String) -> bool:
	return points(id) >= per_heart() * max_hearts()


func hearts_text(id: String) -> String:
	var h := hearts(id)
	# 빈 칸은 '·' — UI 폰트(NotoSansKR-Medium-ui)에 ♡ 글자가 없어 폰 웹에선 네모(□)로 보였어요 (2026-12-14)
	return "♥".repeat(h) + "·".repeat(max_hearts() - h)


func _add(id: String, n: int) -> int:
	var rec := _rec(id)
	var before := hearts(id)
	rec["pts"] = clampi(int(rec["pts"]) + n, 0, per_heart() * max_hearts())
	return hearts(id) - before


func talked_today(id: String, day: int) -> bool:
	return int(_rec(id).get("talk_day", -1)) == day


func gifted_today(id: String, day: int) -> bool:
	return int(_rec(id).get("gift_day", -1)) == day


## 오늘 처음 이야기하면 호감 +talk. 오른 ♥ 수를 돌려줘요
func mark_talk(id: String, day: int) -> int:
	if talked_today(id, day):
		return 0
	_rec(id)["talk_day"] = day
	return _add(id, _r("talk", 15))


# ---------------- 이야기 대화 ----------------

func stories(id: String) -> Array:
	return (data.get(id, {}) as Dictionary).get("stories", [])


func heard(id: String) -> Array:
	return _rec(id).get("heard", [])


## 조건(requires) — "" / creature(생명체를 만남) / bloomed:n(꽃 n종 피움) / crossing:id / quest:id
func requires_ok(req: String, quests: QuestManager) -> bool:
	if req == "":
		return true
	var parts := req.split(":")
	match parts[0]:
		"creature":
			return not state.creatures.is_empty()
		"bloomed":
			return state.bloomed.size() >= int(parts[1]) if parts.size() > 1 else not state.bloomed.is_empty()
		"crossing":
			return parts.size() > 1 and state.crossings.has(StringName(parts[1]))
		"quest":
			return quests != null and parts.size() > 1 and quests.completed.has(parts[1])
	return false


## 지금 들을 수 있는(아직 안 들은) 이야기 대화 — 낮은 ♥ 부터 하나
func next_story(id: String, quests: QuestManager) -> Dictionary:
	var h := hearts(id)
	var done := heard(id)
	for s: Dictionary in stories(id):
		if done.has(String(s.get("id", ""))):
			continue
		if int(s.get("hearts", 0)) > h:
			continue
		if not requires_ok(String(s.get("requires", "")), quests):
			continue
		return s
	return {}


## 다음 이야기까지 무엇이 필요한지 (수첩 안내용)
func next_story_hint(id: String, quests: QuestManager) -> String:
	# 앞 이야기의 조건을 못 채웠어도 뒤 이야기는 들을 수 있어요 — 예전엔 머리 위 '!' 가 떴는데 수첩은
	# 앞 이야기의 조건('꽃에서 무언가가 태어나면…')만 알려 줬어요 (2026-12-19)
	if not next_story(id, quests).is_empty():
		return "들려줄 이야기가 있대요"
	var done := heard(id)
	for s: Dictionary in stories(id):
		if done.has(String(s.get("id", ""))):
			continue
		var need := int(s.get("hearts", 0))
		if need > hearts(id):
			return "♥%d 이 되면 새 이야기를 들려줄 것 같아요" % need
		var req := String(s.get("requires", ""))
		if not requires_ok(req, quests):
			return String(s.get("hint", "무언가 일이 생기면 이야기해 줄 것 같아요"))
		return "들려줄 이야기가 있대요"
	return "지금은 들려줄 이야기를 다 들었어요"


func mark_heard(id: String, story: Dictionary) -> void:
	var arr: Array = _rec(id)["heard"]
	var sid := String(story.get("id", ""))
	if not arr.has(sid):
		arr.append(sid)
	# 이야기 끝에 건네주는 것 (있으면)
	var reward: Dictionary = story.get("reward", {})
	for k in reward:
		var key := String(k)
		var n := int(reward[k])
		if key.begins_with("m:"):
			state.add_item(key.substr(2), n)
		elif key.begins_with("s:"):
			state.add_seeds(StringName(key.substr(2)), n)
		elif key == "coins":
			state.coins += n
	if not reward.is_empty():
		state.changed.emit()


func reward_text(story: Dictionary) -> String:
	var parts := PackedStringArray()
	var reward: Dictionary = story.get("reward", {})
	for k in reward:
		var key := String(k)
		var n := int(reward[k])
		if key.begins_with("m:"):
			parts.append("%s ×%d" % [state.item_name(key.substr(2)), n])
		elif key.begins_with("s:"):
			var d := state.get_def(StringName(key.substr(2)))
			parts.append("%s 종자 ×%d" % [d.display_name.split(" (")[0] if d else key.substr(2), n])
		elif key == "coins":
			parts.append("%d 코인" % n)
	return ", ".join(parts)


# ---------------- 선물 ----------------

## 선물할 수 있는 것: [{"key", "name", "count"}] — 꽃(f:)·만든 것(p:)·재료(m:, 쓰는 아이템 빼고)
func giftables() -> Array:
	var out: Array = []
	var fk: Array = state.flowers.keys()
	fk.sort_custom(GameState.name_less)
	for id in fk:
		var n := int(state.flowers[id])
		if n > 0:
			var d := state.get_def(id)
			var fname := d.display_name.split(" (")[0] if d else String(id)
			out.append({"key": "f:" + String(id), "name": fname if fname.contains("꽃") else fname + " 꽃", "count": n})
	var pk: Array = state.products.keys()
	pk.sort()
	for id in pk:
		var n2 := int(state.products[id])
		if n2 > 0:
			out.append({"key": "p:" + String(id), "name": String(state.recipe(String(id)).get("name", id)), "count": n2})
	var ik: Array = state.sorted_item_ids(state.items.keys())
	for id in ik:
		var n3 := int(state.items[id])
		var def := state.item_def(String(id))
		if n3 > 0 and String(def.get("kind", "")) != "usable":
			out.append({"key": "m:" + String(id), "name": state.item_name(String(id)), "count": n3})
	return out


func _matches(pattern: String, key: String) -> bool:
	if pattern == key:
		return true
	if pattern == "f:any":
		return key.begins_with("f:") or key == "m:" + FlowerPlot.PRIME_ITEM   # 최고 등급 꽃도 꽃 (2026-12-18 — 예전엔 보통 꽃보다 덜 반겼어요)
	if pattern == "p:any":
		return key.begins_with("p:")
	if pattern.begins_with("kind:") and key.begins_with("m:"):
		return String(state.item_def(key.substr(2)).get("kind", "")) == pattern.substr(5)
	return false


## love · like · neutral · dislike (구체적인 것이 먼저: 정확한 id → kind/any)
func taste(id: String, key: String) -> String:
	var g: Dictionary = (data.get(id, {}) as Dictionary).get("gifts", {})
	for exact in [true, false]:
		for tier in ["love", "like", "dislike"]:
			for p in g.get(tier, []):
				var ps := String(p)
				var is_exact := not (ps.ends_with(":any") or ps.begins_with("kind:"))
				if is_exact == exact and _matches(ps, key):
					return tier
	return "neutral"


func _take(key: String) -> bool:
	var id := key.substr(2)
	match key.substr(0, 2):
		"f:":
			if int(state.flowers.get(StringName(id), 0)) <= 0:
				return false
			state._take_flowers(StringName(id), 1)
			return true
		"p:":
			if int(state.products.get(id, 0)) <= 0:
				return false
			state.products[id] = int(state.products[id]) - 1
			if int(state.products[id]) <= 0:
				state.products.erase(id)
			state.changed.emit()
			return true
		"m:":
			return state.take_item(id, 1)
	return false


## 선물하기 → {"ok", "tier", "line", "hearts_up"}
func give(id: String, key: String, day: int) -> Dictionary:
	if gifted_today(id, day) or not _take(key):
		return {"ok": false}
	var rec := _rec(id)
	rec["gift_day"] = day
	var tier := taste(id, key)
	var known: Array = rec["known"]
	if not known.has(key):
		known.append(key)
	rec["known_tiers"] = rec.get("known_tiers", {})
	(rec["known_tiers"] as Dictionary)[key] = tier
	var up := _add(id, _r(tier, {"love": 80, "like": 45, "neutral": 20, "dislike": -20}[tier]))
	var lines: Dictionary = (data.get(id, {}) as Dictionary).get("gift_lines", {})
	var line := String(lines.get(tier, {"love": "정말 좋아!", "like": "고마워.", "neutral": "고마워.", "dislike": "음… 고마워."}[tier]))
	return {"ok": true, "tier": tier, "line": line, "hearts_up": up}


## 수첩용: 알게 된 취향 {key: tier}
func known_tastes(id: String) -> Dictionary:
	return _rec(id).get("known_tiers", {})
