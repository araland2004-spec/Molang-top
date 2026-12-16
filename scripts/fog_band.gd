extends ColorRect
## 화면 위·아래 안개 띠 (스위치 isle_fog_band · 값 data/fog_band.json) — 사용자 요청 2026-12-16.
## 평소엔 가장자리만 옅게 덮고, 섬을 바꿀 때 pulse() 로 잠깐 화면 전체를 덮었다가 걷어요.
## 화면 블러를 쓰지 않아요 (폰 웹에서 비쌈). 사각형 한 장 + 짧은 셰이더.

const PATH := "res://data/fog_band.json"

var conf := {
	"top_size": 0.16, "bottom_size": 0.10, "top_alpha": 0.85, "bottom_alpha": 0.70,
	"wobble": 0.018, "drift": 0.035, "pulse_in": 0.22, "pulse_hold": 0.05, "pulse_out": 0.42,
	"tint_from_sky": 0.75, "fog_tint": "#eef5f8",
}
var _tw: Tween


func _init() -> void:
	if FileAccess.file_exists(PATH):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if d is Dictionary:
			for k in d:
				if conf.has(k):
					conf[k] = d[k]
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color.WHITE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/fog_band.gdshader")
	for k in ["top_size", "bottom_size", "top_alpha", "bottom_alpha", "wobble", "drift"]:
		m.set_shader_parameter(k, float(conf[k]))
	material = m
	set_sky(Color(conf["fog_tint"]), Color(conf["fog_tint"]))


## 하늘 색(위·아래)에 맞춰 안개 색을 정해요. 낮·밤이 바뀌어도 띠가 따로 놀지 않게.
func set_sky(top: Color, bot: Color) -> void:
	var fog := Color(conf["fog_tint"])
	var k := float(conf["tint_from_sky"])
	var m := material as ShaderMaterial
	m.set_shader_parameter("top_color", fog.lerp(top, k))
	m.set_shader_parameter("bottom_color", fog.lerp(bot, k))


var cover := 0.0


func set_cover(v: float) -> void:
	cover = clampf(v, 0.0, 1.0)
	(material as ShaderMaterial).set_shader_parameter("cover", clampf(v, 0.0, 1.0))


## 안개가 화면을 덮었다가 걷혀요. scale = 시간 배수 (세로 넘기기는 조금 길게).
func pulse(scale := 1.0) -> void:
	if _tw and _tw.is_valid():
		_tw.kill()
	_tw = create_tween()
	_tw.tween_method(set_cover, 0.0, 1.0, float(conf["pulse_in"]) * scale).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tw.tween_interval(float(conf["pulse_hold"]) * scale)
	_tw.tween_method(set_cover, 1.0, 0.0, float(conf["pulse_out"]) * scale).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## 안개를 v 까지 덮거나(1) 걷어요(0). 끝날 때까지 기다릴 수 있게 Tween 을 돌려줘요.
func cover_to(v: float, dur: float) -> Tween:
	if _tw and _tw.is_valid():
		_tw.kill()
	var from := cover
	_tw = create_tween()
	_tw.tween_method(set_cover, from, v, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return _tw
