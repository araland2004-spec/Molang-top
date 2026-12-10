extends Node
## 사운드 매니저 (autoload 「Snd」) — 몰랑팝 사운드 기획 v0.1 의 ID 규칙.
## 소리 파일은 assets/audio/sfx/<id>.ogg|.wav, assets/audio/bgm/<id>.ogg 에 넣으면 자동으로 그 파일을 울려요.
## 파일이 아직 없으면 fallback(지금의 synth.gd 합성음을 부르는 함수)을 대신 불러요 → 파일을 넣기 전과 소리가 같아요.
##   Snd.sfx("pl_merge_s", func(): synth.tone(...))
##   Snd.sfx("pl_combo", fb, 2.0 * combo)   # 피치를 반음 단위로 올리기
## 볼륨: Save.d["vol_bgm"](기본 0.6) · Save.d["vol_sfx"](기본 0.8). 효과음 끄기는 기존 Save.d["muted"] 그대로.
## 화면별 BGM(교차)은 bgm.gd 「Bgm.set_scene」 이 이 ID 로 파일을 찾아 틀어요. (설정 볼륨 막대·남은 효과음 연결은 로드맵 B 다음 조각)

const SFX_DIR := "res://assets/audio/sfx/"
const BGM_DIR := "res://assets/audio/bgm/"
const VOL_BGM_DEFAULT := 0.6
const VOL_SFX_DEFAULT := 0.8
const POOL := 8

## 기획서 ID (파일 이름 = 소문자 ID)
const BGM_IDS := ["bgm_home", "bgm_play", "bgm_daily", "bgm_result", "bgm_night"]
const JINGLE_IDS := ["jg_stage_clear", "jg_new_record", "jg_game_over", "jg_awaken", "jg_box_open", "jg_rare", "jg_league_up"]
const SFX_IDS := [
	"ui_tap", "ui_tap_big", "ui_tab", "ui_toggle", "ui_open", "ui_close", "ui_buy", "ui_error", "ui_reward",
	"mol_poke_1", "mol_poke_2", "mol_poke_3", "mol_hop", "mol_heart",
	"pl_throw", "pl_land", "pl_merge_s", "pl_merge_m", "pl_merge_l", "pl_shiny", "pl_combo", "pl_warning", "pl_merge_2048", "pl_merge_opal",
	"it_shake", "it_hammer", "it_undo", "it_tilt", "it_x2",
]

var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _cache := {}      # id → AudioStream 또는 null(파일 없음)


func _ready() -> void:
	for i in POOL:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	get_tree().node_added.connect(_on_node_added)


## 모든 버튼에 누름 소리: 기본 ui_tap. 버튼에 meta "snd" 로 바꿔요 (ui_tap_big · ui_tab · ui_toggle · ui_close, "none" = 소리 없음)
## 소리 파일이 없으면 조용해요 (예전과 같음). 따로 소리를 내는 버튼(아이템·스테이지 창 아이템 고르기 등)은 "none".
func _on_node_added(n: Node) -> void:
	if n is BaseButton and not n.has_meta("snd_hook"):
		n.set_meta("snd_hook", true)
		n.pressed.connect(_btn_snd.bind(n))


func _btn_snd(b: BaseButton) -> void:
	if not is_instance_valid(b):
		return
	var id := str(b.get_meta("snd", "ui_tap"))
	if id != "none":
		sfx(id)


func vol_sfx() -> float:
	return clampf(float(Save.d.get("vol_sfx", VOL_SFX_DEFAULT)), 0.0, 1.0)


func vol_bgm() -> float:
	return clampf(float(Save.d.get("vol_bgm", VOL_BGM_DEFAULT)), 0.0, 1.0)


func sfx_muted() -> bool:
	return bool(Save.d.get("muted", false)) or vol_sfx() <= 0.0


## 「mol_poke」처럼 번호 없이 부르면 _1~_3 중 있는 것을 골라요
func _resolve(id: String) -> String:
	if id == "mol_poke":
		return "mol_poke_%d" % (randi() % 3 + 1)
	return id


## 파일을 찾아 한 번만 불러 두기 (웹에서도 ResourceLoader 로 pck 안 파일을 봐요)
func stream_for(id: String, dir := SFX_DIR) -> AudioStream:
	var key := dir + id
	if _cache.has(key):
		return _cache[key]
	var s: AudioStream = null
	for ext in [".ogg", ".wav", ".mp3"]:
		var p: String = dir + id + ext
		if ResourceLoader.exists(p):
			s = load(p) as AudioStream
			if s:
				break
	_cache[key] = s
	return s


func has_sfx(id: String) -> bool:
	return stream_for(_resolve(id)) != null


## 효과음 한 번. 파일이 있으면 파일, 없으면 fallback. semi = 반음 단위 피치
func sfx(id: String, fallback := Callable(), semi := 0.0) -> void:
	if sfx_muted():
		return
	var s := stream_for(_resolve(id))
	if s == null:
		if fallback.is_valid():
			fallback.call()
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = s
	p.pitch_scale = pow(2.0, semi / 12.0)
	p.volume_db = linear_to_db(vol_sfx())
	p.play()
