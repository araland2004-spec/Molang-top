extends PanelContainer
## 결과 카드 「데려오기」 바 — 이 판에서 만든 만큼 차오르는 걸 보여 줘요 (스위치 meet_grow) [사용자 결정 2026-12-16]
## 아직 안 데려온 숫자 중 이 판에서 찬 것만, 다 찬 것 → 많이 찬 순서로 넷까지.

const PopArt := preload("res://scripts/ui/social_art.gd")
const GC := preload("res://scripts/game_core.gd")


static func make(made: Dictionary) -> Control:
	var list := []
	for t in made:
		if t < Save.DEX_FROM or t > Save.DEX_TO or Save.mol_lv(t) > 0:
			continue
		var need := maxi(1, Save.mol_need(t, 0))
		var n := int(Save.dex().get(str(t), {}).get("n", 0))
		list.append({"t": t, "need": need, "n": n, "from": maxi(0, n - int(made[t])), "k": minf(1.0, float(n) / need)})
	if list.is_empty():
		return null
	list.sort_custom(func(a, b): return a["k"] > b["k"] if not is_equal_approx(a["k"], b["k"]) else a["t"] < b["t"])
	var me = load("res://scripts/ui/meet_row.gd").new()
	me.name = "MeetRow"
	me._build(list.slice(0, 4),list.filter(func(r): return r["k"]>=1.0).size())
	return me


var _fills := []      # 카드가 보일 때 차오르기 시작 (전면 광고 뒤에 나와도 보이게)


func _process(_dt: float) -> void:
	if is_visible_in_tree() and not _fills.is_empty():
		for f in _fills: f.call()
		_fills = []


func _build(list: Array,total:int) -> void:
	PopArt.frame(self, Vector2(18, 12), 40)
	custom_minimum_size = Vector2(548, 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(h)
	if total>4:
		list.resize(3)
	for i in list.size():
		var r: Dictionary = list[i]
		var v := VBoxContainer.new()
		v.custom_minimum_size.x = 118
		v.add_theme_constant_override("separation", 3)
		h.add_child(v)
		var full: bool = r["k"] >= 1.0
		var pic := PopArt.D.pic("t:%d" % r["t"], 0, 66)
		if not full: pic.modulate = Color(0.55, 0.5, 0.8)
		v.add_child(pic)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.max_value = 1.0
		bar.step = 0.0
		bar.custom_minimum_size.y = 20
		bar.value = minf(1.0, float(r["from"]) / r["need"])
		bar.add_theme_stylebox_override("background", Mol.sb(Color("#c7d5e4"), Color("#ecf2fa"), 10, Vector2.ZERO, 2))
		bar.add_theme_stylebox_override("fill", Mol.sb(Color("#ffd75a") if full else Color("#10c9ac"), Color("#fff0b8") if full else Color("#baffef"), 10, Vector2.ZERO, 1))
		v.add_child(bar)
		v.add_child(PopArt.D.caption("데려와요!" if full else "%s  %d/%d" % [GC.num_text(r["t"]), r["n"], r["need"]], 20, Mol.AMBER if full else Color("#e9e2ff")))
		_fills.append(func():
			var tw := bar.create_tween()
			tw.tween_interval(0.35 + i * 0.16)
			tw.tween_property(bar, "value", float(r["k"]), 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT))

	if total>4:
		var more := PopArt.D.caption("+%d마리\n함께 영입" % (total-3),23)
		more.custom_minimum_size.x=118
		h.add_child(more)
