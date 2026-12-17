extends RefCounted
## 능력 있는 몰랑이 스킨 · 플레이 화면 (상점 「몰랑이」·「화면」 탭) [사용자 요청 2026-12-16]
## 목록·가격·능력은 data/skins.json. 산 기록은 광고 제거와 같은 Save.d["iap"](scripts/monet.gd), 쓰는 중인 것은 Save.d["skin"] · Save.d["board"](없으면 기본).
## 능력은 「쓰는 동안만」 먹히고, 점수·랭킹에는 닿지 않아요. 스위치 features.json skin_shop 을 끄면 모양도 능력도 꺼져요(산 기록은 남음).

static var _data := {}
static var trying := {}      # 「한 판 입어 보기」: 다음 판 한 번만 모양만 {slot, id} (저장 안 함, 능력 없음)


static func on() -> bool:
	return Save.feat("skin_shop")


static func list(slot: String) -> Array:
	if _data.is_empty():
		_data = Save._read_json("res://data/skins.json")
	return _data.get(slot, [])


static func row(slot: String, id: String) -> Dictionary:
	for r in list(slot):
		if str(r["id"]) == id:
			return r
	return {}


## 플레이 상품 id → 줄 (없으면 빈 것)
static func product(pid: String) -> Dictionary:
	for slot in ["mol", "board"]:
		for r in list(slot):
			if str(r.get("pid", "")) == pid and pid != "":
				return r
	return {}


static func pids() -> Array:
	var out := []
	if on():
		for slot in ["mol", "board"]:
			for r in list(slot):
				if r.has("pid"):
					out.append(str(r["pid"]))
	return out


static func owned(slot: String, r: Dictionary) -> bool:
	if r.is_empty():
		return false
	if r.get("free", false):
		return true
	if r.has("pid"):
		return Save.monet != null and Save.monet.owns(str(r["pid"]))
	return slot == "mol" and (Save.d.get("skins", []) as Array).has(str(r["id"]))


## 지금 쓰는 것 ("" = 기본)
static func worn(slot: String) -> String:
	var id := str(Save.d.get("skin" if slot == "mol" else "board", ""))
	if id == "basic" or id == "" or not on():
		return ""
	return id if owned(slot, row(slot, id)) else ""


static func wear(slot: String, id: String) -> bool:
	if id != "" and not owned(slot, row(slot, id)):
		return false
	Save.farm_collect_silent()      # 섬 능력이 바뀌기 전까지 번 것은 예전 능력으로 정산
	Save.d["skin" if slot == "mol" else "board"] = id if id != "" or slot == "board" else "basic"
	Save.save()
	Save.jelly_changed.emit()
	return true


## 젤리로 사던 스킨: 젤리를 상자에만 쓰면(jelly_box_only) 몰랑이 레벨 합으로 받아요
static func can_get(r: Dictionary) -> bool:
	if Save.jelly_box_only():
		return Save.mol_lv_sum() >= int(r.get("lvsum", 30))
	return int(Save.d["jelly"]) >= int(r.get("jelly", 0))


static func buy_jelly(id: String) -> bool:
	var r := row("mol", id)
	var cost := int(r.get("jelly", 0))
	if cost <= 0 or owned("mol", r) or not can_get(r):
		return false
	if Save.jelly_box_only(): cost = 0
	Save.d["jelly"] = int(Save.d["jelly"]) - cost
	var arr: Array = Save.d.get("skins", [])
	arr.append(id)
	Save.d["skins"] = arr
	return wear("mol", id)


## 쓰는 중인 스킨·화면의 능력 k 값 합 (없으면 0)
static func ab(k: String) -> float:
	var s := 0.0
	for slot in ["mol", "board"]:
		var id := worn(slot)
		if id == "":
			continue
		var a: Dictionary = row(slot, id).get("ab", {})
		if str(a.get("k", "")) == k:
			s += float(a.get("v", 0))
	return s


static func ab_text(r: Dictionary) -> String:
	var a: Dictionary = r.get("ab", {})
	var v := int(a.get("v", 0))
	match str(a.get("k", "")):
		"ejelly": return "무한 모드 젤리 +%d%%" % v
		"farm": return "섬이 버는 젤리 +%d%%" % v
		"gift": return "오늘의 무료 선물 %d배" % v
		"dup": return ("솜털이가 버는 젤리 %d배" if Save.econ2() else "상자 중복 젤리 %d배") % v + ("" if Save.box_on() else " (준비 중)")
		"cap": return "섬 모으는 시간 +%d시간" % v
		"paid": return "무한 모드 보상 판 하루 +%d번" % v
	return "능력 없음" if r.get("free", false) else "모양만 바뀌어요"


## 판을 시작할 때 쓸 모양 {mol, board} — 입어 보기 중이면 그 칸만 바꿔 한 번 써요
static func for_game() -> Dictionary:
	var out := {"mol": worn("mol"), "board": worn("board")}
	if trying.has("slot"):
		out[trying["slot"]] = trying["id"]
	trying = {}
	return out
