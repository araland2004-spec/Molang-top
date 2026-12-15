extends RefCounted
## 홈 광고 아이콘 두 개 (퀘스트 버튼 아래) — [사용자 요청 2026-12-16], 스위치 data/features.json `ad_icons`
##   · 광고 보상: 누르면 보상형 광고(Save.monet.rewarded — 지금은 테스트 흐름) → 젤리. 하루 economy.json ad_reward.per_day 번.
##     광고 제거를 샀으면 광고 없이 바로 받아요.
##   · 광고 제거: 누르면 상점 「패키지」 탭(광고 제거 결제 줄)으로. 이미 샀으면 숨겨요.
## 그림은 코드로 그려요(둥근 보라 판 + AD 글자 + 선물 / 금지선). 저장 키 ad_rw {day, n} (없으면 오늘 0번).

const UI := preload("res://scripts/ui/jelly.gd")
const X0 := 648.0      # shared_top(842 폭) 기준 — 퀘스트 버튼(570~826) 아래 오른쪽
const Y0 := 256.0
const SZ := 82.0
const GAP := 10.0


class Icon extends Control:
	var kind := "reward"      # reward | remove
	var left := 0
	var font: Font
	func _draw() -> void:
		var c := size / 2
		var r := minf(size.x, size.y) / 2 - 2
		draw_circle(c + Vector2(0, 3), r, Color(0.08, 0.05, 0.22, 0.45))
		draw_circle(c, r, Color("#6f56d8") if kind == "reward" else Color("#4a3f86"))
		draw_arc(c, r - 1.5, 0, TAU, 48, Color(1, 1, 1, 0.85), 3.0, true)
		var fs := int(size.y * 0.3)
		var txt := "AD"
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if kind == "reward":
			# 위: AD · 아래: 작은 선물 상자
			draw_string(font, c + Vector2(-w / 2, -r * 0.12), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
			var g := Rect2(c + Vector2(-r * 0.3, r * 0.1), Vector2(r * 0.6, r * 0.42))
			draw_rect(g, Color("#ffd35a"))
			draw_rect(Rect2(g.position + Vector2(-r * 0.05, -r * 0.1), Vector2(r * 0.7, r * 0.14)), Color("#ffe58c"))
			draw_rect(Rect2(g.position + Vector2(g.size.x / 2 - r * 0.06, -r * 0.1), Vector2(r * 0.12, g.size.y + r * 0.1)), Color("#ff6b8a"))
		else:
			draw_string(font, c + Vector2(-w / 2, fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.9))
			draw_line(c + Vector2(-r * 0.6, r * 0.6), c + Vector2(r * 0.6, -r * 0.6), Color("#ff5a7a"), 5.0, true)
		if kind == "reward" and left > 0:
			var bc := Vector2(size.x - 13, 13)
			draw_circle(bc, 13, Color("#ff506c"))
			draw_arc(bc, 13, 0, TAU, 24, Color.WHITE, 2.0, true)
			var t2 := str(left)
			var w2 := font.get_string_size(t2, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			draw_string(font, bc + Vector2(-w2 / 2, 6.5), t2, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)


var main
var reward: Button
var remove: Button
var reward_ic: Icon
var _busy := false


static func on() -> bool:
	return Save.feat("ad_icons", true)


func build(m, parent: Control) -> void:
	main = m
	var font: Font = load("res://assets/fonts/NotoSansKR-Medium-ui.otf")
	reward = UI.hit(parent, "광고 보고 젤리 받기", X0, Y0, SZ, SZ, _on_reward)
	reward_ic = Icon.new(); reward_ic.kind = "reward"; reward_ic.font = font
	reward_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(reward, reward_ic, 0, 0, SZ, SZ)
	remove = UI.hit(parent, "광고 제거", X0 + SZ + GAP, Y0, SZ, SZ, _on_remove)
	var ri := Icon.new(); ri.kind = "remove"; ri.font = font
	ri.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(remove, ri, 0, 0, SZ, SZ)
	if not Save.monet.changed.is_connected(refresh):
		Save.monet.changed.connect(refresh)
	refresh()


## 홈(tab == "")에서만 보여요
func show_for(tab: String) -> void:
	var home: bool = tab == ""
	if is_instance_valid(reward): reward.visible = home
	if is_instance_valid(remove): remove.visible = home and not Save.monet.has_no_ads()
	if home: refresh()      # 켜 둔 채 날이 바뀌면 남은 횟수가 어제 값으로 흐리게 남던 것 [2026-12-16 03시]


func refresh() -> void:
	if not is_instance_valid(reward):
		return
	var left: int = Save.ad_reward_left()
	reward_ic.left = left
	reward_ic.modulate = Color.WHITE if left > 0 else Color(1, 1, 1, 0.45)
	reward_ic.queue_redraw()
	remove.visible = reward.visible and not Save.monet.has_no_ads()
	if Save.monet.has_no_ads():      # 제거 아이콘이 없으면 보상 아이콘을 오른쪽 끝으로
		reward.position.x = X0 + SZ + GAP


func _on_reward() -> void:
	if _busy:
		return
	if Save.ad_reward_left() <= 0:
		main._toast("오늘 광고 보상을 다 받았어요 · 내일 다시 와요")
		return
	_busy = true
	Save.monet.rewarded(func(ok: bool):
		_busy = false
		if not ok:
			main._toast("광고를 불러오지 못했어요")
			return
		var j: int = Save.take_ad_reward()
		if j > 0:
			main._toast("광고 보상 · 젤리 +%d (오늘 %d번 남음)" % [j, Save.ad_reward_left()])
		refresh())


func _on_remove() -> void:
	main.shop_tab = "pack"
	main._open_shop()
