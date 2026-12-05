class_name Sfx
extends Node
## 임시 효과음: 녹음 파일 없이 코드로 만든 짧은 소리 (나중에 진짜 소리로 바꿀 자리).
## Sfx.play("pickup") 처럼 어디서든 불러요. 소리 크기는 설정의 '소리 크기'(마스터 버스).

const RATE := 22050

static var _inst: Sfx
var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	_inst = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 8:
		var a := AudioStreamPlayer.new()
		a.volume_db = -8.0
		add_child(a)
		_players.append(a)
	_streams["pickup"] = _tones([[880.0, 0.07], [1320.0, 0.16]], 0.5)
	_streams["plant"] = _mix(_sweep(170.0, 80.0, 0.14, 0.7), _noise(0.05, 0.25, 0.3))
	_streams["water"] = _wav(_noise(0.42, 0.35, 0.82))
	_streams["harvest"] = _tones([[659.0, 0.07], [880.0, 0.07], [1047.0, 0.07], [1319.0, 0.22]], 0.45)
	_streams["weed"] = _mix(_noise(0.12, 0.45, 0.4), _sweep(380.0, 180.0, 0.12, 0.3))
	_streams["pest"] = _mix(_noise(0.1, 0.4, 0.2), _sweep(900.0, 500.0, 0.1, 0.25))
	_streams["soil_up"] = _wav(_sweep(220.0, 330.0, 0.12, 0.45))
	_streams["soil_land"] = _mix(_sweep(130.0, 60.0, 0.12, 0.8), _wobble(260.0, 0.35, 0.35))
	_streams["gather"] = _mix(_noise(0.18, 0.4, 0.55), _sweep(240.0, 160.0, 0.14, 0.35))
	_streams["refill"] = _mix(_noise(0.5, 0.3, 0.9), _sweep(300.0, 600.0, 0.5, 0.15))
	_streams["click"] = _tones([[1200.0, 0.035]], 0.25)
	_streams["select"] = _tones([[760.0, 0.05]], 0.25)
	_streams["step_done"] = _tones([[784.0, 0.08], [1175.0, 0.18]], 0.4)
	_streams["quest"] = _tones([[523.0, 0.12], [659.0, 0.12], [784.0, 0.12], [1047.0, 0.4]], 0.45)
	_streams["sleep"] = _tones([[784.0, 0.18], [659.0, 0.18], [523.0, 0.45]], 0.35)
	_streams["deny"] = _tones([[220.0, 0.08], [196.0, 0.12]], 0.3)
	_streams["bloom"] = _tones([[1047.0, 0.08], [1568.0, 0.25]], 0.3)


static func play(name: String, pitch := 1.0) -> void:
	if _inst == null or not _inst._streams.has(name):
		return
	var a := _inst._players[_inst._next]
	_inst._next = (_inst._next + 1) % _inst._players.size()
	a.stream = _inst._streams[name]
	a.pitch_scale = pitch * randf_range(0.97, 1.03)
	a.play()


# ---- 소리 만들기 ----

func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var v := int(clampf(samples[i], -1.0, 1.0) * 32000.0)
		data.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w


func _env(t: float, dur: float) -> float:
	var attack := minf(0.008, dur * 0.2)
	if t < attack:
		return t / attack
	return pow(1.0 - (t - attack) / maxf(dur - attack, 0.001), 2.0)


func _tone_samples(freq: float, dur: float, vol: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var s := sin(TAU * freq * t) * 0.8 + sin(TAU * freq * 2.0 * t) * 0.15
		out[i] = s * _env(t, dur) * vol
	return out


func _tones(notes: Array, vol: float) -> AudioStreamWAV:
	var all := PackedFloat32Array()
	for n in notes:
		all.append_array(_tone_samples(n[0], n[1], vol))
	return _wav(all)


func _sweep(f0: float, f1: float, dur: float, vol: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := lerpf(f0, f1, t / dur)
		phase += TAU * f / RATE
		out[i] = sin(phase) * _env(t, dur) * vol
	return out


func _wobble(freq: float, dur: float, vol: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := freq * (1.0 + 0.25 * sin(TAU * 14.0 * t) * (1.0 - t / dur))
		phase += TAU * f / RATE
		out[i] = sin(phase) * _env(t, dur) * vol
	return out


## smooth: 0(거친 소리) ~ 0.95(부드러운 물소리)
func _noise(dur: float, vol: float, smooth: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var last := 0.0
	for i in n:
		var t := float(i) / RATE
		last = lerpf(randf_range(-1.0, 1.0), last, smooth)
		out[i] = last * _env(t, dur) * vol * (1.0 + smooth * 2.0)
	return out


func _mix(a: PackedFloat32Array, b: PackedFloat32Array) -> AudioStreamWAV:
	var n := maxi(a.size(), b.size())
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = (a[i] if i < a.size() else 0.0) + (b[i] if i < b.size() else 0.0)
	return _wav(out)
