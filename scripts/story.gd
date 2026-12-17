extends RefCounted
## 게임 안 이야기 (스위치 features.json story, 글 data/story.json) [사용자 결정 2026-12-17]
##  · 기록 기계가 하는 말: rec("키", 예전 글, {바꿀 값})  — 스위치를 끄면 예전 글(안내 몰랑이)
##  · 몰랑이 대사: lines(k, "birth"|"ear"|"tail"|"awake"|"g1"|"g2")   k = 숫자 단계(int) 또는 상자 몰랑이 id(String)
##  · 각성(스위치 awake_tap): Lv.5 가 되고 귀·꼬리까지 다 자란 몰랑이는 그 자리에서 빛나며 머리 위에 느낌표 → 누르면 대화와 함께 각성
## 저장(없으면 migrate 가 채움): "cine" 첫 영상을 봤나 · "met" 첫 대화를 나눈 아이들 · "met_old" 이 기능 전부터 있던 아이들 · "awk" 각성한 숫자들

const Mol := preload("res://scripts/ui/mol.gd")
const PATH := "res://data/story.json"
static var _d := {}


static func _s():
	return Engine.get_main_loop().root.get_node_or_null("/root/Save")


static func data() -> Dictionary:
	if _d.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_d = j if j is Dictionary else {"rec": {}, "mol": [], "box": {}}
	return _d


static func on() -> bool:
	var s = _s()
	return s != null and s.feat("story", false) and not data().get("mol", []).is_empty()


# ───────── 기록 기계 ─────────

static func rec(key: String, old: Array, vals := {}) -> Array:
	var src = data().get("rec", {}).get(key)
	if not on() or not (src is Array):
		return old
	return src.map(func(x): return str(x).format(vals))


# ───────── 몰랑이 대사 ─────────

static func key_of(k) -> String:
	return ("b:" + k) if k is String else "t:%d" % int(k)


static func _row(k) -> Dictionary:
	if k is String:
		return data().get("box", {}).get(k, {})
	for e in data().get("mol", []):
		if int(e.get("t", 0)) == int(k):
			return e
	return {}


static func lines(k, what: String) -> Array:
	if not on():
		return []
	var v = _row(k).get(what, [])
	return v if v is Array else [str(v)]


static func title(k) -> String:
	return str(_row(k).get("title", ""))


static func _list(key: String) -> Array:
	var v = _s().d.get(key, [])
	return v if v is Array else []


static func met(k) -> bool:
	return not on() or lines(k, "birth").is_empty() or _list("met").has(key_of(k))


static func met_before(k) -> bool:
	return _list("met_old").has(key_of(k))


static func mark_met(k) -> void:
	var l := _list("met")
	if not l.has(key_of(k)):
		l.append(key_of(k))
	_s().d["met"] = l
	_s().save()


# ───────── 각성 ─────────

static func awake_on() -> bool:
	return on() and _s().feat("awake_tap", false)


static func awakened(t: int) -> bool:
	if not awake_on():
		return true
	for x in _list("awk"):
		if int(x) == t:
			return true
	return false


## 빛나며 기다리는 중인가: Lv.5 + 귀·꼬리까지 자람 + 아직 각성 전
static func awake_ready(k) -> bool:
	if k is String or not awake_on() or awakened(int(k)):
		return false
	return _s().mol_lv(int(k)) >= load("res://scripts/isles.gd").evolve_lv() and grown(int(k))


static func grown(t: int) -> bool:
	var g = _s().Grow
	return not g.on() or g.stage(t) >= g.LAST


static func awaken(t: int) -> void:
	if awakened(t):
		return
	var l := _list("awk")
	l.append(t)
	_s().d["awk"] = l
	_s().save()


# ───────── 첫 영상 ─────────

static func cine_due() -> bool:
	var s = _s()
	return on() and s.feat("intro_cine", false) and not bool(s.d.get("cine", false)) and str(s.d.get("onb", "")) == ""


## 예전 저장: 이미 하던 사람은 첫 영상이 저절로 뜨지 않고, 이미 Lv.5 인 아이는 각성한 걸로(섬에서 되돌아오지 않게),
## 이미 있던 아이들은 「할 말이 있어요」 표시만 (한 마리씩 눌러서 들어요). 스위치가 꺼져 있어도 기록해 둬서 나중에 켜도 섞이지 않아요
static func migrate() -> void:
	var s = _s()
	if s == null:
		return
	if not s.d.has("awk"):
		var a := []
		for t in range(s.DEX_FROM, s.DEX_TO + 1):
			if s.mol_lv(t) >= load("res://scripts/isles.gd").evolve_lv():
				a.append(t)
		s.d["awk"] = a
	if not s.d.has("met"):
		var o := []
		for t in range(s.DEX_FROM, s.DEX_TO + 1):
			if s.dex_has(t):
				o.append(key_of(t))
		for id in s.boxmol():
			if int(s.boxmol()[id]) > 0:
				o.append(key_of(str(id)))
		s.d["met"] = []
		s.d["met_old"] = o
