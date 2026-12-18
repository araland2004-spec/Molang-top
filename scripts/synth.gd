extends Node
## 작은 신스: 웹 버전 tone(f0, f1, dur, vol, type) 과 같은 효과음.

const RATE := 22050.0
const FILL := 660      # 약 0.03초
var player: AudioStreamPlayer
var pb: AudioStreamGeneratorPlayback
var voices: Array = []    # [파형(_waves 의 한 칸), 어디까지 냈나]
var springs: Array = []   # 스프링 소리 (spring 참고)
var muted := false


func _ready() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.12
	player = AudioStreamPlayer.new()
	player.stream = gen
	player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM   # 웹에서도 실시간 합성
	add_child(player)
	player.play()
	pb = player.get_stream_playback()


func tone(f0: float, f1: float, dur: float, vol: float, kind := "sine") -> void:
	if muted or voices.size() >= 12:      # 동시에 12개까지 (많이 겹치면 어차피 안 들리고 계산만 무거움)
		return
	# 설정의 효과음 크기(기본 80%)를 따라요 — 기본값이면 예전 크기 그대로
	var sv: float = Snd.vol_sfx() if is_instance_valid(Snd) else 0.8
	if sv <= 0.001:
		return
	player.volume_db = linear_to_db(sv / 0.8)
	var key := "%s %.3f %.3f %.4f %.4f" % [kind, f0, f1, dur, vol]
	if not _waves.has(key):
		if _waves.size() >= 240:
			_waves.clear()
		_waves[key] = {"s": PackedFloat32Array(), "ph": 0.0, "t": 0.0, "f0": f0, "f1": f1, "dur": dur, "vol": vol, "kind": kind, "end": false}
	voices.append([_waves[key], 0])


## 소리 한 개의 파형을 upto 번째 샘플까지만 이어서 만들어요. 같은 소리는 다시 계산하지 않고 그대로 써요 [2026-12-18 합칠 때 움찔하던 것]
var _waves := {}
func _grow(w: Dictionary, upto: int, dt: float) -> void:
	var smp: PackedFloat32Array = w["s"]
	if w["end"] or smp.size() >= upto:
		return
	w["s"] = PackedFloat32Array()      # 베껴 쓰지 않게 잠깐 비워 둠
	var ph: float = w["ph"]
	var t: float = w["t"]
	var f0: float = w["f0"]
	var f1: float = maxf(w["f1"], 1.0)
	var dur: float = w["dur"]
	var vol: float = w["vol"]
	var kind: String = w["kind"]
	# 높이·크기 변화를 샘플마다 pow 로 다시 구하지 않고, 한 번 구한 뒤 곱해 나감 (같은 소리, 계산은 훨씬 가벼움)
	var k0 := t / dur
	var f := f0 * pow(f1 / f0, k0)
	var g := vol * pow(0.001 / vol, k0) if vol > 0.001 else 0.0
	var rf := pow(f1 / f0, dt / dur)
	var rg := pow(0.001 / vol, dt / dur) if vol > 0.001 else 1.0
	var kk := 1 if kind == "square" else (2 if kind == "saw" else (3 if kind == "triangle" else (4 if kind == "pop" else 0)))
	while smp.size() < upto:
		if t >= dur:
			w["end"] = true
			break
		ph += f * dt
		if ph >= 1.0:
			ph -= 1.0
		f *= rf
		g *= rg
		var s: float
		if kk == 0: s = sin(ph * TAU)
		elif kk == 1: s = 1.0 if ph < 0.5 else -1.0
		elif kk == 2: s = ph * 2.0 - 1.0
		elif kk == 3: s = 1.0 - 4.0 * absf(ph - 0.5)
		else:      # pop [사용자 요청 2026-12-11]: 말랑한 「뽁」 — 5ms 동안 부드럽게 커져서 딸깍 소리가 안 나고, 2배음을 살짝 섞어 둥글게
			var sn := sin(ph * TAU)
			s = (sn + 0.18 * sin(ph * TAU * 2.0)) * minf(t / 0.005, 1.0)
		smp.append(s * g * 0.6)
		t += dt
	w["ph"] = ph
	w["t"] = t
	w["s"] = smp


## 스프링 소리 「도잉·또잉」 [사용자 요청 2026-12-10]: 높이가 용수철처럼 위아래로 흔들리다 잦아들어요.
##   f 기본 높이 · dur 길이 · vol 크기 · depth 흔들림 폭(0.2 = ±20%) · wob0→wob1 흔들림 빠르기(초당, 점점 느려짐)
##   glide0 처음 높이 배율(0.6 = 낮게 시작해 「도→잉」 올라감) · warm 0 = 맑은 사인, 1 = 둥글고 두툼한 소리 · delay 늦게 시작(여운 메아리)
func spring(f: float, dur: float, vol: float, depth: float, wob0: float, wob1: float, glide0 := 0.6, warm := 0.0, delay := 0.0) -> void:
	if muted or springs.size() >= 6:
		return
	var sv: float = Snd.vol_sfx() if is_instance_valid(Snd) else 0.8
	if sv <= 0.001:
		return
	player.volume_db = linear_to_db(sv / 0.8)
	# [ph, wph, t, f, dur, vol, depth, wob0, wob1, glide0, warm]
	springs.append([0.0, 0.0, -delay, f, dur, vol, depth, wob0, wob1, glide0, warm])


func _mix_springs(buf: PackedVector2Array, n: int, dt: float) -> void:
	for v in springs:
		var ph: float = v[0]
		var wph: float = v[1]
		var t: float = v[2]
		var f: float = v[3]
		var dur: float = v[4]
		var vol: float = v[5]
		var depth: float = v[6]
		var wob0: float = v[7]
		var wob1: float = v[8]
		var gl: float = v[9] - 1.0
		var warm: float = v[10]
		var ka := 4.0 / dur      # 크기 줄어드는 빠르기
		var kw := 2.5 / dur      # 흔들림 폭 줄어드는 빠르기
		# exp 를 샘플마다 다시 구하지 않고 곱해 나감 (tone 과 같은 방식, 웹에서 가볍게)
		var t0 := maxf(t, 0.0)
		var ea := exp(-t0 * ka)
		var ew := exp(-t0 * kw)
		var eg := exp(-t0 / 0.05)
		var ra := exp(-dt * ka)
		var rw := exp(-dt * kw)
		var rg := exp(-dt / 0.05)
		for i in n:
			if t >= dur:
				break
			if t < 0.0:          # 메아리: 아직 시작 전
				t += dt
				continue
			var w := wob0 + (wob1 - wob0) * (t / dur)
			wph += w * dt
			if wph >= 1.0:
				wph -= 1.0
			var ff := f * (1.0 + gl * eg) * (1.0 + depth * ew * sin(wph * TAU))
			ph += ff * dt
			if ph >= 1.0:
				ph -= 1.0
			var x := ph * TAU
			var sn := sin(x)
			var smp := sn
			if warm > 0.0:      # 2·3배음을 더해 둥글고 두툼하게 (sin2x = 2·sin·cos, sin3x = 3sin − 4sin³)
				smp += warm * (0.8 * sn * cos(x) + 0.12 * (3.0 * sn - 4.0 * sn * sn * sn))
				smp = smp / (1.0 + 0.35 * warm * absf(smp))
			var g := vol * minf(t / 0.006, 1.0) * ea * clampf((dur - t) / (dur * 0.2), 0.0, 1.0)
			var a := smp * g * 0.6
			buf[i] += Vector2(a, a)
			ea *= ra
			ew *= rw
			eg *= rg
			t += dt
		v[0] = ph
		v[1] = wph
		v[2] = t
	springs = springs.filter(func(v): return v[2] < v[4])


func _process(_dt: float) -> void:
	if pb == null or (voices.is_empty() and springs.is_empty()):
		return      # [최적화 12-08] 낼 소리가 없으면 빈 소리를 만들어 넣지 않아요 (멈춘 동안은 원래 조용해요)
	var n := pb.get_frames_available()
	if n <= 0:
		return
	# 한 화면에 최대 FILL 만큼만 미리 만들어요 (소리는 같고, 시작하는 순간 0.12초치를 몰아서 만들다 움찔하던 것을 나눔) [2026-12-18]
	n = mini(n, FILL + int(_dt * RATE))
	var buf := PackedVector2Array()
	buf.resize(n)
	var dt := 1.0 / RATE
	if not springs.is_empty():
		_mix_springs(buf, n, dt)
	for v in voices:
		var w: Dictionary = v[0]
		var at: int = v[1]
		_grow(w, at + n, dt)
		var smp: PackedFloat32Array = w["s"]
		var m := mini(n, smp.size() - at)
		for i in m:
			var q := smp[at + i]
			buf[i] += Vector2(q, q)
		v[1] = at + n
	voices = voices.filter(func(v): return not v[0]["end"] or v[1] < v[0]["s"].size())
	pb.push_buffer(buf)
