extends Node
## 배경 음악.
## 앞 4곡(c0~c3)은 동숲처럼 잔잔한 곡 (1분 반 길이 반복, 처음부터 열림). 기본은 「시간대에 맞춰」: 아침·낮·저녁·밤마다 바뀌어요.
## 그 뒤 12곡은 웹 버전 MOLBGM 을 녹음해 둔 짧은 곡(t0~t11)으로, 플레이 25분마다 한 곡씩 열려요.
## 「차례대로」면 한 곡을 두 번 돈 뒤 다음 곡으로 넘어가요.

signal track_changed(i: int)
signal unlocked(name: String)

const CALM := ["아침 산책", "오후의 낮잠", "바닷가 오솔길", "별 보는 밤"]
const NAMES := ["아침 산책", "오후의 낮잠", "바닷가 오솔길", "별 보는 밤"]     # 예전 칩튠 12곡은 가볍고 분위기에 안 맞아서 뺌
const TRACK_MIN := 25
const CALM_DB := -9.0      # 잔잔한 곡: 말소리·효과음을 가리지 않게 작게
const OLD_DB := 3.0

## 화면별 음악 (사운드 기획 v0.1): assets/audio/bgm/<id>.ogg 가 있으면 화면이 바뀔 때 부드럽게 바꿔 틀어요.
## 파일이 없으면 지금처럼 잔잔한 곡(시간대·고른 곡) 그대로. 「음악」 창에서 곡을 직접 고르면(시간대 끔) 그 곡을 계속 들어요.
const SCENE_DB := -6.0      # [미정] 화면별 음악 파일 기본 크기 (파일을 받으면 들어 보고 맞춤)
const FADE := 0.8           # 화면 바뀔 때 교차 시간(초)
const SCENE_BGM := {"home": "bgm_home", "play": "bgm_play", "daily": "bgm_daily", "result": "bgm_result"}

var player: AudioStreamPlayer
var player_b: AudioStreamPlayer      # 교차할 때 잠깐 쓰는 두 번째 플레이어
var scene_kind := "home"
var scene_id := ""                   # 지금 트는 화면별 음악 ID ("" = 잔잔한 곡)
var _base_db := CALM_DB
var _fade_tw: Tween
var cur := 0
var loops := 0
var last_open := 0


func _ready() -> void:
	player = AudioStreamPlayer.new()
	add_child(player)
	player.finished.connect(_on_finished)
	player_b = AudioStreamPlayer.new()
	add_child(player_b)
	if not Save.d.has("bgm_v2"):
		# 잔잔한 곡 4개가 앞에 생겨서 예전 번호를 뒤로 밀고, 모두 「시간대에 맞춰」로 시작
		Save.d["bgm_track"] = int(Save.d.get("bgm_track", 0)) + CALM.size()
		Save.d["bgm_auto"] = true
		Save.d["bgm_v2"] = true
	if int(Save.d.get("bgm_track", 0)) >= NAMES.size():
		Save.d["bgm_track"] = 0
	cur = clampi(int(Save.d.get("bgm_track", 0)), 0, tracks_open() - 1)
	last_open = tracks_open()
	if is_on():
		var id := _scene_pick("home")
		if id != "":
			scene_id = id      # 홈 음악 파일이 있으면 처음부터 그것 (잔잔한 곡 → 교차 없이)
			_switch(Snd.stream_for(id, Snd.BGM_DIR), SCENE_DB, false)
		else:
			_play(time_track() if auto() else cur)


func is_on() -> bool:
	return bool(Save.d.get("bgm_on", true))


func seq() -> bool:
	return bool(Save.d.get("bgm_seq", true))


## 시간대에 맞춰 듣기 (기본 켜짐)
func auto() -> bool:
	return bool(Save.d.get("bgm_auto", true))


## 지금 시각(한국)에 맞는 잔잔한 곡: 6~11시 아침 · 11~17시 낮 · 17~21시 저녁 · 그 밖은 밤
func time_track() -> int:
	var h := int(Time.get_datetime_dict_from_unix_time(int(Time.get_unix_time_from_system()) + 9 * 3600)["hour"])
	if h >= 6 and h < 11:
		return 0
	if h >= 11 and h < 17:
		return 1
	if h >= 17 and h < 21:
		return 2
	return 3


func tracks_open() -> int:
	return NAMES.size()


func _path(i: int) -> String:
	return "res://assets/bgm/c%d.ogg" % clampi(i, 0, CALM.size() - 1)


func _play(i: int) -> void:
	cur = i
	loops = 0
	scene_id = ""
	_switch(load(_path(i)), CALM_DB, false)
	track_changed.emit(i)


## 설정 볼륨(기본 60%)을 곱한 크기. 기본값이면 예전 크기 그대로
func _db(base: float) -> float:
	var v: float = Snd.vol_bgm() if is_instance_valid(Snd) else 0.6
	if v <= 0.001:
		return -80.0
	return base + linear_to_db(v / 0.6)


## 볼륨 설정이 바뀌면 바로 반영
func apply_volume() -> void:
	if _fade_tw and _fade_tw.is_valid():
		return
	player.volume_db = _db(_base_db)


## 곡 바꾸기: fade 면 지금 곡을 줄이면서 새 곡을 키워요 (교차)
func _switch(st: AudioStream, base_db: float, fade: bool) -> void:
	_base_db = base_db
	if _fade_tw and _fade_tw.is_valid():
		_fade_tw.kill()
	player_b.stop()
	if fade and player.playing:
		# 지금 곡은 두 번째 플레이어로 넘겨 줄이고, 첫 플레이어(끝 신호 연결)가 새 곡
		player_b.stream = player.stream
		player_b.volume_db = player.volume_db
		player_b.play(player.get_playback_position())
		player.stream = st
		player.volume_db = -40.0
		player.play()
		_fade_tw = create_tween().set_parallel()
		_fade_tw.tween_property(player, "volume_db", _db(base_db), FADE)
		_fade_tw.tween_property(player_b, "volume_db", -40.0, FADE)
		_fade_tw.chain().tween_callback(player_b.stop)
	else:
		player.stream = st
		player.volume_db = _db(base_db)
		player.play()


## 화면이 바뀔 때 부르기: "home" · "play" · "daily" · "result"
func set_scene(kind: String) -> void:
	scene_kind = kind
	if not is_on():
		return
	var id := _scene_pick(kind)
	if id == scene_id and player.playing:
		return
	if id == "":
		# 화면별 파일이 없음 → 잔잔한 곡. 이미 잔잔한 곡이 나오고 있으면 끊지 않아요
		if scene_id != "" or not player.playing:
			cur = time_track() if auto() else cur
			loops = 0
			scene_id = ""
			_switch(load(_path(cur)), CALM_DB, true)
			track_changed.emit(cur)
		return
	var st: AudioStream = Snd.stream_for(id, Snd.BGM_DIR)
	if st is AudioStreamOggVorbis:
		st.loop = id != "bgm_result"      # 결과 음악은 한 번만, 나머지는 반복
	elif st is AudioStreamWAV and id != "bgm_result":
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		if st.loop_end <= 0:
			st.loop_end = int(st.get_length() * st.mix_rate)
	scene_id = id
	_switch(st, SCENE_DB, true)


## 이 화면에 틀 파일 ID ("" = 파일 없음 → 잔잔한 곡). 곡을 직접 골랐으면(시간대 끔) 늘 ""
func _scene_pick(kind: String) -> String:
	if not auto() or not is_instance_valid(Snd):
		return ""
	var ids: Array = []
	match kind:
		"home":
			if time_track() == 3:
				ids.append("bgm_night")      # 밤(21~6시) 홈은 밤 음악이 있으면 그것
			ids.append("bgm_home")
		"daily":
			ids.append_array(["bgm_daily", "bgm_play"])
		"result":
			# 결과 음악 파일이 없으면 지금 나오던 음악을 그대로
			return "bgm_result" if Snd.stream_for("bgm_result", Snd.BGM_DIR) != null else scene_id
		_:
			ids.append(str(SCENE_BGM.get(kind, "bgm_home")))
	for id in ids:
		if Snd.stream_for(id, Snd.BGM_DIR) != null:
			return id
	return ""


func _on_finished() -> void:
	if scene_id != "":
		# 화면별 음악 중 반복이 아닌 것(결과 음악)이 끝남 → 홈 음악(또는 잔잔한 곡)으로
		scene_id = ""
		var id := _scene_pick("home")
		if id != "":
			scene_id = id
			_switch(Snd.stream_for(id, Snd.BGM_DIR), SCENE_DB, false)
		else:
			_play(time_track() if auto() else cur)
		return
	loops += 1
	if auto():
		var t := time_track()
		if t != cur:
			_play(t)
		else:
			player.play()
		return
	var open := tracks_open()
	if seq() and open > 1 and loops >= 2:
		_play((cur + 1) % open)
		Save.d["bgm_track"] = cur
	else:
		player.play()


func set_on(v: bool) -> void:
	Save.d["bgm_on"] = v
	Save.save()
	if v:
		scene_id = ""
		_play(time_track() if auto() else cur)
		set_scene(scene_kind)
	else:
		player.stop()
		player_b.stop()


func toggle() -> void:
	set_on(not is_on())


func set_auto(v: bool) -> void:
	Save.d["bgm_auto"] = v
	Save.d["bgm_on"] = true
	Save.save()
	_play(time_track() if v else cur)
	if v:
		set_scene(scene_kind)


func set_track(i: int) -> void:
	if i < 0 or i >= tracks_open():
		return
	Save.d["bgm_track"] = i
	Save.d["bgm_on"] = true
	Save.d["bgm_auto"] = false
	Save.save()
	_play(i)


func set_seq(v: bool) -> void:
	Save.d["bgm_seq"] = v
	Save.save()


func _process(_dt: float) -> void:
	var o := tracks_open()
	if o > last_open:
		last_open = o
		unlocked.emit(NAMES[o - 1])
