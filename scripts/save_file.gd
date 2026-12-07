class_name SaveFile
extends RefCounted
## 저장 파일을 안전하게 쓰고 읽어요 (로드맵 Phase 8 「저장/불러오기 완성」 첫 조각).
## - 쓰기: 먼저 `<이름>.tmp` 에 다 쓰고, 지금 저장을 `<이름>.bak`(한 번 전 저장)으로 옮긴 뒤, tmp 를 진짜 이름으로 바꿔요.
##   쓰는 도중에 꺼져도(정전·강제 종료) 진짜 저장이나 한 번 전 저장 중 하나는 멀쩡히 남아요.
## - 읽기: 진짜 저장이 없거나 깨졌으면 한 번 전 저장을 읽어요. 깨진 파일은 `<이름>.broken` 으로 남겨 두고
##   (덮어써서 잃지 않게) 다음 저장 때 지워지지 않아요.
## - 저장 칸 여러 개는 [미정] — 지금은 칸 하나(경로 하나)만 써요.

const TMP_EXT := ".tmp"
const BAK_EXT := ".bak"
const BROKEN_EXT := ".broken"


static func exists(path: String) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + BAK_EXT)


## 사전을 JSON 으로 안전하게 써요. 성공하면 true.
static func write(path: String, data: Dictionary) -> bool:
	var tmp := path + TMP_EXT
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("저장 실패(열기): %s — %s" % [tmp, error_string(FileAccess.get_open_error())])
		return false
	var text := JSON.stringify(data, "  ")
	if not f.store_string(text):
		f.close()
		push_warning("저장 실패(쓰기): " + tmp)
		return false
	f.close()
	# 다 쓴 것을 다시 읽어 확인 (디스크가 가득 찼을 때 등)
	if _read_dict(tmp).is_empty():
		push_warning("저장 실패(확인): " + tmp)
		return false
	var g_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		# 지금 저장이 멀쩡할 때만 한 번 전 저장으로 남김 (깨진 걸로 좋은 백업을 덮지 않게)
		if _read_dict(path).is_empty():
			_keep_broken(path)
		else:
			var g_bak := ProjectSettings.globalize_path(path + BAK_EXT)
			if FileAccess.file_exists(path + BAK_EXT):
				DirAccess.remove_absolute(g_bak)
			DirAccess.rename_absolute(g_path, g_bak)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(g_path)
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), g_path)
	if err != OK:
		push_warning("저장 실패(이름 바꾸기): %s" % error_string(err))
		return false
	return true


## 읽은 결과: {"data": 사전(못 읽으면 빈 사전), "from_backup": 한 번 전 저장에서 읽었는가, "broken": 진짜 저장이 깨져 있었는가}
static func read(path: String) -> Dictionary:
	var result := {"data": {}, "from_backup": false, "broken": false}
	if FileAccess.file_exists(path):
		var d := _read_dict(path)
		if not d.is_empty():
			result.data = d
			return result
		result.broken = true
		_keep_broken(path)
	if FileAccess.file_exists(path + BAK_EXT):
		var b := _read_dict(path + BAK_EXT)
		if not b.is_empty():
			result.data = b
			result.from_backup = true
	return result


## 새로 하기: 진짜 저장과 한 번 전 저장을 지워요 (깨진 파일 보관본은 남김).
static func remove(path: String) -> void:
	for p in [path, path + BAK_EXT, path + TMP_EXT]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


static func _read_dict(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	# JSON.parse_string 은 깨진 글에 오류를 찍어서, 조용히 실패를 돌려주는 JSON.parse 를 씀
	var json := JSON.new()
	if json.parse(f.get_as_text()) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	return json.data


## 깨진 저장을 `.broken` 으로 옮겨 둠 (나중에 살펴볼 수 있게, 예전 보관본은 새것으로 바꿈)
static func _keep_broken(path: String) -> void:
	var g_broken := ProjectSettings.globalize_path(path + BROKEN_EXT)
	if FileAccess.file_exists(path + BROKEN_EXT):
		DirAccess.remove_absolute(g_broken)
	DirAccess.rename_absolute(ProjectSettings.globalize_path(path), g_broken)
	push_warning("깨진 저장을 보관했어요: " + path + BROKEN_EXT)
