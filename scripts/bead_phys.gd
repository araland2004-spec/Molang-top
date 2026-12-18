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
var skin_out := 0.4      # 둘레가 제 길이보다 늘어날 때 당기는 세기 (줄처럼 안 늘어나야 구슬 사이가 벌어져 파고들지 않아요). skin 은 줄어들 때만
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
## _shape · _walls_light · _pair · _contact 의 식을 바꾸면 molphys.cpp 의 bead_shape1 · bead_walls1 · bead_push · bead_contacts 도 같이 바꿔야 해요.
var nat = null
var _pq2 := PackedFloat64Array()     # bead_open 에 넘기는 값
var _gp := PackedFloat64Array()      # 반원 gauge 2 · press 2
var _pq := PackedFloat64Array()      # bead_pair 에 넘기는 값
var _bx := PackedFloat64Array()      # bead_open 에 넘기는 값 (숫자마다 19개, molphys.cpp 참고)
var _pts := []                       # bead_open 에 넘기는 점들 (숫자마다 x y px py vx vy)

## 낀 짝 떼기 (스위치 features.json `unstick`, 사용자 요청 2026-12-16 「가만히 있을 때 튀는 버그」)
## 작은 숫자가 큰 숫자 속으로 파고든 채 끼면 「깊이 겹침 빼내기」가 밀어내고 구슬 고리가 도로 밀어 넣기를 되풀이해서 팍팍 튀었어요.
## → [끼는 순간 35가지를 10초씩 돌려 비교: 튄 프레임 2,857 → 429] 같은 짝이 stuck_n 번 넘게 빼내지면 그 둘만 잠깐 부딪힘 계산을 바꿔서, 속에 든 점을 가장 가까운 바깥으로 조금씩(stuck_step) 속도 없이 밀어내요(_soft_pair). 다 떨어지면 평소대로.
## 다른 짝과 평소 부딪힘 계산은 그대로예요(낀 적이 없는 판은 예전과 비트까지 같아요).
var unstick := true
var _knots: Array = []     # 둘레가 꼬인 숫자 (이번 서브스텝)
const CUT_AFTER := 10     # 떼기 시작한 지 이 서브스텝(약 0.07초) 뒤에도 깊이 맞물려 있으면 도려내기
var _free: Array = []     # 지금 C++ 에 올라가 있는 숫자들 (같은 순서)
var _mv := {}             # _slide 가 옆으로 옮길 거리
var _vi := PackedFloat64Array()
## ── 겹침 고침 [사용자 요청 2026-12-16 「플레이할 때 여전히 막 겹침」] 스위치 features.json `no_overlap` (끄면 예전 값·예전 계산) ──
## 원인(봇 측정): 오래 가는 겹침의 8할이 「합쳐진 숫자가 제 크기로 옆 숫자 속에 태어난 것」에서 시작. 한번 맞물리면 구슬이 안쪽에서 서로를 붙잡아 안 떨어짐.
## ① 빈자리만큼 작게 태어나 자라기(game_core._room_s) ② 맞물린 짝을 바로 찾아(deep_k·stuck_n) 바깥 점은 제대로 밀고(out_step) 몸째로도 떼기(push_k) ③ iters 3
var fit_merge := false
var vmax := 1400.0         # 최고 속도 (판 단위/초)
var melt := false          # 합쳐질 때 두 몸을 이은 모양 그대로 태어나기 (game_core._melt)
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
	_pq2.resize(18)
	_gp.resize(4)
	_pq.resize(19)


func setup(cfg: Dictionary) -> void:
	iters = int(cfg.get("iters", iters))
	skin = float(cfg.get("skin", skin))
	skin_out = float(cfg.get("skin_out", skin))
	press = float(cfg.get("press", press))
	bead_k = float(cfg.get("bead_k", bead_k))
	fric = float(cfg.get("fric", fric))
	smooth = float(cfg.get("smooth", smooth))
	smooth_air = float(cfg.get("smooth_air", smooth_air))
	fold_at = float(cfg.get("fold_at", fold_at))
	fold_k = float(cfg.get("fold_k", fold_k))
	near = float(cfg.get("near", near))
	vmax = float(cfg.get("vmax", vmax))
	melt = bool(cfg.get("melt", melt))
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
## gv = 숫자 → Vector2(이번 서브스텝에 더할 속도). 있으면 C++ 로 한꺼번에(움직이기까지) 하고 속도 정리는 game_core 가 이어서 finish 로
func solve(core, h: float, gv = null) -> void:
	var free: Array = []
	_mv.clear()
	for b in core.blobs:
		if free_blob(b):
			free.append(b)
			if b.bead <= 0.0:
				_adopt(b)      # 막 판 위로 나온 숫자(던짐·합쳐짐·이어 하기): 그 자리에서 바로 구슬 고리로 (천천히 바꾸면 잠깐 홀쭉해 보였어요)
			b.bead = rb(b)
			if b.entering:      # 가장자리에 걸친 채 던져진 숫자: 속도 없이 안쪽으로 조금씩
				var lo: float = b.bead - b.x0
				var hi: float = b.x1 + b.bead - core.W
				if lo > 0.0 or hi > 0.0:
					_shift(b, minf(lo, 1.5) if lo > 0.0 else -minf(hi, 1.5), 0.0, true)
				else:
					b.entering = false
			if b.lane_v != 0.0:
				var dx := _slide(core, b, h)
				if gv == null: _shift(b, dx, 0.0, false)      # 속도는 자리 차이로 계산돼서, 자리를 옮겨 옆 속도를 맞춰요
				else: _mv[b] = dx
		elif b.bead > 0.0:
			b.bead = 0.0
	if gv != null:
		_solve_nat(core, free, h, gv)
		return
	for it in iters:
		var last: bool = it == iters - 1
		for b in free:
			if b.rest:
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
func _slide(core, b, h: float) -> float:
	b.lane_t += h
	var up: bool = b.min_y < core.shelf_bot
	var at_wall: bool = (b.x0 < b.bead + 3.0) if b.lane_v < 0.0 else (b.x1 > core.W - b.bead - 3.0)
	if (b.lane_t > 0.25 and not up) or (at_wall and b.lane_t > 0.45) or b.lane_t > slide_max:
		b.lane_v = 0.0      # 넓이(af)는 game_core 가 서서히 되돌려요
		return 0.0
	b.af = lerpf(b.af, slide_area, minf(1.0, h * 10.0))
	var mv: Vector2 = core.blob_motion(b)
	return (b.lane_v - mv.x) * (1.0 - exp(-7.0 * h)) * h


## 둘레 점(몸 바깥선)을 구슬 가운데 자리로: 가운데를 기준으로 kq 배 줄여요. 그리는 바깥선은 그대로(점 + 구슬 반지름)
func _adopt(b) -> void:
	b.set_meta("why","adopt"); b.set_meta("wt",0)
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
	# 대기줄 알약은 둘레 점이 모서리에 몰려 있어서 그대로 풀면 별처럼 찌그러져요 → 같은 간격으로 다시 나눠요 (첫 점은 그대로 → 글자 각도 유지)
	var per := 0.0
	var longest := 0.0
	for i in n:
		var d := Vector2(x[(i + 1) % n] - x[i], y[(i + 1) % n] - y[i]).length()
		per += d; longest = maxf(longest, d)
	if longest > per / n * 1.6:
		var ox := x.duplicate()
		var oy := y.duplicate()
		var mx := 0.0
		var my := 0.0
		for i in n:
			mx += x[i] - px[i]; my += y[i] - py[i]
		mx /= n; my /= n
		var e := 0
		var at := 0.0
		for i in n:
			var A := Vector2(ox[e], oy[e])
			var B := Vector2(ox[(e + 1) % n], oy[(e + 1) % n])
			var p := A.lerp(B, at / maxf(1e-6, A.distance_to(B)))
			x[i] = p.x; y[i] = p.y
			px[i] = x[i] - mx; py[i] = y[i] - my
			var left := per / n
			while left > 0.0:
				var l := Vector2(ox[e], oy[e]).distance_to(Vector2(ox[(e + 1) % n], oy[(e + 1) % n])) - at
				if left < l:
					at += left; break
				left -= l; at = 0.0; e = (e + 1) % n
		cx = 0.0; cy = 0.0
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


## solve 의 되풀이를 C++ 로: 판 위 숫자를 한 번만 올려 두고, GDScript 가 꼭 해야 하는 것(대기줄에 닿기 · 합치기 판정 · 낀 짝 떼기)만 꺼내서 해요.
## 계산 식은 아래 GDScript(_shape · _walls_light · _contact)와 같고, 합치기로 정해진 숫자도 그 서브스텝 끝까지는 부딪혀요(GDScript 는 바로 그만 봄)
func _solve_nat(core, free: Array, h: float, gv: Dictionary) -> void:
	var N := free.size()
	_free = free
	if N == 0:
		return
	_pts.resize(N * 6)
	_bx.resize(N * 19)
	for i in N:
		var b = free[i]
		var q := kq(b)
		var k := i * 6
		_pts[k] = b.x; _pts[k + 1] = b.y; _pts[k + 2] = b.px; _pts[k + 3] = b.py; _pts[k + 4] = b.vx; _pts[k + 5] = b.vy
		k = i * 19
		_bx[k] = b.bead; _bx[k + 1] = b.L * b.s * q * slack; _bx[k + 2] = b.A0 * b.s * b.s * b.af * q * q; _bx[k + 3] = b.r * b.s * q
		_bx[k + 4] = b.age; _bx[k + 5] = _smooth(b); _bx[k + 6] = b.w * _punch(b); _bx[k + 7] = b.w
		_bx[k + 8] = (1 if b.rest else 0) | (2 if b.launch else 0) | (4 if b.launch_up else 0) | (8 if b.entering else 0)
		_bx[k + 9] = b.spd; _bx[k + 10] = b.r * b.s; _bx[k + 11] = b.r; _bx[k + 12] = b.load; _bx[k + 13] = b.id
		_bx[k + 14] = -1 if b.rock else (1000 if b.wild else b.t); _bx[k + 15] = b.s
		var g: Vector2 = gv.get(b, Vector2.ZERO)
		_bx[k + 16] = g.x; _bx[k + 17] = g.y; _bx[k + 18] = _mv.get(b, 0.0)
	_pq2[0] = skin; _pq2[1] = skin_out; _pq2[2] = press; _pq2[3] = fold_at; _pq2[4] = fold_k; _pq2[5] = core.W; _pq2[6] = core.H; _pq2[7] = core.chamfer
	_pq2[8] = top_room; _pq2[9] = near; _pq2[10] = pop_max; _pq2[11] = fric; _pq2[12] = deep_k; _pq2[13] = floor_fric; _pq2[14] = core.sensor_y; _pq2[15] = core.WAKE_SPD; _pq2[16] = core.DAMP; _pq2[17] = h
	nat.bead_open(_pts, _bx, _pq2)
	_pts.clear()
	_gp[0] = core.gauge[0]; _gp[1] = core.gauge[1]; _gp[2] = core.press[0]; _gp[3] = core.press[1]
	if core.lane_free:
		for r in core.queue:
			core.bounds(r)
	for it in iters:
		var last: bool = it == iters - 1
		_gp = nat.bead_shapes(last, _gp)
		if core.lane_free:
			var up: PackedInt32Array = nat.bead_near(core.shelf_bot + 16.0)
			if not up.is_empty():
				var top: Array = []
				for i in up:
					_pull(core, i, free[i])
					top.append(free[i])
				_row_contacts(core, top)
				for i in up:
					var b = free[i]
					nat.bead_put(i, b.x, b.y, b.px, b.py, b.rest)
		var skip := PackedInt32Array()
		if not _loose.is_empty():
			for k in _loose:
				var ia := free.find(_loose[k][0])
				var ib := free.find(_loose[k][1])
				if ia >= 0 and ib >= 0:
					skip.append(ia); skip.append(ib)
		var ev: PackedInt32Array = nat.bead_contacts(last, skip)
		for k in range(0, ev.size(), 3):
			var a = free[ev[k]]
			var b = free[ev[k + 1]]
			if a.flag or b.flag:
				continue
			if ev[k + 2] & 2:
				_note_deep(core, a, b)
			if ev[k + 2] & 1:
				core._note_touch(a, b)
		if not _loose.is_empty():
			var ids := {}
			for k in _loose:
				for o in [_loose[k][0], _loose[k][1]]:
					var i := free.find(o)
					if i >= 0: ids[i] = o
			for i in ids: _pull(core, i, ids[i])
			_unstick(core)
			for i in ids: nat.bead_put(i, ids[i].x, ids[i].y, ids[i].px, ids[i].py, ids[i].rest)
	_vi.resize(N)
	for i in N:
		_vi[i] = core.P_VISC * (0.5 if free[i].wob > 0 else 1.0)
	var o: PackedFloat64Array = nat.bead_speed(_gp, _vi)      # 벽 한 번 더 + 속도
	core.gauge[0] = o[N * 10]; core.gauge[1] = o[N * 10 + 1]; core.press[0] = o[N * 10 + 2]; core.press[1] = o[N * 10 + 3]
	for i in N:
		var b = free[i]
		var k := i * 10
		var f := int(o[k])
		if f & 4:      # 쉬다가 부딪혀 깨어남 (core._wake)
			b.rest = false; b.still = 0.0; b.woke = 0.3
		if f & 8: _knots.append(b)
		if f & 1: b.touch = true
		if f & 2: b.hit = true
		b.load_next += o[k + 1]
		b.cx = o[k + 2]; b.cy = o[k + 3]; b.x0 = o[k + 4]; b.x1 = o[k + 5]; b.y0 = o[k + 6]; b.y1 = o[k + 7]; b.min_y = o[k + 6]
		b.mean = Vector2(o[k + 8], o[k + 9])


## game_core 가 숫자마다 정한 [내보낼 평균 속도 x y · 흔들림 남기기 · 최고 속도]로 마무리하고 점들을 돌려받아요
func finish(core, vo: PackedFloat64Array) -> void:
	if _free.is_empty():
		return
	var o: Array = nat.bead_close(vo)
	for i in _free.size():
		var b = _free[i]
		var k := i * 6
		if o[k] != null:
			b.x = o[k]; b.y = o[k + 1]; b.px = o[k + 2]; b.py = o[k + 3]; b.vx = o[k + 4]; b.vy = o[k + 5]
	_free = []
	for b in _knots:
		if not b.dead and not b.flag: core.unknot(b)
	_knots.clear()


## C++ 에 올려 둔 숫자를 잠깐 꺼내 와요
func _pull(core, i: int, b) -> void:
	var o: Array = nat.bead_get(i)
	b.x = o[0]; b.y = o[1]; b.px = o[2]; b.py = o[3]; b.cx = o[4]; b.cy = o[5]
	core.bounds(b)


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
		var c := (d - L) / d * 0.5 * (skin_out if d > L else skin)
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
			# 가장자리에서 막 던진 숫자 뒤로 들어오는 새 숫자: 들어오는 쪽이 잠깐 물러서요
			if a.fly and (r.entering or (r.boing >= 0.0 and r.slow_in and r.boing < 1.0)):
				var left: bool = r.cx < core.W * 0.5
				var pen: float = (r.x1 - (a.x0 - ra)) if left else (a.x1 + ra - r.x0)
				if pen > 0.0 and a.y0 - ra < r.y1 and a.y1 + ra > r.y0:
					_shift(r, -minf(pen, 4.0) if left else minf(pen, 4.0), 0.0, true)
					core.bounds(r)
				if core._note_touch(a, r):
					break
				continue
			# 아래로 던져 막 나가는 숫자: 나는 숫자는 그대로 두고 대기줄 쪽이 옆으로 비켜서요 (스위치 row_wait) [2026-12-18]
			if core.row_wait and a.fly and not a.launch_up and a.lane_v == 0.0:
				var sl: Vector2 = core.band_x(a, r.y0, r.y1)
				if sl.x < sl.y:
					var lft: bool = r.cx < a.cx
					var pn: float = (r.x1 - sl.x) if lft else (sl.y - r.x0)
					if pn > 0.0:
						_shift(r, -minf(pn, 1.5) if lft else minf(pn, 1.5), 0.0, true)
						core.bounds(r)
				if pairs_up(a, r) and _pair(a, r, ra, rr, 0.0, 0.0, 1.0) > 0 and core._note_touch(a, r):
					break
				continue
			# 던져진 숫자 위에서 대기줄 숫자가 합쳐져 커지면: 날던 숫자를 아래로 비켜 줘요 (속도는 그대로)
			if a.fly and not a.launch_up and a.cy > r.cy - 4.0 and a.lane_v == 0.0:
				var deep: float = r.y1 - (a.y0 - ra)
				var side: float = minf(a.x1, r.x1) - maxf(a.x0, r.x0)
				if deep > 0.0 and side > 0.35 * (a.x1 - a.x0):
					_shift(a, 0.0, minf(deep * 0.12, 0.12 if core.row_wait else 1.2), true)      # 살살(한 화면에 약 1) — 1.2 는 한 화면에 10 넘게 툭 튀었어요 [2026-12-18]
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
			var was_touch: bool = a.touch
			var res := _pair(a, r, ra, rr, 1.0, 0.0, 1.0)
			# 아래로 던져 나는 중엔 대기줄에 스친 것을 「닿음」으로 안 쳐요 (빈자리를 메우러 온 옆 숫자에 스치면 천천히 날기가 공중에서 풀려 갑자기 빨라졌음)
			var graze: bool = a.fly and not a.launch_up
			if graze:
				a.touch = was_touch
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
			a.touch = was_touch if graze else true
			r.touch = true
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
	if pairs_up(a, b):
		return      # 합쳐질 사이는 떼지 않아요 (떼는 동안은 부딪힘을 안 봐서 합쳐지지도 못하고 겹친 채 남았어요)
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


## 닿으면 합쳐질 사이인가 (game_core._note_touch 와 같은 조건)
static func pairs_up(a, b) -> bool:
	if a.rock or b.rock or (a.wild and b.wild):
		return false
	return a.wild or b.wild or a.t == b.t


## 이 짝을 지금부터 속도 없이 살살 떼요 (다 떨어지면 저절로 풀림)
func part(a, b, tick: int) -> void:
	if unstick and fit_merge and not pairs_up(a, b):
		_loose[_key(a, b)] = [a, b, tick]


func _unstick(core) -> void:
	for k in _loose.keys():
		var a = _loose[k][0]
		var b = _loose[k][1]
		if a.dead or b.dead or a.flag or b.flag or not free_blob(a) or not free_blob(b) or not core.blobs.has(a) or not core.blobs.has(b):
			_loose.erase(k)
			continue
		for o in [a, b]:
			if o.rest: core._wake(o)
		for o in [a,b]: o.set_meta("why","soft_pair"); o.set_meta("wt",core.tick)
		if _soft_pair(a, b) < 1.0:
			_loose.erase(k)
			continue
		if melt and core.tick - _loose[k][2] > CUT_AFTER and _ad > 0.25 * minf(a.r * a.s, b.r * b.s):      # 살살 밀어서 안 떨어지게 깊이 맞물림 → 겹친 부분을 도려내요
			core.unlap(a if a.r <= b.r else b, b if a.r <= b.r else a)
			_loose[k][2] = core.tick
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
	if nat != null and nat.has_method("separate_rings"):
		var result: Array = nat.separate_rings([a.x, a.y, a.px, a.py, b.x, b.y, b.px, b.py], dmin, fa, stuck_step, out_step, fit_merge)
		if result.size() == 11:
			a.x = result[0]; a.y = result[1]; a.px = result[2]; a.py = result[3]
			b.x = result[4]; b.y = result[5]; b.px = result[6]; b.py = result[7]
			_ax = result[8]; _ad = result[9]
			return _finish_pair(a, b, fa, result[10])
	var P := [[a.x, a.y, a.px, a.py, a.n, fa], [b.x, b.y, b.px, b.py, b.n, 1.0 - fa]]
	var deep := 0.0
	_ax = Vector2.ZERO; _ad = 0.0
	for s in 2:
		var A: Array = P[s]
		var B: Array = P[1 - s]
		var x: PackedFloat64Array = A[0]; var y: PackedFloat64Array = A[1]; var px: PackedFloat64Array = A[2]; var py: PackedFloat64Array = A[3]
		var u: PackedFloat64Array = B[0]; var v: PackedFloat64Array = B[1]; var pu: PackedFloat64Array = B[2]; var pv: PackedFloat64Array = B[3]
		var m: int = B[4]
		# 상대 윤곽 바깥의 먼 점은 모든 변과 비교할 필요가 없어요.
		var left := u[0]; var right := u[0]; var top := v[0]; var bottom := v[0]
		for j in m:
			left = minf(left, u[j]); right = maxf(right, u[j])
			top = minf(top, v[j]); bottom = maxf(bottom, v[j])
		for i in A[4]:
			var X := x[i]
			var Y := y[i]
			if X < left - dmin or X > right + dmin or Y < top - dmin or Y > bottom + dmin:
				continue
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
			for j in [be, b2]:
				left = minf(left, u[j]); right = maxf(right, u[j])
				top = minf(top, v[j]); bottom = maxf(bottom, v[j])
		P[s] = [x, y, px, py, A[4], A[5]]
		P[1 - s] = [u, v, pu, pv, B[4], B[5]]
	a.x = P[0][0]; a.y = P[0][1]; a.px = P[0][2]; a.py = P[0][3]
	b.x = P[1][0]; b.y = P[1][1]; b.px = P[1][2]; b.py = P[1][3]
	return _finish_pair(a, b, fa, deep)


func _finish_pair(a, b, fa: float, deep: float) -> float:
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
func _contact(core, a, b, ra: float, rbb: float, last: bool) -> bool:
	if not _loose.is_empty() and _loose.has(_key(a, b)):
		return false      # 떼는 중인 짝은 서로 안 부딪혀요 (_unstick)
	if a.rest != b.rest:
		var mover = b if a.rest else a
		if mover.spd > core.WAKE_SPD or mover.launch:
			core._wake(a if a.rest else b)
	var wa: float = 0.0 if a.rest else a.w * _punch(a)
	var wb: float = 0.0 if b.rest else b.w * _punch(b)
	if wa + wb <= 0.0:
		return false
	var res: int = _pair(a, b, ra, rbb, wa / (wa + wb), wb / (wa + wb))
	# 받침: 구슬이 다른 몸 「안쪽」까지 들어가 버리면(합쳐져 커진 몸이 겹쳐 생기는 경우 등) 둘레 구슬과 멀어서 위 검사로는 못 찾아요
	# → 마지막 회차에만 예전 「점이 몸 안에 있나」 검사로 바깥 둘레까지 밀어내요(드묾·몸 상자가 겹칠 때만)
	# 무거워서 두 몸의 상자가 「깊이」 겹칠 때만(가로·세로 모두 작은 쪽 반지름의 deep_k 배 넘게)
	var ovx: float = minf(a.x1, b.x1) - maxf(a.x0, b.x0)
	var ovy: float = minf(a.y1, b.y1) - maxf(a.y0, b.y0)
	var dlim: float = deep_k * minf(a.r * a.s, b.r * b.s)
	if last and ovx > dlim and ovy > dlim:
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
