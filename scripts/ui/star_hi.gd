extends RefCounted
## 별빛 인사 다음 단계 — 별빛 → 무지개 → 은하수 (스위치 data/features.json `star_steps`) [자동 결정 2026-12-20 03시]
## 다 키운 뒤 젤리가 쌓이기만 하던 것 → 단짝을 꾸미는 긴 목표. 꾸미기뿐이라 젤리 수입·판·랭킹은 안 바뀌어요.
## 값: economy.json growth.memory_price(별빛) · memory_steps(무지개, 은하수). 저장: pal_stars(별빛, 예전 그대로) + pal_sky {친구: 1 무지개 · 2 은하수}
## 무지개: 톡 누르면 일곱 빛깔 별이 두 겹으로. 은하수: 세 겹 + 단짝으로 두면 곁에 늘 작은 별이 맴돌아요(단짝 셋까지만이라 그리기 +3).

const A := preload("res://scripts/ui/social_art.gd")
const DArt := preload("res://scripts/ui/dex_art.gd")
const Parts := preload("res://scripts/ui/mol_parts.gd")
const NAMES := ["", "별빛 인사", "무지개 인사", "은하수 인사"]
const LINES := ["", "이 친구를 톡 누르면 별빛이 피어나요", "톡 누르면 무지갯빛 별이 두 겹으로 피어나요", "은하수가 피어나고, 단짝일 땐 별이 늘 맴돌아요"]
const COUNT := [0, 8, 14, 24]      # 톡 누를 때 별 수


static func _gp():      # grow_pick.gd 도 이 파일을 미리 불러서, 여기서는 쓸 때 불러요
	return load("res://scripts/ui/grow_pick.gd")


static func on() -> bool:
	return Save.feat("star_steps", false)


static func color(lv: int, i: int, n: int) -> Color:
	if lv <= 1:
		return Color("#ffdc76")
	if lv == 2:
		return Color.from_hsv(float(i) / n * 2.0 - floorf(float(i) / n * 2.0), 0.72, 1.0)
	return [Color("#8f6bff"), Color("#4fb8ff"), Color("#ffc93c"), Color("#ff8fd0")][i % 4]


## 별 i 가 가는 자리 (몸 반지름 배수): 단계마다 고리가 한 겹씩
static func spot(lv: int, i: int) -> Vector3:
	var ring := i % maxi(1, lv)
	var per := int(COUNT[lv]) / maxi(1, lv)
	var a := TAU * (i / maxi(1, lv)) / per + ring * 0.4
	var far := 1.6 + 0.35 * ring
	return Vector3(cos(a) * far, 2.1 + 0.45 * sin(a * 3.0) + 0.5 * ring, sin(a) * far)


## 네 갈래 별 조각 (늘 카메라를 봄). 모양은 하나를 같이 써요
static var _mesh: ArrayMesh
static func star_mesh() -> ArrayMesh:
	if _mesh == null:
		var v := PackedVector3Array()
		for q in 8:
			for at in [Vector2.ZERO, _tip(q + 1), _tip(q)]:
				v.append(Vector3(at.x, at.y, 0))
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		_mesh = ArrayMesh.new()
		_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _mesh


static func _tip(q: int) -> Vector2:
	return Vector2.from_angle(TAU * q / 8.0) * (1.0 if q % 2 == 0 else 0.4)


static func mat(col: Color, particles := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES if particles else BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_color = col
	return m


## 은하수: 단짝 곁에 늘 맴도는 작은 별 (그리기 하나)
static func orbit(p: Node3D, r: float) -> CPUParticles3D:
	var c: CPUParticles3D = Parts.sparkles(p, r)
	c.amount = 8
	c.lifetime = 2.2
	c.mesh = star_mesh()
	c.material_override = mat(Color("#8f6bff"), true)
	c.scale_amount_min = r * 0.1
	c.scale_amount_max = r * 0.2
	return c


## 단짝 줄 아래 버튼 하나: 다음 단계 또는 「다 꾸몄어요」
static func row(menus, k) -> Button:
	var lv: int = Save.star_lv(k)
	var price: int = Save.star_price(k)
	var txt := "%s · 다 꾸몄어요" % NAMES[lv]
	if price > 0:
		txt = "%s%s  ·  젤리 %s" % [NAMES[lv + 1], " 꾸미기" if lv == 0 else "로 키우기", menus.main._comma(price)]
	var b: Button = DArt.button(txt, false, 68, 24)
	b.disabled = price <= 0
	b.name = "StarRow"
	return b


## 단짝 탭 아래: 다른 친구들에게도 (스위치 star_all). 인사를 배운 수 + 다음 친구 버튼 [자동 결정 2026-12-20 04시]
## 단짝만 꾸밀 수 있으면 친구 하나에 2만 1천이 끝이라, 다 키운 뒤 젤리가 다시 쌓였어요 (밸런스-기준 12-20 04시)
static func others(menus, v: VBoxContainer) -> void:
	if not on() or not Save.feat("star_all", false) or not Save.Revive.done():
		return
	var all: Array = _gp()._friends().filter(func(k): return Save.friend_lv(k) > 0)
	var got := all.filter(func(k): return Save.star_lv(k) > 0).size()
	v.add_child(DArt.caption("인사를 배운 친구   %d / %d" % [got, all.size()], 30))
	var p := _cheap(all.filter(func(k): return not Save.pal_keys().has(k) and Save.star_ok(k)))
	if p.is_empty():
		v.add_child(DArt.caption("Lv.%d까지 키운 친구는 단짝이 아니어도 배울 수 있어요" % Save.MOL_LV_MAX, 23))
		return
	var b: Button = _gp()._btn(p, "%s에게 %s  ·  젤리 %s  ›" % [_gp().name_of(p["who"]), p["star"], menus.main._comma(p["cost"])], 88, 26)
	b.name = "StarNext"
	b.pressed.connect(func(): confirm(menus, p["who"]))
	v.add_child(b)


## 사는 창: 그림 둘레에 별이 도는 미리 보기 + 세 단계 표시. back = 닫거나 산 뒤 돌아갈 곳 (없으면 단짝 탭)
static func confirm(menus, k, back := Callable()) -> void:
	if not back.is_valid(): back = menus.open_dex.bind("pals")
	var lv: int = Save.star_lv(k) + 1
	var price: int = Save.star_price(k)
	if price <= 0:
		return
	var c: Control = A.popup(menus, back, 640)
	A.label(c, NAMES[lv], 50, 30, 540, 78, 46)
	var p := Preview.new()
	p.lv = lv
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	A.place(c, p, 20, 108, 600, 220)
	A.pic(c, DArt.texture(Save.Story.key_of(k)), 220, 138, 200, 162)
	A.label(c, "   ".join([1, 2, 3].map(func(i): return ("● " if i <= lv else "○ ") + str(NAMES[i]).trim_suffix(" 인사"))), 20, 330, 600, 44, 26, A.GOLD)
	A.label(c, LINES[lv], 20, 378, 600, 52, 27)
	var pal: bool = Save.pal_keys().has(k)
	A.label(c, "한 번 구매하면 단짝을 바꿔도 남아요" if pal else "%s 배워요 · 한 번 구매하면 늘 남아요" % Mol.josa(_gp().name_of(k), "이", "가"), 20, 430, 600, 44, 24)
	var b: Button = A.button(c, "젤리 %s개로 구매" % menus.main._comma(price), 52, 486, 536, 96, func():
		if is_instance_valid(menus.sheet) and menus.sheet.is_ancestor_of(c) and Save.star_lv(k) == lv - 1 and Save.buy_stars(k):
			back.call()
			menus.rest_sheet()
			menus.main.toast_top("%s 배웠어요! %s" % [Mol.josa(NAMES[lv], "을", "를"), "만나기를 눌러 보세요" if pal else "섬에서 톡 눌러 보세요"]), true, 32)
	b.name = "StarBuy"
	b.disabled = int(Save.d["jelly"]) < price
	if b.disabled:
		b.modulate.a = 0.55
		A.label(c, "젤리 %s개만 더 모으면 돼요" % menus.main._comma(price - int(Save.d["jelly"])), 20, 586, 600, 36, 23, A.GOLD)


## 다 키웠을 때 결과 카드·도감 추천: 단짝의 다음 인사 중 가장 싼 것, 단짝이 다 배웠으면 다른 친구 (없으면 {})
static func pick() -> Dictionary:
	if not on() or not Save.Revive.done():
		return {}
	var p := _cheap(Save.pal_keys())
	return p if not p.is_empty() or not Save.feat("star_all", false) else _cheap(_gp()._friends().filter(func(k): return Save.star_ok(k)))


static func _cheap(ks: Array) -> Dictionary:
	var best := {}
	for k in ks:
		var c: int = Save.star_price(k)
		if c > 0 and (best.is_empty() or c < int(best["cost"])):
			var have := int(Save.d["jelly"])
			best = {"k": "@star:" + Save.Story.key_of(k), "who": k, "star": NAMES[Save.star_lv(k) + 1], "cost": c, "ok": have >= c, "more": maxi(0, c - have)}
	return best


class Preview extends Control:
	var lv := 1
	var t := 0.0
	func _process(d: float) -> void:
		t += d
		queue_redraw()
	func _draw() -> void:
		var S = load("res://scripts/ui/star_hi.gd")
		var n: int = S.COUNT[lv]
		for i in n:
			var ring := i % lv
			var a := TAU * (i / lv) / float(n / lv) + ring * 0.4 + t * (0.5 if ring % 2 == 0 else -0.35)
			var at := size * 0.5 + Vector2(cos(a) * (150 + 42 * ring), sin(a) * (84 + 8 * ring))
			var s := 9.0 + 3.0 * sin(t * 3.0 + i)
			var col: Color = S.color(lv, i, n)
			var pts := PackedVector2Array()
			for q in 8:
				pts.append(at + Vector2.from_angle(TAU * q / 8.0) * (s if q % 2 == 0 else s * 0.4))
			draw_colored_polygon(pts, col)
			pts.append(pts[0])
			draw_polyline(pts, Color("#6a4fb0", 0.55), 1.5, true)
