extends RefCounted
## 각성·레벨 업 축하 카드 (피그마 09 「08 · 레벨 업!」 145:169, 스위치 data/features.json `lvup_card`)
## 도감 상세에서 각성하기 / 레벨 업을 누르면 예전엔 화면 아래 알림 한 줄만 떴어요.
## 이제 그 몰랑이를 가운데 크게 + 뒤로 도는 빛살 · 떨어지는 색종이 + 「Lv.1 → Lv.2」 알약 + 새 능력 줄 + 확인.
## 확인·X 는 모두 그 몰랑이의 도감 상세로 돌아가요(다음 레벨 업을 바로 이어서 할 수 있게).
## 도감 PNG와 빛살·색종이를 별도 레이어로 표시해요.
## 쓰는 법(home_menus.open_dex_detail): if LvupCard.on(): LvupCard.open(main, t, 이전_레벨, func(): 돌아갈_창())

const MOL := preload("res://scripts/ui/mol.gd")
const A=preload("res://scripts/ui/social_art.gd")
const GC := preload("res://scripts/game_core.gd")


static func on() -> bool:
	return Save.feat("lvup_card", true)


## 뒤로 천천히 도는 금빛 빛살 + 바닥 빛 고리
class Rays extends Control:
	var t := 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(d: float) -> void:
		t += d
		queue_redraw()
	func _draw() -> void:
		var c := size / 2
		var r := minf(size.x, size.y) * 0.62
		var n := 14
		for i in n:
			var a := t * 0.35 + TAU * i / n
			var w := TAU / n * 0.32
			var pts := PackedVector2Array([c, c + Vector2.from_angle(a - w) * r, c + Vector2.from_angle(a + w) * r])
			var light:=Color(1.0,.81,.35,.81 if i%2==0 else .53)
			var edge:=Color(1.0,.81,.35,0)
			draw_polygon(pts,PackedColorArray([light,edge,edge]))
		for k in 12:      # 가운데 부드러운 빛
			draw_circle(c, r * (0.86 - k * 0.055), Color(1.0, 0.9, 0.55, 0.048))
		# 바닥 빛 고리 (피그마: 몰랑이 아래 금빛 타원)
		var base := Rect2(c.x - r * 0.62, c.y + r * 0.42, r * 1.24, r * 0.26)
		draw_set_transform(Vector2(c.x, base.get_center().y), 0, Vector2(1.0, 0.21))
		draw_arc(Vector2.ZERO, r * 0.62, 0, TAU, 48, Color(1.0, 0.78, 0.36, 0.85), 10.0, true)
		draw_circle(Vector2.ZERO, r * 0.58, Color(1.0, 0.85, 0.5, 0.22))
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


## 위에서 팔랑팔랑 떨어지는 색종이 (카드를 연 뒤 약 2.4초, 그 뒤 반짝이만)
class Confetti extends Control:
	var bits: Array = []
	var t := 0.0
	const COLS := [Color("#FF8FB8"), Color("#7EF0C8"), Color("#FFD36B"), Color("#8FC7FF"), Color("#C9A8FF")]
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 26:
			bits.append({"x": rng.randf(), "y": -rng.randf() * 0.6, "v": rng.randf_range(0.22, 0.42),
				"rot": rng.randf() * TAU, "spin": rng.randf_range(-4.0, 4.0), "c": COLS[i % COLS.size()],
				"w": rng.randf_range(10, 16), "sway": rng.randf() * TAU})
	func _process(d: float) -> void:
		t += d
		for b in bits:
			b["y"] += b["v"] * d
			b["rot"] += b["spin"] * d
		queue_redraw()
	func _draw() -> void:
		for b in bits:
			var y: float = b["y"]
			if y < -0.05 or y > 1.05:
				continue
			var p := Vector2((b["x"] + sin(t * 2.0 + b["sway"]) * 0.03) * size.x, y * size.y)
			var a := clampf((1.05 - y) * 4.0, 0.0, 1.0)
			var w: float = b["w"]
			draw_set_transform(p, b["rot"], Vector2(1.0, absf(cos(t * 3.0 + b["sway"])) * 0.7 + 0.3))
			draw_rect(Rect2(-w / 2, -w * 0.3, w, w * 0.6), Color(b["c"], a))
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		for k in 6:      # 반짝이 별 (늘)
			var q := Vector2(size.x * (0.12 + 0.15 * k), size.y * (0.2 + 0.5 * fmod(k * 0.37, 1.0)))
			var s := 6.0 + 4.0 * (0.5 + 0.5 * sin(t * 3.0 + k * 1.7))
			var col := Color(1, 0.95, 0.7, 0.85)
			draw_line(q - Vector2(s, 0), q + Vector2(s, 0), col, 2.5, true)
			draw_line(q - Vector2(0, s), q + Vector2(0, s), col, 2.5, true)


## t: 숫자 몰랑이 단계 · lv0: 올리기 전 레벨(0 = 각성 전) · back: 확인·X 를 누르면 부를 것
static func open(main: Node, t: int, lv0: int, back := Callable()) -> void:
	var menus = main.get("menus")
	if menus == null:
		return
	var lv1 := lv0 + 1
	var t_open := Time.get_ticks_msec()
	# 두 번 터치 막기: 각성하기 버튼과 확인이 같은 자리라, 열자마자 들어온 두 번째 터치로 카드가 바로 닫히던 것 (0.45초 동안 무시)
	var leave := func():
		if Time.get_ticks_msec() - t_open < 450:
			return
		if back.is_valid():
			back.call()
		else:
			menus.close_sheet()
	var c:=A.popup(menus,leave)
	A.laurels(c,46,130)
	A.label(c,"각성!" if lv0==0 else "레벨 업!",176,32,288,103,62)
	var stage:=Control.new()
	A.place(c,stage,13,129,614,382)
	stage.clip_contents=true
	A.place(stage,Rays.new(),0,0,614,382)
	var icon:=A.pic(stage,A.D.texture("t:%d"%t),136,40,342,305)
	A.place(stage,Confetti.new(),0,0,614,382)
	icon.pivot_offset=icon.size*.5
	icon.scale=Vector2.ONE*.42
	icon.create_tween().tween_property(icon,"scale",Vector2.ONE,.37).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var pill:=A.panel(c,80,518,480,96,48)
	A.label(pill,"각성 전" if lv0==0 else "Lv.%d"%lv0,18,0,167,96,43)
	A.label(pill,"→",186,0,90,96,53,A.MINT)
	A.label(pill,"Lv.%d"%lv1,275,0,183,96,57,A.MINT)
	var info:=Save.mol_abil_text(t,lv1)
	if lv0==0 and Save.feat("species_reveal",true) and not Save.species(t).is_empty():
		info=GC.num_text(t)+" · "+str(Save.species(t).animal)+" · "+info
	A.label(c,info+"  ·  하루 젤리 +"+Save.farm_day_text(t,lv1),33,619,574,66,24,A.GOLD)
	A.button(c,"확인",55,693,530,114,leave,true,50)
