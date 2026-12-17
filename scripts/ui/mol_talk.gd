extends CanvasLayer
## 몰랑이가 직접 하는 말 — 카메라가 다가간 동안 아래에 뜨는 크림색 말풍선(기록 기계의 남색 화면과 구분) [사용자 결정 2026-12-17]
## 쓰는 법: await MolTalk.talk(main, k, lines)      k = 숫자 단계(int) 또는 상자 몰랑이 id(String)
## 누르면 글이 다 나오고, 한 번 더 누르면 다음 줄. 두 줄 이상이면 오른쪽 위 「건너뛰기」.

signal done

const Mol := preload("res://scripts/ui/mol.gd")
const Story := preload("res://scripts/story.gd")
const INK := Color("#3b2a5c")

var main
var _lines: Array = []
var _i := 0
var _over := false
var _tl: Label
var _tw: Tween
var _hint: Label
var _pitch := 700.0
var _col := Color.WHITE


static func talk(m, k, lines: Array) -> void:
	if lines.is_empty() or not is_instance_valid(m):
		return
	var o := new()
	o.main = m
	o._lines = lines
	m.add_child(o)
	o._build(k)
	await o.done


func _build(k) -> void:
	layer = 7
	var S = main.get_node("/root/Save")
	var nm := ""
	if k is String:
		var b: Dictionary = S.box_mol(k)
		nm = str(b.get("n", "몰랑이"))
		_col = Color("#c9b6ff") if str(b.get("col", "")) == "rainbow" else Color(str(b.get("col", "#fff1d6")))
		_pitch = 620.0 + (hash(k) % 9) * 45.0
	else:
		nm = S.mol_label(int(k))
		_col = Color(str(S.species(int(k)).get("fur", "#fff1d6")))
		_pitch = 1080.0 - int(k) * 40.0      # 큰 숫자일수록 낮은 목소리
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	root.gui_input.connect(_tap)
	var vs: Vector2 = main.get_viewport().get_visible_rect().size
	var w := minf(vs.x - 32.0, 688.0)      # 넓은 화면에서도 폰 크기로 가운데
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := Mol.sb(Color("#fffaf0"), _col.lerp(Color("#7a5cc0"), 0.35), 40, Vector2(34, 30), 5)
	st.content_margin_top = 52
	st.shadow_color = Color(0.05, 0.02, 0.15, 0.4)
	st.shadow_size = 18
	st.shadow_offset = Vector2(0, 6)
	box.add_theme_stylebox_override("panel", st)
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = -w * 0.5
	box.offset_right = w * 0.5
	box.offset_bottom = -40
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(box)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 4)
	box.add_child(v)
	_tl = Mol.lbl("", 31, INK, "b")
	_tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tl.custom_minimum_size = Vector2(100, 92)
	_tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_tl)
	_hint = Mol.lbl("▼", 22, _col.darkened(0.25).lerp(INK, 0.3), "b")
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hold := Control.new()      # ▼ 가 나타나고 사라져도 말풍선 높이는 그대로 (글자가 다 나올 때마다 위로 튀던 것)
	hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hold.custom_minimum_size = _hint.get_minimum_size()
	_hint.set_anchors_preset(Control.PRESET_FULL_RECT)
	hold.add_child(_hint)
	v.add_child(hold)
	var bl := _hint.create_tween().set_loops()
	bl.tween_property(_hint, "modulate:a", 0.35, 0.5)
	bl.tween_property(_hint, "modulate:a", 1.0, 0.5)
	# 이름표: 말풍선 왼쪽 위에 걸친 알약 (털 색 점 + 이름 + 한 줄 성격)
	var tag := PanelContainer.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_theme_stylebox_override("panel", Mol.sb(INK, _col.lerp(Color.WHITE, 0.25), 30, Vector2(20, 8), 3))
	root.add_child(tag)
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 12)
	tag.add_child(hb)
	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(24, 24)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.add_theme_stylebox_override("panel", Mol.sb(_col, Color.WHITE, 12, Vector2.ZERO, 2))
	hb.add_child(dot)
	hb.add_child(Mol.lbl(nm, 28, Color.WHITE, "b"))
	var ti := Story.title(k)
	if ti != "":
		hb.add_child(Mol.lbl(ti, 21, Color("#e3d8ff"), "m"))
	var place := func():
		if is_instance_valid(tag) and is_instance_valid(box):
			tag.position = box.position + Vector2(26, -tag.size.y * 0.5)
	box.resized.connect(place)
	tag.resized.connect(place)
	place.call_deferred()
	if _lines.size() >= 2:
		var sk := Button.new()
		sk.text = "건너뛰기"
		sk.focus_mode = Control.FOCUS_NONE
		sk.add_theme_font_override("font", Mol.font("b"))
		sk.add_theme_font_size_override("font_size", 24)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			sk.add_theme_color_override(c, Mol.CREAM)
		for s in ["normal", "hover", "pressed", "focus"]:
			sk.add_theme_stylebox_override(s, Mol.sb(Color(0.10, 0.07, 0.22, 0.72), Color(0, 0, 0, 0), 44, Vector2(22, 10)))
		sk.custom_minimum_size = Vector2(160, 88)
		sk.anchor_left = 0.5
		sk.anchor_right = 0.5
		sk.offset_left = w * 0.5 - 160
		sk.offset_right = w * 0.5
		sk.offset_top = 24
		root.add_child(sk)
		sk.pressed.connect(_finish)
	box.modulate.a = 0.0
	tag.modulate.a = 0.0
	var tin := create_tween().set_parallel(true)
	tin.tween_property(box, "modulate:a", 1.0, 0.18)
	tin.tween_property(tag, "modulate:a", 1.0, 0.18)
	_show()


func _show() -> void:
	var s := str(_lines[_i])
	_tl.text = Mol.keep(s)
	_tl.visible_ratio = 0.0
	_hint.visible = false
	_tw = create_tween()
	_tw.tween_property(_tl, "visible_ratio", 1.0, maxf(0.25, s.length() * 0.04))
	_tw.finished.connect(func(): _hint.visible = true)
	# 종알종알: 글자가 나오는 동안 짧은 소리 서너 번
	for j in clampi(s.length() / 6, 1, 4):
		get_tree().create_timer(j * 0.13).timeout.connect(func():
			if not _over and is_instance_valid(main):
				var f := _pitch * randf_range(0.92, 1.12)
				main.sfx_tone("mol_talk", f, f * 1.18, 0.06, 0.04))


func _tap(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or _over:
		return
	if _tl.visible_ratio < 1.0:
		_tw.kill()
		_tl.visible_ratio = 1.0
		_hint.visible = true
		return
	_i += 1
	if _i >= _lines.size():
		_finish()
	else:
		_show()


func _finish() -> void:
	if _over:
		return
	_over = true
	done.emit()
	queue_free()
