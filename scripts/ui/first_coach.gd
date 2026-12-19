extends CanvasLayer
## 처음 30분 손가락 안내 (로드맵 F7, 스위치 first_coach) [자동 결정 2026-12-11 03시]
## 지금 퀘스트(save.gd QUESTS)를 하려면 어디를 눌러야 하는지, 그 버튼 위에서 통통 뛰는 화살표 + 짧은 글로 가리켜요.
##   홈 → 아래 탭 「플레이」/「상점」/「도감」 · 플레이 고르기 창 → 스테이지/무한/오늘의 판 카드 · 입장 창 → 입장/도전 버튼 · 상점 → 상자 1개
##   섬에 젤리가 처음 모였으면(농장 받기 0번) 홈의 「젤리 받기」 버튼을 먼저.
## 저장 키를 새로 쓰지 않아요: 퀘스트 번호(d.quest)와 횟수(d.cnt.farm)만 보고, 앞의 퀘스트 6개(각성하기까지)를 받으면 다시 안 떠요.
## 가리킬 버튼은 set_meta("coach", 이름) 으로 표시해 둬요 (main.gd 아래 탭·입장 창·상점 상자, home_v2.gd 플레이 고르기·젤리 받기).
## 마우스·터치는 전부 통과(그리기만 해요).

const MOL = preload("res://scripts/ui/mol.gd")

## 퀘스트 종류 → 찾을 버튼 이름 (앞에 있을수록 먼저: 창 안 버튼 → 창을 여는 버튼)
const KEYS := {
	"prog": ["stage_go", "stage", "play"],
	"endless": ["endless", "play"],
	"dex": ["endless", "play"],
	"daily": ["daily_go", "daily", "play"],
	"box": ["box", "shop"],
	"awake": ["dex"],
	"farm": ["farm"],
	"revive": ["pour", "revive"],
}
const TEXT := {
	"play": "여기서 게임 시작!",
	"stage": "스테이지부터 해 봐요",
	"stage_go": "눌러서 입장!",
	"endless": "무한 모드로!",
	"daily": "오늘의 판으로!",
	"daily_go": "눌러서 도전!",
	"shop": "상점에서 상자 열기",
	"box": "상자 1개 열어 봐요",
	"dex": "도감에서 데려오기",
	"farm": "모인 젤리 받기!",
	"revive": "젤리로 섬 살리기",
	"pour": "눌러서 젤리 붓기!",
}
const QUEST_LAST := 6      # 퀘스트 0~5(스테이지 5 · 무한 1 · 상자 1 · 오늘의 판 1 · 도감 6 · 각성 1)까지만 [자동 결정]
const FARM_LAST := 12      # 「젤리 받기」 안내는 퀘스트 12번 전까지(그 뒤엔 다 아는 걸로)

var main
var draw: Control
var target: Control
var key := ""
var modal := false      # 창(입장 창·시트·페이지) 안 버튼이면 true — 화살표는 버튼 아래에서 위로, 글 알약 없음(창 글을 가리지 않게)
var _t := 0.0
var _scan := 0.0
var _a := 0.0      # 나타나는 정도 (0~1)


static func on() -> bool:
	var Save = Engine.get_main_loop().root.get_node_or_null("/root/Save")
	return Save != null and Save.feat("first_coach", true)


func setup(m) -> void:
	main = m
	layer = 3      # 홈 위 줄·아래 탭(layer 2) 위, 판 화면엔 없음
	draw = Control.new()
	draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	draw.draw.connect(_paint)
	add_child(draw)


## 지금 가리킬 이름들 (비어 있으면 안 보임)
func _want() -> Array:
	var Save = main.get_node("/root/Save")
	if str(Save.d.get("onb", "")) != "done":
		return []
	var qi: int = Save.quest_idx()
	var out: Array = []
	var cnt: Dictionary = Save.d.get("cnt", {}) if Save.d.get("cnt") is Dictionary else {}
	if qi < FARM_LAST and int(cnt.get("farm", 0)) == 0 and Save.farm_rate() > 0 and Save.farm_pending() > 0:
		out.append("farm")
	if qi < QUEST_LAST and not Save.quest_ready():
		var q: Dictionary = Save.quest_cur()
		if not q.is_empty():
			out.append_array(KEYS.get(str(q["kind"]), []))
	return out


## 지금 맨 위 창(입장 창 > 시트·페이지 > 홈)에서 이름이 맞고 화면에 보이는 버튼 찾기
func _find(want: Array) -> Array:
	modal = false
	if want.is_empty() or main.input_guard > 0.0 or main.focusing:      # 성장·분화 장면 동안은 안 가리켜요
		return [null, ""]
	var roots: Array = []
	if is_instance_valid(main.stage_pop):
		roots = [main.stage_pop]
		modal = true
	elif main.menus and is_instance_valid(main.menus.sheet):
		roots = [main.menus.sheet]
		modal = true
	else:
		roots = [main.shared_dock]
		if main.island_home and main.island_home.v2:
			roots.append(main.island_home.v2)
	var found := {}
	for r in roots:
		_collect(r, found)
	for k in want:
		if found.has(k):
			return [found[k], k]
	return [null, ""]


func _collect(n: Node, found: Dictionary) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible:
		return
	if n is Control and n.has_meta("coach"):
		var k := str(n.get_meta("coach"))
		if not found.has(k) and _on_screen(n):
			found[k] = n
	for c in n.get_children():
		_collect(c, found)


func _on_screen(c: Control) -> bool:
	if not c.is_visible_in_tree() or (c is BaseButton and (c as BaseButton).disabled):
		return false
	var r := _screen_rect(c)
	if r.size.x < 4 or r.size.y < 4:
		return false
	var ctr := r.get_center()
	if not draw.get_rect().has_point(ctr):
		return false
	var p := c.get_parent()
	while p:      # 스크롤 안에 있으면 보이는 칸 안에 있을 때만
		if p is ScrollContainer and not _screen_rect(p).has_point(ctr):
			return false
		p = p.get_parent()
	return true


func _screen_rect(c: Control) -> Rect2:
	var xf := c.get_global_transform_with_canvas()
	return Rect2(xf.origin, xf.basis_xform(c.size))


func _process(dt: float) -> void:
	_t += dt
	_scan -= dt
	if _scan <= 0.0:
		_scan = 0.2
		var r := _find(_want())
		if r[0] != target:
			_a = 0.0
		target = r[0]
		key = r[1]
	var show := is_instance_valid(target) and _on_screen(target) and not _toast_near()
	_lift(show)
	_hide_name(show)
	_a = move_toward(_a, 1.0 if show else 0.0, dt * 4.0)
	draw.queue_redraw()


## 「젤리 받기」를 위에서 가리키면 화살표가 바로 위 섬 이름 글자를 덮어요 → 그동안 이름을 쉬어요 (12-20 QA)
func _hide_name(show: bool) -> void:
	var nav = main.island_home.nav if main.island_home else null
	if nav == null or not is_instance_valid(nav.name_l):
		return
	var on: bool = show and not modal and key == "farm" and _screen_rect(target).get_center().y > draw.size.y * 0.35
	if on and not nav.name_l.has_meta("coached"):
		nav.name_l.set_meta("coached", true)
	elif not on and nav.name_l.has_meta("coached"):
		nav.name_l.remove_meta("coached")


## 아래 탭을 가리킬 때 화살표·글 알약이 바로 위 「젤리 모으는 중」 칸의 글을 덮었어요 → 그만큼 칸이 위로 비켜요
## (스위치 coach_lift) [자동 결정 2026-12-19 05시]
func _lift(show: bool) -> void:
	var v2 = main.island_home.v2 if main.island_home else null
	if v2 == null:
		return
	var want := 0.0
	if show and not modal and is_instance_valid(v2.bubble) and v2.bubble.is_visible_in_tree() and main.shared_dock.is_ancestor_of(target) and main.get_node("/root/Save").feat("coach_lift", true):
		var k := clampf(draw.size.x / 720.0, 0.75, 1.15)
		var h := 34 * k * 1.2
		var ph := _pill_size(TEXT.get(key, ""), k).y
		var top := _screen_rect(target).position.y - 17 * k - h * 0.5 - maxf(h, ph) * 0.5      # 통통 튀는 7 까지
		var b := _screen_rect(v2.bubble)
		want = clampf(b.end.y + v2._lift + 6 * k - top, 0.0, 90.0 * k)
	v2.lift_to = want


## 위쪽 버튼 바로 아래에 알림이 떠 있으면 그동안 안내를 쉬어요 (글 알약이 알림 글을 덮던 것, 12-19)
func _toast_near() -> bool:
	if main.toast_t <= 0.0 or not is_instance_valid(main.toast_label) or not main.toast_label.visible:
		return false
	var r := _screen_rect(target)
	var t := _screen_rect(main.toast_label)
	return t.position.y >= r.end.y - 2.0 and t.position.y - r.end.y < 110.0 * clampf(draw.size.x / 720.0, 0.75, 1.15)


func _paint() -> void:
	if _a <= 0.01 or not is_instance_valid(target):
		return
	var r := _screen_rect(target)
	var k := clampf(draw.size.x / 720.0, 0.75, 1.15)
	var ctr := r.get_center()
	var a := _a
	# 버튼 둘레 반짝이는 테두리 (두 겹, 바깥으로 퍼짐)
	var pulse := fmod(_t * 0.9, 1.0)
	var rr := r.grow(6 * k + pulse * 14 * k)
	_round_rect(rr, 22 * k, Color(MOL.MINT, (1.0 - pulse) * 0.8 * a), 4 * k)
	_round_rect(r.grow(5 * k), 20 * k, Color(1, 1, 1, 0.9 * a), 3 * k)
	# 화살표: 버튼 위(아래 탭·아래쪽 버튼) 또는 아래(창 안 버튼)에서 통통
	var up := ctr.y > draw.size.y * 0.35 and not modal      # true = 버튼 위에서 아래로 가리킴 (창 안은 아래에서 위로)
	var bob := absf(sin(_t * 4.2)) * (7 if up else 14) * k      # 아래 탭 위에선 조금만 튀어요 — 바로 위 섬 이름(「중층 · 연구소」)을 덮지 않게
	var w := 30 * k
	var h := 34 * k
	var tail := 1.2 if up else 1.5      # 화살표 꼬리 길이 (h 의 배수) — 짧게 해서 버튼 위 글을 덜 가려요
	# [자동 결정 2026-12-11 05시] 화면 위쪽 버튼(섬 「젤리 받기」)은 아래에서 가리키면 화살표·글 알약이
	# 버튼 바로 아래 글 줄(모으는 중 · 시간당 N)을 가려서 → 옆에서 가리키고 글 알약은 아래 글 줄들 밑으로 (스위치 coach_side, 끄면 예전)
	var side: bool = not up and not modal and main.get_node("/root/Save").feat("coach_side", true)
	if side:
		_paint_side(r, ctr, k, a, bob, w, h, tail)
		return
	var below := r.end.y
	if not up and target.has_meta("coach_under"):      # coach_side 를 끈 때: 버튼 바로 아래 글 줄(「모으는 중」)이 있으면 그 아래에서 가리켜 글을 가리지 않게 (야간 QA PR qa/2026-12-11)
		var u = target.get_meta("coach_under")
		if is_instance_valid(u) and u is Control and (u as Control).is_visible_in_tree():
			below = maxf(below, _screen_rect(u).end.y)
	var tip := Vector2(ctr.x, (r.position.y - 10 * k - bob) if up else (below + 10 * k + bob))
	var dir := 1.0 if up else -1.0      # 화살표 꼬리 방향(위 = -y)
	var pts := PackedVector2Array([tip, tip + Vector2(-w, -h * dir), tip + Vector2(-w * 0.38, -h * dir),
		tip + Vector2(-w * 0.38, -h * tail * dir), tip + Vector2(w * 0.38, -h * tail * dir), tip + Vector2(w * 0.38, -h * dir), tip + Vector2(w, -h * dir)])
	_arrow(pts, k, a)
	# 글 알약: 화살표 옆(오른쪽, 자리가 없으면 왼쪽)에 화살표 가운데 높이로 — 위에 쌓지 않아 창 안 글을 덜 가려요
	var txt: String = TEXT.get(key, "")
	if txt == "" or modal:
		return
	var ps := _pill_size(txt, k)
	var my := tip.y - h * tail * 0.5 * dir
	var px := tip.x + w + 8 * k
	if px + ps.x > draw.size.x - 10 * k:
		px = tip.x - w - 8 * k - ps.x
	px = clampf(px, 10 * k, draw.size.x - ps.x - 10 * k)
	_pill(Rect2(Vector2(px, my - ps.y * 0.5), ps), txt, k, a)


## 옆에서 가리키기: 화살표는 버튼 오른쪽(자리가 없으면 왼쪽)에서 버튼 쪽으로 통통, 글 알약은 버튼 아래 홈 글 줄을 피해 그 밑에
func _paint_side(r: Rect2, ctr: Vector2, k: float, a: float, bob: float, w: float, h: float, tail: float) -> void:
	var need := 10 * k + h * tail + 14 * k + 10 * k
	var sx := 1.0      # 1 = 오른쪽에서 왼쪽을 가리킴
	if r.end.x + need > draw.size.x and r.position.x - need >= 0.0:
		sx = -1.0
	elif r.end.x + need > draw.size.x and draw.size.x - r.end.x < r.position.x:
		sx = -1.0
	if main.get_node("/root/Save").feat("coach_dodge", true):      # 옆자리에 다른 버튼이 있으면(큰 목표 칸 옆 광고 선물) 버튼 아래 빈 곳에서 [자동 결정 2026-12-18 05시]
		var reach := need + 4 * k      # 통통 튀는 거리까지 넣은 화살표 길이
		var ar := Rect2(r.end.x if sx > 0 else r.position.x - reach, ctr.y - w, reach, w * 2)
		var p0 := _pill_size(TEXT.get(key, ""), k)
		var pq := Rect2(Vector2(clampf(ctr.x - p0.x * 0.5, 10 * k, draw.size.x - p0.x - 10 * k), r.end.y + 12 * k), p0)      # 글 알약이 다른 줄에 밀려 멀리 떨어질 때도
		if (_hits(ar) or _hits(pq)) and _paint_under(r, k, a, bob, w, h):
			return
	var tip := Vector2((r.end.x + 10 * k + bob) if sx > 0 else (r.position.x - 10 * k - bob), ctr.y)
	var pts := PackedVector2Array([tip, tip + Vector2(h * sx, -w), tip + Vector2(h * sx, -w * 0.38),
		tip + Vector2(h * tail * sx, -w * 0.38), tip + Vector2(h * tail * sx, w * 0.38), tip + Vector2(h * sx, w * 0.38), tip + Vector2(h * sx, w)])
	_arrow(pts, k, a)
	var txt: String = TEXT.get(key, "")
	if txt == "":
		return
	var ps := _pill_size(txt, k)
	var pr := Rect2(Vector2(clampf(ctr.x - ps.x * 0.5, 10 * k, draw.size.x - ps.x - 10 * k), r.end.y + 12 * k), ps)
	pr = _below_blocks(pr, k)
	if is_instance_valid(main.birth_card) and _screen_rect(main.birth_card).intersects(pr):      # 탄생 창이 같은 자리에 떠 있는 동안은 글 알약을 쉬어요 [2026-12-17 야간 QA]
		return
	_pill(pr, txt, k, a)


## 홈의 다른 버튼·글 줄(작은 것)과 겹치나
func _hits(q: Rect2) -> bool:
	var scr := draw.size.x * draw.size.y
	var bs: Array = main.hud_blocks.duplicate()
	if main.island_home and main.island_home.ads:
		bs.append_array([main.island_home.ads.reward, main.island_home.ads.remove])
	for b in bs:
		if not is_instance_valid(b) or b == target or not b.is_visible_in_tree() or b.is_ancestor_of(target) or target.is_ancestor_of(b):
			continue
		var br := _screen_rect(b)
		if br.size.x * br.size.y <= scr * 0.2 and br.intersects(q):
			return true
	return false


## 버튼 아래에서 위로 가리키기: 아래쪽 변을 왼쪽부터 훑어 화살표와 글 알약이 다른 것과 안 겹치는 자리를 찾아요. 없으면 false
func _paint_under(r: Rect2, k: float, a: float, bob: float, w: float, h: float) -> bool:
	var txt: String = TEXT.get(key, "")
	var ps := _pill_size(txt, k)
	var ah := h * 1.2
	var y0 := r.end.y + 8 * k
	# 글꼴이 바뀌면 옆 퀘스트 줄이 몇 픽셀 커져요(특수 글자가 한 번 나온 뒤) → 글 알약만 조금씩 더 내려 보며 자리 찾기 [2026-12-18 06시]
	for j in 36:
		var x := lerpf(r.position.x + w + 6 * k, r.end.x - w - 6 * k, (j % 9) / 8.0)
		var pr := Rect2(Vector2(clampf(x - ps.x * 0.5, 10 * k, draw.size.x - ps.x - 10 * k), y0 + ah + (16 + (j / 9) * 10) * k), ps)
		if _hits(Rect2(x - w, y0, w * 2, ah + 8 * k)) or (txt != "" and _hits(pr)):
			continue
		var tip := Vector2(x, y0 + bob * 0.5)
		_arrow(PackedVector2Array([tip, tip + Vector2(-w, h * 0.8), tip + Vector2(-w * 0.38, h * 0.8), tip + Vector2(-w * 0.38, ah),
			tip + Vector2(w * 0.38, ah), tip + Vector2(w * 0.38, h * 0.8), tip + Vector2(w, h * 0.8)]), k, a)
		if txt != "":
			_pill(pr, txt, k, a)
		return true
	return false


## 글 알약이 홈 글 줄·버튼(main.hud_blocks 의 작은 것)과 겹치면 그 밑으로 내려요
func _below_blocks(pr: Rect2, k: float) -> Rect2:
	var scr := draw.size.x * draw.size.y
	for _i in 4:
		var moved := false
		for b in main.hud_blocks + ([main.toast_label] if main.toast_t > 0.0 else []):      # 알림이 떠 있는 동안은 알림 글도 피해요
			if not is_instance_valid(b) or b == target or not b.is_visible_in_tree() or b.is_ancestor_of(target):
				continue
			var br := _screen_rect(b)
			if br.size.x * br.size.y > scr * 0.2:
				continue
			if br.intersects(pr):
				pr.position.y = br.end.y + 8 * k
				moved = true
		if not moved:
			break
	return pr


func _arrow(pts: PackedVector2Array, k: float, a: float) -> void:
	var sh := PackedVector2Array()
	for p in pts:
		sh.append(p + Vector2(0, 4 * k))
	draw.draw_colored_polygon(sh, Color(0.05, 0.02, 0.15, 0.45 * a))
	draw.draw_colored_polygon(pts, Color(MOL.AMBER, a))
	var ol := pts.duplicate()
	ol.append(pts[0])
	draw.draw_polyline(ol, Color(0.24, 0.12, 0.05, a), 3 * k, true)


func _pill_size(txt: String, k: float) -> Vector2:
	var f: Font = MOL.font("b")
	var ts := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(26 * k))
	return Vector2(ts.x + 36 * k, ts.y + 16 * k)


func _pill(pr: Rect2, txt: String, k: float, a: float) -> void:
	var f: Font = MOL.font("b")
	var fs := int(26 * k)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(MOL.Cool.SHEET, a)
	sb.border_color = Color(MOL.AMBER, a)
	sb.set_border_width_all(int(maxf(2.0, 3 * k)))
	sb.set_corner_radius_all(int(pr.size.y * 0.5))
	draw.draw_style_box(sb, pr)
	draw.draw_string(f, Vector2(pr.position.x + 18 * k, pr.position.y + 8 * k + f.get_ascent(fs)), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(MOL.Cool.INK, a))


func _round_rect(r: Rect2, rad: float, col: Color, wd: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = col
	sb.set_border_width_all(int(maxf(1.0, wd)))
	sb.set_corner_radius_all(int(rad))
	sb.anti_aliasing = true
	draw.draw_style_box(sb, r)
