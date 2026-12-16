extends RefCounted
## 구슬 고리 판 물리 (sobosuba 식) — [사용자 요청 2026-12-15 「막 던지면 뭉치기도 함 · sobosuba 방식 시험 판을 메인 플레이에」]
## 스위치 data/features.json `phys_bead` · 값 data/physics.json `bead` (modes = 이 물리를 쓰는 모드)
##
## sobosuba 개발자 설명(80.lv): 몰랑이마다 「작은 원 구슬을 둥글게 이은 고리」 + 이웃 구슬을 붙잡는 껍질 힘 + 바깥으로 미는 넓이 압력.
## 예전 물리와 다른 점:
##   · 예전: 몸 둘레의 「점」이 다른 몸 「안에 들어갔는지」를 보고 밀어냄 → 빠르게 던지면 점이 깊이 파고들어 서로 겹치고 엉김(뭉침).
##   · 구슬: 둘레 점마다 두께(반지름 rb)가 있는 구슬. 다른 몸의 구슬과 rb+rb 보다 가까워지면 바로 밀어내요 → 겹치기 전에 막힘.
##     구슬 사이가 벌어져도 구슬 지름이 간격과 같아 다른 구슬이 빠져나가지 못해요.
##   · 모양을 되돌리는 힘이 없어요(껍질 + 압력만) → 눌리면 눌린 대로, 닿은 면이 평평하게 맞닿아요.
## 그리기: 구슬 고리의 바깥 둘레가 몸 모양 → 점들을 rb 만큼 안쪽에 두고, 그릴 때 rb 만큼 밖으로 넓혀요(Blob.bead).
## 줄(대기줄·위로 던진 숫자 lane)은 예전 계산 그대로 — 판 위로 떨어진 숫자끼리만 구슬로 계산해요.

var iters := 2          # 한 서브스텝 안에서 껍질·압력·부딪힘을 몇 번 맞출지 (많을수록 단단·정확, 무거움)
var skin := 0.12        # 껍질(이웃 구슬 거리) 세기 0~1
var press := 0.4         # 넓이 압력 세기 0~1 (sobosuba 처럼 1 보다 작으면 세게 눌릴 때 잠깐 작아졌다 돌아와요)
var bead_k := 0.5       # 구슬 반지름 = bead_k × 둘레 점 간격(원래 크기 기준). 0.5 = 이웃 구슬끼리 딱 붙음
var fric := 0.03        # 몸끼리 닿은 면에서 미끄러짐을 줄이는 정도 0~1
var smooth := 0.03      # 둘레를 고르게 (꼬임 방지)
var smooth_air := 0.0   # 공중에 있을 때의 smooth (0 = 같게)
var fold_at := 0.45     # 둘레가 이만큼(점 간격 배수)보다 뾰족하게 꺾이면
var fold_k := 0.0       # 그 초과분 × fold_k 만큼 더 세게 펴기 (0 = 끔). smooth 를 낮춰 물렁하게 해도 몸이 꼬이지 않게 [사용자 요청 2026-12-17]
var punch := 0.35       # 세게 던진 숫자의 「밀리는 몫」 배수(작을수록 묵직하게 밀고 들어감, 1 = 끔)
var punch_t := 0.7      # 던진 뒤 이 시간(초) 동안만
var row_k := 0.25       # 대기줄 숫자 구슬 반지름 ÷ 점 간격 (lane_free)
var slide_v0 := 40.0     # 위로 던진 숫자가 옆으로 미끄러지는 속도 = slide_v0 + 당긴 세기 × slide_v1 (판 단위/초, 예전 윗줄 22 + 75)
var slide_v1 := 110.0
var slide_area := 0.7    # 미끄러지는 동안 넓이 배수(천장과 대기줄 사이가 좁아서)
var slide_max := 3.5     # 이 시간(초)이 지나면 미끄러지기 끝 → 대기줄이 틈을 열어 내려보내요
var row_slide := 0.12   # 대기줄 위에 얹힌 숫자가 옆으로 미끄러지는 세기(서브스텝마다 판 단위)
var row_push := 0.15    # 막 던진 숫자가 대기줄에 밀리는 몫 배수(작을수록 던진 숫자는 그대로 가고 대기줄이 비켜요)
var top_room := 0.0      # 판 위로 더 올라갈 수 있는 높이(판 단위) — 위로 던진 숫자가 대기줄 위로 넘어가게
var floor_fric := 0.18   # 바닥 마찰(서브스텝마다 옆 속도를 이만큼 줄임). 예전 물리 0.18
var throw_v0 := 30.0     # 던지는 속도 = throw_v0 + 당긴 세기^throw_exp × throw_v1 (예전 물리 30 + p^1.7 × 540)
var throw_v1 := 900.0
var throw_exp := 1.5
var bounce := 1.0        # [사용자 요청 2026-12-15 「튀어오르는 강도 올려줘」] 닿은 채 위로 되튀어 오르는 속도 배수(서브스텝마다, 1 = 그대로 · 1.03 이면 더 높이 튐)
var bounce_min := 80.0   # 이보다 빠르게 올라갈 때만 키워요(쌓여서 살살 떨리는 건 안 키움)
var time_scale := 1.0   # [사용자 요청 2026-12-16 「전체적으로 천천히」] 판 물리 시간 배수(0.8 = 떨어지기·튀기·출렁임이 모두 0.8배 빠르기)
var slack := 1.0         # [사용자 요청 2026-12-16 「좀 더 물렁하게」] 둘레 길이 여유 배수(1.06 = 6% 느슨 → 닿으면 더 납작하게 퍼지고 틈을 메움)
var pop_max := 1.5      # [12-15 「퍽퍽 튐」] 한 서브스텝에 밀어낸 거리 중 이만큼까지만 속도로 남기고 나머지는 자리만 옮겨요(깊게 겹쳤다 풀릴 때 튀어 나가지 않게)
var near := 1.35        # 같은 숫자 합치기 판정 거리 = 닿는 거리 × near (구슬은 딱 붙기 전에 서로 밀어내서, 닿았다고 보는 폭을 조금 넓게)

## C++ 확장(MolPhys, native/src/molphys.cpp) — game_core._nat_setup 이 넣어 줘요. null 이면 아래 GDScript 로 계산 [2026-12-16 막 던질 때 끊김]
## _shape · _walls_light · _pair 의 식을 바꾸면 molphys.cpp 의 bead_shape · bead_pair 도 같이 바꿔야 해요(결과가 비트까지 같아야 함).
var nat = null
var _ps := PackedFloat64Array()      # bead_shape 에 넘기는 값
var _pq := PackedFloat64Array()      # bead_pair 에 넘기는 값
var _bx := PackedFloat64Array()      # bead_begin 에 넘기는 값 (숫자마다 x0 x1 y0 y1 구슬 반지름 cx cy w)
var _pts := []                       # bead_begin 에 넘기는 점들 (숫자마다 x y px py)

## 낀 짝 떼기 (스위치 features.json `unstick`, 사용자 요청 2026-12-16 「가만히 있을 때 튀는 버그」)
## 작은 숫자가 큰 숫자 속으로 파고든 채 끼면 「깊이 겹침 빼내기」가 밀어내고 구슬 고리가 도로 밀어 넣기를 되풀이해서 팍팍 튀었어요.
## → [끼는 순간 35가지를 10초씩 돌려 비교: 튄 프레임 2,857 → 429] 같은 짝이 stuck_n 번 넘게 빼내지면 그 둘만 잠깐 부딪힘 계산을 바꿔서, 속에 든 점을 가장 가까운 바깥으로 조금씩(stuck_step) 속도 없이 밀어내요(_soft_pair). 다 떨어지면 평소대로.
## 다른 짝과 평소 부딪힘 계산은 그대로예요(낀 적이 없는 판은 예전과 비트까지 같아요).
var unstick := true
## ── 겹침 고침 [사용자 요청 2026-12-16 「플레이할 때 여전히 막 겹침」] 스위치 features.json `no_overlap` (끄면 예전 값·예전 계산) ──
## 원인(봇 측정): 오래 가는 겹침의 8할이 「합쳐진 숫자가 제 크기로 옆 숫자 속에 태어난 것」에서 시작. 한번 맞물리면 구슬이 안쪽에서 서로를 붙잡아 안 떨어짐.
## ① 빈자리만큼 작게 태어나 자라기(game_core._room_s) ② 맞물린 짝을 바로 찾아(deep_k·stuck_n) 바깥 점은 제대로 밀고(out_step) 몸째로도 떼기(push_k) ③ iters 3
var fit_merge := false
var deep_k := 0.6         # 두 몸 상자가 이만큼(작은 쪽 반지름 배수) 겹치면 속에 들어간 점을 찾아봐요
var note_t := 0.9         # 던진 뒤 이 시간(초) 동안은 낀 것으로 안 봄
var out_step := 0.25      # 떼는 동안 바깥에서 닿은 점을 한 번에 미는 최대 거리
var push_k := 0.0         # 속에 든 깊이의 이만큼을 몸째로 떼기
var push_max := 1.5
var _ax := Vector2.ZERO
var _ad := 0.0
var stuck_n := 12         # 같은 짝이 이만큼 되풀이 빼내지면 낀 것으로 봄
var stuck_gap := 480      # 이 서브스텝(약 4초) 동안 안 빼내졌으면 처음부터 다시 셈
var stuck_step := 0.25    # 떼어 놓는 빠르기 (한 번에 판 단위) — 크면(1~2) 다시 튀어요
var stuck_rigid := 0.3    # 작은 쪽이 통째로 속에 들어가 있을 때 한 방향으로 미는 빠르기
var _deep := {}           # 짝 → [횟수, 마지막 tick]
var _loose := {}          # 떼는 중인 짝 → [a, b, 시작 tick]

func _init() -> void:
	_ps.resize(14)
	_pq.resize(19)


func setup(cfg: Dictionary) -> void:
	iters = int(cfg.get("iters", iters))
	skin = float(cfg.get("skin", skin))
	press = float(cfg.get("press", press))
	bead_k = float(cfg.get("bead_k", bead_k))
	fric = float(cfg.get("fric", fric))
	smooth = float(cfg.get("smooth", smooth))
	smooth_air = float(cfg.get("smooth_air", smooth_air))
	fold_at = float(cfg.get("fold_at", fold_at))
	fold_k = float(cfg.get("fold_k", fold_k))
	near = float(cfg.get("near", near))
	pop_max = float(cfg.get("pop_max", pop_max))
	slack = float(cfg.get("slack", slack))
	time_scale = float(cfg.get("time_scale", time_scale))
	punch = float(cfg.get("punch", punch))
	bounce = float(cfg.get("bounce", bounce))
	bounce_min = float(cfg.get("bounce_min", bounce_min))
	throw_v0 = float(cfg.get("throw_v0", throw_v0))
	throw_v1 = float(cfg.get("throw_v1", throw_v1))
	throw_exp = float(cfg.get("throw_exp", throw_exp))
	floor_fric = float(cfg.get("floor_fric", floor_fric))
	top_room = float(cfg.get("top_room", top_room))
	row_k = float(cfg.get("row_k", row_k))
	row_push = float(cfg.get("row_push", row_push))
	row_slide = float(cfg.get("row_slide", row_slide))
	slide_v0 = float(cfg.get("slide_v0", slide_v0))
	slide_v1 = float(cfg.get("slide_v1", slide_v1))
	slide_area = float(cfg.get("slide_area", slide_area))
	slide_max = float(cfg.get("slide_max", slide_max))
	punch_t = float(cfg.get("punch_t", punch_t))
	stuck_n = int(cfg.get("stuck_n", stuck_n))
	stuck_step = float(cfg.get("stuck_step", stuck_step))
	stuck_rigid = float(cfg.get("stuck_rigid", stuck_rigid))
	var fx = cfg.get("no_overlap")
	if fx is Dictionary and Save.feat("no_overlap"):
		fit_merge = true
		for k in fx:
			set(k, int(fx[k]) if k in ["iters", "stuck_n"] else float(fx[k]))


## 구슬 반지름 (판 단위)
func rb(b) -> float:
	return bead_k * b.L * b.s


## 구슬 고리일 때 점들이 놓이는 원 반지름 비율 (몸 반지름 r 에서 구슬 반지름만큼 안쪽)
func kq(b) -> float:
	return maxf(0.5, 1.0 - bead_k * b.L / b.r)


static func free_blob(b) -> bool:
	return not (b.row or b.lane)


## core.substep 이 점을 움직인(중력·속도) 다음 부름. 껍질·압력·구슬 부딪힘·벽을 iters 번 맞춰요.
func solve(core, h: float) -> void:
	var free: Array = []
	for b in core.blobs:
		if free_blob(b):
			free.append(b)
			if b.bead <= 0.0:
				_adopt(b)      # 막 판 위로 나온 숫자(던짐·합쳐짐·이어 하기): 그 자리에서 바로 구슬 고리로 (천천히 바꾸면 잠깐 홀쭉해 보였어요)
			b.bead = rb(b)
			if b.lane_v != 0.0:
				_slide(core, b, h)
		elif b.bead > 0.0:
			b.bead = 0.0
	for it in iters:
		var last: bool = it == iters - 1
		for b in free:
			if b.rest:
				continue
			if nat:
				_shape_nat(core, b, not last)
				if last:
					core.walls(b)
				continue
			_shape(b)
			if last:
				core.walls(b)      # 마지막만 진짜 벽(반원 센서·막대·기둥 포함 — 반원 누름은 한 번만 세요)
			else:
				_walls_light(core, b)
		if core.lane_free:
			for r in core.queue:
				core.bounds(r)
			for b in free:
				core.bounds(b)
			_row_contacts(core, free)
		_contacts(core, free, last)      # 부딪힘을 맨 끝에: 벽이 밀어 넣은 구슬도 바로 떼어 놓아요(겹침이 다음 스텝까지 남지 않게)


## 위로 던진 숫자: 천장과 대기줄 사이에 눌린 채 옆으로 미끄러져요(예전 「윗줄」 느낌, 하지만 칸이 아니라 대기줄 숫자와 부딪히며).
## 옆 속도만 lane_v 로 맞춰 주고, 눌려 있는 동안은 넓이를 조금 줄여요(대기줄 알약처럼). 대기줄 끝·벽을 지나 내려가거나 3.5초가 지나면 끝
func _slide(core, b, h: float) -> void:
	b.lane_t += h
	var up: bool = b.min_y < core.shelf_bot
	var at_wall: bool = (b.x0 < b.bead + 3.0) if b.lane_v < 0.0 else (b.x1 > core.W - b.bead - 3.0)
	if (b.lane_t > 0.25 and not up) or (at_wall and b.lane_t > 0.45) or b.lane_t > slide_max:
		b.lane_v = 0.0; b.af = 1.0
		return
	b.af = lerpf(b.af, slide_area, minf(1.0, h * 10.0))
	var mv: Vector2 = core.blob_motion(b)
	_shift(b, (b.lane_v - mv.x) * (1.0 - exp(-7.0 * h)) * h, 0.0, false)      # 속도는 자리 차이로 계산돼서, 자리를 옮겨 옆 속도를 맞춰요


## 둘레 점(몸 바깥선)을 구슬 가운데 자리로: 가운데를 기준으로 kq 배 줄여요. 그리는 바깥선은 그대로(점 + 구슬 반지름)
func _adopt(b) -> void:
	var n: int = b.n
	var x: PackedFloat64Array = b.x
	var y: PackedFloat64Array = b.y
	var px: PackedFloat64Array = b.px
	var py: PackedFloat64Array = b.py
	var cx := 0.0
	var cy := 0.0
	for i in n:
		cx += x[i]; cy += y[i]
	cx /= n; cy /= n
	var q := kq(b)
	for i in n:
		var vx := x[i] - px[i]
		var vy := y[i] - py[i]
		x[i] = cx + (x[i] - cx) * q
		y[i] = cy + (y[i] - cy) * q
		px[i] = x[i] - vx; py[i] = y[i] - vy
	b.x = x; b.y = y; b.px = px; b.py = py


## _shape (+ light 면 이어서 _walls_light) 를 C++ 로
func _shape_nat(core, b, light: bool) -> void:
	var q := kq(b)
	_ps[0] = b.L * b.s * q * slack; _ps[1] = b.A0 * b.s * b.s * b.af * q * q; _ps[2] = b.r * b.s * q; _ps[3] = b.age
	_ps[4] = skin; _ps[5] = press; _ps[6] = _smooth(b); _ps[7] = b.bead; _ps[8] = core.W; _ps[9] = core.H; _ps[10] = core.chamfer; _ps[11] = top_room; _ps[12] = fold_at; _ps[13] = fold_k
	var r: Array = nat.bead_shape(b.x, b.y, _ps, (1 if light else 0) | (2 if b.entering else 0))
	b.x = r[0]; b.y = r[1]; b.cx = r[2]; b.cy = r[3]
	if r[4]:
		b.touch = true


## 둘레를 고르는 세기: 공중에선 물방울처럼 동그래지게 세게, 닿아 있으면 물렁하게 (smooth)
func _smooth(b) -> float:
	return maxf(smooth, smooth_air) if b.fly or b.air_t > 0.15 else smooth


## 껍질(이웃 거리) + 넓이 압력 + 꼬임 방지
func _shape(b) -> void:
	var n: int = b.n
	var x: PackedFloat64Array = b.x
	var y: PackedFloat64Array = b.y
	b.x = PackedFloat64Array(); b.y = PackedFloat64Array()
	var q := kq(b)
	var L: float = b.L * b.s * q * slack      # 둘레에 여유(slack)가 있어야 넓이를 지키면서도 눌려 퍼질 수 있어요(여유 0 이면 동그라미밖에 못 돼요)
	for i in n:
		var j := 0 if i + 1 == n else i + 1
		var dx := x[j] - x[i]
		var dy := y[j] - y[i]
		var d := sqrt(dx * dx + dy * dy)
		if d < 1e-6:
			d = 1e-6
		var c := (d - L) / d * 0.5 * skin
		x[i] += dx * c; y[i] += dy * c; x[j] -= dx * c; y[j] -= dy * c
	var area := 0.0
	var gg := 0.0
	for i in n:
		var j := 0 if i + 1 == n else i + 1
		var k := n - 1 if i == 0 else i - 1
		area += x[i] * y[j] - x[j] * y[i]
		var gx := 0.5 * (y[j] - y[k])
		var gy := 0.5 * (x[k] - x[j])
		gg += gx * gx + gy * gy
	area *= 0.5
	var A: float = b.A0 * b.s * b.s * b.af * q * q
	var lam := (A - area) / (gg if gg != 0.0 else 1.0) * press
	var ox := x.duplicate()
	var oy := y.duplicate()
	for i in n:
		var j := 0 if i + 1 == n else i + 1
		var k := n - 1 if i == 0 else i - 1
		x[i] += lam * 0.5 * (oy[j] - oy[k])
		y[i] += lam * 0.5 * (ox[k] - ox[j])
	var cx := 0.0
	var cy := 0.0
	for i in n:
		cx += x[i]; cy += y[i]
	cx /= n; cy /= n
	b.cx = cx; b.cy = cy
	if fold_k > 0.0:      # 뾰족하게 접힌 곳만 펴요 → 크게는 물렁하게 퍼지고 둘레는 안 꼬이게. 이웃 두 점을 반대로 같이 옮겨서 몸이 저절로 밀려가지 않아요
		for i in n:
			var j := 0 if i + 1 == n else i + 1
			var k := n - 1 if i == 0 else i - 1
			var mx := (x[k] + x[j]) * 0.5 - x[i]
			var my := (y[k] + y[j]) * 0.5 - y[i]
			var bend := sqrt(mx * mx + my * my) / L - fold_at
			if bend > 0.0:
				var f := minf(0.4, bend * fold_k)
				mx *= f; my *= f
				x[i] += mx; y[i] += my
				x[k] -= mx * 0.5; y[k] -= my * 0.5
				x[j] -= mx * 0.5; y[j] -= my * 0.5
	if b.age > 0.1:
		ox = x.duplicate()
		oy = y.duplicate()
		var sm := _smooth(b)
		var R: float = b.r * b.s * q
		var lo := R * 0.4
		var hi := R * 2.0
		for i in n:
			var j := 0 if i + 1 == n else i + 1
			var k := n - 1 if i == 0 else i - 1
			x[i] += ((ox[k] + ox[j]) * 0.5 - ox[i]) * sm
			y[i] += ((oy[k] + oy[j]) * 0.5 - oy[i]) * sm
			var ex := x[i] - cx
			var ey := y[i] - cy
			var d := sqrt(ex * ex + ey * ey)
			if d < 0.01:
				d = 0.01
			var e := lo - d if d < lo else (hi - d if d > hi else 0.0)
			if e != 0.0:
				x[i] += ex / d * e * 0.5; y[i] += ey / d * e * 0.5
	b.x = x; b.y = y


## 바닥·옆벽·아래 모서리(챔퍼)만 — 구슬 두께만큼 떨어지게
func _walls_light(core, b) -> void:
	var n: int = b.n
	var r := rb(b)
	var x: PackedFloat64Array = b.x
	var y: PackedFloat64Array = b.y
	b.x = PackedFloat64Array(); b.y = PackedFloat64Array()
	var W: float = core.W
	var H: float = core.H
	var ch: float = core.chamfer
	var s2 := sqrt(2.0)
	for i in n:
		if y[i] > H - r:
			y[i] = H - r; b.touch = true
		var dl := ch - (x[i] + H - y[i]) + r * s2
		if dl > 0:
			x[i] += dl / 2; y[i] -= dl / 2; b.touch = true
		var dr := ch - (W - x[i] + H - y[i]) + r * s2
		if dr > 0:
			x[i] -= dr / 2; y[i] -= dr / 2; b.touch = true
		if y[i] < r - top_room:
			y[i] = r - top_room
		if not b.entering:
			if x[i] < r:
				x[i] = r
			elif x[i] > W - r:
				x[i] = W - r
	b.x = x; b.y = y


func _shift(b, dx: float, dy: float, with_prev: bool) -> void:
	var x: PackedFloat64Array = b.x
	var y: PackedFloat64Array = b.y
	for i in b.n:
		x[i] += dx; y[i] += dy
	b.x = x; b.y = y
	if with_prev:
		var px: PackedFloat64Array = b.px
		var py: PackedFloat64Array = b.py
		for i in b.n:
			px[i] += dx; py[i] += dy
		b.px = px; b.py = py


## 판 위 숫자 ↔ 대기줄 숫자 (스위치 lane_free): 위로 던진 숫자가 「윗줄 칸」을 타지 않고, 천장과 대기줄 사이에서 대기줄을 밀며 낑겨 지나가요.
## 대기줄 숫자는 둘레 점이 몸 바깥선이라 얇은 구슬(row_k)만 줘요. 밀린 대기줄 숫자는 제자리 힘(row_force)으로 돌아와요.
## 같은 숫자(×2 별 포함)가 닿으면 예전처럼 대기줄 자리에서 합쳐져요.
func _row_contacts(core, free: Array) -> void:
	for a in free:
		if a.flag or a.rest:
			continue
		var ra := rb(a)
		for r in core.queue:
			if r.flag or a.flag:
				continue
			var rr: float = row_k * r.L * r.s
			var m := ra + rr
			if a.x1 + m < r.x0 or r.x1 + m < a.x0 or a.y1 + m < r.y0 or r.y1 + m < a.y0:
				continue
			# 대기줄보다 위에 있는 숫자(위로 던져 미끄러지는 중 · 위에 얹힘): 알약 윗면을 바닥처럼 — 점마다 윗면 위로 올려요.
			# (구슬끼리 미는 방식만으론 천장과 알약 사이에 납작하게 눌린 몸이 알약을 뚫고 지나갔어요)
			if a.cy < r.cy - 2.0 and (a.launch_up or not a.launch):
				var top: float = r.y0 - ra
				var lx: float = r.x0 - ra * 0.5
				var hx: float = r.x1 + ra * 0.5
				var x: PackedFloat64Array = a.x
				var y: PackedFloat64Array = a.y
				var sum := 0.0
				var near_hit := false
				for i in a.n:
					if x[i] > lx and x[i] < hx:
						if y[i] > top:
							sum += y[i] - top
							y[i] = top
						if y[i] > top - 2.0:
							near_hit = true
				a.y = y
				if near_hit:
					a.touch = true
					if sum > 0.0:
						_shift(r, 0.0, minf(sum / a.n * 0.6, 1.5), false)      # 알약이 눌려 살짝 내려갔다 제자리로
					if a.lane_v == 0.0 and not a.launch and a.above_t > 0.15:
						var dir2 := 1.0 if a.cx >= r.cx else -1.0
						_shift(a, dir2 * row_slide, 0.0, false)
						_shift(r, -dir2 * row_slide * 0.5, 0.0, false)
					if core._note_touch(a, r):
						break
				continue
			# 대기줄 숫자는 점마다 밀면 알약 모양이 꼬여요 → 던진 숫자만 점으로 밀어내고, 그 반작용만큼 대기줄 숫자를 통째로 옮겨요
			var ax0: PackedFloat64Array = a.x.duplicate()
			var ay0: PackedFloat64Array = a.y.duplicate()
			var res := _pair(a, r, ra, rr, 1.0, 0.0, 1.0)
			if res < 2:
				continue
			var sx := 0.0
			var sy := 0.0
			for i in a.n:
				sx += a.x[i] - ax0[i]; sy += a.y[i] - ay0[i]
			var give: float = (1.0 - row_push) if a.launch else 0.5      # 막 던진 숫자는 거의 그대로 가고 대기줄이 비켜요
			var kx: float = sx / a.n * give
			var ky: float = sy / a.n * give
			_shift(a, -kx, -ky, false)
			_shift(r, -kx * float(a.n) / r.n * 1.0, -ky * float(a.n) / r.n * 1.0, false)
			# 대기줄 위에 얹힌 숫자: 알약 윗면이 평평해서 그대로 서 있어요 → 알약 가운데에서 먼 쪽(가까운 끝)으로 살살 미끄러져 틈으로 내려가게
			if not a.launch and a.lane_v == 0.0 and a.above_t > 0.15 and a.cy < r.cy:
				var dir := 1.0 if a.cx >= r.cx else -1.0
				_shift(a, dir * row_slide, 0.0, false)
				_shift(r, -dir * row_slide * 0.5, 0.0, false)
			a.touch = true; r.touch = true
			if core._note_touch(a, r):
				break


## 몸끼리 구슬 부딪힘 (판 위 숫자끼리). 같은 숫자가 닿으면 합치기 판정(core._note_touch)
func _contacts(core, free: Array, last: bool) -> void:
	_contacts_all(core, free, last)
	if not _loose.is_empty():
		_unstick(core)


static func _key(a, b) -> int:
	return mini(a.id, b.id) * 1000000 + maxi(a.id, b.id)


## 「깊이 겹침 빼내기」가 일어난 짝을 세요 (던진 숫자가 파고드는 중은 빼고)
func _note_deep(core, a, b) -> void:
	if not unstick or ((a.launch or b.launch) and (not fit_merge or minf(a.age, b.age) < punch_t)) or (a.shot > 0 and a.age < note_t) or (b.shot > 0 and b.age < note_t):
		return
	var k := _key(a, b)
	var e = _deep.get(k)
	if e == null or core.tick - e[1] > stuck_gap:
		e = [0, core.tick]
	e[0] += 1; e[1] = core.tick
	_deep[k] = e
	if e[0] >= stuck_n:
		_deep.erase(k)
		_loose[k] = [a, b, core.tick]
	if _deep.size() > 200:
		for q in _deep.keys():
			if core.tick - _deep[q][1] > stuck_gap: _deep.erase(q)


func _unstick(core) -> void:
	for k in _loose.keys():
		var a = _loose[k][0]
		var b = _loose[k][1]
		if a.dead or b.dead or a.flag or b.flag or not free_blob(a) or not free_blob(b) or not core.blobs.has(a) or not core.blobs.has(b):
			_loose.erase(k)
			continue
		for o in [a, b]:
			if o.rest: core._wake(o)
		if _soft_pair(a, b) < 1.0:
			_loose.erase(k)
			continue
		# 작은 쪽이 거의 통째로 속에 들어가 있으면 점마다 나가려는 쪽이 달라 제자리 → 한 방향으로 통째로 밀어요
		var sm = a if a.r <= b.r else b
		var bg = b if sm == a else a
		if stuck_rigid > 0.0 and core._center_inside(sm, bg):
			var d := Vector2(sm.cx - bg.cx, sm.cy - bg.cy)
			d = Vector2(0, -1) if d.length() < 0.5 else d.normalized()
			_shift(sm, d.x * stuck_rigid, d.y * stuck_rigid, true)
			_shift(bg, -d.x * stuck_rigid * 0.5, -d.y * stuck_rigid * 0.5, true)


## 낀 두 몸을 살살 떼요: 상대 속에 든 점은 가장 가까운 바깥쪽으로, 밖에 있는데 구슬이 겹친 점은 서로 반대로 — 한 번에 stuck_step 까지만.
## 이전 자리도 같이 옮겨서 속도가 안 생겨요(튀지 않아요). 가장 깊은 겹침을 돌려줌
func _soft_pair(a, b) -> float:
	var dmin: float = a.bead + b.bead
	var fa: float = a.w / (a.w + b.w)      # w 는 작은 숫자일수록 커요 → 작은 쪽이 더 움직여요
	var P := [[a.x, a.y, a.px, a.py, a.n, fa], [b.x, b.y, b.px, b.py, b.n, 1.0 - fa]]
	var deep := 0.0
	_ax = Vector2.ZERO; _ad = 0.0
	for s in 2:
		var A: Array = P[s]
		var B: Array = P[1 - s]
		var x: PackedFloat64Array = A[0]; var y: PackedFloat64Array = A[1]; var px: PackedFloat64Array = A[2]; var py: PackedFloat64Array = A[3]
		var u: PackedFloat64Array = B[0]; var v: PackedFloat64Array = B[1]; var pu: PackedFloat64Array = B[2]; var pv: PackedFloat64Array = B[3]
		var m: int = B[4]
		for i in A[4]:
			var X := x[i]
			var Y := y[i]
			# 가장 가까운 변과 안팎
			var inside := false
			var best := 1e12
			var be := 0
			var bt := 0.0
			var k := m - 1
			for j in m:
				if (v[j] > Y) != (v[k] > Y) and X < (u[k] - u[j]) * (Y - v[j]) / (v[k] - v[j]) + u[j]:
					inside = not inside
				var ex := u[j] - u[k]
				var ey := v[j] - v[k]
				var q := clampf(((X - u[k]) * ex + (Y - v[k]) * ey) / maxf(1e-9, ex * ex + ey * ey), 0.0, 1.0)
				var dd := (u[k] + ex * q - X) * (u[k] + ex * q - X) + (v[k] + ey * q - Y) * (v[k] + ey * q - Y)
				if dd < best:
					best = dd; be = k; bt = q
				k = j
			var dist := sqrt(best)
			var pen := dmin + dist if inside else dmin - dist
			if pen <= 0.0 or dist < 1e-6:
				continue
			deep = maxf(deep, pen)
			var b2 := (be + 1) % m
			var nx := (u[be] + (u[b2] - u[be]) * bt - X) / dist * (1.0 if inside else -1.0)
			var ny := (v[be] + (v[b2] - v[be]) * bt - Y) / dist * (1.0 if inside else -1.0)
			var mv := minf(pen, stuck_step) if inside or not fit_merge else minf(pen * 0.5, out_step)
			if inside:
				var sg := 1.0 if s == 0 else -1.0
				_ax += Vector2(nx, ny) * dist * sg
				_ad = maxf(_ad, dist)
			var ma: float = mv * A[5]
			var mb: float = mv * B[5]
			x[i] += nx * ma; y[i] += ny * ma; px[i] += nx * ma; py[i] += ny * ma
			u[be] -= nx * mb * (1.0 - bt); v[be] -= ny * mb * (1.0 - bt); pu[be] -= nx * mb * (1.0 - bt); pv[be] -= ny * mb * (1.0 - bt)
			u[b2] -= nx * mb * bt; v[b2] -= ny * mb * bt; pu[b2] -= nx * mb * bt; pv[b2] -= ny * mb * bt
		P[s] = [x, y, px, py, A[4], A[5]]
		P[1 - s] = [u, v, pu, pv, B[4], B[5]]
	a.x = P[0][0]; a.y = P[0][1]; a.px = P[0][2]; a.py = P[0][3]
	b.x = P[1][0]; b.y = P[1][1]; b.px = P[1][2]; b.py = P[1][3]
	a.touch = true; b.touch = true
	if push_k > 0.0 and _ad > 0.0 and _ax.length() > 0.001:      # 통째로도 떼요: 속에 든 점들이 나가려는 쪽으로
		var d := _ax.normalized() * minf(_ad * push_k, push_max)
		_shift(a, d.x * fa, d.y * fa, true)
		_shift(b, -d.x * (1.0 - fa), -d.y * (1.0 - fa), true)
	return (deep if _ad > 0.0 else 0.0) if fit_merge else deep


func _contacts_all(core, free: Array, last: bool) -> void:
	var N := free.size()
	for b in free:
		core.bounds(b)
	if nat:      # 숫자들을 한 번에 C++ 로 올리고 상자가 가까운 쌍만 돌아요(순서는 아래 두 겹 반복과 같음) [2026-12-16]
		_bx.resize(N * 8)
		_pts.resize(N * 4)
		for i in N:
			var b = free[i]
			var k := i * 8
			_bx[k] = b.x0; _bx[k + 1] = b.x1; _bx[k + 2] = b.y0; _bx[k + 3] = b.y1; _bx[k + 4] = b.bead; _bx[k + 5] = b.cx; _bx[k + 6] = b.cy; _bx[k + 7] = b.w
			k = i * 4
			_pts[k] = b.x; _pts[k + 1] = b.y; _pts[k + 2] = b.px; _pts[k + 3] = b.py
		var cand: PackedInt32Array = nat.bead_begin(_pts, _bx, near, pop_max, fric)
		_pts.clear()
		var done := -1      # 이 숫자는 합치기로 정해져서(break) 나머지 쌍은 안 봄
		for c in range(0, cand.size(), 2):
			var ii := cand[c]
			if ii == done:
				continue
			var a = free[ii]
			var b = free[cand[c + 1]]
			if a.flag or b.flag or (a.rest and b.rest):
				continue
			if _contact(core, a, b, a.bead, b.bead, last, ii, cand[c + 1]):
				done = ii
		var o: Array = nat.bead_end()
		for c in range(0, o.size(), 5):
			var b = free[o[c]]
			b.x = o[c + 1]; b.y = o[c + 2]; b.px = o[c + 3]; b.py = o[c + 4]
		return
	for ii in N:
		var a = free[ii]
		if a.flag:
			continue
		var ra: float = a.bead      # = rb(a), solve 첫머리에서 넣어 둔 값
		for jj in range(ii + 1, N):
			var b = free[jj]
			if b.flag or a.flag:
				continue
			if a.rest and b.rest:
				continue
			var rbb: float = b.bead
			var m := ra + rbb
			if a.x1 + m < b.x0 or b.x1 + m < a.x0 or a.y1 + m < b.y0 or b.y1 + m < a.y0:
				continue
			if _contact(core, a, b, ra, rbb, last):
				break


## 상자가 가까운 한 쌍 → true 면 a 의 나머지 쌍은 그만 봄(합치기로 정해짐)
## ia·ib = C++ 에 올린 번호(bead_begin ~ bead_end 사이, 이때 a.x 등은 옛 값이라 여기서 읽으면 안 돼요) · -1 이면 GDScript
func _contact(core, a, b, ra: float, rbb: float, last: bool, ia := -1, ib := -1) -> bool:
	if not _loose.is_empty() and _loose.has(_key(a, b)):
		return false      # 떼는 중인 짝은 서로 안 부딪혀요 (_unstick)
	if a.rest != b.rest:
		var mover = b if a.rest else a
		if mover.spd > core.WAKE_SPD or mover.launch:
			if ia >= 0:
				nat.bead_wake(ia if a.rest else ib)      # 이전 자리도 C++ 쪽에서 같이 (_wake 가 a.px = a.x 로 하는 것)
			core._wake(a if a.rest else b)
	var wa: float = 0.0 if a.rest else a.w * _punch(a)
	var wb: float = 0.0 if b.rest else b.w * _punch(b)
	if wa + wb <= 0.0:
		return false
	var res: int = nat.bead_hit(ia, ib, wa / (wa + wb), wb / (wa + wb)) if ia >= 0 else _pair(a, b, ra, rbb, wa / (wa + wb), wb / (wa + wb))
	# 받침: 구슬이 다른 몸 「안쪽」까지 들어가 버리면(합쳐져 커진 몸이 겹쳐 생기는 경우 등) 둘레 구슬과 멀어서 위 검사로는 못 찾아요
	# → 마지막 회차에만 예전 「점이 몸 안에 있나」 검사로 바깥 둘레까지 밀어내요(드묾·몸 상자가 겹칠 때만)
	# [2026-12-16 끊김] 이 검사는 무거워서(점마다 다각형 검사) 붙어 있는 모든 쌍에 매번 하면 꽉 찬 판에서 느려져요
	# → 두 몸의 상자가 「깊이」 겹칠 때만(가로·세로 모두 작은 쪽 지름의 0.3 넘게), 그리고 서브스텝 두 번에 한 번만
	var ovx: float = minf(a.x1, b.x1) - maxf(a.x0, b.x0)
	var ovy: float = minf(a.y1, b.y1) - maxf(a.y0, b.y0)
	var dlim: float = deep_k * minf(a.r * a.s, b.r * b.s)
	if last and ovx > dlim and ovy > dlim and (core.tick + a.id + b.id) % 2 == 0 and ia >= 0:
		var hb: int = nat.bead_deep(ia, ib, (1 if a.launch else 0) | (2 if a.launch_up else 0) | (8 if a.rest else 0) \
			| (16 if b.launch else 0) | (32 if b.launch_up else 0) | (128 if b.rest else 0))
		if hb & 4:
			a.touch = true
		if hb & 8:
			b.touch = true
		if hb & 16:
			a.hit = true
		if hb & 32:
			b.hit = true
		if hb & 3:
			_note_deep(core, a, b)
		if (hb & 3) and res == 0:
			res = 2
	elif last and ovx > dlim and ovy > dlim and (core.tick + a.id + b.id) % 2 == 0:
		var sax: PackedFloat64Array = a.x.duplicate(); var say: PackedFloat64Array = a.y.duplicate()
		var sbx: PackedFloat64Array = b.x.duplicate(); var sby: PackedFloat64Array = b.y.duplicate()
		var h1: bool = core.points_into(a, b, true)
		var h2: bool = core.points_into(b, a, true)
		if h1 or h2:      # 몸 안에서 꺼낸 건 자리만 옮김 (속도로 남기면 퍽 튀어 나가요)
			_shift_prev(a, sax, say)
			_shift_prev(b, sbx, sby)
		if h1 or h2:
			_note_deep(core, a, b)
		if (h1 or h2) and res == 0:
			res = 2
	if res == 0:
		return false
	if res == 1:      # 가까이만 (밀지 않음) — 같은 숫자면 합치기 판정만
		if core._note_touch(a, b):
			return true
		return false
	a.touch = true; b.touch = true; a.hit = true; b.hit = true
	if last:
		var up = a if a.cy < b.cy else b
		var low = b if up == a else a
		low.load_next += up.r * up.r + up.load * 0.6
	if core._note_touch(a, b):
		return true
	return false


## 점을 옮긴 만큼 이전 자리(px·py)도 옮겨, 옮긴 게 속도로 남지 않게
func _shift_prev(b, ox: PackedFloat64Array, oy: PackedFloat64Array) -> void:
	var px: PackedFloat64Array = b.px
	var py: PackedFloat64Array = b.py
	var x: PackedFloat64Array = b.x
	var y: PackedFloat64Array = b.y
	for i in b.n:
		px[i] += x[i] - ox[i]; py[i] += y[i] - oy[i]
	b.px = px; b.py = py


## 막 던진 숫자는 잠깐 묵직하게(밀리는 몫을 줄임) → 세게 던지면 쌓인 숫자 사이를 비집고 들어가요 (sobosuba 소개 「launch fast to push and squeeze through tight gaps」)
## 살살 던지면(느리면) 거의 1 이라 옆 숫자를 안 건드려요. 던진 지 punch_t 초가 지나면 1
func _punch(b) -> float:
	if punch >= 1.0 or not fresh(b):
		return 1.0
	var k: float = clampf(pow(b.pow, 1.5) * 1.15, 0.0, 1.0) * (1.0 if b.fly else 1.0 - (b.age - b.fly_end) / punch_t)      # 당긴 세기(화살 길이)에 따라 — 살살이면 거의 0
	return 1.0 - (1.0 - punch) * k


## 막 던진 숫자인가: 나는 중이거나 닿은 지 punch_t 초 안 (천천히 던지기가 꺼져 있으면 fly_end 0 = 던진 때부터)
func fresh(b) -> bool:
	return b.shot > 0 and (b.fly or b.age - b.fly_end < punch_t)


## 두 몸의 구슬 쌍을 모두 보고 밀어냄 → 0 안 닿음 · 1 가까이만(합치기 판정 거리 안) · 2 닿아서 밀어냄
func _pair(a, b, ra: float, rbb: float, fa: float, fb: float, nr := -1.0) -> int:
	if nat:
		_pq[0] = ra; _pq[1] = rbb; _pq[2] = fa; _pq[3] = fb; _pq[4] = near if nr < 0.0 else nr; _pq[5] = pop_max; _pq[6] = fric
		_pq[7] = a.cx; _pq[8] = a.cy; _pq[9] = b.cx; _pq[10] = b.cy
		_pq[11] = a.x0; _pq[12] = a.x1; _pq[13] = a.y0; _pq[14] = a.y1; _pq[15] = b.x0; _pq[16] = b.x1; _pq[17] = b.y0; _pq[18] = b.y1
		var o: Array = nat.bead_pair(a.x, a.y, a.px, a.py, b.x, b.y, b.px, b.py, _pq)
		if o.size() > 1:
			a.x = o[1]; a.y = o[2]; a.px = o[3]; a.py = o[4]; b.x = o[5]; b.y = o[6]; b.px = o[7]; b.py = o[8]
		return o[0]
	var ax: PackedFloat64Array = a.x
	var ay: PackedFloat64Array = a.y
	var bx: PackedFloat64Array = b.x
	var by: PackedFloat64Array = b.y
	var apx: PackedFloat64Array = a.px
	var apy: PackedFloat64Array = a.py
	var bpx: PackedFloat64Array = b.px
	var bpy: PackedFloat64Array = b.py
	a.x = PackedFloat64Array(); a.y = PackedFloat64Array(); b.x = PackedFloat64Array(); b.y = PackedFloat64Array()
	var dmin := ra + rbb
	var d2min := dmin * dmin
	var dn := dmin * (near if nr < 0.0 else nr)
	var d2n := dn * dn
	var x0: float = b.x0 - dn
	var x1: float = b.x1 + dn
	var y0: float = b.y0 - dn
	var y1: float = b.y1 + dn
	var hit := 0
	var n: int = a.n
	var m: int = b.n
	# b 의 구슬 중 a 근처(a 의 상자 + 닿는 거리)에 있는 것만 골라 둬요 (옆으로 닿을 땐 몇 개뿐)
	var ax0: float = a.x0 - dn
	var ax1: float = a.x1 + dn
	var ay0: float = a.y0 - dn
	var ay1: float = a.y1 + dn
	var jl := PackedInt32Array()
	for j in m:
		var qx := bx[j]
		var qy := by[j]
		if qx >= ax0 and qx <= ax1 and qy >= ay0 and qy <= ay1:
			jl.append(j)
	if jl.is_empty():
		a.x = ax; a.y = ay; b.x = bx; b.y = by
		return 0
	for i in n:
		var X := ax[i]
		var Y := ay[i]
		if X < x0 or X > x1 or Y < y0 or Y > y1:
			continue
		for j in jl:
			var dx := X - bx[j]
			var dy := Y - by[j]
			var d2 := dx * dx + dy * dy
			if d2 >= d2min:
				if d2 < d2n and hit == 0:
					hit = 1
				continue
			hit = 2
			var d := sqrt(d2)
			var nx: float
			var ny: float
			if d < 1e-4:
				nx = a.cx - b.cx; ny = a.cy - b.cy
				var l := sqrt(nx * nx + ny * ny)
				if l < 1e-4:
					nx = 0.0; ny = -1.0
				else:
					nx /= l; ny /= l
				d = 0.0
			else:
				nx = dx / d; ny = dy / d
			var pen := dmin - d
			ax[i] += nx * pen * fa; ay[i] += ny * pen * fa
			bx[j] -= nx * pen * fb; by[j] -= ny * pen * fb
			if pen > pop_max:      # 깊은 겹침: 넘친 만큼은 이전 자리도 같이 옮겨 속도가 안 생기게
				var ex := pen - pop_max
				apx[i] += nx * ex * fa; apy[i] += ny * ex * fa
				bpx[j] -= nx * ex * fb; bpy[j] -= ny * ex * fb
			# 닿은 면 미끄럼 줄이기 (이번 스텝 상대 이동의 접선 성분)
			if fric > 0.0:
				var rx := (ax[i] - apx[i]) - (bx[j] - bpx[j])
				var ry := (ay[i] - apy[i]) - (by[j] - bpy[j])
				var tn := rx * -ny + ry * nx
				var f := tn * fric
				ax[i] -= -ny * f * fa; ay[i] -= nx * f * fa
				bx[j] += -ny * f * fb; by[j] += nx * f * fb
			X = ax[i]; Y = ay[i]
	a.x = ax; a.y = ay; b.x = bx; b.y = by
	a.px = apx; a.py = apy; b.px = bpx; b.py = bpy
	return hit
