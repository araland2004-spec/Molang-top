extends Node
## 창 뒤 정리 (스위치 data/features.json `back_tidy`) [자동 결정 2026-12-19 05시]
## 12-18 낮 개편으로 창 뒤를 어둡게 하는 막이 없어져서, 창 가장자리에 홈·판의 글자(「젤리 모으는 중」·「무한 모드」·점수·「잠김」)가
## 반쯤 잘려 비쳐 보였어요. 막을 다시 깔지 않고, 떠 있는 창과 겹치는 줄만 창이 떠 있는 동안 옅어졌다가 닫으면 돌아와요.
## 겹치지 않는 줄(위 젤리 칸·아래 탭)은 그대로예요. 누르기는 원래 창이 다 막고 있어서 안 바뀌어요.
## 쓰는 법: BackTidy.attach(main 또는 game_screen) 한 번. 저장 키 없음.

const FADE := 7.0      # 1초에 바뀌는 투명도 (약 0.14초)

var host: Node
var game := false
var _a := {}           # 지금 숨기는 중인 것: instance id → 투명도
var _tuck := {}        # 이번에 숨길 것: instance id → 노드
var _wait := 0.0
var _pop_id := 0
var _age := 0.0


static func attach(h: Node, in_game := false) -> void:
	if not h.get_node("/root/Save").feat("back_tidy", true):
		return
	var t = new()
	t.name = "BackTidy"
	t.host = h
	t.game = in_game
	h.add_child(t)


## 지금 떠 있는 창들, 맨 위가 먼저 (페이지는 빼요 — 홈 줄이 원래 안 보임)
func _popups() -> Array:
	var all: Array = []
	if game:
		all = [host.hud.modal, host.guide, host.card]
	else:
		all = [host.stage_pop, host.menus.sheet if host.menus and host.menus.page_tab == "" else null]
	return all.filter(func(o): return is_instance_valid(o) and not o.is_queued_for_deletion() and o.visible)


## 같이 사라질 묶음들 — 한 줄에서 하나만 사라지면 어색해서 줄 단위로
func _groups() -> Array:
	var out: Array = []
	if game:
		out.append([host.hud.header])
		out.append(host.hud.slots.values().map(func(s): return s[0]))
		if is_instance_valid(host.hud.modal):      # 결과 카드 위에 「최고 기록!」 창이 겹쳐 뜨는 동안 뒤 카드도 쉬어요
			out.append([host.card.get_child(0)])
		return out
	var home = host.island_home
	if home == null or home.v2 == null:
		return out
	var v2 = home.v2
	var top: Array = [v2.revive_card, v2.tracker, v2.tr_dot]
	if home.ads:
		top.append_array([home.ads.reward, home.ads.remove])
	out.append(top)
	out.append([v2.bubble])
	out.append([host.shared_dock])      # 폴드·가로에선 긴 창이 아래 탭까지 내려와요
	if home.nav:
		out.append([home.nav.left, home.nav.right, home.nav.dots])
		out.append([home.nav.name_l])
	return out


func _process(dt: float) -> void:
	var pops := _popups()
	var id: int = pops[0].get_instance_id() if not pops.is_empty() else 0
	if id != _pop_id:
		_pop_id = id
		_age = 0.0
		_wait = 0.0
	_age += dt
	_wait -= dt
	if _wait <= 0.0:
		_wait = 0.1 if _age < 0.8 else 0.4      # 창이 자리 잡는 동안은 자주, 그 뒤엔 가끔
		_scan(pops)
	for k in _tuck:
		if not _a.has(k):
			_a[k] = (_tuck[k] as CanvasItem).modulate.a if is_instance_valid(_tuck[k]) else 1.0      # 말풍선 때 이미 숨은 아래 탭이 깜빡이지 않게
	for k in _a.keys():
		var n = instance_from_id(k)
		if not is_instance_valid(n):
			_a.erase(k)
			continue
		_a[k] = move_toward(_a[k], 0.0 if _tuck.has(k) else 1.0, dt * FADE)
		(n as CanvasItem).modulate.a = _a[k]
		n.set_meta("tucked", true)
		if _a[k] >= 1.0:
			n.remove_meta("tucked")
			_a.erase(k)


func _scan(pops: Array) -> void:
	_tuck.clear()
	var r := Rect2()
	for p in pops:
		var q := _solid(p, get_viewport().get_visible_rect())
		if q.size != Vector2.ZERO:
			r = q if r.size == Vector2.ZERO else r.merge(q)
	if r.size == Vector2.ZERO:
		return
	r = r.grow(8.0)      # 판 테두리·그림자 몫
	for g in _groups():
		var live: Array = g.filter(func(n): return is_instance_valid(n) and n.is_visible_in_tree())
		if live.any(func(n): return _hit(n, r)):
			for n in live:
				_tuck[n.get_instance_id()] = n


func _hit(n: Control, r: Rect2) -> bool:
	if _rect(n).size.x > 1.0 and _rect(n).intersects(r):
		return true
	return game and n == host.hud.header and n.get_children().any(func(c): return c is Control and c.visible and _rect(c).intersects(r))


static func _rect(c: Control) -> Rect2:
	var xf := c.get_global_transform_with_canvas()
	return Rect2(xf.origin, xf.basis_xform(c.size))


## 창에서 실제로 그려지는 판·그림·버튼을 모두 감싼 네모 (화면을 다 덮는 투명 막은 빼요)
static func _solid(n: Node, scr: Rect2) -> Rect2:
	var out := Rect2()
	for c in n.get_children():
		if not (c is Control) or not c.visible:
			continue
		var r := _rect(c)
		var full := r.size.x >= scr.size.x * 0.99 and r.size.y >= scr.size.y * 0.95
		var sub := Rect2()
		if not full and (c is Panel or c is PanelContainer or c is TextureRect or c is ColorRect or c is NinePatchRect or c is BaseButton):
			sub = r
		else:
			sub = _solid(c, scr)
		if sub.size != Vector2.ZERO:
			out = sub if out.size == Vector2.ZERO else out.merge(sub)
	return out
