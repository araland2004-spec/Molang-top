extends RefCounted
## 이름 거르기 [사용자 요청 2026-12-09] — 욕·비방·성적인 말·운영자 사칭은 이름으로 못 써요.
## 목록은 data/name_filter.json (스위치 data/features.json `name_filter`).
## 띄어쓰기·숫자·기호를 빼고 소문자로 바꿔서 비교해요 → 「시 1 발」 「s.h.i.t」 같은 것도 걸려요.

static var _words: Array = []


static func _load() -> void:
	if not _words.is_empty():
		return
	var t := FileAccess.get_file_as_string("res://data/name_filter.json")
	var j = JSON.parse_string(t) if t != "" else null
	if j is Dictionary:
		_words = j.get("words", [])


static func normalize(s: String) -> String:
	var out := ""
	for ch in s.to_lower():
		var c := ch.unicode_at(0)
		var keep := (c >= 0xAC00 and c <= 0xD7A3) or (c >= 0x3131 and c <= 0x318E) or (c >= 97 and c <= 122)
		if keep:
			out += ch
	return out


## 못 쓰는 이름이면 true
static func bad(name: String) -> bool:
	if not Save.feat("name_filter", true):
		return false
	_load()
	var n := normalize(name)
	if n == "":
		return false
	for w in _words:
		if n.contains(normalize(str(w))):
			return true
	return false
