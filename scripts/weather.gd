class_name Weather
extends Node3D
## 오늘 날씨 (맑음·흐림·비) [제안, 2026-12-08]. 규칙은 data/rules/weather_rules.tres.
## - 아침마다 roll(year, day_index, season) 으로 정해요. 해·날로 정한 시드라 불러오기를 해도 같은 날은 같은 날씨.
## - 비: 심은 바깥 화단이 젖어 있고(flower_plot 이 is_raining() 을 봐요), 카메라 둘레에 빗줄기, 하늘이 어두워요.
## - 저장: main.gd 의 "weather" (없으면 그날 시드로 다시 정함 → 예전 저장도 그대로 읽힘)

signal changed

const RULES_PATH := "res://data/rules/weather_rules.tres"
const NAMES := {"sunny": "맑음", "cloudy": "흐림", "rain": "비"}

var rules: WeatherRules
var today := "sunny"
var _rain: CPUParticles3D


func _ready() -> void:
	add_to_group("weather")
	rules = load(RULES_PATH) as WeatherRules
	if rules == null:
		rules = WeatherRules.new()
	_rain = CPUParticles3D.new()
	_rain.name = "Rain"
	_rain.amount = 260
	_rain.lifetime = 0.9
	_rain.preprocess = 0.9
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = Vector3(11, 0.5, 11)
	_rain.direction = Vector3(0.15, -1, 0.05)
	_rain.spread = 2.0
	_rain.gravity = Vector3.ZERO
	_rain.initial_velocity_min = 13.0
	_rain.initial_velocity_max = 16.0
	var streak := BoxMesh.new()
	streak.size = Vector3(0.022, 0.4, 0.022)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.7, 0.8, 0.95, 0.6)
	streak.material = m
	_rain.mesh = streak
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.emitting = false
	add_child(_rain)


func _process(_delta: float) -> void:
	if not _rain.emitting:
		return
	var cam := get_viewport().get_camera_3d()
	if cam:
		# 카메라가 보는 땅 둘레 위에서 내려요
		var p := cam.global_position
		var fwd := -cam.global_transform.basis.z
		var ground := p + fwd * (p.y / maxf(0.2, -fwd.y)) if fwd.y < -0.1 else p
		_rain.global_position = Vector3(ground.x, ground.y + 9.0, ground.z)


func roll(year: int, day_index: int, season: int) -> String:
	if rules.first_day_sunny and year == 1 and day_index == 0:
		return "sunny"
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150 + year * 1000 + day_index * 7
	var s := clampi(season, 0, 3)
	var r := rng.randf()
	var rain := rules.rain_chance[s] if s < rules.rain_chance.size() else 0.2
	if r < rain:
		return "rain"
	var cloudy := rules.cloudy_chance[s] if s < rules.cloudy_chance.size() else 0.2
	if rng.randf() < cloudy:
		return "cloudy"
	return "sunny"


func set_today(w: String) -> void:
	today = w if NAMES.has(w) else "sunny"
	_rain.emitting = today == "rain"
	changed.emit()


func is_raining() -> bool:
	return today == "rain"


## 하늘 밝기 배율 (main.gd 의 빛 계산에 곱해요)
func light_factor() -> float:
	match today:
		"rain":
			return rules.rain_light
		"cloudy":
			return rules.cloudy_light
	return 1.0


func display_name() -> String:
	return NAMES.get(today, "맑음")


## 실내에선 빗줄기를 숨겨요
func set_indoors(on: bool) -> void:
	_rain.visible = not on
