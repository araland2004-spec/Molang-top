extends Control
## 아이템 튜토리얼 [사용자 요청 2026-12-08] — 스위치 data/features.json `item_tutorial`
## 아이템이 열린 뒤 처음 하는 판에서: ① 「새 아이템」 창(선물) → ② 판에 숫자가 쌓이면 화면이 어두워지고
## 손가락이 아이템 칸을 가리킴(그 칸만 눌려요, 이 한 번은 공짜) → ③ 아이템마다 이어지는 한 동작(뿅망치: 숫자 누르기,
## ×2 별: 던지기) → ④ 한 줄 설명 뒤 끝. 본 아이템은 Save.d["tut_items"] 에 적어 다시 안 떠요.
## 글로만 설명하던 예전 안내 창(guides 의 undo·hammer·tilt·x2)은 지웠어요.
const UI = preload("res://scripts/ui/jelly.gd")
const ORDER := ["shake", "hammer", "tilt", "undo", "x2"]
const INFO := {
	"shake": ["판을 흔들어 숫자들의 자리를 바꾸고\n잠든(흐린) 숫자를 깨워요.", "흔들기를 눌러 보세요!", "흔들흔들! 막혔을 때 써 보세요"],
	"hammer": ["걸리적거리는 숫자 하나를\n뿅! 하고 지워요.", "뿅망치를 눌러 보세요!", "뿅! 숫자 하나가 사라졌어요"],
	"tilt": ["8초 동안 판을 기울여\n숫자들을 한쪽으로 굴려요.", "기울이기를 눌러 보세요!", "폰을 기울이거나 ◀ ▶ 를 눌러 굴려요"],
	"undo": ["방금 던진 게 마음에 안 들면\n던지기 전으로 돌아가요.", "되돌리기를 눌러 보세요!", "던지기 전으로 돌아왔어요 · 횟수도 그대로!"],
	"x2": ["별이 된 숫자는 어떤 숫자와 닿아도\n합쳐져서 두 배가 돼요.", "×2 별을 눌러 보세요!", "별이 닿은 숫자가 두 배로!"],
}
enum { OFF, WAIT_INTRO, INTRO, WAIT_BOARD, POINT, TARGET, THROW, MSG }

var game
var k := ""
var state := OFF
var t := 0.0
var msg_t := 0.0
var left0 := 0
var idle_t := 0.0
var shot0 := 0
var intro: Control
var hole := Rect2()
var bubble := ""


func setup(g) -> void:
	game = g
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


## 판을 멈추고 다른 입력을 막는 중인가 (game_screen 이 물어봐요)
func blocking() -> bool:
	return state == INTRO or state == POINT or state == TARGET


func active() -> bool:
	return state != OFF


## 새 판을 시작할 때마다: 이번 판에서 가르칠 아이템을 골라요(없으면 꺼짐)
func arm() -> void:
	_end(false)
	if not Save.feat("item_tutorial", true) or str(Save.d.get("onb", "")) != "done":
		return
	var c = game.core
	if c.mode == "daily":
		return
	for id in ORDER:
		if Save.tut_seen(id):
			continue
		var open: bool = (c.stage_idx + 1 >= int(c.item_at[id])) if c.mode == "stage" else Save.endless_open(id)
		if open:
			k = id
			state = WAIT_INTRO
			left0 = int(c.get(k + "_left"))
			shot0 = c.shot_no
			return


func _end(seen: bool) -> void:
	if seen and k != "":
		Save.tut_mark(k)
	if is_instance_valid(intro):
		intro.queue_free()
	intro = null
	state = OFF
	k = ""
	bubble = ""
	hole = Rect2()
	mouse_filter = MOUSE_FILTER_IGNORE
	queue_redraw()


func _board_ready() -> bool:
	var c = game.core
	if c.over or c.clear_t > 0 or game.dragging or c.sel != null or c.busy > 0:
		return false
	var n := 0
	for b in c.blobs:
		if b.row:
			continue
		if b.lane or b.age < 0.8:
			return false      # 방금 던진 숫자가 아직 날아가는 중
		n += 1
	# 대기줄 목표 단계는 판에 숫자가 잘 안 쌓여요 → 몇 번 던진 뒤면 시작
	match k:
		"undo": return c.undo_snap != null
		"hammer": return n >= 3 or (n >= 1 and (c.shot_no - shot0) >= 4)
		"x2": return n >= 2 or (c.shot_no - shot0) >= 3
	return n >= 3 or (c.shot_no - shot0) >= 4


## game_screen._process 가 매 프레임 불러요 (일시정지 창이 떠 있을 땐 안 불러요)
func tick(dt: float) -> void:
	if state == OFF:
		return
	t += dt
	var c = game.core
	if c.over or game.card.visible or game.menu.visible:
		if state != WAIT_INTRO:
			_end(state == MSG or state == THROW)
		return
	match state:
		WAIT_INTRO:
			if not game.guide.visible and game.mission_t <= 0:
				_show_intro()
		WAIT_BOARD:
			if int(c.get(k + "_left")) < left0 or (k == "hammer" and c.hammer_armed) or (k == "x2" and c.x2_armed) or (k == "tilt" and c.tilt_t > 0):
				_end(true)      # 혼자 먼저 써 봤으면 가르칠 게 없어요
				return
			idle_t = idle_t + dt if _board_ready() else 0.0
			if idle_t > 0.45:
				_start_point()
		POINT:
			hole = _slot_rect()
			queue_redraw()
		TARGET:
			hole = game.board_area.get_global_rect()
			hole.position -= global_position
			queue_redraw()
		THROW:
			if not c.x2_armed:
				_say_done()
			queue_redraw()
		MSG:
			msg_t -= dt
			queue_redraw()
			if msg_t <= 0:
				_end(true)


func _show_intro() -> void:
	state = INTRO
	mouse_filter = MOUSE_FILTER_STOP
	var gift := Save.econ_i("item_unlock", "gift", 2)
	# 선물은 아이템마다 한 번만: 「본 아이템」(tut_items)은 끝까지 따라 해야 적히는데, 선물은 창이 뜰 때 넣어서
	# 다시 시작·홈·앱 닫기로 튜토리얼을 끝내지 않으면 다음 판에 창이 또 뜨며 선물이 또 들어갔어요(누를 때마다 +2).
	# 준 아이템은 Save.d["tut_gift"] 에 적어 둬요 (없으면 빈 목록 — 예전 저장 그대로)
	var given = Save.d.get("tut_gift", [])
	if not (given is Array):
		given = []
	if given.has(k):
		gift = 0
	intro = Control.new()
	add_child(intro)
	intro.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	intro.mouse_filter = MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color("#070421", 0.72)
	intro.add_child(dim)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.mouse_filter = MOUSE_FILTER_IGNORE
	var p := Control.new()
	UI.place(intro, p, 0, 0, 412, 915)
	var align := func():
		var s: float = minf(size.x / 412.0, size.y / 915.0)
		p.scale = Vector2.ONE * s
		p.position = size / 2 - Vector2(206, 457.5) * s
	align.call()
	intro.resized.connect(align)
	var box := UI.panel(p, "새 아이템", 420)
	UI.art(box, k, 105, 50, 141, 117)
	UI.label(box, game.ITEM_NAMES[k], 12, 168, 326, 44, 32)
	UI.label(box, INFO[k][0], 12, 212, 326, 66, 20, Color("#e6e0ff"))
	if gift > 0:
		UI.label(box, "선물 %d개를 가방에 넣었어요" % gift, 12, 282, 326, 30, 18, Color("#ffdc9d"))
		Save.d["bag"][k] = Save.bag_count(k) + gift
		given.append(k)
		Save.d["tut_gift"] = given
		Save.save()
		var c = game.core
		if c.mode == "endless":      # 무한 모드는 판을 시작할 때 가방을 세어 둬서, 지금 넣은 선물도 이 판 개수에 더해요 (목표 달성 보상과 같은 방식)
			c.daily_left[k] = int(c.daily_left.get(k, 0)) + gift
			c.set(k + "_left", int(c.get(k + "_left")) + gift)
			game._paint_items()
	UI.action(box, "써 볼게요!", "mint", 33, 338, 284, 54, _intro_ok)
	Snd.sfx("ui_reward")
	Save.buzz(30)


func _intro_ok() -> void:
	if state != INTRO:
		return
	if is_instance_valid(intro):
		intro.queue_free()
	intro = null
	state = WAIT_BOARD
	idle_t = 0.0
	mouse_filter = MOUSE_FILTER_IGNORE
	game.input_guard = 0.18
	left0 = int(game.core.get(k + "_left"))
	bubble = ""
	queue_redraw()


func _slot_rect() -> Rect2:
	var b: Control = game.hud.slots[k][0]
	var r := b.get_global_rect()
	r.position -= global_position
	return r.grow(4)


func _start_point() -> void:
	var c = game.core
	# 이 한 번은 공짜: 한 번 더 넣어 줘요 (무한 모드는 mol_extra 로 — _spend 가 하루 무료·가방을 안 건드려요)
	c.set(k + "_left", int(c.get(k + "_left")) + 1)
	if c.mode == "endless":
		game.mol_extra[k] = int(game.mol_extra.get(k, 0)) + 1
		c.daily_left[k] = int(c.daily_left.get(k, 0)) + 1
	c.tilt_btn = 0
	game.hud.refresh_items()
	state = POINT
	t = 0.0
	bubble = INFO[k][1]
	hole = _slot_rect()
	mouse_filter = MOUSE_FILTER_STOP
	queue_redraw()


func _say_done() -> void:
	state = MSG
	msg_t = 4.0 if k == "tilt" else 2.6
	bubble = INFO[k][2]
	hole = Rect2()
	mouse_filter = MOUSE_FILTER_IGNORE
	game.input_guard = 0.18
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton) or e.button_index != MOUSE_BUTTON_LEFT:
		accept_event()
		return
	accept_event()
	var c = game.core
	if state == POINT:
		if not e.pressed or not hole.has_point(e.position) or t < 0.35:
			return
		game._use_item(k)
		game.toast_t = 0.0      # 말풍선이 같은 말을 해요
		game.toast_lbl.visible = false
		match k:
			"hammer":
				if c.hammer_armed:
					state = TARGET
					t = 0.0
					bubble = "지우고 싶은 숫자를 톡 눌러요"
				else:
					_say_done()
			"x2":
				if c.x2_armed:
					state = THROW
					bubble = "이제 아무 숫자나 던져 보세요!"
					hole = Rect2()
					mouse_filter = MOUSE_FILTER_IGNORE
					game.input_guard = 0.18
				else:
					_say_done()
			_:
				_say_done()
		queue_redraw()
	elif state == TARGET:
		if not e.pressed or t < 0.25:
			return
		game._board_input(e, true)
		if not c.hammer_armed:
			_say_done()


func _draw() -> void:
	if state == OFF or state == INTRO or state == WAIT_INTRO or bubble == "":
		return
	var s: float = minf(size.x / 412.0, size.y / 915.0)
	var has_hole := hole.size.x > 0
	if has_hole:
		var ink := Color("#070421", 0.74)
		draw_rect(Rect2(0, 0, size.x, hole.position.y), ink)
		draw_rect(Rect2(0, hole.end.y, size.x, size.y - hole.end.y), ink)
		draw_rect(Rect2(0, hole.position.y, hole.position.x, hole.size.y), ink)
		draw_rect(Rect2(hole.end.x, hole.position.y, size.x - hole.end.x, hole.size.y), ink)
		var pulse := 0.5 + 0.5 * sin(t * 6.0)
		var ring := StyleBoxFlat.new()
		ring.bg_color = Color(0, 0, 0, 0)
		ring.border_color = Color("#ffe26a", 0.75 + 0.25 * pulse)
		ring.set_border_width_all(int(maxf(3, 4 * s)))
		ring.set_corner_radius_all(int(16 * s))
		draw_style_box(ring, hole.grow(2 + 4 * pulse * s))
	# 말풍선
	var fs := int(clampf(21 * s, 16, 44))
	var ts := UI.FONT.get_multiline_string_size(bubble, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
	var pad := Vector2(22, 14) * s
	var bw := ts.x + pad.x * 2
	var bh := ts.y + pad.y * 2
	var c := Vector2(size.x / 2, size.y * 0.42)
	var hand_len := 112.0 * s
	var down := true
	if has_hole and state == POINT:
		down = hole.get_center().y > size.y * 0.5 or hole.position.y > bh + hand_len + 20
		c.x = hole.get_center().x
		c.y = (hole.position.y - hand_len - bh / 2 - 10 * s) if down else (hole.end.y + hand_len + bh / 2 + 10 * s)
	elif state == TARGET:
		c.y = maxf(bh / 2 + 8, hole.position.y + bh / 2 + 70 * s)
	elif state == THROW or state == MSG:
		c.y = game.board_area.position.y + game.board_area.size.y * 0.42
		c.x = game.board_area.position.x + game.board_area.size.x / 2
	c.x = clampf(c.x, bw / 2 + 8, size.x - bw / 2 - 8)
	c.y = clampf(c.y, bh / 2 + 8, size.y - bh / 2 - 8)
	var a := 1.0 if state != MSG else clampf(msg_t * 2.5, 0, 1)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#fff8e6", a)
	sb.border_color = Color("#8977ec", a)
	sb.set_border_width_all(int(maxf(2, 3 * s)))
	sb.set_corner_radius_all(int(18 * s))
	sb.shadow_color = Color(0, 0, 0, 0.3 * a)
	sb.shadow_size = int(6 * s)
	var br := Rect2(c - Vector2(bw, bh) / 2, Vector2(bw, bh))
	draw_style_box(sb, br)
	draw_multiline_string(UI.FONT, br.position + Vector2(pad.x, pad.y + UI.FONT.get_ascent(fs)), bubble, HORIZONTAL_ALIGNMENT_CENTER, ts.x, fs, -1, Color(UI.INK, a))
	# 손가락 (콕콕 누르는 움직임)
	if has_hole and state == POINT:
		var bob := absf(sin(t * 4.5)) * 16.0 * s
		var tip := Vector2(hole.get_center().x, (hole.position.y - 6 * s - bob) if down else (hole.end.y + 6 * s + bob))
		_hand(tip, 1.0 if down else -1.0, s)


## 손가락: tip 이 손끝. dir 1 = 위에서 아래로 가리킴
func _hand(tip: Vector2, dir: float, s: float) -> void:
	var ol := Color("#302566")
	var skin := Color("#fff4dc")
	var w := 13.0 * s
	var a := tip + Vector2(0, -dir * w)
	var b := tip + Vector2(0, -dir * 46 * s)
	var palm := tip + Vector2(6 * s, -dir * 62 * s)
	for pass_ in 2:
		var col := ol if pass_ == 0 else skin
		var g := 3.0 * s if pass_ == 0 else 0.0
		draw_line(a, b, col, (w + g) * 2)
		draw_circle(a, w + g, col)
		draw_circle(palm, 25 * s + g, col)
		draw_circle(palm + Vector2(-22 * s, dir * 8 * s), 11 * s + g, col)
	draw_arc(a, w * 0.55, 0, TAU, 16, Color("#ffd9a8"), 2.0 * s, true)
