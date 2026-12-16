extends Button
## 홈 「쑥 자란 친구」 알림 줄 (스위치 data/features.json `grow_chip`, 로드맵 F10) [자동 결정 2026-12-17 03시]
## 앱을 꺼 둔 동안 다 자라 반짝이는 아이가 있으면 섬 이름 위에 떠요. 누르면 그 아이가 사는 섬으로 가서
## 카메라가 다가가며 귀·꼬리가 나와요(몰랑이를 직접 톡 누르는 것과 같은 main._reveal). 여럿이면 누를 때마다 한 마리씩.
## 상자 몰랑이 대부분이 호수에 살아서, 홈 섬만 보면 다 자란 걸 알 길이 없었어요. 저장 키 없음 — 자란 시각만 봐요.

const UI := preload("res://scripts/ui/jelly.gd")
const DArt := preload("res://scripts/ui/dex_art.gd")
const ISLES := preload("res://scripts/isles.gd")

var main
var lab: Label
var pic: TextureRect
var _key := ""
var _wait := 0.0
var _t := 0.0
var _busy := false      # 섬을 옮겨 가는 동안 두 번 눌리지 않게


static func on() -> bool:
	return Save.Grow.on() and Save.feat("grow_chip", true)


## 그 아이가 사는 섬 id ("" = 처음 섬)
static func home_of(k) -> String:
	if k is String:
		return ISLES.box_away(Save, k)
	return ISLES.isle_of(k) if ISLES.moved(Save, k) else ""


## 다 자라 반짝이는 아이들: 지금 보는 섬에 사는 아이가 먼저
static func ready_list(isle := "") -> Array:
	var here := []
	var away := []
	var all: Array = range(Save.DEX_FROM, Save.DEX_TO + 1)
	if Save.Grow.box_on():
		all = all + Save.BOX_MOLS.map(func(m): return str(m["id"]))
	for k in all:
		if Save.Grow.ready(k):
			(here if home_of(k) == isle else away).append(k)
	return here + away


static func who(k) -> String:
	return str(Save.box_mol(k).get("n", "몰랑이")) if k is String else Save.mol_label(k)


## v2 = 홈 화면(home_v2), area = 섬 영역, s = 화면 배율
static func attach(v2: Control, m, area: Rect2, s: float) -> Button:
	var w := minf(430.0 * s, area.size.x - 220.0 * s)      # 오른쪽 섬 넘기기 화살표와 겹치지 않게
	var h := 70.0 * s
	var b := new()
	b.name = "GrowChip"
	b.main = m
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	UI.place(v2, b, area.get_center().x - w * 0.5, area.end.y - 92.0 - h, w, h)
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.pivot_offset = b.size * 0.5
	UI.art(b, "violet", 0, 0, w, h)
	b.pic = DArt.pic("t:1", 0, int(h * 0.9))
	UI.place(b, b.pic, 14 * s, h * 0.05, h * 0.9, h * 0.9)
	b.lab = UI.label(b, "", h + 8 * s, 0, w - h - 56 * s, h, int(27 * s), Color("#fff3a8"))
	UI.label(b, "›", w - 48 * s, 0, 34 * s, h, int(34 * s), Color("#fff3a8"))
	b.lab.set_meta("fs", int(27 * s))
	b.pressed.connect(b._go)
	b.visible = false
	return b


func _process(dt: float) -> void:
	_t += dt
	_wait -= dt
	if _wait <= 0.0:
		_wait = 0.3
		refresh()
	if visible:
		scale = Vector2.ONE * (1.0 + 0.025 * sin(_t * 4.0))


func refresh() -> void:
	var list := ready_list(main.isle)
	visible = not list.is_empty() and not _busy and main._home_clear() and str(Save.d.get("onb", "")) == "done"
	if not visible:
		return
	var k = list[0]
	var key := "%s:%d" % [k, list.size()]
	if key == _key:
		return
	_key = key
	var txt := "%s 쑥 자랐어요!" % Mol.josa(who(k), "이", "가") if list.size() == 1 else "쑥 자란 친구 %d마리!" % list.size()
	pic.texture = DArt.texture(("b:" + k) if k is String else "t:%d" % k)
	UI.set_label(lab, txt, int(lab.get_meta("fs")))
	accessibility_name = txt + " 보러 가기"


func _go() -> void:
	var list := ready_list(main.isle)
	if _busy or list.is_empty() or not main._home_clear():
		return
	_busy = true
	visible = false
	var k = list[0]
	var to := home_of(k)
	if to != main.isle:
		Snd.sfx("ui_tab")
		var ids := ISLES.unlocked(Save)
		await main.switch_isle(to, signi(ids.find(to) - ids.find(main.isle)))
		await get_tree().create_timer(0.7).timeout      # 안개가 걷힌 뒤에
	if main.isle == to and main._home_clear():
		for q in ready_list(to):      # 아직 안 나온 아이(탄생 연출 전)는 건너뛰고 다음 아이
			var m := _find(q)
			if m:
				main._reveal(m)
				break
	_busy = false


func _find(k) -> Node3D:
	for m in main.molangs:
		if is_instance_valid(m) and m.visible and m.can_reveal() and str(m.gkey()) == str(k):
			return m
	return null
