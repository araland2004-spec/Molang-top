extends Node2D
## 몰랑팝 숫자 판 — 웹 버전(index.html 첫 번째 스크립트)의 소프트바디 물리·규칙을 그대로 옮긴 것.
## 좌표는 웹과 같은 판 단위(W=360, H=468). 화면 크기에 맞춰 부모가 scale 로 키움.

signal score_changed(score: int)
signal info_changed()
signal toast(text: String)
signal finished(kind: String, reason: String)   # kind: "over" | "clear"
signal items_changed()
signal made(t: int, shiny: bool)   # 합쳐서 숫자를 만들 때마다 (도감 기록 · 반짝이)
signal buzz(ms: int)   # 진동 (웹: 합치기 8/16, 세게 던지기 12, 클리어 30, 끝 60)

const INK := Color("#111113")
const MILK := Color("#f4f4f2")
const FRAME := Color("#2F6F78")      # 판 테두리: 앱 색(청록)에 맞춰 살짝 푸르게 (예전 #434348 회색)
const FRAME_HI := Color("#8FD3D8")
const WELL := Color("#D3ECF4")       # 판 바닥 (예전 #151517) — 아래로 갈수록 조금 더 어두워요
const EDGE := Color("#151517")
var _cur_off := Vector2.ZERO
const COLORS := ["#ff4034", "#ffe135", "#5cff3a", "#2bf5b0", "#4a94ff", "#ad66ff", "#ff3aa6", "#ff7f33", "#d6ff33", "#f2f2f2", "#2ff3ff", "#6f7dff", "#dc4dff"]

const W := 360.0
const ASPECT := 1.3
static var H := W * ASPECT      # 판 높이 — [사용자 요청 2026-12-14] sobosuba 판 비율이면 무한에서 W × physics.json sobo_board.aspect (스위치 sobo_board)
const SHELF_TOP := 35.0
const SHELF_BOT := 65.0
const ROW_Y := 50.0
const ROW_AREA := 0.65
const ROW_ROUND := 0.58
const SENSOR_Y := 150.0
const MEM_A := 21.0
const MEM_B := 32.0
const MEM_TRAVEL := 21.0
const PRESS_FULL := 3.5          # 반원이 「꽉 눌림」으로 보는 깊이 (작을수록 예민)
const REST_SPD := 12.0           # 평균 속도가 이보다 느리면 쉬기 시작 (px/s)
const REST_AFTER := 1.2          # 그만큼 계속 제자리면 쉼 (초) — 짧으면 쌓인 숫자가 굳어 흘러내리지 않았음
const REST_MIN := 14             # 숫자가 이만큼 넘을 때만 쉬기 (적을 땐 모두 끝까지 말랑하게 흘러요)
const REST_DRIFT := 2.5          # 중심이 이 안에서만 움직이면 제자리 떨림 (px)
const WAKE_SPD := 50.0           # 이보다 빠른 숫자가 닿으면 깨움
var heavy_blobs := 14          # 숫자가 이보다 많으면 가벼운 계산 (겹침 정리 1번)
const CHAMFER := 80.0
const MERGE_SUBSTEPS := 10
const GRAV := 1100.0
const DAMP := 0.9994
const SUB := 3
const H_STEP := 1.0 / (60.0 * SUB)
const QMAX := 4
const LANE_H := 30.0
const ODDS := [10, 12, 18, 20, 18, 13, 7, 2]
## 무한 모드: 큰 숫자(64~256)가 덜 나오게 → 8192 가 첫 번째 큰 고비 (예전엔 너무 쉽게 나왔음)
const ODDS_ENDLESS := [17, 19, 21, 18, 13, 8, 3, 1]
const ROCK_FROM := 19
const MISS_LIMIT := 3
const MISS_WAIT := 2.2
const COMBO_MAX := 10
const TILT_SECS := 8.0
# 연속 합치기: 던질 때마다 그 숫자가 뭔가와 합쳐지면 +1, 아무것도 못 합치면 0으로.
# 점수 = 숫자 × 연쇄 × (1 + 0.5×연속), 최대 ×5. 빨리 막 던지는 건 도움이 안 되고(던지기 단위),
# 헛던지면 바로 끊겨서 꾸준히 맞히는 판일수록 점수가 팍팍 올라가요.
const STREAK_STEP := 0.5
const STREAK_MAX := 8
const STREAK_WAIT := 2.5
const TIER_MAX := 899
## 합치면 몇 단계 뛰나: 보통은 두 배(1단계), 반짝이(금빛 테두리)가 끼면 네 배(2단계: 32 + 32 → 128)
const MERGE_STEP := 1
const SHINY_STEP := 2
# 몸 둘레 점 개수 (웹 버전 10 + r×0.3). GDScript 는 느려서 조금 줄임 — 모양은 곡선으로 부드럽게 그림
const POINTS_BASE := 8.0
const POINTS_PER_R := 0.18      # 숫자 고리 점 수: 점이 적으면 동글동글 딱딱해 보였음 (0.13 → 0.18)

var num_font: Font
var txt_font: Font

# ── 상태 ──
var blobs: Array = []
var pending: Array = []
var particles: Array = []
var floaters: Array = []
var queue: Array = []
var touches := {}
var warp_fx: Array = []
var score := 0
var best := 0
var max_tier := 0
var busy := 0.0
var over := false
var gauge := [0.0, 0.0]
var warn_on := false     # 양쪽 반원이 다 많이 눌렸을 때 경고음 한 번 (pl_warning, 파일이 있을 때만)
var press := [0.0, 0.0]
var combo_t := 0.0
var combo := 0
var shake := 0.0
var clock := 0.0
var next_id := 1
var big_start := 0      # 「최고 몰랑이와 시작」 판이면 데려온 숫자 단계(0 = 보통 판) — 최고 기록·주간 랭킹에 안 올라요 [사용자 요청 2026-12-16]
var tick := 0
var tilt_now := 0.0
var tilt_g := 0.0
var tilt_btn := 0
var tilt_deg := 0.0
var tilt_cos := 1.0
var shake_t := 0.0
var shake_ph := 0.0
var shake_ax := 0.0
var shake_ay := 0.0
var shake_ang := 0.0
var shake_safe := 0.0

var chamfer := CHAMFER
var rest_count := -1
var run_id := 0          # 판마다 새 번호: 같은 판 보상을 두 번 받지 않게
var got_items := 0       # 무한 모드: 이번 판에 목표 게이지로 받은 아이템 수
var thrown := 0          # 무한 모드: 이번 판에 던진 수 (던지기 제한 없음, 보여 주기만)
var sensor_y := SENSOR_Y
## [사용자 요청 2026-12-15 「위로 잘 올라가게 · 판이 너무 작아」] 대기줄·반원을 판 안에서 아래로 row_off 만큼 내려 대기줄 위에 빈자리를 둬요
## (physics.json sobo_board.row_off, 그 판을 쓰는 모드만 — 다른 판은 0 이라 예전 자리)
var row_off := 0.0
var sensor_lift := 0.0     # 섬 살리기로 양쪽 원이 올라간 만큼 (무한 모드만 · scripts/revive.gd lift, 오늘의 판·스테이지는 0)
var sensor_off := 0.0      # 양쪽 반원만 더 아래로 (physics.json sobo_board.sensor_off) — 판을 세로로 키워도 반원 아래 놀이 칸 깊이(판 길이)는 그대로 두려고
var row_y := ROW_Y
var shelf_top := SHELF_TOP
var shelf_bot := SHELF_BOT
var sensor_clock := 0.0
var pegs: Array = []
var bars: Array = []
var warps: Array = []
var glues: Array = []      # 끈끈이 구슬 [x, y, r, 붙잡은 숫자(Blob 또는 null), 쉬는 시간, 출렁임] [사용자 결정 2026-12-16: 포탈 대신]

var miss_count := 0
var miss_watch = null
var held_combo := 0
var held_shot := 0
var streak := 0
var streak_on := true
var shot_wait := {}      # 던진 숫자 id → 아직 못 합친 채 지난 시간
var streak_bonus := 0.0  # 화면 표시용
var shot_no := 0

var hammer_left := 0
var hammer_armed := false
var undo_left := 0
var undo_snap = null
var tilt_left := 0
var tilt_t := 0.0
var x2_left := 0
var x2_armed := false
var shake_left := 0

var up_count := 0
var up_tier := 0
var board_tier := 0
var mode := "endless"     # "endless" | "stage" | "daily"(오늘의 판: 고정 순서 · 규칙 하나)
var daily_rule := ""      # 오늘의 판 규칙 id (league.gd RULES)
var rng := RandomNumberGenerator.new()    # 오늘의 판: 모두 같은 순서로 나오게 날짜로 씨앗을 심어요
var shiny_p := 0.0        # 반짝이 몰랑이 확률 (화면 쪽에서 넣어 줌)
var stage_idx := 0
var throws_left := 0
var prog := 0
var out_t := 0.0
var since_merge := 0.0
var clear_t := 0.0

var stages: Array = []
var item_at := {"shake": 18, "undo": 26, "hammer": 41, "tilt": 56, "x2": 71}
var endless_at := {"shake": 40, "hammer": 70, "tilt": 120, "undo": 160, "x2": 197}
var daily_left := {}     # 화면 쪽에서 채워 줌: 무한 모드 아이템 남은 수(하루 무료 + 가방)

# 입력
var sel = null
var pull := 0.0
var aim := 0.0

var tiers_r := PackedFloat64Array()
## 배열을 잠깐 떼어 내는 자리표: 로컬로 꺼낸 배열을 고칠 때 Blob 쪽이 같은 배열을 잡고 있으면
## 고닷이 매번 통째로 복사해요(쓰기 시 복사). 꺼낸 동안 이걸 꽂아 두면 제자리에서 고쳐져서 훨씬 가벼움.
var _E := PackedFloat64Array()
var synth = null    # 소리 (game_screen 이 넣어 줌)


class Blob:
	var air_t := 0.0        # 아무 데도 안 닿은 채 지난 시간(구슬 물리 되튐용)
	var boost_t := 0.0      # 공중에 있다 막 닿은 뒤 이 시간 동안만 되튐을 키워요(쌓여서 가만히 있는 더미는 안 키움)
	var fly := false        # 천천히 던지기(throw_slow): 던진 뒤 처음 닿을 때까지 천천히 나는 중
	var hole := 0.0         # 던질 때 대기줄에서 차지하던 폭 (빠져나갈 때까지 비워 둘 자리, row_wait)
	var fly_end := 0.0      # 날기가 끝난 때(age) — 파고드는 힘(punch)은 여기서부터 줄어요
	var boing := -1.0       # 대기줄에 들어온 뒤 지난 시간(도오옹 출렁임), 음수 = 끔
	var boing_a := 0.0      # 출렁임 크기
	var slow_in := false    # 지금 들어오는 숫자(느릿하게) — 옆에서 덩달아 출렁이는 숫자는 false
	var pow := 0.0          # 던질 때 당긴 세기 0~1 (구슬 물리: 세게 던질수록 쌓인 숫자 틈을 파고듦)
	var bead := 0.0         # 구슬 고리 물리(scripts/bead_phys.gd)일 때 그릴 때 밖으로 넓힐 양 = 구슬 반지름
	var fl := 0.0            # 납작하게 퍼진 정도 0~1 (닿아 있으면 차오르고 공중이면 빠져요 · physics.json flat) [사용자 요청 2026-12-11]
	var rest := false        # 멈춰서 쉬는 중: 움직임 계산을 건너뜀 (반원 누름은 계속 셈)
	var anchor := Vector2(-999, -999)   # 쉬기 판정: 이 자리에서 크게 안 벗어나면 「제자리 떨림」으로 봄
	var woke := 0.0          # 막 깨어난 뒤 잠깐: 모양 되돌리기가 튀어 오르는 속도로 바뀌지 않게
	var still := 0.0
	var mean := Vector2.ZERO   # 평균 속도 (bead_phys 가 C++ 에서 받아 둠)
	var spd := 0.0
	var spd_avg := 100.0
	var id := 0
	var t := 0
	var r := 0.0
	var n := 0
	var s := 1.0
	var age := 0.0
	var cx := 0.0
	var cy := 0.0
	var min_y := 0.0
	var dead := false
	var over := false
	var lane := false
	var lane_v := 0.0
	var lane_t := 0.0
	var wob := 0.0
	var load := 0.0
	var load_next := 0.0
	var row := false
	var af := 1.0
	var ga := 0.0
	var gb := 0.0
	var entering := false
	var above_t := 0.0
	var tx := 0.0
	var w := 0.0
	var L := 0.0
	var A0 := 0.0
	var flag := false
	var sq := 0.0
	var c_sq := 3.4
	var x0 := 0.0
	var x1 := 0.0
	var y0 := 0.0
	var y1 := 0.0
	var touch := false
	var hit := false
	var launch := false
	var launch_up := false
	var shot := 0
	var land_snd := false    # 던진 뒤 처음 닿을 때 pl_land 한 번 (파일이 있을 때만)
	var wild := false
	var rock := false
	var sleep := false
	var warp_cd := 0.0
	var warp_n := 0
	var tri_ok := true
	var tri_idx := PackedInt32Array()   # 그리기용 삼각형 번호 (매 프레임 한 번만 나눠서 그대로 그려요, 12-13)
	var shiny := false       # 반짝이 몰랑이 (금빛 테두리·반짝임)
	var a0 := 0.0            # 처음 점들을 둘러 놓은 시작 각 (돌아간 각도 = 지금 점 각 - 처음 각)
	var pop_a := 0.18    # 「퐁」 크기
	var pop_t := 0.0     # 새로 합쳐진 젤리의 「퐁」(그림만 1→1.18→1)
	var rx := PackedFloat64Array()
	var ry := PackedFloat64Array()
	var x := PackedFloat64Array()
	var y := PackedFloat64Array()
	var px := PackedFloat64Array()
	var py := PackedFloat64Array()
	var vx := PackedFloat64Array()
	var vy := PackedFloat64Array()
	var sx := PackedFloat64Array()
	var sy := PackedFloat64Array()

	## [2026-12-16 끊김] 던질 때마다 되돌리기용으로 모든 숫자를 베껴요. 예전엔 숫자마다 get_property_list() 로 변수 목록을
	## 새로 만들어서(숫자 30개면 한 번 던질 때 3~5ms, 폰 웹에선 그 몇 배) 던지는 순간 뚝 끊겼어요 → 변수 이름 목록은 한 번만 만들어 둬요.
	static var _clone_names: Array = []
	func clone() -> Blob:
		var b := Blob.new()
		if _clone_names.is_empty():
			for p in get_property_list():
				if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
					_clone_names.append(p["name"])
		for nm in _clone_names:
			var v = get(nm)
			if v is PackedFloat64Array:
				v = v.duplicate()
			b.set(nm, v)
		return b


## 무한 모드만 숫자 몰랑이를 조금 크게 → 판이 빨리 차서 어려워져요 [사용자 결정 12-06: 8192 가 너무 쉬움, 4096 도 약간 어렵게]
## 스테이지·오늘의 판은 1.0 그대로. 값은 [미정] — 봇으로 맞춘 임시값
const ENDLESS_SIZE := 1.2
var size_k := 0.0
var size_override := 0.0     # 시험용 (봇으로 크기 맞출 때)


func _init() -> void:
	tiers_r.resize(TIER_MAX + 1)
	_set_size(1.0)


var size_sobo_on := false   # 지금 tiers_r 이 sobosuba 크기 곡선인지 (스위치 size_sobo)


func _set_size(k: float, sobo := false) -> void:
	if is_equal_approx(k, size_k) and sobo == size_sobo_on:
		return
	size_k = k
	size_sobo_on = sobo
	if sobo:
		# [사용자 요청 2026-12-12] sobosuba 화면에서 잰 숫자 크기: 판 폭 대비 지름 = a × g^단계 (4 → 0.09 · 256 → 0.24 · 4096 → 0.44)
		# 무한·스테이지 같은 크기 (예전 무한 1.2배를 대신해요). 값은 data/physics.json size_sobo
		var all = JSON.parse_string(FileAccess.get_file_as_string("res://data/physics.json"))
		var c: Dictionary = all.get("size_sobo", {}) if all is Dictionary else {}
		var a := float(c.get("a", 0.0687)); var g := float(c.get("g", 1.167))
		var knee := int(c.get("knee", 13)); var tail := float(c.get("tail", 30.0)); var tg := float(c.get("tail_g", 0.75))
		var half := W * 0.5
		var rk := half * a * pow(g, knee)
		for i in TIER_MAX + 1:
			tiers_r[i] = k * (half * a * pow(g, i) if i <= knee else rk + tail * (1.0 - pow(tg, i - knee)))
		return
	# 크기 배수 (data/physics.json size_mul, [사용자 요청 2026-12-12 「크기를 2배 정도로」] 넓이 2배 = 반지름 1.41배) · 판 폭을 넘지 않게 지름 최대 size_max_d × 판 폭
	var sm := 1.0
	var dmax := 2.0
	var allp = JSON.parse_string(FileAccess.get_file_as_string("res://data/physics.json"))
	if allp is Dictionary and Save.feat("size_big", true):
		sm = float(allp.get("size_mul", 1.0)); dmax = float(allp.get("size_max_d", 2.0))
	for i in TIER_MAX + 1:
		tiers_r[i] = minf(W * 0.5 * dmax, sm * k * (17.0 * pow(1.135, i) if i <= 12 else 17.0 * pow(1.135, 12) + 22.0 * (1.0 - pow(0.8, i - 12))))


static func tier_color(t: int) -> Color:
	return Color(COLORS[t % COLORS.size()])


static func num_text(t: int) -> String:
	if t < 63:
		var n := 1 << t
		if n < 10000000:
			return str(n)
	var v := pow(2.0, t)
	for u in [[1e15, "Q"], [1e12, "T"], [1e9, "B"], [1e6, "M"]]:
		if v >= u[0]:
			var q: float = v / u[0]
			return (str(roundi(q)) if q >= 100 else str(snappedf(q, 0.1))) + u[1]
	return str(int(v))


## 큰 수 표기 (로드맵 F1) [자동 결정 2026-12-07]: 9,999 까지는 쉼표, 그 위는 만·억·조 (1.2만 · 34만 · 1.2억).
## 10 보다 작으면 소수 한 자리(0 이면 뺌), 그 위는 버림 정수 — 젤리·생산량 칩처럼 좁은 곳에 써요
static func big_text(n: int) -> String:
	var neg := n < 0
	var a := absi(n)
	var out := ""
	if a < 10000:
		out = score_text(a)
	else:
		out = str(a)
		for u in [[1000000000000.0, "조"], [100000000.0, "억"], [10000.0, "만"]]:
			if a >= u[0]:
				var q: float = a / u[0]
				if q < 10.0:
					var f := floorf(q * 10.0) / 10.0
					out = (str(int(f)) if is_equal_approx(f, floorf(f)) else "%.1f" % f) + u[1]
				else:
					out = score_text(int(floorf(q))) + u[1]
				break
	return ("-" if neg else "") + out


static func score_text(n: int) -> String:
	var s := str(n)
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "," + out
	return out


func tone(f0: float, f1: float, dur: float, vol: float, kind := "sine") -> void:
	if synth:
		synth.tone(f0, f1, dur, vol, kind)


## 합치기 소리 [사용자 요청 2026-12-10] (스위치 merge_sfx_v2, 끄면 예전 소리)
## 예전: 연쇄마다 +12% 높아지지만 연쇄는 늘 한 단계 큰 숫자를 만들어 단계마다 −11% 낮아져서 → 서로 지워져 모두 같은 높이로 들렸어요.
## 지금: 연쇄 1~10 = 도·레·미·솔·라·(높은)도… 5음 음계로 한 칸씩 올라감, 숫자 크기는 아주 조금만(단계당 −1.5%).
##   2048 = 짧은 「도잉」(낮게 시작해 튀어 오르며 빠르게 떨림) · 4096 이상(오팔) = 둥글고 낮은 「또잉」이 천천히 흔들리다 잦아들고 메아리 여운
const PENTA := [0, 2, 4, 7, 9, 12, 14, 16, 19, 21]
const T_DOING := 11      # 1 << 11 = 2048
const T_TTOING := 12     # 1 << 12 = 4096 (오팔)
var merge_sfx_v2 := true
var merge_sfx_soft := true      # [사용자 요청 2026-12-11] sobosuba 처럼 말랑한 「뽁」 소리 (스위치 merge_sfx_soft, 끄면 merge_sfx_v2 소리)

## 말랑한 합치기 소리: 물방울이 톡 터지듯 짧게 올라가는 「뽁」 + 아주 작은 낮은 「웅」. 오래 울리거나 떨리지 않아요.
## 연쇄마다 도·레·미·솔·라… 로 올라가는 건 그대로, 큰 숫자일수록 낮고 둥글게. 2048 = 깊은 「뽀옹」 · 4096 이상 = 더 낮은 「뿌웅」 + 작은 반짝
func _merge_soft(nt: int, c: int, mid: String) -> void:
	var semi: float = PENTA[c - 1]
	if nt >= T_TTOING:
		var g := 150.0 * pow(0.944, mini(nt - T_TTOING, 4))
		var fo := func():
			tone(g * 0.55, g * 1.4, 0.15, 0.24, "pop")
			tone(g * 0.5, g * 0.28, 0.5, 0.13, "pop")
			tone(g * 4.0, g * 4.5, 0.22, 0.03, "pop")
		sfx("pl_merge_opal", fo)
	elif nt == T_DOING:
		var fd := func():
			tone(120.0, 330.0, 0.12, 0.23, "pop")
			tone(110.0, 70.0, 0.34, 0.11, "pop")
		sfx("pl_merge_2048", fd)
	else:
		var f := 392.0 * pow(2.0, semi / 12.0) * pow(0.97, nt)
		var fm := func():
			tone(f * 0.55, f * 1.5, 0.075, 0.2, "pop")
			tone(f * 0.5, f * 0.35, 0.14, 0.07, "pop")
			if c >= 3:
				tone(f * 2.0, f * 2.6, 0.05, 0.05, "pop")
		sfx(mid, fm, semi)
	if combo > 1:
		sfx("pl_combo", Callable(), semi - 2.0)


## 던진 숫자가 처음 닿을 때 작은 「퐁」 (말랑 소리일 때만 · 파일 pl_land 가 있으면 그 파일). 큰 숫자일수록 낮게
func land_sound(b) -> void:
	if not merge_sfx_soft:
		sfx("pl_land")
		return
	var f := 260.0 * pow(0.93, b.t)
	var fl := func(): tone(f * 0.7, f * 1.25, 0.06, 0.07, "pop")
	sfx("pl_land", fl)

func merge_sound(nt: int) -> void:
	var c := clampi(combo, 1, 10)
	var mid := "pl_merge_s" if nt <= 5 else ("pl_merge_m" if nt <= 9 else "pl_merge_l")
	if merge_sfx_soft:
		_merge_soft(nt, c, mid)
		return
	if not merge_sfx_v2:
		var f0 := 760 * pow(0.89, nt) * (1 + (c - 1) * 0.12)
		var fb0 := func():
			tone(f0 * 0.7, f0 * 1.05, 0.1, 0.16)
			tone(f0 * 0.5, f0 * 0.34, 0.26, 0.14)
		sfx(mid, fb0, 2.0 * (c - 1))
		if combo > 1:
			sfx("pl_combo", Callable(), 2.0 * (c - 2))
		return
	var semi: float = PENTA[c - 1]
	var sp: bool = synth != null and synth.has_method("spring")
	if nt >= T_TTOING:
		var g := 196.0 * pow(0.944, mini(nt - T_TTOING, 4))     # 더 큰 숫자일수록 반음씩 낮고 묵직하게 (4단계까지)
		var fbo := func():
			tone(g * 1.5, g * 2.2, 0.06, 0.10)                    # 톡 (시작)
			if sp:
				synth.spring(g, 1.8, 0.22, 0.22, 7.0, 2.5, 0.55, 0.8)
				synth.spring(g, 1.8, 0.08, 0.22, 7.0, 2.5, 0.55, 0.8, 0.13)    # 메아리 여운
				synth.spring(g, 1.6, 0.035, 0.22, 7.0, 2.5, 0.55, 0.8, 0.29)
		sfx("pl_merge_opal", fbo)
	elif nt == T_DOING:
		var fbd := func():
			tone(528.0, 792.0, 0.06, 0.10)
			if sp:
				synth.spring(330.0, 0.55, 0.22, 0.12, 14.0, 9.0, 0.6, 0.4)
		sfx("pl_merge_2048", fbd)
	else:
		var f := 523.0 * pow(2.0, semi / 12.0) * pow(0.985, nt)
		var fb := func():
			tone(f * 0.7, f * 1.05, 0.1, 0.16)
			tone(f * 0.5, f * 0.34, 0.26, 0.14)
			if c >= 3:
				tone(f * 2.0, f * 2.02, 0.12, 0.05, "triangle")    # 3연쇄부터 위에 반짝 한 음
		sfx(mid, fb, semi)
	if combo > 1:
		sfx("pl_combo", Callable(), semi - 2.0)   # 연쇄 딩 (파일이 있을 때만)


## 기획서 ID 효과음 (assets/audio/sfx/<id>.ogg 가 있으면 그 파일, 없으면 fb 합성음). semi = 반음 단위 피치
func sfx(id: String, fb := Callable(), semi := 0.0) -> void:
	var snd: Node = Engine.get_main_loop().root.get_node_or_null("Snd") if Engine.get_main_loop() is SceneTree else null
	if snd:
		snd.sfx(id, fb, semi)
	elif fb.is_valid():
		fb.call()


func stage_opt(k: String) -> Variant:
	if mode == "stage":
		return stages[stage_idx].get(k)
	return null


func endless_throws() -> int:
	if mode == "daily":
		return Save.league.rule_throws(daily_rule)      # [사용자 결정 2026-12-20] 150번 제한 (economy.json daily.throws)
	return 450 if prog >= 10 else 300      # 스테이지가 10단계로 줄어서: 다 깨면 450번


var bonus := {}          # 스테이지 입장 때 가방에서 골라 들고 온 아이템 (k → 개수)


func item_open(k: String) -> bool:
	if mode == "daily":
		return int(daily_left.get(k, 0)) > 0
	if mode == "stage":
		return stage_idx + 1 >= item_at[k] or int(bonus.get(k, 0)) > 0
	return prog >= endless_at[k] or int(daily_left.get(k, 0)) > 0


func item_start(k: String) -> int:
	if not item_open(k):
		return 0
	if mode == "stage":
		return (1 if stage_idx + 1 >= item_at[k] else 0) + int(bonus.get(k, 0))
	return int(daily_left.get(k, 0))      # 무한: 하루 무료 + 가방 · 오늘의 판: 규칙대로 (화면 쪽에서 넣어 줌)


func rocks_on() -> bool:
	return mode == "stage" and stage_idx >= ROCK_FROM


## 랜덤: 오늘의 판은 날짜 씨앗(모두 같은 순서), 그 밖은 그냥
func _rf() -> float:
	return rng.randf() if mode == "daily" else randf()


const ODDS_BIG := [8, 12, 18, 20, 18, 14, 7, 3]     # 오늘의 판 「큰 몰랑이 날」


func pick() -> int:
	var od: Array = ODDS.duplicate() if mode == "stage" else ODDS_ENDLESS.duplicate()
	if mode == "daily" and daily_rule == "big":
		od = ODDS_BIG.duplicate()
	if mode != "stage" and max_tier >= 12:
		od.append(ODDS_ENDLESS[6])      # 8192 를 만든 뒤에야 512 도 가끔
	var cap: int = int(stages[stage_idx]["cap"]) if mode == "stage" else od.size() - 1
	var tot := 0.0
	for i in cap + 1:
		tot += od[i]
	var v := _rf() * tot
	for i in cap + 1:
		v -= od[i]
		if v < 0:
			return i
	return 3


# ───────────────────────── 소프트바디 ─────────────────────────

func make_blob(t: int, cx: float, cy: float, vx := 0.0, vy := 0.0, s := 1.0) -> Blob:
	var r := tiers_r[t]
	var n := roundi(POINTS_BASE + r * POINTS_PER_R)
	var start := randf() * TAU
	var b := Blob.new()
	b.a0 = start
	b.id = next_id
	next_id += 1
	b.t = t
	b.r = r
	b.n = n
	b.s = s
	b.ga = r
	b.gb = r
	b.tx = cx
	b.cx = cx
	b.cy = cy
	b.min_y = cy - r
	b.w = n / pow(r, 1.25)
	b.L = TAU * r / n
	b.A0 = 0.5 * n * r * r * sin(TAU / n)
	for arr in ["rx", "ry", "x", "y", "px", "py", "vx", "vy", "sx", "sy"]:
		var a := PackedFloat64Array()
		a.resize(n)
		b.set(arr, a)
	var rx := b.rx; var ry := b.ry; var x := b.x; var y := b.y; var px := b.px; var py := b.py
	var vxa := b.vx; var vya := b.vy; var sx := b.sx; var sy := b.sy
	for i in n:
		var a := start + float(i) / n * TAU
		rx[i] = cos(a) * r
		ry[i] = sin(a) * r
		sx[i] = signf(cos(a)) * pow(absf(cos(a)), ROW_ROUND)
		sy[i] = signf(sin(a)) * pow(absf(sin(a)), ROW_ROUND)
		x[i] = cx + rx[i] * s
		px[i] = x[i]
		y[i] = cy + ry[i] * s
		py[i] = y[i]
		vxa[i] = vx
		vya[i] = vy
	var unit := 0.0
	for i in n:
		var j := 0 if i + 1 == n else i + 1
		unit += sx[i] * sy[j] - sx[j] * sy[i]
	b.c_sq = unit / 2.0
	b.rx = rx; b.ry = ry; b.x = x; b.y = y; b.px = px; b.py = py; b.vx = vxa; b.vy = vya; b.sx = sx; b.sy = sy
	return b


func internal_constraints(b: Blob) -> void:
	var n := b.n
	var x := b.x
	var y := b.y
	b.x = _E; b.y = _E
	var s := b.s
	var L := b.L * s
	# 납작하게 퍼지기 (physics.json flat): 넓이는 그대로, 위아래 vs 배 · 옆 hs 배 타원 → 둘레도 그만큼 늘려야 퍼져요
	var fl := P_FLAT * b.fl if not (b.row or b.lane) else 0.0
	var vs := 1.0
	var hs := 1.0
	if fl > 0.0:
		vs = 1.0 - fl
		hs = 1.0 / vs
		L *= (3.0 * (hs + vs) - sqrt((3.0 * hs + vs) * (hs + 3.0 * vs))) / 2.0      # 타원 둘레 ÷ 원 둘레 (라마누잔)
	# 껍질 줄 세기 (physics.json tension, 12-12 liquid): 둘레를 원 둘레로 붙잡는 줄이 넓이 지키는 힘과 합쳐지면 모양은 원밖에 못 돼요.
	# 닿아 있을 때(Blob.fl) 줄을 약하게 하면 중력·이웃에 눌려 틈을 메우는 모양이 돼요 (sobosuba 느낌). 1 이면 예전과 같은 계산
	var ten := 1.0 - (1.0 - P_TEN) * b.fl if not (b.row or b.lane) else 1.0
	var edges := 0 if ((b.row and b != sel) or b.lane) else n
	for i in edges:
		var j := 0 if i + 1 == n else i + 1
		var dx := x[j] - x[i]
		var dy := y[j] - y[i]
		var d := sqrt(dx * dx + dy * dy)
		if d == 0.0:
			d = 1e-6
		var c := (d - L) / d * 0.5 * 0.11 * ten
		x[i] += dx * c; y[i] += dy * c; x[j] -= dx * c; y[j] -= dy * c
	var cx := 0.0
	var cy := 0.0
	for i in n:
		cx += x[i]; cy += y[i]
	cx /= n; cy /= n
	b.cx = cx; b.cy = cy
	var rx := b.rx
	var ry := b.ry
	if b.row or b.lane:
		var k := 0.025 if b == sel else 0.05
		var q := b.sq
		var cw := (1.0 - q) / b.r
		var sx := b.sx
		var sy := b.sy
		# [사용자 요청 2026-12-15 「당겨 내릴 때 모양 버그」] 잡아당긴 숫자: 납작한 알약을 당기는 쪽으로 속도만 줘서 늘리면
		# 비스듬히 찢어진 깃발 모양이 됐어요 → 당긴 만큼 알약 → 동그라미로 바꾸고, 당기는 방향으로 길쭉한 타원이 목표 (스위치 pull_round)
		var pw := clampf(pull * 2.5, 0.0, 1.0) if (pull_round and b == sel and b.row) else 0.0
		pw = pw * pw * (3.0 - 2.0 * pw)
		var pax := sin(aim)
		var pay := cos(aim)
		var along := 1.0 + 0.18 * pull
		var across := 1.0 / along
		if pw > 0.0:
			k = lerpf(k, 0.1, pw)
		for i in n:
			var ux := rx[i] * cw + sx[i] * q
			var uy := ry[i] * cw + sy[i] * q
			var gx := cx + ux * b.ga
			var gy := cy + uy * b.gb
			if pw > 0.0:
				var al := (rx[i] * pax + ry[i] * pay) * s * along
				var ac := (-rx[i] * pay + ry[i] * pax) * s * across
				gx = lerpf(gx, cx + al * pax - ac * pay, pw)
				gy = lerpf(gy, cy + al * pay + ac * pax, pw)
			x[i] += (gx - x[i]) * k
			y[i] += (gy - y[i]) * k
	else:
		var A := 0.0
		var B := 0.0
		for i in n:
			var qx := x[i] - cx
			var qy := y[i] - cy
			A += qy * rx[i] - qx * ry[i]
			B += qx * rx[i] + qy * ry[i]
		var ang := atan2(A, B)
		var ca := cos(ang)
		var sa := sin(ang)
		# 모양 되돌리는 힘(장력): 낮을수록 물렁·쫀득 (0.0032 → 0.0024 → 0.002)
		var k := (0.002 * minf(1.0, (36.0 / b.r) * (36.0 / b.r)) + 0.006 * maxf(0.0, (34.0 - b.r) / 17.0)) * (0.3 if b.wob > 0 else 1.0) * P_K      # 손맛 배수 (physics.json shape_k)
		var small := maxf(0.0, (42.0 - b.r) / 25.0)
		var dev := 0.0
		var gxs := PackedFloat64Array()
		var gys := PackedFloat64Array()
		gxs.resize(n)
		gys.resize(n)
		var cas := ca * s
		var sas := sa * s
		for i in n:
			var gx := cx + rx[i] * cas - ry[i] * sas
			var gy := cy + rx[i] * sas + ry[i] * cas
			if fl > 0.0:
				gx = cx + (gx - cx) * hs
				gy = cy + (gy - cy) * vs
			gxs[i] = gx
			gys[i] = gy
			dev += absf(gx - x[i]) + absf(gy - y[i])
		dev = dev / n / (b.r * s)
		var kk := k + (small * 0.3 + (0.0 if b.wob > 0 else 0.03)) * P_K * maxf(0.0, dev - (0.15 if small > 0 else 0.4) * P_FREE)      # physics.json shape_k · shape_free
		# 큰 숫자에 깔린 숫자가 납작하게 눌려 찌그러져 보이지 않게: 위에 실린 무게만큼 더 버팀
		var heavy := minf(0.12, b.load / (b.r * b.r) * 0.01) * P_HEAVY      # physics.json heavy (1 = 예전, 작을수록 깔린 숫자가 눌려 모양이 바뀜)
		if heavy > 0.0 and b.wob <= 0:
			kk += heavy * maxf(0.0, dev - 0.22)
		for i in n:
			x[i] += (gxs[i] - x[i]) * kk
			y[i] += (gys[i] - y[i]) * kk
	var area := 0.0
	var gg := 0.0
	for i in n:
		var j := 0 if i + 1 == n else i + 1
		var h := n - 1 if i == 0 else i - 1
		area += x[i] * y[j] - x[j] * y[i]
		var gx := 0.5 * (y[j] - y[h])
		var gy := 0.5 * (x[h] - x[j])
		gg += gx * gx + gy * gy
	area *= 0.5
	var lam := (b.A0 * s * s * b.af - area) / (gg if gg != 0.0 else 1.0) * 0.5 * P_PRESS      # physics.json pressure (부피를 지키는 힘)
	var ox := x.duplicate()
	var oy := y.duplicate()
	# 물 압력 (physics.json hydro, 12-12 liquid): 넓이 보정을 아래 점일수록 크게 → 기체 풍선처럼 동그래지지 않고 아래로 퍼져 틈을 메워요. 0 이면 예전 계산
	var hy := P_HYDRO * b.fl if not (b.row or b.lane) else 0.0
	if hy > 0.0:
		var Rh := b.r * s
		var wv := PackedFloat64Array()
		wv.resize(n)
		var gw := 0.0
		for i in n:
			var j := 0 if i + 1 == n else i + 1
			var h := n - 1 if i == 0 else i - 1
			var w := maxf(0.05, 1.0 + hy * (y[i] - cy) / Rh)
			wv[i] = w
			var gx := 0.5 * (y[j] - y[h])
			var gy := 0.5 * (x[h] - x[j])
			gw += w * (gx * gx + gy * gy)
		lam = (b.A0 * s * s * b.af - area) / (gw if gw != 0.0 else 1.0) * 0.5 * P_PRESS
		for i in n:
			var j := 0 if i + 1 == n else i + 1
			var h := n - 1 if i == 0 else i - 1
			x[i] += lam * wv[i] * 0.5 * (oy[j] - oy[h])
			y[i] += lam * wv[i] * 0.5 * (ox[h] - ox[j])
	else:
		for i in n:
			var j := 0 if i + 1 == n else i + 1
			var h := n - 1 if i == 0 else i - 1
			x[i] += lam * 0.5 * (oy[j] - oy[h])
			y[i] += lam * 0.5 * (ox[h] - ox[j])
	if not (b.row or b.lane or b.age < 0.2):
		ox = x.duplicate()
		oy = y.duplicate()
		var R := b.r * s
		var lo := R * 0.55
		var hi := R * (1.75 if b.wob > 0 else 1.62)
		var LL := b.L * b.L * 0.09
		for i in n:
			var j := 0 if i + 1 == n else i + 1
			var h := n - 1 if i == 0 else i - 1
			var lx := (ox[h] + ox[j]) / 2.0 - ox[i]
			var ly := (oy[h] + oy[j]) / 2.0 - oy[i]
			var sm := 0.25 if lx * lx + ly * ly > LL else 0.1
			x[i] += lx * sm; y[i] += ly * sm
			var dx := x[i] - cx
			var dy := y[i] - cy
			var d := sqrt(dx * dx + dy * dy)
			if d == 0.0:
				d = 0.01
			var e := lo - d if d < lo else (hi - d if d > hi else 0.0)
			if e != 0.0:
				x[i] += dx / d * e * 0.6; y[i] += dy / d * e * 0.6
	b.x = x
	b.y = y


func walls(b: Blob) -> void:
	if nat:
		_walls_nat(b)
		return
	var n := b.n
	var x := b.x
	var y := b.y
	b.x = _E; b.y = _E
	var px := b.px
	var py := b.py
	var bvx := b.vx
	var bvy := b.vy
	# 구슬 고리 물리(bead_phys)면 점이 구슬 가운데라 벽·반원·막대에서 구슬 반지름만큼 떨어져요 (예전 물리는 0 → 같은 계산)
	var wr := b.bead
	var top_y: float = wr - (bead_phys.top_room if (bead_phys and wr > 0.0) else 0.0)      # 천장: 구슬 물리 판은 판 위로 top_room 만큼 더 올라갈 수 있어요(위로 던지기)
	var floor_fr: float = bead_phys.floor_fric if (bead_phys and wr > 0.0) else 0.18      # 바닥에서 옆으로 미끄러지는 걸 줄이는 정도 (구슬 물리는 값으로 — 작을수록 철썩 퍼졌다 돌아오며 출렁여요)
	var Hb := H - wr
	var chb := chamfer + wr * 1.4142
	var ma_b := MEM_A + wr
	var mb_b := MEM_B + wr
	for i in n:
		if y[i] > Hb:
			y[i] = Hb; x[i] -= (x[i] - px[i]) * floor_fr; b.touch = true
		elif y[i] < top_y:
			y[i] = top_y; x[i] -= (x[i] - px[i]) * (floor_fr if wr > 0.0 else 0.12); b.touch = true
		var dl := chb - (x[i] + H - y[i])
		if dl > 0:
			x[i] += dl / 2; y[i] -= dl / 2; b.touch = true
		var dr := chb - (W - x[i] + H - y[i])
		if dr > 0:
			x[i] -= dr / 2; y[i] -= dr / 2; b.touch = true
		if not b.row:
			for w in bars:
				var ax: float = w[0]
				var ay: float = w[1]
				var dx: float = w[2] - ax
				var dy: float = w[3] - ay
				var L2 := dx * dx + dy * dy
				var R: float = w[4] / 2.0 + wr
				var t := ((x[i] - ax) * dx + (y[i] - ay) * dy) / L2
				t = clampf(t, 0.0, 1.0)
				var qx := ax + dx * t
				var qy := ay + dy * t
				var ex := x[i] - qx
				var ey := y[i] - qy
				var d2 := ex * ex + ey * ey
				var l := sqrt(L2)
				var lnx := -dy / l
				var lny := dx / l
				var s_now := (x[i] - ax) * lnx + (y[i] - ay) * lny
				var s_was := (px[i] - ax) * lnx + (py[i] - ay) * lny
				if t > 0 and t < 1 and s_now * s_was < 0 and absf(s_was) >= R * 0.5:
					var sg := signf(s_was)
					x[i] = qx + lnx * sg * R; y[i] = qy + lny * sg * R; b.touch = true
					continue
				if d2 < R * R:
					var d := sqrt(d2)
					var nx: float
					var ny: float
					if d < 0.001:
						nx = lnx; ny = lny
						if s_was < 0 or (s_was == 0 and ny > 0):
							nx = -nx; ny = -ny
					else:
						nx = ex / d; ny = ey / d
					x[i] = qx + nx * R; y[i] = qy + ny * R; b.touch = true
					x[i] -= (x[i] - px[i]) * 0.015 * absf(ny)
			for p in pegs:
				var ex: float = x[i] - p[0]
				var ey: float = y[i] - p[1]
				var d2 := ex * ex + ey * ey
				var pr: float = p[2] + wr
				if d2 < pr * pr:
					var d := sqrt(d2)
					if d == 0.0:
						d = 0.01
					var k := pr / d
					x[i] = p[0] + ex * k; y[i] = p[1] + ey * k; b.touch = true
					if ey < 0:
						var side := (1.0 if b.id % 2 else -1.0) if b.cx == p[0] else signf(b.cx - p[0])
						x[i] += side * 0.35
			var dy2 := y[i] - sensor_y
			if dy2 > -mb_b and dy2 < mb_b:
				var side := 0 if x[i] < W / 2 else 1
				var dx2: float = x[i] - W if side == 1 else x[i]
				var off: float = MEM_TRAVEL * gauge[side]
				var ma := ma_b - off
				var sx: float = dx2 - off if side == 1 else dx2 + off
				var q2 := sx * sx / (ma_b * ma_b) + dy2 * dy2 / (mb_b * mb_b)
				if q2 < 1:
					var q := 1.0 / sqrt(q2) if q2 > 0.0004 else 1.02
					var ox := sx * q
					var oy := dy2 * q
					var depth := Vector2(ox - sx, oy - dy2).length()
					x[i] += ox - sx; y[i] += oy - dy2; b.touch = true
					y[i] -= (y[i] - py[i]) * 0.05
					if b.age > 0.8:
						press[side] += depth
					var hit_sp := Vector2(bvx[i], bvy[i]).length()
					if hit_sp > 150:
						gauge[side] = maxf(gauge[side], minf(0.22, hit_sp / 3500.0))
				elif b.age > 0.8 and absf(dx2) < ma + 1.5 and absf(dy2) < mb_b * 0.85:
					press[side] += 0.15
		if b.entering:
			continue
		if x[i] < wr:
			x[i] = wr; y[i] -= (y[i] - py[i]) * 0.06
		elif x[i] > W - wr:
			x[i] = W - wr; y[i] -= (y[i] - py[i]) * 0.06
	# 막대·기둥에 꿰이지 않게 몸 전체를 밀어냄
	if not b.row and not b.lane and (bars.size() or pegs.size()):
		var mx := 0.0; var my := 0.0; var qx0 := 0.0; var qy0 := 0.0
		for i in n:
			mx += x[i]; my += y[i]; qx0 += px[i]; qy0 += py[i]
		mx /= n; my /= n; qx0 /= n; qy0 /= n
		var core := b.r * b.s * 0.62
		for w in bars:
			var ax: float = w[0]
			var ay: float = w[1]
			var dx: float = w[2] - ax
			var dy: float = w[3] - ay
			var L2 := dx * dx + dy * dy
			var R: float = w[4] / 2.0 + core
			var t := clampf(((mx - ax) * dx + (my - ay) * dy) / L2, 0.0, 1.0)
			var qx := ax + dx * t
			var qy := ay + dy * t
			var ex := mx - qx
			var ey := my - qy
			var d := sqrt(ex * ex + ey * ey)
			if d >= R:
				continue
			var l := sqrt(L2)
			var lnx := -dy / l
			var lny := dx / l
			var side := (qx0 - ax) * lnx + (qy0 - ay) * lny
			var nx: float
			var ny: float
			if t > 0 and t < 1:
				var sg := signf(side) if side != 0 else (-1.0 if lny > 0 else 1.0)
				nx = lnx * sg; ny = lny * sg
			elif d > 0.01:
				nx = ex / d; ny = ey / d
			else:
				nx = 0; ny = -1
			var along := (mx - qx) * nx + (my - qy) * ny
			var sxx := nx * (R - along)
			var syy := ny * (R - along)
			for i in n:
				x[i] = clampf(x[i] + sxx, 0, W); y[i] = clampf(y[i] + syy, 0, H)
			mx += sxx; my += syy; b.touch = true
		for pg in pegs:
			var ex: float = mx - pg[0]
			var ey: float = my - pg[1]
			var d := sqrt(ex * ex + ey * ey)
			var R: float = pg[2] + core
			if d >= R:
				continue
			var nx := ex / d if d > 0.01 else 0.0
			var ny := ey / d if d > 0.01 else -1.0
			if d < pg[2] * 0.5:
				var ox: float = qx0 - pg[0]
				var oy: float = qy0 - pg[1]
				var od := sqrt(ox * ox + oy * oy)
				if od > 0.01:
					nx = ox / od; ny = oy / od
			var sxx := nx * (R - d)
			var syy := ny * (R - d)
			for i in n:
				x[i] = clampf(x[i] + sxx, 0, W); y[i] = clampf(y[i] + syy, 0, H)
			mx += sxx; my += syy; b.touch = true
	b.x = x
	b.y = y


## ───── 판 물리 C++ 확장 (native/ · 스위치 data/features.json native_phys) [사용자 요청 2026-12-09 · 판 버벅임] ─────
## 가장 무거운 계산(몸 모양·벽·파고듦·밀어내기·속도 정리)을 C++(MolPhys)로 해요. 식은 아래 GDScript 와 한 줄씩 같아서
## 결과도 같아요(같은 난수로 나란히 돌려 비교함). 확장을 못 불러오면(앱·에디터에 없음) nat = null 이라 예전 GDScript 로 계산해요.
## GDScript 쪽 물리를 바꾸면 native/src/molphys.cpp 도 같이 바꿔야 해요.
var nat = null
var nat_outline := false      # 확장에 outline(둘레 그리기 점)이 있는지 — 예전 확장이면 GDScript
## 판 물리 손맛 값 (data/physics.json, 스위치 soft_phys) [사용자 요청 2026-12-11]
static var PHYS := {}
static var P_JIG := 0.992
static var P_JIGW := 0.9975
static var P_VISC := 0.14
static var P_CONTACT := 0.975
static var P_K := 1.0
static var P_FREE := 1.0
static var P_PRESS := 1.0
static var P_HYDRO := 0.0     # physics.json hydro: 넓이 보정을 아래로 몰기 (0 = 예전)
static var P_TEN := 1.0       # physics.json tension: 닿아 있을 때 껍질 줄 세기 배수 (1 = 예전)
static var P_HEAVY := 1.0     # physics.json heavy: 깔린 숫자 버티는 힘 배수 (1 = 예전)
static var P_FLAT := 0.0      # physics.json flat: 닿아 있을 때 쉬는 모양을 위아래로 눌러 옆으로 퍼지게 (0 = 동그란 그대로)
static func phys_load(force_key := "") -> void:
	var all = JSON.parse_string(FileAccess.get_file_as_string("res://data/physics.json"))
	var key := "soft" if Save.feat("soft_phys", true) else "classic"
	if key == "soft" and Save.feat("phys_mochi", true) and all is Dictionary and all.get("mochi") is Dictionary:
		key = "mochi"      # [사용자 요청 2026-12-11 낮] 더 튀고 출렁이고 납작하게 퍼지는 손맛 (끄면 soft)
		if Save.feat("phys_liquid", true) and all.get("liquid") is Dictionary:
			key = "liquid"      # [사용자 요청 2026-12-12] 더 물렁하게, 약간 액체같이 (끄면 mochi)
	if force_key != "" and all is Dictionary and all.get(force_key) is Dictionary:
		key = force_key
	PHYS = {"jiggle": 0.992, "jiggle_wob": 0.9975, "visc": 0.14, "contact": 0.975, "shape_k": 1.0, "shape_free": 1.0, "pressure": 1.0, "flat": 0.0, "tension": 1.0, "heavy": 1.0, "hydro": 0.0}
	if all is Dictionary and all.get(key) is Dictionary:
		for k in PHYS.keys():
			PHYS[k] = float(all[key].get(k, PHYS[k]))
	P_JIG = PHYS["jiggle"]; P_JIGW = PHYS["jiggle_wob"]; P_VISC = PHYS["visc"]; P_CONTACT = PHYS["contact"]; P_K = PHYS["shape_k"]; P_FREE = PHYS["shape_free"]; P_PRESS = PHYS["pressure"]; P_FLAT = PHYS["flat"]; P_TEN = PHYS["tension"]; P_HYDRO = PHYS["hydro"]; P_HEAVY = PHYS["heavy"]
var use_native := true       # 시험용: false 면 확장이 있어도 GDScript 로
var _pb := PackedFloat64Array()
var _pw := PackedFloat64Array()
var _pi := PackedFloat64Array()
var _pp := PackedFloat64Array()


## [사용자 요청 2026-12-15] sobosuba 식 구슬 고리 물리 (scripts/bead_phys.gd, 스위치 phys_bead, 값 physics.json bead). null 이면 예전 물리
var bead_phys = null
## 천천히 던지기 · 늦게 도오옹 들어오기 [사용자 요청 2026-12-17 「던져지는 속도 3배 느리게 · 힘은 당기는 만큼 그대로 · 옆으로 나오는 버블도 늦게 도오오잉」]
## 값 physics.json feel, 스위치 features.json feel_slow. 속도 ÷ slow · 나는 동안 중력 ÷ slow² → 날아가는 길은 예전과 같고 시간만 slow 배
var throw_slow := 1.0
var heavy_t := 0.6           # 닿은 뒤 이 시간(초) 동안 묵직함이 남아요 (구슬 물리가 아닌 판)
var row_boing := {}          # 비어 있으면 예전처럼 빠르게 제자리로
var any_fly := {}            # 지금 날고 있는 던진 번호 → true (연속·헛던지기·마지막 던지기 시계를 멈춰 둠)
var row_wait := true       # 던진 숫자가 빠져나갈 때까지 대기줄이 자리를 비워 둠 (스위치 row_wait)
var lane_free := false       # 위로 던진 숫자를 「윗줄 칸」 없이 그냥 물리로 (스위치 features.json lane_free, 구슬 물리일 때만)
var pull_round := false      # 잡아당긴 숫자를 동그랗게 (스위치 features.json pull_round, _nat_setup 에서 읽음)
var force_old_phys := false     # 시험용: true 면 phys_bead 가 켜져 있어도 예전 물리


static func bead_cfg() -> Dictionary:
	var all = JSON.parse_string(FileAccess.get_file_as_string("res://data/physics.json"))
	return all.get("bead", {}) if all is Dictionary and all.get("bead") is Dictionary else {}


func _nat_setup() -> void:
	pull_round = Save.feat("pull_round", true)
	row_wait = Save.feat("row_wait", true)
	lane_free = Save.feat("lane_free", true)
	var feel := {}
	if Save.feat("feel_slow", true):
		var all = JSON.parse_string(FileAccess.get_file_as_string("res://data/physics.json"))
		if all is Dictionary and all.get("feel") is Dictionary:
			feel = all["feel"]
	throw_slow = maxf(1.0, float(feel.get("throw_slow", 1.0)))
	heavy_t = float(feel.get("heavy_t", 0.6))
	row_boing = feel.get("row", {})
	bead_phys = null
	var bc := bead_cfg()
	if not force_old_phys and Save.feat("phys_bead", false) and not bc.is_empty() and mode in bc.get("modes", ["endless"]):
		bead_phys = preload("res://scripts/bead_phys.gd").new()
		bead_phys.setup(bc)
		if not feel.is_empty():
			throw_slow = maxf(1.0, float(bc.get("throw_slow", throw_slow)))
		bead_phys.unstick = Save.feat("unstick", true)      # 낀 짝 떼기 [사용자 요청 2026-12-16]
		phys_load("bead")
		nat = null
		# [2026-12-16 막 던질 때 끊김] 구슬 물리의 무거운 계산도 C++ 로 (스위치 bead_native, 결과는 GDScript 와 비트까지 같음).
		# 확장이 없거나 구슬 함수가 없는 예전 확장이면 null → 지금까지처럼 GDScript
		if use_native and Save.feat("native_phys", true) and Save.feat("bead_native", true) and ClassDB.class_exists("MolPhys"):
			nat = ClassDB.instantiate("MolPhys")
			if nat and not nat.has_method("bead_open"):
				nat = null
		bead_phys.nat = nat
		nat_outline = nat != null and nat.has_method("outline")
		if nat:
			_pb.resize(30); _pw.resize(15); _pi.resize(14); _pp.resize(16)
			nat.set_obstacles(bars, pegs)
		return
	phys_load()
	nat = null
	if use_native and Save.feat("native_phys", true) and ClassDB.class_exists("MolPhys"):
		nat = ClassDB.instantiate("MolPhys")
	if nat:
		nat_outline = nat.has_method("outline")
		_pb.resize(30); _pw.resize(15); _pi.resize(14); _pp.resize(16)
		nat.set_obstacles(bars, pegs)


## substep 의 한 숫자 몫: 움직이기 + internal_constraints + walls (C++)
func _body_step_nat(b: Blob, gx: float, gy: float, damp: float, h: float) -> void:
	_pb[0] = h; _pb[1] = gx; _pb[2] = gy; _pb[3] = damp; _pb[4] = b.s; _pb[5] = b.L; _pb[6] = b.r; _pb[7] = b.sq
	_pb[8] = b.ga; _pb[9] = b.gb; _pb[10] = b.wob; _pb[11] = b.load; _pb[12] = b.A0; _pb[13] = b.af; _pb[14] = b.age
	_pb[15] = b.id; _pb[16] = chamfer; _pb[17] = sensor_y; _pb[18] = gauge[0]; _pb[19] = gauge[1]; _pb[20] = press[0]; _pb[21] = press[1]; _pb[22] = P_K; _pb[23] = P_FREE; _pb[24] = P_PRESS; _pb[25] = P_FLAT * b.fl if not (b.row or b.lane) else 0.0; _pb[26] = 1.0 - (1.0 - P_TEN) * b.fl if not (b.row or b.lane) else 1.0; _pb[27] = P_HEAVY; _pb[28] = P_HYDRO * b.fl if not (b.row or b.lane) else 0.0; _pb[29] = H
	var f := (1 if b.row else 0) | (2 if b.lane else 0) | (4 if b == sel else 0) | (8 if b.entering else 0)
	var r: Array = nat.body_step(b.x, b.y, b.px, b.py, b.vx, b.vy, b.rx, b.ry, b.sx, b.sy, _pb, f)
	b.x = r[0]; b.y = r[1]; b.px = r[2]; b.py = r[3]; b.vx = r[4]; b.vy = r[5]; b.cx = r[6]; b.cy = r[7]
	if r[8]:
		b.touch = true
	gauge[0] = r[9]; gauge[1] = r[10]; press[0] = r[11]; press[1] = r[12]


func _walls_nat(b: Blob) -> void:
	_pw[0] = b.cx; _pw[1] = b.r; _pw[2] = b.s; _pw[3] = b.age; _pw[4] = b.id; _pw[5] = chamfer; _pw[6] = sensor_y
	_pw[7] = gauge[0]; _pw[8] = gauge[1]; _pw[9] = press[0]; _pw[10] = press[1]; _pw[11] = H
	_pw[12] = b.bead; _pw[13] = bead_phys.top_room if bead_phys else 0.0; _pw[14] = bead_phys.floor_fric if bead_phys else 0.18      # 구슬 물리: 벽에서 구슬 반지름만큼
	var f := (1 if b.row else 0) | (2 if b.lane else 0) | (8 if b.entering else 0)
	var r: Array = nat.walls(b.x, b.y, b.px, b.py, b.vx, b.vy, _pw, f)
	b.x = r[0]; b.y = r[1]
	if r[2]:
		b.touch = true
	gauge[0] = r[3]; gauge[1] = r[4]; press[0] = r[5]; press[1] = r[6]


## collide 의 한 쌍: points_into(a, b) 다음 points_into(b, a) (C++) → [h1, h2]
func _pair_into_nat(a: Blob, b: Blob) -> Array:
	_pi[0] = a.w; _pi[1] = a.cx; _pi[2] = a.cy; _pi[3] = a.x0; _pi[4] = a.x1; _pi[5] = a.y0; _pi[6] = a.y1
	_pi[7] = b.w; _pi[8] = b.cx; _pi[9] = b.cy; _pi[10] = b.x0; _pi[11] = b.x1; _pi[12] = b.y0; _pi[13] = b.y1
	var f := (1 if a.launch else 0) | (2 if a.launch_up else 0) | (4 if a.row else 0) | (8 if a.rest else 0) \
		| (16 if b.launch else 0) | (32 if b.launch_up else 0) | (64 if b.row else 0) | (128 if b.rest else 0)
	var r: Array = nat.pair_into(a.x, a.y, a.px, a.py, b.x, b.y, b.px, b.py, _pi, f)
	a.x = r[0]; a.y = r[1]; b.x = r[2]; b.y = r[3]
	var bits: int = r[6]
	if bits & 1:
		a.touch = true
	if bits & 2:
		b.touch = true
	if bits & 4:
		a.hit = true
	if bits & 8:
		b.hit = true
	return [r[4], r[5]]


## collide 의 겹침 밀어내기 (C++)
func _pair_push_nat(a: Blob, b: Blob) -> void:
	_pp[0] = a.cx; _pp[1] = a.cy; _pp[2] = a.r; _pp[3] = a.s; _pp[4] = b.cx; _pp[5] = b.cy; _pp[6] = b.r; _pp[7] = b.s
	_pp[8] = a.x0; _pp[9] = a.x1; _pp[10] = a.y0; _pp[11] = a.y1; _pp[12] = b.x0; _pp[13] = b.x1; _pp[14] = b.y0; _pp[15] = b.y1
	var f := (1 if a.row else 0) | (2 if a.rest else 0) | (4 if b.row else 0) | (8 if b.rest else 0)
	var r: Array = nat.pair_push(a.x, a.y, b.x, b.y, _pp, f)
	if r.size():
		a.x = r[0]; a.y = r[1]; b.x = r[2]; b.y = r[3]


func bounds(b: Blob) -> void:
	if nat:
		var o: PackedFloat64Array = nat.bounds(b.x, b.y)
		b.x0 = o[0]; b.x1 = o[1]; b.y0 = o[2]; b.y1 = o[3]; b.min_y = o[2]
		return
	var a := 1e9; var c := -1e9; var d := 1e9; var e := -1e9
	var x := b.x
	var y := b.y
	for i in b.n:
		var xi := x[i]
		var yi := y[i]
		if xi < a: a = xi
		if xi > c: c = xi
		if yi < d: d = yi
		if yi > e: e = yi
	b.x0 = a; b.x1 = c; b.y0 = d; b.y1 = e; b.min_y = d


func points_into(A: Blob, B: Blob, resolve: bool) -> bool:
	var n := A.n
	var m := B.n
	var ax := A.x
	var ay := A.y
	var bx := B.x
	var by := B.y
	A.x = _E; A.y = _E; B.x = _E; B.y = _E
	var row_shove := (A.launch and B.row) or (B.launch and A.row)
	var wp := A.w * ((0.2 if A.launch_up else 0.03) if (A.launch and B.row) else 1.0)
	var we := B.w * ((0.2 if B.launch_up else 0.03) if (B.launch and A.row) else 1.0)
	# 쉬는 숫자는 움직이지 않는 받침처럼: 밀리지도 찌그러지지도 않음
	# (예전엔 쉬는 동안 옆 숫자에 조금씩 눌려 모양이 쌓여 찌그러졌다가, 깨는 순간 한꺼번에 되돌아오며 팍 튀었음)
	if A.rest:
		wp = 0.0
	if B.rest:
		we = 0.0
	if wp == 0.0 and we == 0.0:
		A.x = ax; A.y = ay; B.x = bx; B.y = by
		return false
	var grip := (0.14 if (A.launch_up or B.launch_up) else 0.005) if A.row != B.row else 0.11
	var hit := false
	var apx := A.px
	var apy := A.py
	var bpx := B.px
	var bpy := B.py
	for i in n:
		var X := ax[i]
		var Y := ay[i]
		if X < B.x0 or X > B.x1 or Y < B.y0 or Y > B.y1:
			continue
		var inside := false
		var k := m - 1
		for j in m:
			if (by[j] > Y) != (by[k] > Y) and X < (bx[k] - bx[j]) * (Y - by[j]) / (by[k] - by[j]) + bx[j]:
				inside = not inside
			k = j
		if not inside:
			continue
		hit = true
		if not resolve:
			A.x = ax; A.y = ay; B.x = bx; B.y = by
			return true
		A.touch = true; B.touch = true
		if not row_shove or A.launch_up or B.launch_up:
			A.hit = true; B.hit = true
		var best_d := 1e12
		var be := 0
		var bt := 0.0
		var qx := 0.0
		var qy := 0.0
		for j in m:
			var kk := 0 if j + 1 == m else j + 1
			var ex := bx[kk] - bx[j]
			var ey := by[kk] - by[j]
			var den := ex * ex + ey * ey
			var t := ((X - bx[j]) * ex + (Y - by[j]) * ey) / (den if den != 0.0 else 1e-9)
			t = clampf(t, 0.0, 1.0)
			var cx := bx[j] + ex * t
			var cy := by[j] + ey * t
			var dd := (cx - X) * (cx - X) + (cy - Y) * (cy - Y)
			if dd < best_d:
				best_d = dd; be = j; bt = t; qx = cx; qy = cy
		var k2 := 0 if be + 1 == m else be + 1
		var u := 1.0 - bt
		var v := bt
		var dx := qx - X
		var dy := qy - Y
		var dep := sqrt(best_d)
		if dep > 7:
			var ox := X - B.cx
			var oy := Y - B.cy
			var ol := sqrt(ox * ox + oy * oy)
			if ol == 0.0:
				ol = 1.0
			dx = ox / ol * dep; dy = oy / ol * dep
		var lam := 1.0 / (wp + we * (u * u + v * v))
		ax[i] += dx * wp * lam; ay[i] += dy * wp * lam
		var ip := 0 if i + 1 == n else i + 1
		var im := n - 1 if i == 0 else i - 1
		var sp := 0.4 * wp * lam
		ax[ip] += dx * sp; ay[ip] += dy * sp; ax[im] += dx * sp; ay[im] += dy * sp
		bx[be] -= dx * u * we * lam; by[be] -= dy * u * we * lam
		bx[k2] -= dx * v * we * lam; by[k2] -= dy * v * we * lam
		if dep > 1e-5:
			var tx := -dy / dep
			var ty := dx / dep
			var rx := (ax[i] - apx[i]) - u * (bx[be] - bpx[be]) - v * (bx[k2] - bpx[k2])
			var ry := (ay[i] - apy[i]) - u * (by[be] - bpy[be]) - v * (by[k2] - bpy[k2])
			var f := (rx * tx + ry * ty) * grip * lam
			ax[i] -= tx * f * wp; ay[i] -= ty * f * wp
			bx[be] += tx * f * u * we; by[be] += ty * f * u * we
			bx[k2] += tx * f * v * we; by[k2] += ty * f * v * we
	A.x = ax; A.y = ay; B.x = bx; B.y = by
	return hit


func collide() -> void:
	var N := blobs.size()
	for i in N:
		if bead_phys == null or bead_phys.nat == null or blobs[i].row or blobs[i].lane:      # 판 위 숫자의 상자는 C++ 가 돌려줘요
			bounds(blobs[i])
	# [2026-12-16 막 던질 때 끊김] 구슬 물리(+ lane_free)에선 판 위 숫자가 낀 쌍을 아래에서 모두 건너뛰어요 → 윗줄 칸(lane)을 탄 숫자가 없으면 아예 안 돌아요(결과 같음)
	var skip_free: bool = bead_phys != null and lane_free
	if skip_free:
		for b: Blob in blobs:
			if b.lane:
				skip_free = false
				break
	for i in N:
		var a: Blob = blobs[i]
		if a.flag or (skip_free and not a.row):
			continue
		for j in range(i + 1, N):
			var b: Blob = blobs[j]
			if b.flag or a.x1 < b.x0 or b.x1 < a.x0 or a.y1 < b.y0 or b.y1 < a.y0:
				continue
			if a.rest and b.rest:
				continue      # 둘 다 쉬는 중이면 이미 자리를 잡은 사이
			if bead_phys and not (a.row or a.lane or b.row or b.lane):
				continue      # 판 위 숫자끼리는 구슬 물리(bead_phys)가 맡아요
			if bead_phys and lane_free and a.row != b.row and not (a.lane or b.lane):
				continue      # 판 위 숫자 ↔ 대기줄도 구슬 물리가 (위로 던진 숫자가 대기줄을 밀고 낑겨 지나가게)
			# [12-08 고침 · 사용자 요청] 위로 던져 대기줄 위를 미끄러지는 숫자는 다른 숫자인 대기줄 몰랑이와 부딪히지 않고 뒤로 지나가요
			# (예전: 대기줄 몰랑이를 파고들어 서로 찌그러져 겹쳐 보였음). 같은 숫자·×2 별은 그대로 닿아서 합쳐져요.
			if (a.lane and b.row) or (b.lane and a.row):
				var ln: Blob = a if a.lane else b
				var rw: Blob = b if ln == a else a
				if not (ln.wild or rw.wild or ln.t == rw.t):
					continue
			# 대기줄끼리 (안 합쳐지는 사이): 점마다 밀면 들어오던 숫자가 옆 숫자에 걸려 맞물린 채 남았어요 → 순서대로 통째로 떼어 놓기만 [2026-12-17]
			if a.row and b.row and not row_boing.is_empty() and (a.t != b.t or a.t >= TIER_MAX) and not (a.wild or b.wild):
				var lf: Blob = a if a.tx < b.tx or (a.tx == b.tx and a.cx <= b.cx) else b
				var rt: Blob = b if lf == a else a
				var gap := minf(lf.x1 - rt.x0, 30.0)
				if gap > 0.0:
					_move_x(lf, 0.0 if lf == sel else -gap * (0.48 if rt != sel else 0.96))
					_move_x(rt, 0.0 if rt == sel else gap * (0.48 if lf != sel else 0.96))
				continue
			if a.rest != b.rest:
				var mover: Blob = b if a.rest else a
				if mover.spd > WAKE_SPD or mover.launch or mover.row:
					_wake(a if a.rest else b)
			var h1: bool
			var h2: bool
			if nat:
				var hh := _pair_into_nat(a, b)
				h1 = hh[0]; h2 = hh[1]
			else:
				h1 = points_into(a, b, true)
				h2 = points_into(b, a, true)
			if not a.row and not b.row and (h1 or h2):
				var up: Blob = a if a.cy < b.cy else b
				var low: Blob = b if up == a else a
				low.load_next += up.r * up.r + up.load * 0.6
			if (h1 or h2) and _note_touch(a, b):
				break
			if nat:
				_pair_push_nat(a, b)
				continue
			var dx := b.cx - a.cx
			var dy := b.cy - a.cy
			var d := sqrt(dx * dx + dy * dy)
			if d == 0.0:
				d = 0.01
			var lim := 0.42 * maxf(a.r * a.s, b.r * b.s)
			# 작은 숫자의 중심이 큰 숫자 몸 안으로 파고들면(흔들기·세게 던지기로 뚫고 들어감)
			# 점마다 바깥으로 밀면 작은 숫자가 제자리에서 늘어나기만 하고 갇혀요(찌그러짐·겹침).
			# 그럴 땐 몸 전체를 중심선 따라 밖으로 밀어냄.
			var big: Blob = a if a.r >= b.r else b
			var small: Blob = b if big == a else a
			var deep := lim
			if d < big.r * big.s and not (a.row or b.row) and _center_inside(small, big):
				deep = big.r * big.s + small.r * small.s * 0.5
				if d < 0.5:
					dy = 1.0 if b == small else -1.0
					dx = 0.0
					d = 1.0
			if d < deep:
				var push := (deep - d) * (0.25 if deep == lim else 0.18)
				var ma := a.r * a.r
				var mb := b.r * b.r
				var fa := mb / (ma + mb)
				var fb := ma / (ma + mb)
				if a.rest:
					fa = 0.0; fb = 1.0
				elif b.rest:
					fb = 0.0; fa = 1.0
				var ux := dx / d * push
				var uy := dy / d * push
				var axs := a.x; var ays := a.y
				a.x = _E; a.y = _E
				for k in a.n:
					axs[k] -= ux * fa; ays[k] -= uy * fa
				a.x = axs; a.y = ays
				var bxs := b.x; var bys := b.y
				b.x = _E; b.y = _E
				for k in b.n:
					bxs[k] += ux * fb; bys[k] += uy * fb
				b.x = bxs; b.y = bys


func _move_x(b: Blob, dx: float) -> void:
	var x := b.x
	var px := b.px
	for i in b.n:
		x[i] += dx; px[i] += dx
	b.x = x; b.px = px
	# 다음 짝을 검사할 때 이미 옮긴 위치를 써요.
	b.x0 += dx; b.x1 += dx; b.cx += dx


# 같은 쌍이 여러 번 검사돼도 한 번만 세요. 무한 모드는 물리 분할 횟수와 무관하게 같은 시간에 합쳐져요.
var contact_step := 0.0
func _note_touch(a: Blob, b: Blob) -> bool:
	if a.flag or b.flag or a.dead or b.dead or a.rock or b.rock or (a.sleep and b.sleep):
		return false
	if a.wild or b.wild:
		if a.wild == b.wild or (a.wild and a.row) or (b.wild and b.row): return false
	elif a.t != b.t:
		return false
	if maxi(0 if a.wild else a.t, 0 if b.wild else b.t) >= TIER_MAX:
		return false
	var key := (mini(a.id,b.id) << 32) | maxi(a.id,b.id)
	var record = touches.get(key)
	if record == null or tick - record[1] > (3 if bead_phys else 8):
		touches[key] = [tick,tick,0.0]
		return false
	if record[1] == tick: return false
	record[1] = tick
	record[2] += contact_step
	if bead_phys:
		if record[2] < 0.036: return false
	elif tick - record[0] < MERGE_SUBSTEPS:
		return false
	touches.erase(key)
	a.flag = true
	b.flag = true
	pending.append([a,b])
	return true


func _center_inside(s: Blob, B: Blob) -> bool:
	var X := s.cx
	var Y := s.cy
	if X < B.x0 or X > B.x1 or Y < B.y0 or Y > B.y1:
		return false
	var bx := B.x
	var by := B.y
	var m := B.n
	var inside := false
	var k := m - 1
	for j in m:
		if (by[j] > Y) != (by[k] > Y) and X < (bx[k] - bx[j]) * (Y - by[j]) / (by[k] - by[j]) + bx[j]:
			inside = not inside
		k = j
	return inside


func blob_motion(b: Blob) -> Vector2:
	var mx := 0.0
	var my := 0.0
	var vx := b.vx
	var vy := b.vy
	for i in b.n:
		mx += vx[i]; my += vy[i]
	return Vector2(mx / b.n, my / b.n)


func add_vel(b: Blob, ax: float, ay: float) -> void:
	var vx := b.vx
	var vy := b.vy
	for i in b.n:
		vx[i] += ax; vy[i] += ay
	b.vx = vx; b.vy = vy


func lane_force(b: Blob, h: float) -> void:
	var r := b.r * b.s
	var area := ROW_AREA * PI * r * r
	var gb := minf(LANE_H / 2, r)
	var ga := area / (b.c_sq * gb)
	if ga < gb:
		ga = gb
	if ga > 150:
		ga = 150; gb = area / (b.c_sq * ga)
	b.ga = ga; b.gb = gb
	b.sq = clampf((ga / gb - 1) * 2.5, 0, 1)
	b.af = (b.A0 / (b.r * b.r) * (1 - b.sq) + b.c_sq * b.sq) * ga * gb / (b.A0 * b.s * b.s)
	var mv := blob_motion(b)
	var mt = null
	for q: Blob in queue:
		if (b.wild or q.t == b.t) and not q.wild and q.x1 > b.x0 and q.x0 < b.x1:
			mt = q
			break
	var ty: float = mt.cy if mt else maxf(LANE_H / 2, gb + 1)
	var ax := (b.lane_v - mv.x) * (1 - exp(-7 * h))
	var ay := ((ty - b.cy) * 9 - mv.y) * (1 - exp(-12 * h))
	add_vel(b, ax, ay)


func row_force(b: Blob, h: float) -> void:
	var n := b.n
	var ux := sin(aim)
	var uy := cos(aim)
	var held: bool = b == sel
	var mv := blob_motion(b)
	var tx := b.tx + (ux * pull * 16 if held else 0.0)
	var ty := row_y + (uy * pull * 16 if held else 0.0)
	var c := 1 - exp(-14 * h)
	var ax := (tx - b.cx) * 55 * h - mv.x * c
	if b.boing >= 0.0 and b.boing < 1.0 and b.boing_a > 0.0 and not held and b.slow_in:      # 막 들어온 숫자: 약한 용수철로 느릿하게, 제자리를 살짝 지나쳤다 돌아와요
		ax = (tx - b.cx) * float(row_boing.get("k", 20.0)) * h - mv.x * (1 - exp(-float(row_boing.get("damp", 5.0)) * h))
	var ay := (ty - b.cy) * 55 * h - mv.y * c
	var vx := b.vx
	var vy := b.vy
	for i in n:
		vx[i] += ax; vy[i] += ay
	if held and pull > 0 and not pull_round:
		var x := b.x
		var y := b.y
		# [12-08 고침 · 사용자 승인] 당길 때 늘어나는 힘을 「나눠 계산 한 번마다」 같은 크기로 (h 대신 기준 1/180초).
		# 숫자가 15개 넘으면 나눠 계산하는 횟수가 3 → 2 로 줄어 늘어나는 힘만 1.5배가 되고 되돌리는 힘은 그대로라,
		# 잡은 숫자가 3~4배로 찢어지고 아래 같은 숫자에 닿아 합쳐지던 문제. 숫자 15개 미만(3번)일 땐 예전과 똑같아요.
		var hs := 1.0 / (60.0 * SUB)
		var R := b.r * b.s
		for i in n:
			var pr := (x[i] - b.cx) * ux + (y[i] - b.cy) * uy
			var f := pr * pull * 420 * hs
			if absf(pr) > R * 1.8:
				f = 0.0      # 반지름 1.8배 넘게 늘어난 점은 더 당기지 않아요 [사용자 결정 2026-12-08]
			vx[i] += ux * f; vy[i] += uy * f
	b.vx = vx; b.vy = vy
	if not held:
		var dy := (row_y - b.cy) * 0.06
		var y := b.y
		var py := b.py
		for i in n:
			y[i] += dy; py[i] += dy
		b.y = y; b.py = py
	var hw := maxf(b.r, b.ga) if b.boing >= 0.0 else b.r
	if b.entering and b.cx - hw >= 0 and b.cx + hw <= W:
		b.entering = false


func warp_blobs(h: float) -> void:
	for b: Blob in blobs:
		if b.row or b.lane or b.dead or b.rock:
			continue
		if b.warp_cd > 0:
			b.warp_cd -= h
			continue
		if b.warp_n >= 1:
			continue
		if blob_motion(b).length() < 70:
			continue
		for w in warps:
			var dx: float = b.cx - w[0]
			var dy: float = b.cy - w[1]
			var reach: float = w[4] + b.r * b.s + 6
			if dx * dx + dy * dy < reach * reach:
				var R := b.r * b.s
				var tx: float = w[2]
				var ty: float = w[3]
				for bar in bars:
					var ax: float = bar[0]
					var ay: float = bar[1]
					var ex: float = bar[2] - ax
					var ey: float = bar[3] - ay
					var L2 := ex * ex + ey * ey
					var t := clampf(((tx - ax) * ex + (ty - ay) * ey) / L2, 0, 1)
					var qx := ax + ex * t
					var qy := ay + ey * t
					var need: float = R + bar[4] / 2.0 + 3
					var nx := tx - qx
					var ny := ty - qy
					var d := sqrt(nx * nx + ny * ny)
					if d < need:
						if d < 0.01 or ny > 0:
							var l := sqrt(L2)
							nx = -ey / l; ny = ex / l
							if ny > 0:
								nx = -nx; ny = -ny
						else:
							nx /= d; ny /= d
						tx = qx + nx * need; ty = qy + ny * need
				for pg in pegs:
					var ex: float = tx - pg[0]
					var ey: float = ty - pg[1]
					var d := sqrt(ex * ex + ey * ey)
					var need: float = R + pg[2] + 3
					if d < need:
						if d > 0.01:
							tx = pg[0] + ex * need / d; ty = pg[1] + ey * need / d
						else:
							tx = pg[0]; ty = pg[1] - need
				tx = clampf(tx, R, W - R); ty = clampf(ty, R, H - R)
				# 나오는 자리에 다른 숫자가 있으면 그 숫자 속으로 순간이동해 겹쳐 보여요 → 위쪽 빈자리로 살짝 옮김
				for step in 6:
					var moved := false
					for o: Blob in blobs:
						if o == b or o.row or o.lane or o.dead:
							continue
						var lim2 := (R + o.r * o.s) * 0.8
						var dv := Vector2(tx - o.cx, ty - o.cy)
						if dv.length() < lim2:
							var dir := dv.normalized() if dv.length() > 0.5 else Vector2(0, -1)
							if dir.y > 0.3:
								dir = Vector2(dir.x, -0.3).normalized()
							var p2 := Vector2(o.cx, o.cy) + dir * lim2
							tx = clampf(p2.x, R, W - R); ty = clampf(p2.y, shelf_bot + R, H - R)
							moved = true
					if not moved:
						break
				var ox := tx - b.cx
				var oy := ty - b.cy
				var x := b.x; var y := b.y; var px := b.px; var py := b.py
				for i in b.n:
					x[i] += ox; y[i] += oy; px[i] += ox; py[i] += oy
				b.x = x; b.y = y; b.px = px; b.py = py
				b.cx += ox; b.cy += oy; b.warp_cd = 0.8; b.warp_n += 1
				warp_fx.append([w[0], w[1], 0.35])
				warp_fx.append([tx, ty, 0.45])
				tone(660, 70, 0.07, 0.06)
				break


## 끈끈이 구슬: 가운데가 구슬에 닿은 숫자 하나를 붙잡아요. 붙잡힌 숫자는 그 자리에서 못 움직이고(다른 숫자는 부딪혀 튕겨요),
## 같은 숫자와 합쳐지거나 뿅망치로 사라지면 풀려요. 풀린 뒤 1.5초는 안 붙어서 합쳐진 숫자가 떨어질 틈이 있어요.
func glue_blobs(h: float) -> void:
	for g in glues:
		g[5] = maxf(0.0, g[5] - h)
		var b: Blob = g[3]
		if b != null and (b.dead or not blobs.has(b)):
			g[3] = null; g[4] = 1.5; g[5] = 0.5
			b = null
		if b == null:
			g[4] -= h
			if g[4] > 0.0:
				continue
			for o: Blob in blobs:
				if o.row or o.lane or o.dead or o.rock or o.entering:
					continue
				if Vector2(o.cx - g[0], o.cy - g[1]).length() < g[2] + o.r * o.s * 0.5 and not glues.any(func(q): return q[3] == o):
					g[3] = o; g[5] = 0.5
					if o.fly:      # 붙잡히면 날기 끝 (안 끝내면 그대로 쉬어 버려서 마지막 던지기 뒤 판이 안 끝났어요)
						o.fly = false; o.fly_end = o.age
					b = o
					tone(300, 120, 0.12, 0.07)
					buzz.emit(12)
					break
		if b == null or b.rest:
			continue
		# 몸 전체를 구슬 쪽으로 당기고 움직이던 속도는 없애요 (찌그러지고 출렁이는 건 그대로)
		var x := b.x; var y := b.y; var px := b.px; var py := b.py
		var mx := 0.0; var my := 0.0; var cx := 0.0; var cy := 0.0
		for i in b.n:
			mx += x[i] - px[i]; my += y[i] - py[i]; cx += x[i]; cy += y[i]
		mx /= b.n; my /= b.n; cx /= b.n; cy /= b.n
		var ox := (float(g[0]) - cx) * 0.2; var oy := (float(g[1]) - cy) * 0.2
		for i in b.n:
			x[i] += ox; y[i] += oy; px[i] += ox + mx; py[i] += oy + my
		b.x = x; b.y = y; b.px = px; b.py = py
		b.cx += ox; b.cy += oy


func draw_glue(g: Array, held: bool) -> void:
	var c := Vector2(g[0], g[1])
	var r: float = g[2]
	var wob: float = sin(clock * 22.0) * float(g[5]) * 0.5
	if not held:
		# 젤리 방울: 아래로 흘러내린 모양 + 반짝임
		var pts := PackedVector2Array()
		for i in 40:
			var a := i * TAU / 40.0
			var k := 1.0 + 0.07 * sin(a * 5.0 + clock * 1.6) + 0.10 * wob * cos(a * 2.0)
			pts.append(c + Vector2(cos(a), sin(a)) * r * k)
		draw_circle(c, r * 1.32, Color(0.72, 1.0, 0.36, 0.10), true, -1, true)
		draw_colored_polygon(pts, Color("#8fdc3a"))
		pts.append(pts[0])
		draw_polyline(pts, Color("#e4ffb0"), 2.0, true)
		draw_circle(c + Vector2(0, r * 0.18), r * 0.62, Color(0.36, 0.68, 0.12, 0.55), true, -1, true)
		draw_circle(c + Vector2(-r * 0.36, -r * 0.40), r * 0.20, Color(1, 1, 1, 0.85), true, -1, true)
		draw_circle(c + Vector2(r * 0.30, r * 0.34), r * 0.10, Color(1, 1, 1, 0.5), true, -1, true)
		return
	# 붙잡은 동안: 숫자 뒤로 넓게 퍼진 끈끈이 (아래로 주르륵)
	var b: Blob = g[3]
	var R := b.r * b.s * 1.17 + 3.0
	var goo := PackedVector2Array()
	for i in 120:
		var a := i * TAU / 120.0
		var k := 1.0 + 0.035 * sin(a * 4.0 + clock * 1.3) + 0.06 * wob * cos(a * 2.0)
		for d in [[1.15, 0.34], [1.75, 0.24], [2.10, 0.30]]:
			k += d[1] * exp(-pow((a - d[0]) / 0.17, 2.0))
		goo.append(c + Vector2(cos(a), sin(a)) * R * k)
	draw_colored_polygon(goo, Color("#8fdc3a"))
	goo.append(goo[0])
	draw_polyline(goo, Color("#e4ffb0"), 1.8, true)
	draw_arc(c, R * 0.93, PI * 1.08, PI * 1.42, 14, Color(1, 1, 1, 0.8), 2.4, true)


func substep(h: float) -> void:
	contact_step = h
	tick += 1
	if tick % 120 == 0:
		for k in touches.keys():
			if tick - touches[k][1] > 8:
				touches.erase(k)
	var damp := DAMP
	# 구슬 물리 + C++: 판 위 숫자는 움직이기부터 속도 정리까지 한꺼번에 (숫자마다 오가던 값이 계산보다 비쌌어요) [2026-12-17 버벅임]
	var batch: bool = bead_phys != null and bead_phys.nat != null and warps.is_empty() and glues.is_empty()
	var gv := {}
	var vo := PackedFloat64Array()
	var jiggle := P_JIG      # data/physics.json (스위치 soft_phys)
	var VISC := P_VISC
	var CONTACT := P_CONTACT
	var VMAX: float = bead_phys.vmax if bead_phys else 1400.0      # 구슬 물리: 한 서브스텝에 구슬 두께보다 멀리 가면 옆 숫자를 뚫고 지나가요 (흔들기)
	# 쉬는 숫자 깨우기: 숫자가 늘거나 줄면(합치기·던지기·뿅망치) · 흔들기·기울이기 중엔 모두 깨움
	# (새로 던진 숫자는 부딪힐 때 깨우니, 줄어들 때만 — 받치던 숫자가 사라지면 위가 떨어져야 해요)
	var shrunk := blobs.size() < rest_count
	rest_count = blobs.size()
	if shrunk or shake_ax != 0.0 or shake_ay != 0.0 or tilt_g != 0.0 or warps.size() > 0 or blobs.size() < REST_MIN:
		for b: Blob in blobs:
			if b.rest:
				_wake(b)
	for b: Blob in blobs:
		if b.s < 1:
			b.s += (1 - b.s) * minf(1, h * 5)
			if b.s > 0.998:
				b.s = 1
		if b.wob > 0:
			b.wob -= h
		if b.rest:
			_rest_walls(b)
			continue
		var n: int = b.n
		var g := 0.0 if (b.row or b.lane) else GRAV * (1 + minf(0.8, b.load / (b.r * b.r) * 0.06) + maxf(0, (b.r - 40) / 60.0) * 0.7)
		if b.af < 1.0 and bead_phys and not b.row and not b.lane and b.lane_v == 0.0:      # 납작한 알약 → 제 크기로 서서히 (확 부풀며 앞서 던진 숫자를 덮던 것)
			b.af = minf(1.0, b.af + h * 2.5)
		if b.fly:
			g /= throw_slow * throw_slow
		if b.row:
			row_force(b, h)
		elif b.lane:
			lane_force(b, h)
		var gx := (tilt_g * (g / GRAV) + shake_ax) * h if g != 0.0 else 0.0
		# 기울이면 아래로 당기는 힘도 그만큼 줄어요 (진짜 판을 기울인 것처럼 → 옆으로 와르르)
		var gy := (g * tilt_cos + (shake_ay if g != 0.0 else 0.0)) * h
		var bead_free: bool = bead_phys != null and not (b.row or b.lane)
		if batch and bead_free:
			gv[b] = Vector2(gx, gy)
			continue
		if nat and not bead_free and b.bead <= 0.0 and not (pull_round and b == sel):      # 잡아당긴 숫자 모양(pull_round)은 GDScript 쪽 계산으로
			_body_step_nat(b, gx, gy, damp, h)
			continue
		var vx: PackedFloat64Array = b.vx
		var vy: PackedFloat64Array = b.vy
		var x: PackedFloat64Array = b.x
		var y: PackedFloat64Array = b.y
		var px: PackedFloat64Array = b.px
		var py: PackedFloat64Array = b.py
		b.vx = _E; b.vy = _E; b.x = _E; b.y = _E; b.px = _E; b.py = _E
		for i in n:
			vy[i] += gy; vx[i] += gx
			vx[i] *= damp; vy[i] *= damp
			px[i] = x[i]; py[i] = y[i]
			x[i] += vx[i] * h; y[i] += vy[i] * h
		b.vx = vx; b.vy = vy; b.x = x; b.y = y; b.px = px; b.py = py
		if bead_free:
			continue      # 껍질·압력·벽은 bead_phys.solve 에서
		internal_constraints(b)
		walls(b)
	collide()
	if bead_phys:
		bead_phys.solve(self, h, gv if batch else null)
	# 겹침 정리 두 번째: 숫자가 많을 땐 한 번만 (꽉 찬 판에서 프레임이 뚝뚝 끊기던 가장 큰 원인 중 하나)
	elif blobs.size() <= heavy_blobs:
		for b: Blob in blobs:
			if not b.rest:
				walls(b)
		collide()
	for b: Blob in blobs:
		b.load = b.load * 0.92 + b.load_next * 0.08
		b.load_next = 0
	if warps.size():
		warp_blobs(h)
	if glues.size():
		glue_blobs(h)
	for b: Blob in blobs:
		var packed: bool = batch and not (b.row or b.lane)      # 점들이 아직 C++ 에 있는 숫자 (bead_phys._free 와 같은 순서)
		if b.rest:
			if packed: vo.append_array([0.0, 0.0, 0.0, 0.0])
			continue
		if not packed: walls(b)
		var n: int = b.n
		var x: PackedFloat64Array
		var y: PackedFloat64Array
		var vx: PackedFloat64Array
		var vy: PackedFloat64Array
		var mx := 0.0
		var my := 0.0
		var v := VISC * 0.5 if b.wob > 0 else VISC
		if packed:
			mx = b.mean.x; my = b.mean.y
		elif nat:
			var ra: Array = nat.vel_a(b.x, b.y, b.px, b.py, b.vx, b.vy, h, b.cx, b.cy, v)
			x = ra[0]; y = ra[1]; vx = ra[2]; vy = ra[3]; mx = ra[4]; my = ra[5]
		else:
			x = b.x
			y = b.y
			var px: PackedFloat64Array = b.px
			var py: PackedFloat64Array = b.py
			vx = b.vx
			vy = b.vy
			b.x = _E; b.y = _E; b.vx = _E; b.vy = _E
			for i in n:
				var ux := (x[i] - px[i]) / h
				var uy := (y[i] - py[i]) / h
				if is_nan(ux) or is_nan(uy):
					ux = 0; uy = 0; x[i] = b.cx; y[i] = b.cy
				vx[i] = ux; vy[i] = uy; mx += ux; my += uy
			mx /= n; my /= n
			var ox := vx.duplicate()
			var oy := vy.duplicate()
			for i in n:
				var j := 0 if i + 1 == n else i + 1
				var k := n - 1 if i == 0 else i - 1
				vx[i] = ox[i] + v * ((ox[k] + ox[j]) / 2 - ox[i])
				vy[i] = oy[i] + v * ((oy[k] + oy[j]) / 2 - oy[i])
		var spd := sqrt(mx * mx + my * my)
		b.spd = spd
		if bead_phys == null and throw_slow > 1.0 and b.shot > 0 and not b.fly and b.fly_end > 0.0 and b.age - b.fly_end > heavy_t:
			b.w = b.n / pow(b.r, 1.25); b.fly_end = 0.0
		if b.fly and (b.age > 4.0 or (b.touch and b.min_y > shelf_bot + 2)):      # 무언가에 닿으면 그때부터 보통 빠르기
			b.fly = false; b.fly_end = b.age
		b.spd_avg += (spd - b.spd_avg) * 0.04
		# 거의 안 움직이면 잠깐 뒤 쉬게 (대기줄·날아가는 중·막 생긴 숫자는 빼고). 말랑한 몸은 쌓여 있어도 조금씩 떨려서 평균으로 봐요
		# 쉬기 판정: 속도 대신 「자리」로 봐요. 쌓인 말랑한 몸은 늘 초당 25~50px 로 떨려서 속도 기준(12)으론
		# 거의 쉬지 못했음(20개 중 0~3개) → 중심이 2.5px 안에서만 오가면 제자리 떨림 → 쉼
		var c := Vector2(b.cx, b.cy)
		if not b.row and not b.lane and not b.launch and not b.fly and b.age > 1.0 and b.wob <= 0 and spd < 160.0 \
				and c.distance_squared_to(b.anchor) < REST_DRIFT * REST_DRIFT:
			b.still += h
		else:
			b.still = 0.0
			b.anchor = c
		var ms := 1.0
		if b.hit and not b.row and spd > 520 and not (bead_phys and bead_phys.fresh(b)):      # 막 세게 던진 숫자(구슬 물리)는 부딪혀도 속도를 안 깎아요 → 틈을 파고듦
			ms = 520 / spd
		var up_free: bool = bead_phys != null and lane_free and b.launch_up      # 위로 던진 숫자(칸 없음): 대기줄에 스쳐도 올라가는 속도를 안 죽여요
		if b.launch_up and b.touch and not up_free:
			ms *= 0.92
		b.hit = false
		if b.land_snd and b.touch and not b.row and b.age > 0.1:
			b.land_snd = false
			land_sound(b)
		var mx_out := mx * ms
		var my1 := my * ms
		var my_out := my1 * (CONTACT - 0.015 - 0.06 * maxf(0, (42 - b.r) / 25.0)) if (b.touch and my < 0 and not up_free) else my1
		if bead_phys and b.bead > 0.0:
			if b.touch:
				if b.air_t > 0.1:
					b.boost_t = 0.35
				b.air_t = 0.0
			else:
				b.air_t += h
			b.boost_t = maxf(0.0, b.boost_t - h)
		if bead_phys and b.bead > 0.0 and b.touch and my < 0 and not up_free and not bead_phys.fresh(b):      # 막 던진 숫자는 빼고(파고들어야 해서 도로 튀어나오면 안 돼요)
			# 구슬 물리: 작은 숫자라고 덜 튀게 하지 않고, 빠르게 되튀어 오를 때는 bounce 배로 (physics.json bead.bounce)
			my_out = my1 * (bead_phys.bounce if (my < -bead_phys.bounce_min and b.boost_t > 0.0) else minf(CONTACT, 1.0))
		if (P_FLAT > 0.0 or P_TEN < 1.0 or P_HYDRO > 0.0) and not (b.row or b.lane):
			b.fl = minf(1.0, b.fl + h * 5.0) if b.touch else maxf(0.0, b.fl - h * 1.5)
		b.touch = false
		var jg := P_JIGW if b.wob > 0 else jiggle
		var vmax: float = bead_phys.flight_vmax if bead_phys and b.fly else VMAX
		if b.woke > 0:
			b.woke -= h
			vmax = 260.0       # 막 깨어난 숫자는 모양이 돌아오는 힘으로 튀어 오르지 않게
		if packed:
			if b.still > REST_AFTER and blobs.size() >= REST_MIN:
				b.rest = true
				vmax = 0.0
			vo.append_array([mx_out, my_out, jg, vmax])
			continue
		if nat:
			b.x = x; b.y = y
			var rb: Array = nat.vel_b(vx, vy, mx, my, mx_out, my_out, jg, vmax)
			vx = rb[0]; vy = rb[1]
		else:
			for i in n:
				var wx := mx_out + (vx[i] - mx) * jg
				var wy := my_out + (vy[i] - my) * jg
				var sp := wx * wx + wy * wy
				if sp > vmax * vmax:
					var f := vmax / sqrt(sp)
					wx *= f; wy *= f
				vx[i] = wx; vy[i] = wy
		b.x = x; b.y = y; b.vx = vx; b.vy = vy
		if b.still > REST_AFTER and blobs.size() >= REST_MIN:
			b.rest = true
			vx.fill(0.0); vy.fill(0.0)
			b.vx = vx; b.vy = vy
	if batch:
		bead_phys.finish(self, vo)
	elif bead_phys and tick % 4 == 0:      # C++ 이 없을 때: 꼬인 둘레 찾기 (삼각형으로 못 나누면 꼬인 것)
		for b: Blob in blobs:
			if not b.row and not b.rest and b.bead > 0.0 and not b.flag and Geometry2D.triangulate_polygon(_pts2(b)).is_empty():
				unknot(b)
	if pending.size():
		resolve_merges()


## 합쳐진 숫자가 태어날 크기(0.45~0.94): 둘레에 빈자리만큼만. 예전엔 늘 제 크기로 생겨서 옆 숫자 속에 겹친 채 태어났고,
## 구슬 고리끼리 맞물려 안 떨어지는 겹침의 8할이 여기서 시작됐어요(봇 측정) → 작게 태어나 옆 숫자를 밀며 자라요 [사용자 요청 2026-12-16]
func _room_s(nt: int, X: float, Y: float, a: Blob, b: Blob) -> float:
	var R: float = tiers_r[nt]
	var room := R
	for o: Blob in blobs:
		if o == a or o == b or o.dead or o.row or o.lane:
			continue
		if o.x0 > X + R or o.x1 < X - R or o.y0 > Y + R or o.y1 < Y - R:
			continue
		for i in o.n:
			room = minf(room, Vector2(o.x[i] - X, o.y[i] - Y).length() - o.bead)
	return clampf(room / R, 0.45, 0.94)


func blend_shape(nb: Blob, a: Blob, b: Blob, amt := 1.0) -> void:
	var ux := b.cx - a.cx
	var uy := b.cy - a.cy
	var d := sqrt(ux * ux + uy * uy)
	if d == 0.0:
		d = 1
	ux /= d; uy /= d
	var r := nb.r * nb.s
	var along := lerpf(1.0, clampf((d + a.r + b.r) / (2 * r), 1.15, 1.5), amt)
	var across := 1.0 / along
	var x := nb.x; var y := nb.y; var px := nb.px; var py := nb.py
	for i in nb.n:
		var qx := x[i] - nb.cx
		var qy := y[i] - nb.cy
		var al := qx * ux + qy * uy
		var ac := -qx * uy + qy * ux
		x[i] = nb.cx + al * along * ux - ac * across * uy
		y[i] = nb.cy + al * along * uy + ac * across * ux
		px[i] = x[i]; py[i] = y[i]
	nb.x = x; nb.y = y; nb.px = px; nb.py = py
	nb.wob = 1.1
	# 합쳐진 숫자가 글자와 함께 휙 돌아가게: 둘레 방향으로 도는 속도 (어느 쪽인지는 둘이 부딪힌 방향)
	var w := 7.0 * (1.0 if (ux * (a.vy[0] - b.vy[0]) - uy * (a.vx[0] - b.vx[0])) >= 0.0 else -1.0)
	var vx := nb.vx; var vy := nb.vy
	for i in nb.n:
		vx[i] += -(y[i] - nb.cy) * w
		vy[i] += (x[i] - nb.cx) * w
	nb.vx = vx; nb.vy = vy


## 녹아 붙기 [사용자 요청 2026-12-17 「더 물렁하게 · 겹치는 숫자 없게」]: 합쳐진 숫자가 두 몸을 이은 둘레 그대로 태어나요.
## 둘이 있던 자리만 쓰니 옆 숫자를 품거나 덮지 않고, 물방울처럼 하나로 모여들어요. 못 이으면 빈 배열 → 예전처럼 작게 태어나 자라기
func _melt(a: Blob, b: Blob) -> PackedVector2Array:
	# 접촉한 두 몸에 필요한 여유만 주고 외곽을 한 번 합쳐요.
	var gap := INF
	for i in a.n:
		var point := Vector2(a.x[i], a.y[i])
		for j in b.n:
			gap = minf(gap, point.distance_squared_to(Vector2(b.x[j], b.y[j])))
	var grow := clampf((sqrt(gap) - a.bead - b.bead) * 0.5 + 0.85, 0.45, 5.0)
	var one := _rim(a, a.bead + grow)
	var two := _rim(b, b.bead + grow)
	var loops := Geometry2D.merge_polygons(one, two)
	if loops.size() != 1 or loops[0].size() < 5:
		# 두 몸 사이에 빈 구멍이 생기면 주변 친구를 가두지 않게 한쪽에서 자라요.
		return _rim(a, a.bead) if a.cy > b.cy else _rim(b, b.bead)
	return _melt_clip(loops[0], a, b)


## 이어 붙인 둘레에서 옆 숫자들이 차지한 자리를 도려내요 (오목한 목에 낀 작은 숫자)
func _melt_clip(poly: PackedVector2Array, a: Blob, b: Blob) -> PackedVector2Array:
	var box := Rect2(poly[0], Vector2.ZERO)
	for v in poly: box = box.expand(v)
	for o: Blob in blobs:
		if o == a or o == b or o.dead or o.row or o.lane or o.bead <= 0.0 or not box.intersects(Rect2(o.x0 - o.bead, o.y0 - o.bead, o.x1 - o.x0 + 2 * o.bead, o.y1 - o.y0 + 2 * o.bead)):
			continue
		# 오목한 합체 윤곽은 다시 점을 나눌 때 좁은 틈이 닫혀 안쪽 친구를 삼킬 수 있어요.
		# 두 중심 사이의 통로가 막혔으면 더 여유 있는 쪽에서 자라게 해요.
		var oc := Vector2(o.cx, o.cy)
		var ac := Vector2(a.cx, a.cy)
		var bc := Vector2(b.cx, b.cy)
		var near := Geometry2D.get_closest_point_to_segment(oc, ac, bc)
		if oc.distance_to(near) < o.r * o.s + minf(a.r * a.s, b.r * b.s) * 0.32:
			return _rim(a, a.bead) if oc.distance_squared_to(ac) > oc.distance_squared_to(bc) else _rim(b, b.bead)
		var best := poly
		var ba := 0.0
		for q in Geometry2D.clip_polygons(poly, _rim(o, o.bead)):
			if Geometry2D.is_polygon_clockwise(q):      # 두 몸 사이에 둘러싸인 숫자 → 이어 붙이지 말고 아래쪽 몸에서 태어나 자라요 (속에 갇히지 않게)
				return _rim(a, a.bead) if a.cy > b.cy else _rim(b, b.bead)
			var ar := 0.0
			for i in q.size(): ar += q[i].cross(q[(i + 1) % q.size()])
			if absf(ar) > ba: ba = absf(ar); best = q
		poly = best
		if Geometry2D.is_point_in_polygon(Vector2(o.cx, o.cy), poly):
			return _rim(a, a.bead) if a.cy > b.cy else _rim(b, b.bead)
	return poly


func _rim(b: Blob, g: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in b.n:
		p.append(Vector2(b.x[i], b.y[i]))
	if Geometry2D.is_polygon_clockwise(p):
		p.reverse()
	var big := Geometry2D.offset_polygon(p, g, Geometry2D.JOIN_ROUND)
	var best := p
	var ba := -1.0
	for q in big:
		var r := Rect2(q[0], Vector2.ZERO)
		for v in q: r = r.expand(v)
		if r.get_area() > ba: ba = r.get_area(); best = q
	return best


## 둘레 poly 를 같은 간격 점 n 개로 나눠 새 숫자의 점으로 (구슬 반지름만큼 안쪽). 점 순서·시작 각은 make_blob 과 같게 → 글자 각도가 맞아요
func _melt_in(nb: Blob, poly: PackedVector2Array, face := INF) -> void:
	var c := Vector2.ZERO
	var ar := 0.0
	var m := poly.size()
	for i in m:
		var q := poly[i].cross(poly[(i + 1) % m])
		ar += q; c += (poly[i] + poly[(i + 1) % m]) * q
	if absf(ar) < 0.001 or not is_finite(ar):
		return
	c /= 3.0 * ar
	# 같은 방향(각도가 커지는 쪽)으로 돌며 시작 점은 시작 각에 가장 가까운 곳
	if ar < 0.0:
		poly.reverse()
	var a0 := nb.a0 if face == INF else face
	var dir := Vector2(cos(a0), sin(a0))
	var s0 := 0
	var bd := -2.0
	for i in m:
		var d := (poly[i] - c).normalized().dot(dir)
		if d > bd: bd = d; s0 = i
	var per := 0.0
	for i in m: per += poly[i].distance_to(poly[(i + 1) % m])
	var stp := per / nb.n
	var pts := PackedVector2Array()
	var i := s0
	var at := 0.0      # 변 i 에서 나아간 거리
	for k in nb.n:
		pts.append(poly[i].lerp(poly[(i + 1) % m], at / maxf(1e-6, poly[i].distance_to(poly[(i + 1) % m]))))
		var left := stp
		while left > 0.0:
			var l := poly[i].distance_to(poly[(i + 1) % m]) - at
			if left < l:
				at += left; break
			left -= l; at = 0.0; i = (i + 1) % m
	nb.bead = bead_phys.rb(nb)
	pts = _inset(pts, nb.bead)
	var x := nb.x; var y := nb.y
	for k in nb.n:
		x[k] = pts[k].x; y[k] = pts[k].y
	nb.x = x; nb.y = y; nb.px = x.duplicate(); nb.py = y.duplicate()
	nb.cx = c.x; nb.cy = c.y
	nb.wob = 1.1


## 깊이 맞물려 안 떨어지는 짝 (흔들기·기울이기로 파고든 것): 작은 쪽에서 겹친 부분만 도려내고 다시 부풀게 해요 → 바로 안 겹쳐요.
## 거의 통째로 속에 들어가 있으면 가장 가까운 바깥에서 작게 다시 자라요 [사용자 요청 2026-12-17 「겹치는 숫자 없게」]
func unlap(sm: Blob, bg: Blob) -> void:
	sm.set_meta("why","unlap"); sm.set_meta("wt",tick)
	var me := _rim(sm, sm.bead)
	var other := _rim(bg, bg.bead + 0.5)
	var best := PackedVector2Array()
	var ba := 0.0
	for q in Geometry2D.clip_polygons(me, other):
		if Geometry2D.is_polygon_clockwise(q): continue
		var ar := _poly_area(q)
		if ar > ba: ba = ar; best = q
	var v := blob_motion(sm)
	var face := atan2(sm.y[0] - sm.cy, sm.x[0] - sm.cx)
	var wob := sm.wob
	if ba > 0.3 * _poly_area(me):
		_melt_in(sm, best, face)
	else:
		var c := Vector2(sm.cx, sm.cy)
		var to := c
		var bd := 1e9
		for i in other.size():
			var p := Geometry2D.get_closest_point_to_segment(c, other[i], other[(i + 1) % other.size()])
			if p.x < 14.0 or p.x > W - 14.0 or p.y > H - 14.0: continue      # 벽에 붙은 쪽으로는 안 나가요
			var d := p.distance_to(c) + (0.0 if p.y < c.y else 12.0)      # 되도록 위쪽으로
			if d < bd: bd = d; to = p
		var dir := (to - Vector2(bg.cx, bg.cy)).normalized()
		sm.s = 0.45
		sm.bead = bead_phys.rb(sm)
		var r := sm.r * sm.s
		# 완전히 파묻혀도 한 번에 반대편으로 순간이동하지 않아요.
		var at := c.move_toward(to + dir * (r + 1.0), 3.0)
		at = Vector2(clampf(at.x, r, W - r), minf(at.y, H - r))
		var ring := PackedVector2Array()
		for i in 16: ring.append(at + Vector2.from_angle(TAU * i / 16.0) * r)
		_melt_in(sm, ring, face)
	sm.wob = wob
	var vx := sm.vx; var vy := sm.vy; var px := sm.px; var py := sm.py
	for i in sm.n:
		vx[i] = v.x; vy[i] = v.y
	sm.vx = vx; sm.vy = vy; sm.px = px; sm.py = py
	sm.rest = false; sm.still = 0.0; sm.woke = 0.3
	bounds(sm)


func _pts2(b: Blob) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in b.n: p.append(Vector2(b.x[i], b.y[i]))
	return p


## 제 몸 안에서 꼬인 둘레를 바깥 둘레로 펴요. 움직이던 속도는 그대로
func unknot(b: Blob) -> void:
	b.set_meta("why","unknot"); b.set_meta("wt",tick)
	var v := blob_motion(b)
	var face := atan2(b.y[0] - b.cy, b.x[0] - b.cx)
	var wob := b.wob
	_melt_in(b, _rim(b, b.bead), face)
	b.wob = wob
	var vx := b.vx; var vy := b.vy
	for i in b.n:
		vx[i] = v.x; vy[i] = v.y
	b.vx = vx; b.vy = vy
	b.rest = false; b.still = 0.0
	bounds(b)


func _poly_area(q: PackedVector2Array) -> float:
	var ar := 0.0
	for i in q.size(): ar += q[i].cross(q[(i + 1) % q.size()])
	return absf(ar) * 0.5


func resolve_merges() -> void:
	for pair in pending:
		var a: Blob = pair[0]
		var b: Blob = pair[1]
		var ma := a.r * a.r
		var mb := b.r * b.r
		var tot := ma + mb
		var home: Blob = a if a.row else (b if b.row else null)
		var X := home.cx if home else (a.cx * ma + b.cx * mb) / tot
		var Y := home.cy if home else (a.cy * ma + b.cy * mb) / tot
		var va := blob_motion(a)
		var vb := blob_motion(b)
		a.dead = true; b.dead = true
		var nt := (b.t if a.wild else a.t) + (SHINY_STEP if (a.shiny or b.shiny) else MERGE_STEP)
		var shot_id := a.shot if a.shot else b.shot
		if streak_on and shot_id and shot_wait.has(shot_id):
			shot_wait.erase(shot_id)
			streak = mini(STREAK_MAX if mode != "stage" else 2, streak + 1)   # 스테이지는 ×2까지(점수 목표 판 밸런스 유지)
			if streak in [3, 6, 8]:
				toast.emit("연속 합치기 %d번! 점수 ×%s" % [streak, str(1.0 + streak * STREAK_STEP)])
		if shot_id and shot_id == held_shot:
			if held_combo:
				combo = maxi(combo, held_combo); combo_t = 1
			held_shot = 0; held_combo = 0
		var fit := _room_s(nt, X, Y, a, b) if bead_phys and bead_phys.fit_merge and home == null else 0.94
		var melt := _melt(a, b) if bead_phys and bead_phys.melt and home == null else PackedVector2Array()
		var nb := make_blob(nt, X, Y, (va.x + vb.x) / 2, (va.y + vb.y) / 2, 0.97 if melt.size() else fit)
		if melt.size():
			_melt_in(nb, melt)
		else:
			blend_shape(nb, a, b, clampf((fit - 0.5) / 0.44, 0.0, 1.0))
		nb.pop_t = 0.0 if bead_phys else 0.28      # 구슬 물리는 실제 변형만 그려서 합체 때 옆 숫자를 덮지 않아요
		# 반짝이: 합칠 때 아주 가끔 (반짝이끼리 합치면 더 잘 나와요)
		nb.shiny = randf() < shiny_p * (6.0 if (a.shiny or b.shiny) else 1.0)
		if nb.shiny:
			toast.emit("반짝이 %s 몰랑이가 나타났어요!" % num_text(nt))
			buzz.emit(40)
			sfx("pl_shiny")      # 파일이 있을 때만
			for k in 14:
				var ang2 := randf() * TAU
				var sp2 := 120.0 + randf() * 160.0
				particles.append([X, Y, cos(ang2) * sp2, sin(ang2) * sp2 - 90, 2 + randf() * 3, 0.8, Color("#ffe27a")])
		made.emit(nt, nb.shiny)
		for k in 8:     # 같은 색 조각 8개 (인터랙션 제안서 I)
			var ang := k * TAU / 8.0 + randf() * 0.4
			var sp := 90.0 + randf() * 120.0
			particles.append([X + cos(ang) * nb.r * 0.6, Y + sin(ang) * nb.r * 0.6, cos(ang) * sp, sin(ang) * sp - 60, 2 + randf() * 2.5, 0.45, tier_color(nt)])
		nb.age = 2
		if shot_id:
			nb.shot = shot_id
		blobs.append(nb)
		if home:
			nb.row = true; nb.tx = home.tx
			var qi := queue.find(home)
			if qi >= 0:
				queue[qi] = nb
			queue = queue.filter(func(q): return q != a and q != b)
			if sel == a or sel == b:
				sel = nb
		combo = mini(COMBO_MAX, combo + 1) if combo_t > 0 else 1
		combo_t = 1.5
		var mult := (1.0 + streak * STREAK_STEP if streak_on else 1.0) * (1.0 + momentum())
		var pts: int = int((1 << nt if nt < 62 else 1 << 61) * combo * mult)
		add_score(pts)
		var tag := ""
		if combo > 1:
			tag += " · %d연쇄" % combo   # 배율(연속 ×N)은 정보 줄에 따로 보여서 여기선 짧게
		float_text(X, Y + tiers_r[nt] + 14 if home else Y, "+%d%s" % [pts, tag], combo > 1 or mult >= 2.0)
		merge_sound(nt)
		buzz.emit(16 if nt >= 7 else 8)
		if nt > board_tier:
			board_tier = nt
		if miss_watch:
			miss_watch["merged"] = true
		if not home:
			break_rocks(X, Y, tiers_r[nt])
		if home:
			up_count += 1
			if nt > up_tier:
				up_tier = nt
		info_changed.emit()
		note_tier(nt)
		since_merge = 0
	pending.clear()
	blobs = blobs.filter(func(o): return not o.dead)


func break_rocks(X: float, Y: float, R: float) -> void:
	for r: Blob in blobs:
		if r.rock and not r.dead and Vector2(r.cx - X, r.cy - Y).length() < r.r + R + 4:
			r.dead = true
			for k in 12:
				var a := randf() * TAU
				var v := 60 + randf() * 160
				particles.append([r.cx, r.cy, cos(a) * v, sin(a) * v - 60, 2 + randf() * 3, 0.6, Color("#8a8298")])
			float_text(r.cx, r.cy, "와장창!", true)
			tone(220, 70, 0.1, 0.07, "square")


func judge_miss() -> void:
	if miss_watch == null:
		return
	if miss_watch["merged"]:
		miss_count = 0
	else:
		miss_count += 1
		if miss_count >= MISS_LIMIT:
			miss_count = 0
			drop_rock()
		elif miss_count == MISS_LIMIT - 1:
			toast.emit("한 번 더 헛던지면 돌덩이!")
	miss_watch = null


func drop_rock() -> void:
	var o := make_blob(5, 60 + randf() * (W - 120), shelf_bot + 40, 0, 120, 1)
	o.rock = true; o.age = 2
	blobs.append(o)
	toast.emit("돌덩이가 떨어졌어요! 옆에서 합치면 부서져요")
	tone(140, 160, 0.12, 0.08, "saw")


func note_tier(nt: int) -> void:
	if nt > max_tier:
		max_tier = nt
		if nt >= 7 and mode != "stage":
			if nt >= 9 and nt <= 13:
				toast.emit("첫 %s! 이번 판 점수 +%d%%" % [num_text(nt), roundi(momentum() * 100)])
				info_changed.emit()
			else:
				toast.emit("첫 " + num_text(nt) + "!")
	check_goal()


## 판 기세 (무한 모드): 이번 판에서 512·1024·2048·4096·8192를 처음 만들 때마다 점수 +10% (최대 +50%).
## 큰 숫자를 만들어야만 오르니 막 던지기로는 안 오르고, 초반은 빡빡하다가 후반에 팍팍 올라가요.
func momentum() -> float:
	if mode == "stage":
		return 0.0
	return clampf((max_tier - 8) * 0.1, 0.0, 0.5)


func check_goal() -> void:
	if mode != "stage" or over or clear_t > 0:
		return
	var st: Dictionary = stages[stage_idx]
	var done := false
	match st["goal"]:
		"tier": done = board_tier >= int(st["t"])
		"up": done = up_count >= int(st["v"])
		"upTier": done = up_tier >= int(st["t"])
		_: done = score >= int(st["v"])
	if done:
		clear_t = 0.8


func float_text(x: float, y: float, txt: String, big := false) -> void:
	# 같은 곳에 겹치면 위로 한 줄씩 비켜서
	for k in 4:
		var moved := false
		for f in floaters:
			if absf(float(f[0]) - x) < 90 and absf(float(f[1]) - y) < 26 and float(f[4]) > 0.5:
				y = float(f[1]) - 28
				moved = true
		if not moved:
			break
	floaters.append([x, y, txt, big, 1.0])


func add_score(p: int) -> void:
	score += p
	if mode == "endless" and big_start == 0 and score > best:
		best = score
	score_changed.emit(score)
	info_changed.emit()
	check_goal()


func goal_text(st: Dictionary) -> String:
	match st["goal"]:
		"tier": return num_text(int(st["t"])) + " 만들기"
		"up": return "위로 %d번 합치기" % int(st["v"])
		"upTier": return "대기줄에서 " + num_text(int(st["t"]))
	return "점수 " + score_text(int(st["v"]))


func info_text() -> String:
	if mode != "stage":
		return "무한 모드 · 던진 %d번 · 최고 %s" % [thrown, score_text(best)]
	var st: Dictionary = stages[stage_idx]
	var g := ("대기줄 합치기 %d/%d" % [mini(up_count, int(st["v"])), int(st["v"])]) if st["goal"] == "up" else goal_text(st)
	return "%d단계 · %s · %s" % [stage_idx + 1, g, ("던지기 %d" % throws_left) if int(st["throws"]) else "던지기 무제한"]


# ───────────────────────── 대기줄 ─────────────────────────

func shelf_half(q: Blob) -> float:
	return minf((shelf_bot - shelf_top) / 2, q.r * q.s * sqrt(ROW_AREA))


func shelf_width(q: Blob) -> float:
	var r := q.r * q.s
	var hb := shelf_half(q)
	return maxf(2 * hb, 2 * ROW_AREA * PI * r * r / (q.c_sq * hb))


## 나가는 숫자의 한쪽 옆(가까운 것부터): 가장자리 at 을 안 넘어가게 바깥으로 차례로 비켜요. 벽까지 자리가 모자라면 그 옆 숫자들만 폭을 줄여요
func _row_side(qs: Array, at: float, dir: float, g: float) -> void:
	var need := 0.0
	for q: Blob in qs: need += 2.0 * q.ga + g
	var room := (W - 2.0 - at) if dir > 0.0 else (at - 2.0)
	var k := clampf(room / maxf(1.0, need), 0.5, 1.0)
	for q: Blob in qs:
		if k < 1.0 and q != sel:
			q.ga *= k; q.af *= k
			q.sq = clampf((q.ga / q.gb - 1) * 2.5, 0, 1)
		q.tx = maxf(q.tx, at + q.ga) if dir > 0.0 else minf(q.tx, at - q.ga)
		at = q.tx + (q.ga + g) * dir


## 높이 t~b 사이에서 이 숫자가 차지하는 왼쪽·오른쪽 끝 (없으면 x > y)
func band_x(o: Blob, t: float, b: float) -> Vector2:
	var lo := 1e9
	var hi := -1e9
	for i in o.n:
		if o.y[i] + o.bead > t and o.y[i] - o.bead < b:
			lo = minf(lo, o.x[i]); hi = maxf(hi, o.x[i])
	return Vector2(lo - o.bead, hi + o.bead) if lo < hi else Vector2(1, -1)


func tick_row(dt: float) -> void:
	var n := queue.size()
	var gap := 6.0
	var sum := 0.0
	var wob := PackedFloat64Array()      # 막 들어온 숫자가 출렁이는 만큼 자리도 같이 늘고 줄어요 (옆 숫자와 겹치지 않게)
	for q: Blob in queue:
		var wv := 0.0
		if q.boing >= 0.0:
			q.boing += dt
			var bt := q.boing - 0.3
			wv = q.boing_a * (q.boing / 0.3 if bt < 0.0 else exp(-float(row_boing.get("fade", 2.2)) * bt) * cos(TAU * float(row_boing.get("hz", 1.8)) * bt))
			if q == sel: wv = 0.0
			if q.boing > 2.6: q.boing = -1.0
		wob.append(wv)
		sum += shelf_width(q) * (1.0 + wv)
	var stuck = null
	for b: Blob in blobs:
		if not b.row and b.above_t > 0.5 and (b.lane or b.lane_v == 0.0) and (stuck == null or b.above_t > stuck.above_t):
			stuck = b
	var opening: float = 2 * stuck.r * stuck.s * 1.15 + gap if stuck else 0.0
	var total := sum + gap * maxi(0, n - 1) + opening
	var f := minf(1, (W - 4) / (total if total != 0.0 else 1.0))
	var x := (W - total * f) / 2
	# 방금 던진 숫자가 대기줄을 벗어날 때까지 그 자리를 비워 둬요 (스위치 row_wait) [사용자 요청 2026-12-18 「겹치거나 버벅거리는 거」]
	# 던지기가 3배 느려진 뒤로 옆 숫자가 먼저 메우러 와서, 나는 숫자를 덮고 아래로 툭 밀쳤어요
	var holes: Array = []
	if bead_phys and row_wait:
		for b: Blob in blobs:
			if b.fly and not b.row and not b.lane and not b.launch_up and b.lane_v == 0.0 and b.y0 - b.bead < shelf_bot + 2.0:
				holes.append(b)
		holes.sort_custom(func(p, q): return p.cx < q.cx)
		for b in holes:
			total += maxf(b.hole, b.x1 - b.x0 + 2.0 * b.bead) + gap
		f = minf(1, (W - 4) / (total if total != 0.0 else 1.0))
		x = (W - total * f) / 2
	var hi := 0
	var opened := stuck == null
	for qi in n:
		var q: Blob = queue[qi]
		while hi < holes.size() and q.cx > holes[hi].cx:
			x += (maxf(holes[hi].hole, holes[hi].x1 - holes[hi].x0 + 2.0 * holes[hi].bead) + gap) * f; hi += 1
		if not opened and q.cx > stuck.cx:
			x += opening * f; opened = true
		var w := shelf_width(q) * (1.0 + wob[qi]) * f
		q.ga = w / 2; q.gb = shelf_half(q)
		if wob[qi] != 0.0:
			q.gb /= 1.0 + wob[qi]      # 도오오옹: 옆으로 길쭉해졌다가 통통 잦아들어요 (w 는 위에서 이미 늘렸어요 · 넓이는 그대로)
		q.sq = clampf((q.ga / q.gb - 1) * 2.5, 0, 1)
		var coef: float = q.A0 / (q.r * q.r) * (1 - q.sq) + q.c_sq * q.sq
		q.af = coef * q.ga * q.gb / (q.A0 * q.s * q.s)
		if pull_round and q == sel and pull > 0:      # 잡아당긴 숫자는 동그라미 넓이로 (알약 넓이 → 원래 넓이)
			var pw := clampf(pull * 2.5, 0.0, 1.0)
			q.af = lerpf(q.af, 1.0, pw * pw * (3.0 - 2.0 * pw))
		q.tx = x + w / 2
		x += w + gap * f
	for h: Blob in holes:      # 줄 전체가 옆으로 밀려도 나가는 숫자의 실제 자리는 안 넘어가게 (바깥쪽 숫자까지 차례로 비켜요)
		var sl := band_x(h, shelf_top, shelf_bot)
		if sl.x > sl.y: continue
		_row_side(queue.filter(func(q): return q.cx > h.cx), sl.y + gap * f, 1.0, gap * f)
		var lq := queue.filter(func(q): return q.cx <= h.cx)
		lq.reverse()
		_row_side(lq, sl.x - gap * f, -1.0, gap * f)
	for i in n - 1:
		var a: Blob = queue[i]
		var b: Blob = queue[i + 1]
		if a.t == b.t and not a.wild and not b.wild and a.t < TIER_MAX and not holes.any(func(h): return h.cx > a.cx and h.cx < b.cx):
			var mid := (a.tx + b.tx) / 2
			a.tx = mid; b.tx = mid
	if over:
		return
	if busy > 0:
		busy -= dt
		return
	if n < QMAX:
		# 가장자리에 걸친 채 던져진 숫자가 아직 비켜나지 않은 쪽에서는 새 숫자가 안 나와요 (겹쳐 나오지 않게). 순서를 정하는 난수는 그 뒤에
		var jam := [false, false]
		if bead_phys:
			for o: Blob in blobs:
				if o.row and o.entering:
					jam[0 if o.cx < W * 0.5 else 1] = true
				if not o.row and o.y0 - o.bead < shelf_bot + 6.0:
					if o.x0 - o.bead < 50.0: jam[0] = true
					if o.x1 + o.bead > W - 50.0: jam[1] = true
			if (jam[0] and jam[1]) or (f < 1.0 and not holes.is_empty()):
				return
		var left := _rf() < 0.5
		if jam[0]: left = false
		elif jam[1]: left = true
		var t := pick()
		if mode == "stage" and stages[stage_idx].get("row") and n >= 2 and randf() < (0.45 if stage_idx < 12 else 0.2):
			var far: Array = queue.slice(1) if left else queue.slice(0, n - 1)
			if far.size():
				t = far[randi() % far.size()].t
		var wild_p = stage_opt("wild")
		var wild := wild_p != null and not blobs.any(func(o): return o.wild) and randf() < float(wild_p)
		if wild:
			t = 3
		var r := tiers_r[t]
		var nb := make_blob(t, -r - 2 if left else W + r + 2, row_y, 0, 0, 1)
		nb.row = true; nb.entering = true; nb.age = 2; nb.tx = r if left else W - r
		if not row_boing.is_empty():
			nb.boing = 0.0; nb.boing_a = float(row_boing.get("squash", 0.3)); nb.slow_in = true
			if n > 0:      # 들어오며 톡 건드린 옆 숫자도 살짝 출렁
				var side: Blob = queue[0] if left else queue[n - 1]
				if side.boing < 0.0 or side.boing > 1.0:
					side.boing = 0.0; side.boing_a = nb.boing_a * 0.4; side.slow_in = false
		if wild:
			nb.wild = true
		if left:
			queue.push_front(nb)
		else:
			queue.append(nb)
		blobs.append(nb)
		busy = float(row_boing.get("gap", 0.24))


# ───────────────────────── 던지기·아이템 ─────────────────────────

## 던지기 수 제한이 있는 판인지 (무한 모드는 제한 없음 · 양쪽 반원이 다 눌리면 끝)
func limited() -> bool:
	if mode == "daily":
		return true
	return mode == "stage" and int(stages[stage_idx]["throws"]) > 0


func can_throw() -> bool:
	if over or clear_t > 0:
		return false
	if limited():
		return throws_left > 0
	return true


## 손가락 x(판 좌표)에 가장 가까운 대기 숫자
func grab(lx: float) -> bool:
	var best_d := 1e9
	var found = null
	for q: Blob in queue:
		if throw_slow > 1.0 and (q.cx < 4.0 or q.cx > W - 4.0):
			continue      # 아직 반 넘게 화면 밖인 숫자는 못 잡아요 (판 안으로 순간 이동하며 앞서 던진 숫자에 겹치던 것)
		var d: float = absf(q.cx - lx)
		if d < best_d:
			best_d = d; found = q
	if found == null:
		return false
	sel = found
	pull = 0; aim = 0
	return true


func hammer_at(lx: float, ly: float) -> bool:
	var hit = null
	var hd := 1e9
	for b: Blob in blobs:
		if not b.row and not b.dead:
			var d := Vector2(b.cx - lx, b.cy - ly).length()
			if d < b.r * b.s + 8 and d < hd:
				hd = d; hit = b
	if hit == null:
		return false
	hit.dead = true
	blobs = blobs.filter(func(o): return o != hit)
	for k in 14:
		var a := randf() * TAU
		var v := 80 + randf() * 180
		particles.append([hit.cx, hit.cy, cos(a) * v, sin(a) * v - 80, 2 + randf() * 4, 0.6, tier_color(hit.t)])
	float_text(hit.cx, hit.cy, "뿅!", true)
	sfx("it_hammer", func(): tone(880, 60, 0.12, 0.08, "square"))
	hammer_left -= 1
	hammer_armed = false
	undo_snap = null
	items_changed.emit()
	return true


func release(fire: bool) -> String:
	var used := ""
	if fire and sel and pull > 0 and can_throw():
		used = shoot(sel, pull)
	sel = null
	pull = 0
	return used


func take_undo() -> void:
	if not undo_left:
		return
	undo_snap = {
		"blobs": blobs.map(func(b): return b.clone()), "score": score, "throws_left": throws_left,
		"board_tier": board_tier, "up_count": up_count, "up_tier": up_tier, "gauge": gauge.duplicate(),
		"press": press.duplicate(), "max_tier": max_tier, "streak": streak, "shot_wait": shot_wait.duplicate(),
		"thrown": thrown,
	}
	var ids := {}
	for i in blobs.size():
		ids[blobs[i]] = i
	undo_snap["queue"] = queue.map(func(q): return ids.get(q, -1))


func do_undo() -> bool:
	if undo_snap == null or undo_left <= 0 or over or clear_t > 0:     # 깬 뒤 0.8초 사이에 되돌리면 던지기 수가 늘어 별이 부풀던 것 (PR #5 옮김)
		return false
	var S: Dictionary = undo_snap
	blobs = S["blobs"].map(func(b): return b.clone())
	queue = []
	for i in S["queue"]:
		if i >= 0:
			queue.append(blobs[i])
	score = S["score"]; throws_left = S["throws_left"]; board_tier = S["board_tier"]
	up_count = S["up_count"]; up_tier = S["up_tier"]; gauge = S["gauge"].duplicate(); press = S["press"].duplicate()
	max_tier = S["max_tier"]
	streak = int(S.get("streak", 0)); shot_wait = S.get("shot_wait", {}).duplicate()
	thrown = int(S.get("thrown", thrown))      # 무한 모드 「던진 N번」도 되돌림
	pending.clear(); touches.clear(); particles.clear(); sel = null; pull = 0; hammer_armed = false
	for g in glues:      # 붙잡은 숫자는 새로 베낀 것이라 다시 붙잡게
		g[3] = null; g[4] = 0.0
	undo_left -= 1; undo_snap = null; miss_watch = null; miss_count = maxi(0, miss_count - 1)
	score_changed.emit(score); info_changed.emit(); items_changed.emit()
	float_text(W / 2, H / 2, "되돌렸어요", true)
	sfx("it_undo", func(): tone(520, 90, 0.1, 0.08, "triangle"))
	return true


func do_shake() -> bool:
	if shake_left <= 0 or over or shake_t > 0 or clear_t > 0:     # 깬 뒤 클리어 대기 중엔 아이템만 날아가서 막음 (PR #5 옮김)
		return false
	shake_left -= 1
	for b: Blob in blobs:
		b.sleep = false
	shake_t = 1; shake_ph = 0; shake_ang = randf() * TAU
	shake_safe = 1.8
	buzz.emit(150)
	sfx("it_shake")   # 파일이 생기면 울려요 (지금은 합성음 없음 — 예전과 같음)
	toast.emit("흔들흔들!" if mode == "stage" else "흔들흔들! 남은 흔들기 %d번" % shake_left)
	items_changed.emit()
	return true


func do_tilt() -> bool:
	if tilt_left <= 0 or over or tilt_t > 0 or clear_t > 0:
		return false
	tilt_left -= 1
	tilt_t = TILT_SECS
	sfx("it_tilt")
	toast.emit("8초 동안 ◀ ▶ 로 판을 기울여요")
	items_changed.emit()
	return true


# 조준선과 실제 발사가 같은 방향을 써요. 가장자리에서는 바깥 방향만 반사합니다.
func launch_direction(q: Blob) -> Vector2:
	var dir := Vector2(sin(aim), cos(aim))
	if bead_phys:
		if q.x0 < 0: dir.x = absf(dir.x)
		elif q.x1 > W: dir.x = -absf(dir.x)
	return dir


func _launch(q: Blob, strength: float) -> void:
	bounds(q)
	var p := clampf(strength, 0.0, 1.0)
	var direction := launch_direction(q)
	var speed := 30.0 + 540.0 * pow(p, 1.7)
	if bead_phys:
		speed = bead_phys.launch_speed(p)
	var velocity := direction * (speed / throw_slow)
	q.pow = p
	q.fly = throw_slow > 1.0
	q.fly_end = 0.0
	q.hole = q.ga * 2.0
	q.boing = -1.0
	q.row = false
	q.entering = bead_phys != null and (q.x0 < 0.0 or q.x1 > W)
	q.launch = true
	q.launch_up = direction.y < 0.0
	q.land_snd = true
	q.age = 0.0
	q.above_t = 0.0
	q.af = clampf(q.af, 0.45, 1.0) if bead_phys else 1.0
	q.vx.fill(velocity.x)
	q.vy.fill(velocity.y)
	queue.erase(q)
	if q.launch_up:
		var side := signf(direction.x) if absf(direction.x) > 0.12 else (-1.0 if q.cx < W * 0.5 else 1.0)
		q.lane_t = 0.0
		if bead_phys and lane_free:
			q.lane_v = side * (bead_phys.slide_v0 + p * bead_phys.slide_v1) / sqrt(throw_slow)
		else:
			q.fly = false
			q.lane = true
			q.lane_v = side * (22.0 + p * 75.0)
	elif q.fly and not bead_phys:
		q.w = q.n / pow(q.r, 1.25) / throw_slow
	if bead_phys:
		for o: Blob in blobs:
			if o == q or o.row or o.lane or o.dead or o.flag: continue
			if o.x0 - o.bead >= q.x1 or o.x1 + o.bead <= q.x0: continue
			if o.y0 - o.bead >= q.y1 or o.y1 + o.bead <= q.y0: continue
			bead_phys.part(q, o, tick)


## 쓴 아이템 이름을 돌려줌 (×2 별을 썼으면 "x2")
func shoot(q: Blob, p: float) -> String:
	var used := ""
	if not queue.has(q) or q.flag:
		return used
	take_undo()
	if rocks_on():
		judge_miss()
		miss_watch = {"t": 0.0, "merged": false}
	held_combo = 0 if held_shot else (combo if combo_t > 0 else 0)
	combo = 0
	combo_t = 0
	shot_no += 1
	q.shot = shot_no
	shot_wait[shot_no] = 0.0
	held_shot = q.shot
	if x2_armed and x2_left > 0:
		q.wild = true; x2_left -= 1; x2_armed = false; used = "x2"
		sfx("it_x2")
		items_changed.emit()
	_launch(q, p)
	if q.t > max_tier:
		max_tier = q.t
	if limited():
		throws_left -= 1; out_t = 0
		if mode == "daily": thrown += 1
		info_changed.emit()
	elif mode != "stage":
		thrown += 1
		info_changed.emit()
	if mode == "stage" and int(stages[stage_idx]["throws"]) - throws_left >= 3:
		for b: Blob in blobs:
			b.sleep = false
	sfx("pl_throw", func(): tone(240 + p * 420, 110, 0.1 + p * 0.1, 0.1 + p * 0.06, "triangle"))
	if p > 0.85:
		buzz.emit(12)
	return used


# ───────────────────────── 판 시작·끝 ─────────────────────────

## 아이템 남은 수를 다시 셈 (판 시작 뒤 몰랑이 보너스가 붙었을 때)
func refresh_items() -> void:
	hammer_left = item_start("hammer")
	undo_left = item_start("undo")
	x2_left = item_start("x2")
	tilt_left = item_start("tilt")
	tilt_now = 0.0; tilt_g = 0.0; tilt_cos = 1.0     # 기울이던 중 끝난 판을 다시 하면 새 판이 기운 채 시작하던 것 (PR #5 옮김)
	shake_left = item_start("shake")


## [사용자 요청 2026-12-14] sobosuba 판 비율 + 숫자 크기 (스크린샷에서 잼): 판 높이/폭 aspect, 숫자 지름/판 폭 = a × g^단계 (최대 dmax).
## 값은 data/physics.json sobo_board, 스위치 features.json sobo_board, 어느 모드에 쓸지는 sobo_board.modes. 끄면 예전 판(높이 1.3배)·크기
var board_sobo := false
var force_old_board := false    # 예전 판으로 저장된 이어 하기를 예전 판으로 불러올 때 (restore)
static var SOBO := {}


static func sobo_cfg() -> Dictionary:
	if SOBO.is_empty():
		var all = JSON.parse_string(FileAccess.get_file_as_string("res://data/physics.json"))
		SOBO = all.get("sobo_board", {}) if all is Dictionary else {}
		if SOBO.is_empty():
			SOBO = {"aspect": ASPECT}
	return SOBO


func _apply_board() -> void:
	var c := sobo_cfg()
	board_sobo = not force_old_board and Save.feat("sobo_board", false) and mode in c.get("modes", ["endless"])
	H = W * (float(c.get("aspect", ASPECT)) if board_sobo else ASPECT)
	row_off = float(c.get("row_off", 0.0)) if board_sobo else 0.0
	sensor_off = float(c.get("sensor_off", 0.0)) if board_sobo else 0.0
	row_y = ROW_Y + row_off; shelf_top = SHELF_TOP + row_off; shelf_bot = SHELF_BOT + row_off
	if board_sobo:
		size_k = -1.0; size_sobo_on = false
		var a := float(c.get("a", 0.1025)); var g := float(c.get("g", 1.124)); var dmax := float(c.get("dmax", 0.86))
		for i in TIER_MAX + 1:
			tiers_r[i] = W * 0.5 * minf(dmax, a * pow(g, i))


func new_game() -> void:
	_apply_board()
	if board_sobo:
		pass
	elif Save.feat("size_sobo", true):
		_set_size(size_override if size_override > 0.0 else 1.0, true)      # [사용자 요청 2026-12-12] 무한·스테이지 모두 sobosuba 크기 (끄면 예전: 스테이지 1 · 무한 1.2배)
	else:
		# [자동 결정 2026-12-14 02시] 스위치 daily_size 를 켜면 오늘의 판도 무한처럼 1.2배 (기본 꺼짐 — 「오늘의 판은 1.0배 그대로」 12-06 사용자 결정, 디렉터가 고르게 준비만)
		var big_mode: bool = mode == "endless" or (mode == "daily" and Save.feat("daily_size", false))
		_set_size(size_override if size_override > 0.0 else (ENDLESS_SIZE if big_mode else 1.0))
	shake_t = 0; shake_safe = 0
	blobs = []; pending = []; particles = []; floaters = []; queue = []; touches.clear(); warp_fx = []
	score = 0; max_tier = 0; aim = 0; over = false; out_t = 0; since_merge = 0; clear_t = 0
	big_start = 0
	run_id = int(Time.get_unix_time_from_system() * 1000.0) % 2000000000 + randi() % 1000
	if mode == "daily":
		rng.seed = hash(Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_system()) + 9 * 3600) + daily_rule)
	got_items = 0
	thrown = 0
	board_tier = 0; up_count = 0; up_tier = 0
	miss_count = 0; miss_watch = null; held_combo = 0; held_shot = 0; streak = 0; shot_wait = {}
	var ch = stage_opt("chamfer")
	chamfer = float(ch) if ch else CHAMFER
	pegs = []
	for p in (stage_opt("pegs") if stage_opt("pegs") else []):
		pegs.append([float(p[0]), float(p[1]), float(p[2])])
	bars = []
	for w in (stage_opt("walls") if stage_opt("walls") else []):
		bars.append([float(w[0]), float(w[1]), float(w[2]), float(w[3]), float(w[4])])
	_nat_setup()
	warps = []
	for w in (stage_opt("warps") if stage_opt("warps") else []):
		warps.append([float(w[0]), float(w[1]), float(w[2]), float(w[3]), float(w[4])])
	glues = []
	for g in (stage_opt("glue") if stage_opt("glue") else []):
		glues.append([float(g[0]), float(g[1]), float(g[2]), null, 0.0, 0.0])
	sensor_clock = 0
	var mv = stage_opt("sensorMove")
	var sy = stage_opt("sensorY")
	sensor_y = float(mv[0]) if mv else (float(sy) if sy else SENSOR_Y + row_off + sensor_off)
	# [사용자 요청 2026-12-16 「스테이지 10부터 너무 쉽지 않게 — 양쪽 눌리는 원을 아래로」] 규칙: from 단계부터 반원을 add + (단계 − from) × step 만큼(최대 max) 내려요
	# (physics.json stage_sensor, 스위치 stage_sensor_rule · 움직이는 반원 단계는 그대로)
	if mode == "stage" and not mv and not str(stages[stage_idx]["goal"]).begins_with("up") and Save.feat("stage_sensor_rule", true):
		var all = JSON.parse_string(FileAccess.get_file_as_string("res://data/physics.json"))
		var sr = all.get("stage_sensor") if all is Dictionary else null
		if sr is Dictionary and stage_idx + 1 >= int(sr.get("from", 10)):
			var add := minf(float(sr.get("max", 120)), float(sr.get("add", 40)) + (stage_idx + 1 - int(sr.get("from", 10))) * float(sr.get("step", 2.5)))
			# 반원 자리를 따로 정한 단계(sensorY)는 그 자리와 규칙 자리 중 더 낮은 쪽 [2026-12-16 「눌리는 반원이 아래 있는 느낌으로」]
			sensor_y = maxf(sensor_y, minf(SENSOR_Y + row_off + sensor_off + add, H - float(sr.get("floor_room", 150))))
	if mode == "endless" and board_sobo and sensor_lift > 0.0:
		sensor_y = maxf(shelf_bot + MEM_B + 8.0, sensor_y - sensor_lift)      # 원이 윗줄 숫자와 겹치지 않는 데까지만
	hammer_left = item_start("hammer"); hammer_armed = false
	undo_left = item_start("undo"); undo_snap = null
	x2_left = item_start("x2"); x2_armed = false
	tilt_left = item_start("tilt"); tilt_t = 0; tilt_btn = 0
	shake_left = item_start("shake")
	if mode != "stage":
		throws_left = endless_throws()
	else:
		var st: Dictionary = stages[stage_idx]
		throws_left = int(st["throws"])
		if st.get("row"):
			var i := 0
			for t in st["row"]:
				var q := make_blob(int(t), 52 + i * 85, row_y, 0, 0, 1)
				q.row = true; q.age = 2; q.tx = q.cx
				blobs.append(q); queue.append(q)
				i += 1
			busy = 0.6
		if st.get("well"):
			var wl: Array = st["well"]
			var n := wl.size()
			var w := W - 120
			var placed: Array = []
			for i in n:
				var t := int(wl[i])
				var p := _free_spot(60 + (i * w / (n - 1) if n > 1 else w / 2), H - 150 - (i % 2) * 70, tiers_r[t], placed)
				placed.append([p.x, p.y, tiers_r[t]])
				var o := make_blob(t, p.x, p.y, 0, 0, 1)
				o.sleep = true
				blobs.append(o)
	gauge = [0.0, 0.0]; press = [0.0, 0.0]; warn_on = false; combo = 0; combo_t = 0; busy = 0; sel = null
	score_changed.emit(0)
	info_changed.emit()
	items_changed.emit()


## 시작 숫자 자리: 벽·기둥·다른 시작 숫자에 박히면 가까운 빈자리로 옮김 (박히면 시작하자마자 튕기거나 끼임)
func _free_spot(x: float, y: float, r: float, placed: Array) -> Vector2:
	var best := Vector2(x, y)
	var best_d := 1e9
	for ring in 14:
		for k in (1 if ring == 0 else 12):
			var a := k * TAU / 12.0
			var c := Vector2(x, y) + Vector2(cos(a), sin(a)) * ring * 12.0
			c.x = clampf(c.x, r + 2, W - r - 2)
			c.y = clampf(c.y, shelf_bot + r + 6, H - r - 2)
			if _spot_ok(c, r, placed):
				var d := c.distance_to(Vector2(x, y))
				if d < best_d:
					best_d = d; best = c
		if best_d < 1e9:
			return best
	return best


func _spot_ok(c: Vector2, r: float, placed: Array) -> bool:
	var rr := r * 0.85
	if c.x + H - c.y < chamfer + rr * 1.2 or W - c.x + H - c.y < chamfer + rr * 1.2:
		return false
	for w in bars:
		var a := Vector2(w[0], w[1]); var b := Vector2(w[2], w[3])
		var q := Geometry2D.get_closest_point_to_segment(c, a, b)
		if c.distance_to(q) < w[4] / 2.0 + rr:
			return false
	for p in pegs:
		if c.distance_to(Vector2(p[0], p[1])) < p[2] + rr:
			return false
	for o in placed:
		if c.distance_to(Vector2(o[0], o[1])) < (o[2] + r) * 0.9:
			return false
	return true


## 「최고 몰랑이와 시작」: 새 판 바닥 가운데에 숫자 하나를 놓아요 (new_game 바로 뒤에)
func place_big(t: int) -> void:
	big_start = t
	var r: float = tiers_r[t]
	var b := make_blob(t, W / 2, H - r - 2)
	b.age = 2.0
	b.pop_t = 0.28
	blobs.append(b)
	info_changed.emit()


## 무한 모드 이어 하기(웹과 같게): 대기줄과 판 위 숫자, 점수, 남은 던지기를 저장해요.
func snapshot() -> Dictionary:
	var bl: Array = []
	var qu: Array = []
	for b: Blob in blobs:
		if b.row:
			continue
		var e := {"t": b.t, "x": roundi(b.cx), "y": roundi(b.cy), "s": b.shiny}
		if b.wild:
			e["w"] = true      # 던졌지만 아직 안 합친 ×2 별 (빼먹으면 이어 하기 뒤 보통 숫자로 바뀌어 별을 잃어요, 12-06 QA)
		if Save.feat("run_shape", true):
			# [2026-12-13 02시] 몸 모양(점마다 가운데에서의 위치, 정수 px). 없으면 동그랗게 되살아나
			# 찌그러져 붙어 있던 같은 숫자끼리 겹쳐 저절로 합쳐졌어요(봇 15번 이어 하기에 25번 · 점수 +4.9만, 플레이QA 12-13)
			var pp := PackedInt32Array()
			pp.resize(b.n * 2)
			var qk: float = bead_phys.kq(b) if (bead_phys and b.bead > 0.0) else 1.0      # 구슬 고리면 점이 안쪽에 있어요 → 바깥 모양으로 저장(되살릴 때 다시 안쪽으로)
			for i in b.n:
				pp[i * 2] = roundi((b.x[i] - b.cx) / qk)
				pp[i * 2 + 1] = roundi((b.y[i] - b.cy) / qk)
			e["p"] = Array(pp)
		bl.append(e)
	for q: Blob in queue:
		qu.append(q.t)
	return {"score": score, "max_tier": max_tier, "throws_left": throws_left, "over": over, "blobs": bl, "queue": qu, "streak": streak, "rid": run_id, "got": got_items, "thrown": thrown, "big": big_start, "bd": "sobo" if board_sobo else "old"}


func restore(d: Dictionary) -> void:
	# 판 모양이 바뀌기 전에 저장한 이어 하기(bd 없음)는 예전 판·크기로 이어서 (판 밖·바로 끝남 방지)
	force_old_board = str(d.get("bd", "old")) != "sobo" and not (d.get("blobs", []) as Array).is_empty()
	new_game()
	force_old_board = false
	streak = int(d.get("streak", 0))   # 이어 하기: 연속 합치기 배율도 그대로 (new_game 이 0으로 만든 뒤에)
	run_id = int(d.get("rid", run_id))
	got_items = int(d.get("got", 0))
	thrown = int(d.get("thrown", 0))
	big_start = int(d.get("big", 0))
	score = int(d.get("score", 0))
	max_tier = int(d.get("max_tier", 0))
	throws_left = int(d.get("throws_left", endless_throws()))
	for s in d.get("blobs", []):
		var t := int(s["t"])
		var r: float = tiers_r[t]
		var b := make_blob(t, clampf(float(s["x"]), r, W - r), minf(H - r, float(s["y"])), 0, 0, 1)
		b.age = 2
		b.shiny = bool(s.get("s", false))
		b.wild = bool(s.get("w", false))
		var pp = s.get("p")
		if pp is Array and pp.size() == b.n * 2:
			# 저장한 몸 모양으로 (점 수가 같을 때만 — 크기 설정이 바뀐 예전 저장은 예전처럼 동그랗게)
			var bx := float(s["x"]); var by := float(s["y"])
			var xs := b.x; var ys := b.y; var pxs := b.px; var pys := b.py
			for i in b.n:
				xs[i] = bx + float(pp[i * 2]); ys[i] = by + float(pp[i * 2 + 1])
				pxs[i] = xs[i]; pys[i] = ys[i]
			b.x = xs; b.y = ys; b.px = pxs; b.py = pys
			b.cx = bx; b.cy = by
		blobs.append(b)
	var i := 0
	for t in d.get("queue", []):
		var q := make_blob(int(t), 50 + i * 87, row_y, 0, 0, 1)
		q.row = true; q.age = 2; q.tx = q.cx
		blobs.append(q); queue.append(q)
		i += 1
	score_changed.emit(score)
	info_changed.emit()


func end_game(reason := "") -> void:
	if over:
		return      # 이미 끝난 판: 끝 신호(보상)를 두 번 보내지 않아요
	over = true
	sel = null; pull = 0
	buzz.emit(60)
	finished.emit("over", reason if reason != "" else "양쪽 반원이 다 눌렸어요")


func top_tier() -> int:
	var top := 0
	for b: Blob in blobs:
		if not b.row and not b.rock:      # 돌덩이(속은 32 크기)는 숫자가 아니라서 빼요 (PR #10 옮김)
			top = maxi(top, b.t)
	return top


# ───────────────────────── 한 프레임 ─────────────────────────

func move_sensors(dt: float) -> void:
	var mv = stage_opt("sensorMove")
	if not mv or over:
		return
	sensor_clock += dt
	sensor_y = float(mv[0]) + (float(mv[1]) - float(mv[0])) * (0.5 - 0.5 * cos(sensor_clock * TAU / float(mv[2])))


## 쉬는 숫자: 벽·반원과의 관계만 계속 (반원 누름 계산). 반원이 밀어서 자리가 바뀌면 깨움.
func _rest_walls(b: Blob) -> void:
	var x0 := b.x[0] + b.x[b.n / 2]
	var y0 := b.y[0] + b.y[b.n / 2]
	walls(b)
	if absf(b.x[0] + b.x[b.n / 2] - x0) + absf(b.y[0] + b.y[b.n / 2] - y0) > 0.05:
		_wake(b)


## 쉬던 숫자 깨우기: 이전 자리를 지금 자리로 맞춰서 「멈춰 있던 동안 밀린 거리」가 속도로 튀지 않게
func _wake(b: Blob) -> void:
	b.rest = false
	b.still = 0.0
	b.woke = 0.3
	b.px = b.x.duplicate()
	b.py = b.y.duplicate()


func update_stuck(b: Blob, dt: float) -> void:
	if b.row:
		return
	if b.lane:
		b.lane_t += dt
		var lo := 1e9
		var hi := -1e9
		for q: Blob in queue:
			lo = minf(lo, q.x0); hi = maxf(hi, q.x1)
		var past := queue.is_empty() or (b.x1 < lo - 2 if b.lane_v < 0 else b.x0 > hi + 2)
		var at_wall := b.x0 < 3 if b.lane_v < 0 else b.x1 > W - 3
		if (past and b.lane_t > 0.45) or (at_wall and b.lane_t > 0.45) or b.lane_t > 3.5:
			b.lane = false; b.launch = false; b.launch_up = false; b.af = 1
			b.above_t = 0.0 if past else 0.35
		return
	if b.launch and (b.age > 0.55 * (throw_slow if b.fly else 1.0) or b.min_y > shelf_bot + 2):
		b.launch = false; b.launch_up = false
	if b.min_y > shelf_bot + 4:
		b.above_t = 0
	elif b.min_y < shelf_top or b.above_t > 0:
		b.above_t += dt


func sim_step(dt: float) -> void:
	if not over:
		# 숫자가 많으면(15개+) 한 프레임 3번 → 2번 나눠 계산 (모양은 거의 같고 계산은 2/3)
		var sub := SUB if blobs.size() < 15 else 2
		for i in sub:
			substep(1.0 / (60.0 * sub) * (bead_phys.time_scale if bead_phys else 1.0))      # 구슬 물리: 전체 움직임 빠르기(physics.json bead.time_scale, 1 = 예전)
	clock += dt
	for b: Blob in blobs:
		if b.pop_t > 0:
			b.pop_t = maxf(0.0, b.pop_t - dt)
	if combo_t > 0:
		combo_t -= dt
	if not over:
		any_fly.clear()
		for b: Blob in blobs:
			if b.fly: any_fly[b.shot] = true
		for k in shot_wait.keys():
			if any_fly.has(k): continue
			shot_wait[k] += dt
			if shot_wait[k] > STREAK_WAIT:
				shot_wait.erase(k)
				if streak >= 2:
					float_text(W / 2, H * 0.42, "연속 끊김", false)
				streak = 0
				info_changed.emit()
	if shake_t > 0 and not over:
		shake_t -= dt; shake_ph -= dt
		if shake_ph <= 0:
			shake_ph = 0.11 + randf() * 0.07
			shake_ang += PI * (0.55 + randf() * 0.9)
		var fade := minf(1, shake_t / 0.3)
		var A := GRAV * 9 * fade
		shake_ax = cos(shake_ang) * A
		shake_ay = sin(shake_ang) * A * 0.85
		shake = maxf(shake, 1.8)
	else:
		shake_ax = 0; shake_ay = 0
	if shake_safe > 0:
		shake_safe -= dt
	move_sensors(dt)
	if miss_watch and not over and any_fly.is_empty():
		miss_watch["t"] += dt
		if miss_watch["t"] > MISS_WAIT:
			judge_miss()
	if tilt_t > 0:
		tilt_t -= dt
		if tilt_t <= 0:
			tilt_t = 0; tilt_btn = 0
			items_changed.emit()
	# 기울이기: 예전 최대 28°는 거의 티가 안 났음 → 버튼은 55°, 폰 기울기는 1.8배 (최대 60°)
	var tilt_target := (tilt_btn * 55.0 if tilt_btn else clampf(tilt_deg * 1.8, -60.0, 60.0)) if tilt_t > 0 else 0.0
	tilt_now += (tilt_target - tilt_now) * minf(1, dt * 5)
	tilt_g = 0.0 if absf(tilt_now) < 2 else GRAV * 1.25 * sin(deg_to_rad(tilt_now))
	tilt_cos = cos(deg_to_rad(tilt_now))
	tick_row(dt)
	for b: Blob in blobs:
		b.age += dt
		if b.row:
			b.over = false
			continue
		update_stuck(b, dt)
	if not over:
		for i in 2:
			var amt := minf(1, press[i] / PRESS_FULL)
			press[i] = 0.0
			gauge[i] = minf(1, gauge[i] + dt * 0.75 * amt) if (amt > 0.02 and shake_safe <= 0) else maxf(0, gauge[i] - dt * 0.55)
	if not over:
		var gmin := minf(gauge[0], gauge[1])
		if not warn_on and gmin >= 0.6:
			warn_on = true
			sfx("pl_warning")
		elif warn_on and gmin < 0.4:
			warn_on = false
	if not over and clear_t <= 0 and shake_safe <= 0 and gauge[0] >= 1 and gauge[1] >= 1:     # 이미 깼으면(클리어 대기 중) 반원이 차도 실패로 안 바꿈 (PR #5 옮김)
		end_game()
	if not over:
		since_merge += dt
		if mode == "stage" and clear_t > 0:
			clear_t -= dt
			if clear_t <= 0:
				over = true
				buzz.emit(30)
				finished.emit("clear", "")
		elif limited() and throws_left <= 0 and any_fly.is_empty():
			out_t += dt
			if out_t > 2.5 and since_merge > 1.2:
				end_game("던지기를 다 썼어요")
	queue_redraw()


# ───────────────────────── 그리기 ─────────────────────────

func blob_points(b: Blob) -> PackedVector2Array:
	var n := b.n
	var x := b.x
	var y := b.y
	var pts := PackedVector2Array()
	pts.resize(n * 3)
	var k := 0
	for i in n:
		var j := 0 if i + 1 == n else i + 1
		var h := n - 1 if i == 0 else i - 1
		var a := Vector2((x[h] + x[i]) / 2, (y[h] + y[i]) / 2)
		var c := Vector2(x[i], y[i])
		var e := Vector2((x[i] + x[j]) / 2, (y[i] + y[j]) / 2)
		# 이차 곡선을 세 점으로
		pts[k] = a; k += 1
		pts[k] = a * 0.25 + c * 0.5 + e * 0.25; k += 1
		pts[k] = a.lerp(c, 0.75).lerp(c.lerp(e, 0.75), 0.75); k += 1
	if b.pop_t > 0:
		var q := 1.0 - b.pop_t / 0.28
		var kk := 1.0 + b.pop_a * sin(q * PI) if q < 0.6 else 1.0 + b.pop_a * sin(0.6 * PI) * (1.0 - (q - 0.6) / 0.4)
		var cc := Vector2(b.cx, b.cy)
		for i in pts.size():
			pts[i] = cc + (pts[i] - cc) * kk
	return pts


## [사용자 요청 2026-12-14 「틈 사이 조금 있게」] 그릴 때만 몸 둘레를 안쪽으로 gap 만큼 들여서 닿은 몰랑이 사이에 판 바탕이 가늘게 보이게
## (물리·닿는 판정은 그대로). 값 data/physics.json draw_gap (판 단위, 0 이면 예전처럼 꼭 붙음) · 스위치 features.json blob_gap
var draw_gap := -1.0
var num_scale := 1.0        # 몰랑이 위 숫자 글자 크기 배수 (physics.json num_text_scale)
var blob_line := false      # 판 위 숫자 테두리 선 (스위치 features.json blob_line, draw_blob 이 처음 그릴 때 읽음)


func _inset(pts: PackedVector2Array, g: float) -> PackedVector2Array:
	var n := pts.size()
	if n < 3 or g == 0.0:
		return pts
	var ar := 0.0
	for i in n:
		var j := 0 if i + 1 == n else i + 1
		ar += pts[i].x * pts[j].y - pts[j].x * pts[i].y
	var sg := 1.0 if ar > 0.0 else -1.0
	var out := PackedVector2Array()
	out.resize(n)
	for i in n:
		var d := pts[0 if i + 1 == n else i + 1] - pts[n - 1 if i == 0 else i - 1]
		var l := d.length()
		# 둘레 방향의 왼쪽/오른쪽 중 안쪽으로 (도는 방향 sg 로 고름)
		out[i] = pts[i] + (Vector2(-d.y, d.x) * (sg * g / l) if l > 0.0001 else Vector2.ZERO)
	return out


func draw_blob(b: Blob) -> void:
	if draw_gap < 0.0:
		var all = JSON.parse_string(FileAccess.get_file_as_string("res://data/physics.json"))
		draw_gap = float(all.get("draw_gap", 1.0)) if all is Dictionary and Save.feat("blob_gap", false) else 0.0
		blob_line = Save.feat("blob_line", true)
		num_scale = float(all.get("num_text_scale", 1.0)) if all is Dictionary else 1.0
	var gin := 0.0      # 둘레를 안쪽으로 들일 양(음수 = 바깥으로)
	if draw_gap > 0.0 and not b.entering:
		# 대기줄 알약은 모서리가 좁아서 많이 들이면 선이 꼬여요(삼각형 나누기 실패 → 동그라미로 깜빡) → 1 까지만
		gin = minf(minf(draw_gap, 1.0) if (b.row or b.lane) else draw_gap, b.r * b.s * 0.2) - b.bead
	elif b.bead > 0.0:
		gin = -b.bead      # 구슬 고리: 점은 구슬 가운데 → 구슬 바깥 둘레까지 넓혀 그려요
	var pts: PackedVector2Array
	if nat and nat_outline and b.pop_t <= 0.0:
		pts = nat.outline(b.x, b.y, gin)      # blob_points + _inset 을 C++ 로 [2026-12-16 끊김]
	else:
		pts = _inset(blob_points(b), gin)
	# 잠든 숫자: 반투명이면 뒤 숫자가 비쳐 겹친 것처럼 보여서, 불투명하게 두고 어둡게 숨 쉬듯 깜빡임
	var alpha := 1.0
	var col: Color
	if b.rock:
		col = Color("#6a6a70")
	elif b.wild:
		col = Color.from_hsv(fmod(clock * 0.15, 1.0), 0.45, 1.0)
	else:
		col = MILK if (b.over and fmod(clock, 0.5) < 0.25) else tier_color(b.t)
	if b.sleep:
		col = col.lerp(Color(0.16, 0.2, 0.22), 0.45 + sin(clock * 3 + b.id) * 0.06)
	col.a = alpha
	var poly := pts
	# [2026-12-13 02시] 삼각형 나누기를 매 프레임 한 번만 하고 그 결과로 바로 그려요.
	# 예전엔 꼬임 검사를 3프레임에 한 번만 하고 draw_colored_polygon 이 속에서 또 나눠서, 그 사이 꼬인 몸은
	# 「Invalid polygon data, triangulation failed」와 함께 한 프레임 안 보였어요(sobosuba 물리 뒤로 자주 — 플레이QA 12-13).
	# 쉬는 숫자는 모양이 안 바뀌니 예전 번호를 그대로 써요 (점 수가 같을 때만).
	if not b.rest or b.tri_idx.size() != (poly.size() - 2) * 3:
		b.tri_idx = Geometry2D.triangulate_polygon(poly)
		if b.tri_idx.is_empty() and gin != 0.0:      # 틈을 들이다 꼬였으면 들이지 않은 모양으로 한 번 더
			pts = blob_points(b); poly = pts
			b.tri_idx = Geometry2D.triangulate_polygon(poly)
		if b.tri_idx.is_empty():      # 큰 숫자에 눌려 몸 선이 꼬였으면 바깥 둘레(볼록 껍질)로 — 온전한 동그라미로 그리면 판 밖으로 나가고 옆 숫자를 덮었어요 [2026-12-17 야간 QA]
			var hull := Geometry2D.convex_hull(blob_points(b))
			if hull.size() > 3:
				hull.remove_at(hull.size() - 1)      # 첫 점이 끝에 한 번 더 들어 있어요
				b.tri_idx = Geometry2D.triangulate_polygon(hull)
				if not b.tri_idx.is_empty():
					pts = hull; poly = pts
	b.tri_ok = not b.tri_idx.is_empty()
	var ci := get_canvas_item()
	if not b.tri_ok:
		draw_circle(Vector2(b.cx, b.cy), b.r * b.s, col)
	elif skin == "basic" and wear == "" and not (b.rock or b.wild or b.over or b.sleep):
		RenderingServer.canvas_item_add_triangle_array(ci, b.tri_idx, poly, PackedColorArray([col]))
	elif skin == "basic" and not (b.rock or b.wild or b.over or b.sleep):
		# 같은 삼각형 안에서만 빛을 입혀 찌그러진 몸 밖으로 하이라이트가 새지 않게 한다.
		var uv_light: PackedVector2Array
		if nat_outline and nat.has_method("light_uv"):
			uv_light = nat.light_uv(poly)
		else:
			var bounds := Rect2(poly[0], Vector2.ZERO)
			for point in poly:
				bounds = bounds.expand(point)
			uv_light.resize(poly.size())
			var span := bounds.size.max(Vector2.ONE)
			for i in poly.size():
				uv_light[i] = (poly[i] - bounds.position) / span
		if wear == "cat" and not (b.row or b.lane):
			SkinArt.ears(self, Vector2(b.cx, b.cy), b.r * b.s, blob_angle(b), col)
		RenderingServer.canvas_item_add_triangle_array(ci, b.tri_idx, poly, PackedColorArray([col]))
		if wear_tex:      # 스킨 무늬: 대기줄 알약은 네모 칸에 맞추고, 떨어진 몸은 숫자와 함께 돌아요
			var uv_w := uv_light
			if not (b.row or b.lane):
				uv_w = PackedVector2Array()
				uv_w.resize(poly.size())
				var wc := Vector2(b.cx, b.cy)
				var wt := Transform2D(-blob_angle(b), Vector2.ZERO).scaled(Vector2.ONE * 0.485 / maxf(1.0, b.r * b.s))
				for i in poly.size():
					uv_w[i] = wt * (poly[i] - wc) + Vector2(0.5, 0.5)
			RenderingServer.canvas_item_add_triangle_array(ci, b.tri_idx, poly, PackedColorArray([Color.WHITE]), uv_w, PackedInt32Array(), PackedFloat32Array(), wear_tex.get_rid())
		RenderingServer.canvas_item_add_triangle_array(ci, b.tri_idx, poly, PackedColorArray([Color.WHITE]), uv_light, PackedInt32Array(), PackedFloat32Array(), _surface_light().get_rid())
	elif skin == "jelly" and not b.rock and not b.wild and not b.over:
		# HD 젤리 껍질 (assets/ui/hd/skin_tN.png): 말랑하게 찌그러지는 모양 그대로 그림을 입혀요
		RenderingServer.canvas_item_add_triangle_array(ci, b.tri_idx, poly, PackedColorArray([col]))
		var R0 := b.r * b.s
		var c0 := Vector2(b.cx, b.cy)
		var uv := PackedVector2Array()
		uv.resize(pts.size())
		for i in pts.size():
			var dd := (pts[i] - c0) / R0
			uv[i] = Vector2(0.5 + dd.x * 0.5, 0.6 + dd.y * 0.44)
		var mod := Color(1, 1, 1, 1) if not b.sleep else Color(0.62, 0.66, 0.7, 1)
		RenderingServer.canvas_item_add_triangle_array(ci, b.tri_idx, poly, PackedColorArray([mod]), uv, PackedInt32Array(), PackedFloat32Array(), skin_tex(b.t).get_rid())
	else:
		RenderingServer.canvas_item_add_triangle_array(ci, b.tri_idx, poly, PackedColorArray([col]))
		if not b.rock and skin != "basic":
			# 젤리 속살: 가운데가 밝고 가장자리가 짙게 (시안의 광택 젤리)
			var cc := Vector2(b.cx, b.cy - b.r * b.s * 0.12)
			var inner := PackedVector2Array()
			inner.resize(pts.size())
			for i in pts.size():
				inner[i] = cc + (pts[i] - cc) * 0.8
			RenderingServer.canvas_item_add_triangle_array(ci, b.tri_idx, inner, PackedColorArray([Color(col.lightened(0.16), col.a)]))   # 같은 모양을 줄인 것이라 같은 삼각형 번호
	var loop := pts.duplicate()
	loop.append(pts[0])
	if b.shiny:
		draw_polyline(loop, Color("#ffd84a"), 6.0, true)
		draw_polyline(loop, Color(1, 1, 1, 0.5 + 0.5 * sin(clock * 6.0 + b.id)), 2.0, true)
	elif b.rock or b.wild or b.over:
		draw_polyline(loop, EDGE, 2.6, true)
	elif skin == "basic" and wear == "":
		draw_polyline(loop, Color.WHITE if b == sel else col, 1.8 if b == sel else 0.75, true)
	elif skin == "basic" or not b.tri_ok:
		# 기본 숫자의 기존 얇은 경계 유지
		# 대기줄에서만 같은 색끼리 붙어 한 덩이로 보이지 않게, 몸 색보다 조금 짙은 가는 선
		if b.row or blob_line:      # [사용자 요청 2026-12-15 「아래 떨어져서도 라인이 유지되게」] 스위치 blob_line — 판 위 숫자도 같은 선 (그리기만, 물리는 그대로)
			draw_polyline(loop, Color(col.darkened(0.22), col.a), 1.4, true)
		elif draw_gap > 0.0:
			draw_polyline(loop, col, 0.9, true)      # 같은 색 가는 선 — 틈이 보이면 계단처럼 깨진 가장자리가 눈에 띄어 매끈하게만 (테두리로는 안 보임)
	else:
		draw_polyline(loop, Color(col.darkened(0.45), 0.85), 2.2, true)     # HD 젤리: 몸 색으로 은은한 테두리
	var R := b.r * b.s
	if skin != "basic" and not b.rock and (b.wild or b.over or not b.tri_ok):
		_gloss(Vector2(b.cx, b.cy), R)
	if b.shiny:
		# 반짝임 두 개 (돌아가며 빛나요)
		for k2 in 2:
			var ph := clock * 1.6 + k2 * PI
			var sp := Vector2(b.cx + cos(ph) * R * 0.62, b.cy + sin(ph) * R * 0.62)
			var sz := R * (0.12 + 0.05 * sin(clock * 8.0 + k2))
			draw_colored_polygon(PackedVector2Array([sp + Vector2(0, -sz * 2), sp + Vector2(sz * 0.5, 0), sp + Vector2(0, sz * 2), sp + Vector2(-sz * 0.5, 0)]), Color(1, 1, 0.85))
			draw_colored_polygon(PackedVector2Array([sp + Vector2(-sz * 2, 0), sp + Vector2(0, sz * 0.5), sp + Vector2(sz * 2, 0), sp + Vector2(0, -sz * 0.5)]), Color(1, 1, 0.85))
	if b.rock:
		for d in [[-0.3, 0.0, 0.16], [0.22, 0.32, 0.13], [0.24, -0.36, 0.11]]:
			draw_circle(Vector2(b.cx + R * d[0], b.cy + R * d[1]), R * d[2], Color("#58585e"))
		return
	if b.wild:
		var star := PackedVector2Array()
		for i in 10:
			var a := -PI / 2 + i * PI / 5
			var rr := R * 0.26 if i % 2 else R * 0.62
			star.append(Vector2(b.cx + cos(a) * rr, b.cy + sin(a) * rr))
		draw_colored_polygon(star, Color.WHITE)
		_text_center("×2", Vector2(b.cx, b.cy), maxf(10, R * 0.42), INK, num_font)
		return
	# 새 숫자가 옆에서 들어올 때 글자가 화면 경계에 잘리지 않게 해요.
	var number_at := Vector2(b.cx,b.cy)
	if b.entering:
		var pad := num_size(R) * (0.32 * num_text(b.t).length() + 0.08)
		var lo := maxf(0.0,b.x0) + pad
		var hi := minf(W,b.x1) - pad
		if hi < lo: return
		number_at.x = clampf(b.cx,lo,hi)
	var size := num_size(R)
	# 자라는 동안(s < 1) 글자를 크기마다 새로 만들면 합칠 때마다 3~5ms 씩 걸려요 → 다 큰 크기 글자를 줄여서 [2026-12-18]
	var full := num_size(b.r)
	_text_center(num_text(b.t), number_at + Vector2(0, size * 0.05), full, INK, num_font, clampf(sin(blob_angle(b)) * 0.24, -0.24, 0.24) if skin == "basic" else blob_angle(b), skin != "basic", size / full)


func num_size(R: float) -> float:
	return minf(R * 0.83, 14.0 + R * 0.16) * num_scale      # physics.json num_text_scale


## 숫자 글자를 미리 만들어 두기: 판을 시작할 때(화면 크기가 바뀔 때) 한 화면에 한 크기씩, 안 보이게
var _warm_i := 0
var _warm_s := 0.0
func _warm_text() -> void:
	if _warm_s != scale.x:
		_warm_s = scale.x; _warm_i = 0
	if _warm_i > 14 or num_font == null:
		return
	var c := Color(1, 1, 1, 0)
	if _warm_i <= 12:
		if _warm_i < tiers_r.size(): _text_center(num_text(_warm_i), Vector2(W / 2, H / 2), num_size(tiers_r[_warm_i]), c, num_font)
	else:
		_text_center("+0123456789 · 연쇄", Vector2(W / 2, H / 2), 18 if _warm_i == 13 else 24, c, txt_font)
	_warm_i += 1


# 일반 숫자 전용 조명 맵. 모든 몸이 한 장을 공유하며 HD 스킨은 원본 그대로 그린다.
static var _light_map: ImageTexture
static func _surface_light() -> ImageTexture:
	if _light_map != null:
		return _light_map
	var img := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	for y in 96:
		for x in 96:
			var p := Vector2(x + .5, y + .5) / 96.0
			var spot := (p - Vector2(.27, .19)).rotated(.54) / Vector2(.115, .052)
			var glint := 1.0 - smoothstep(.55, 1.0, spot.length())
			var dot := 1.0 - smoothstep(.018, .041, p.distance_to(Vector2(.13, .38)))
			var light := .37 * pow(1.0 - p.y, 4) + .65 * glint + .50 * dot
			light += .31 * smoothstep(.87, 1.0, p.y) - .19 * smoothstep(.5, .88, p.y)
			img.set_pixel(x, y, Color(1,1,1,light) if light >= 0 else Color(.14,.05,.33,-light))
	img.generate_mipmaps()
	_light_map = ImageTexture.create_from_image(img)
	return _light_map


var _skins := {}
## 판 몰랑이 모양: "basic" 단색 (기본) · "jelly" HD 광택 젤리 (상점 스킨을 산 뒤 고르면)
var skin := "basic"
## 능력 스킨 무늬(꿀단지·야옹·은하수, scripts/skins.gd) — 기본 모양 위에 한 겹 더 입혀요. 그리기만, 물리·판정은 그대로
const SkinArt := preload("res://scripts/ui/skin_art.gd")
var wear := ""
var wear_tex: Texture2D


func skin_tex(t: int) -> Texture2D:
	var k := clampi(t, 1, 14)
	if not _skins.has(k):
		_skins[k] = load("res://assets/ui/hd/skin_t%d.png" % k)
	return _skins[k]


## 젤리 하이라이트 (왼쪽 위 흰 빛 + 작은 점)
func _gloss(c: Vector2, R: float) -> void:
	var hc := c + Vector2(-R * 0.36, -R * 0.44)
	var ca := cos(-0.55)
	var sa := sin(-0.55)
	var e := PackedVector2Array()
	for i in 14:
		var a := TAU * i / 14.0
		var x := cos(a) * R * 0.26
		var y := sin(a) * R * 0.13
		e.append(hc + Vector2(x * ca - y * sa, x * sa + y * ca))
	draw_colored_polygon(e, Color(1, 1, 1, 0.62))
	draw_circle(c + Vector2(-R * 0.06, -R * 0.64), R * 0.055, Color(1, 1, 1, 0.55))


## 숫자 몸이 돌아간 각도 (점들이 처음 자리에서 평균 얼마나 돌았나) → 글자도 같이 돌려요
func blob_angle(b: Blob) -> float:
	var ss := 0.0
	var cc := 0.0
	var step := maxi(1, b.n / 6)
	var i := 0
	while i < b.n:
		var a := atan2(b.y[i] - b.cy, b.x[i] - b.cx) - (b.a0 + float(i) / b.n * TAU)
		ss += sin(a); cc += cos(a)
		i += step
	return atan2(ss, cc)


func _text_center(s: String, at: Vector2, size: float, col: Color, font: Font, rot := 0.0, halo := false, mul := 1.0) -> void:
	if font == null:
		return
	# 판은 통째로 확대돼서 글자가 흐려지니, 실제 화면 크기로 그리고 줄여서 찍음 (모양은 예전 그대로)
	var S := maxf(2.0 if font == num_font else 1.0, scale.x)
	var fs := int(round(size * S))
	var sz := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var asc := font.get_ascent(fs)
	var desc := font.get_descent(fs)
	draw_set_transform(_cur_off + at, rot, Vector2.ONE * mul / S)
	if halo:
		# 진한 글자는 흰 테두리로 (HD 젤리의 반짝이 위에서도 잘 보이게)
		draw_string_outline(font, Vector2(-sz.x / 2, (asc - desc) / 2), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(3, fs / 7), Color(1, 1, 1, 0.75))
	draw_string(font, Vector2(-sz.x / 2, (asc - desc) / 2), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	draw_set_transform(_cur_off)


func draw_arrow() -> void:
	if sel == null or over or pull <= 0.0: return
	var d := launch_direction(sel)
	var center := Vector2(sel.cx, sel.cy)
	var start: float = sel.r * sel.s + 5.0
	var tip: float = start + 18.0 + 95.0 * pull
	if absf(d.x) > 0.001: tip = minf(tip, ((W - 5.0 if d.x > 0 else 5.0) - center.x) / d.x)
	if absf(d.y) > 0.001: tip = minf(tip, ((H - 5.0 if d.y > 0 else 5.0) - center.y) / d.y)
	if tip < 8.0: return
	var end := center + d * tip
	var origin := center + d * minf(start, tip - 12.0)
	var side := d.orthogonal() * (5.0 + pull * 2.0)
	var back := end - d * (8.0 + 3.0 * pull)
	var path := PackedVector2Array([back + side, end, back - side])
	var width := 2.2 + pull * 1.7
	for pass_id in 2:
		var color := Color(0.02,0.04,0.08,0.68) if pass_id == 0 else Color.WHITE
		var stroke := width + (2.0 if pass_id == 0 else 0.0)
		draw_line(origin,end,color,stroke,true)
		draw_polyline(path,color,stroke,true)
		draw_circle(origin,stroke * 0.5,color,true,-1,true)


const GlassBoard = preload("res://scripts/ui/glass_board.gd")
var draw_tick := 0

func _draw() -> void:
	draw_tick += 1
	var off := Vector2.ZERO
	if shake > 0.01:
		off = Vector2((randf() - 0.5) * 6 * shake, (randf() - 0.5) * 6 * shake)
		shake *= 0.86
	draw_set_transform(off)
	_cur_off = off
	for w in bars:
		var a := Vector2(w[0], w[1])
		var b := Vector2(w[2], w[3])
		var th: float = w[4]
		draw_line(a, b, FRAME, th)
		draw_circle(a, th / 2, FRAME)
		draw_circle(b, th / 2, FRAME)
		draw_line(a - Vector2(0, th * 0.18), b - Vector2(0, th * 0.18), FRAME_HI, maxf(2, th * 0.2), true)
	for w in warps:
		for hole in [[Vector2(w[0], w[1]), Color("#a58cff"), 1.0], [Vector2(w[2], w[3]), Color("#5fd6c4"), -1.0]]:
			draw_circle(hole[0], w[4], Color("#0d0d0f"))
			for k in 3:
				var rr: float = w[4] * (1 - k * 0.28)
				var a0: float = clock * 3 * hole[2] + k
				var c: Color = hole[1]
				c.a = 0.9 - k * 0.25
				draw_arc(hole[0], rr, a0, a0 + 4.2, 16, c, 2.4, true)
		draw_dashed_line(Vector2(w[0], w[1]), Vector2(w[2], w[3]), Color(0.65, 0.55, 1, 0.22), 2, 7)
	for f in warp_fx:
		f[2] -= 1.0 / 60
		if f[2] > 0:
			draw_arc(Vector2(f[0], f[1]), 30 * (1 - f[2]), 0, TAU, 24, Color(1, 1, 1, f[2] * 2), 2.4, true)
	warp_fx = warp_fx.filter(func(f): return f[2] > 0)
	for p in pegs:
		draw_circle(Vector2(p[0], p[1]), p[2], FRAME)
		draw_circle(Vector2(p[0] - p[2] * 0.3, p[1] - p[2] * 0.3), p[2] * 0.25, FRAME_HI)
	if rocks_on():
		for k in MISS_LIMIT:
			draw_circle(Vector2(W / 2 - 16 + k * 16, shelf_bot + 15), 4.5, Color("#e2574c") if k < miss_count else Color(0, 0, 0, 0.15))
	for g in glues:
		draw_glue(g, g[3] != null)
	for b: Blob in blobs:
		if not b.row:
			draw_blob(b)
	for b in queue:
		draw_blob(b)
	draw_arrow()
	_warm_text()
	# 물방울
	var dt := 1.0 / 60
	var keep: Array = []
	for p in particles:
		p[5] -= dt
		if p[5] <= 0:
			continue
		p[3] += 700 * dt; p[0] += p[2] * dt; p[1] += p[3] * dt
		draw_circle(Vector2(p[0], p[1]), p[4] * minf(1, p[5] * 3), p[6])
		keep.append(p)
	particles = keep
	# 점수 글자
	var fk: Array = []
	for f in floaters:
		f[4] -= dt * 1.1
		if f[4] <= 0:
			continue
		f[1] -= 38 * dt
		var c := MILK
		c.a = minf(1, f[4] * 2.5)
		# 숫자 위에 떠도 읽히게 어두운 테두리
		var fp := Vector2(clampf(f[0], 60, W - 60), f[1])
		var oc := Color(0.05, 0.08, 0.09, c.a * 0.85)
		for o in [Vector2(-1.2, 0), Vector2(1.2, 0), Vector2(0, -1.2), Vector2(0, 1.2)]:
			_text_center(f[2], fp + o, 24 if f[3] else 18, oc, txt_font)
		_text_center(f[2], fp, 24 if f[3] else 18, c, txt_font)
		fk.append(f)
	floaters = fk
	draw_set_transform(Vector2.ZERO)
