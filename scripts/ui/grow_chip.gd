extends Button
## 홈 「쑥 자란 친구」 알림 줄 (스위치 data/features.json `grow_chip`, 로드맵 F10) [자동 결정 2026-12-17 03시]
## 앱을 꺼 둔 동안 다 자라 반짝이는 아이가 있으면 섬 이름 위에 떠요. 누르면 그 아이가 사는 섬으로 가서
## 카메라가 다가가며 귀·꼬리가 나와요(몰랑이를 직접 톡 누르는 것과 같은 main._reveal). 여럿이면 누를 때마다 한 마리씩.
## 상자 몰랑이 대부분이 호수에 살아서, 홈 섬만 보면 다 자란 걸 알 길이 없었어요. 저장 키 없음 — 자란 시각만 봐요.

const UI := preload("res://scripts/ui/jelly.gd")
const DArt := preload("res://scripts/ui/dex_art.gd")
const ISLES := preload("res://scripts/isles.gd")
const Store := preload("res://scripts/ui/store_art.gd")

var main
var lab: Label
var pic: TextureRect
var _key := ""
var _wait := 0.0
var _t := 0.0
var _busy := false      # 섬을 옮겨 가는 동안 두 번 눌리지 않게


## 「누르면 가요」 꺾쇠 (글꼴의 › 는 작고 흐려서 그려요)
class Chev extends Control:
	var col := Color.WHITE
	func _draw() -> void:
		draw_polyline(PackedVector2Array([Vector2(size.x * 0.15, size.y * 0.1), Vector2(size.x * 0.85, size.y * 0.5), Vector2(size.x * 0.15, size.y * 0.9)]), col, size.x * 0.28, true)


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
	return here.filter(func(k): return Save.pals().has(Save.Story.key_of(k))) + here.filter(func(k): return not Save.pals().has(Save.Story.key_of(k))) + away


## 이 줄이 알려 주는 아이들: [k, "up" 다 자람 · "awake" 각성 준비 · "talk" 새로 온 아이의 첫 대화]. 지금 보는 섬이 먼저 (이야기 · 스위치 story)
static func call_list(isle := "") -> Array:
	var out := ready_list(isle).map(func(k): return [k, "up"])
	if not Save.Story.on():
		return out
	var here := []
	var away := []
	for t in range(Save.DEX_FROM, Save.DEX_TO + 1):
		if Save.Story.awake_ready(t) and not Save.Grow.ready(t):
			(here if home_of(t) == isle else away).append([t, "awake"])
	var born: Array = Save.d.get("born", []) if Save.d.get("born") is Array else []
	var all: Array = range(Save.DEX_FROM, Save.DEX_TO + 1).filter(func(t): return Save.dex_has(t))
	all = all + Save.BOX_MOLS.map(func(m): return str(m["id"])).filter(func(id): return int(Save.boxmol().get(id, 0)) > 0)
	for k in all:
		if Save.Story.met(k) or Save.Story.met_before(k) or Save.Grow.ready(k):
			continue
		var h := home_of(k)
		if h == "" and not born.has(Save.Story.key_of(k)):
			continue      # 곧 태어나는 장면이 나와요
		(here if h == isle else away).append([k, "talk"])
	if out.is_empty() and here.is_empty() and away.is_empty():
		for k in Save.pal_keys():
			if Save.Grow.growing(k): return [[k,"pal"]]
	return out + here + away


static func who(k) -> String:
	return str(Save.box_mol(k).get("n", "몰랑이")) if k is String else Save.mol_label(k)


## v2 = 홈 화면(home_v2), area = 섬 영역, s = 화면 배율
static func attach(v2: Control, m, area: Rect2, s: float) -> Button:
	var w := minf(430.0 * s, area.size.x - 220.0 * s)      # 오른쪽 섬 넘기기 화살표와 겹치지 않게
	# [자동 결정 2026-12-17 05시] 홈의 다른 버튼(퀘스트 · 아래 탭)과 같은 남색 판 + 빛나는 테두리, 누르는 높이 88 (아트 가이드 2장). 스위치 grow_chip_glow (끄면 옅은 보라 70)
	var glow: bool = Save.feat("grow_chip_glow", true)
	var h := (88.0 if glow else 70.0) * s
	if glow:
		w = minf(460.0 * s, area.size.x - 220.0 * s)
	var b := new()
	b.name = "GrowChip"
	b.main = m
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	UI.place(v2, b, area.get_center().x - w * 0.5, area.end.y - 92.0 - h, w, h)
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.pivot_offset = b.size * 0.5
	if glow:
		Store.plate(b, false, h * 0.5)
	else:
		UI.art(b, "violet", 0, 0, w, h)
	var fs := int((30 if glow else 27) * s)
	var ph := h * (0.8 if glow else 0.9)
	b.pic = DArt.pic("t:1", 0, int(ph))
	UI.place(b, b.pic, (20 if glow else 14) * s, (h - ph) * 0.5, ph, ph)
	b.lab = UI.label(b, "", h + 8 * s, 0, w - h - 56 * s, h, fs, Color("#2b4867"))
	if glow:
		var go := Chev.new()
		go.col = Color("#2b4867")
		UI.place(b, go, w - 52 * s, h * 0.5 - 14 * s, 18 * s, 28 * s)
	else:
		UI.label(b, "›", w - 48 * s, 0, 34 * s, h, int(34 * s), Color("#2b4867"))
	b.lab.set_meta("fs", fs)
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
	var list := call_list(main.isle)
	visible = not list.is_empty() and not _busy and main._home_clear() and str(Save.d.get("onb", "")) == "done"
	if not visible:
		return
	var k = list[0][0]
	var kind := str(list[0][1])
	var key := "%s:%s:%d:%d" % [k, kind, list.size(),ceili(Save.Grow.left_sec(k)/60.0) if kind=="pal" else 0]
	if key == _key:
		return
	_key = key
	var txt := "%s 쑥 자랐어요!" % Mol.josa(who(k), "이", "가") if list.size() == 1 else "쑥 자란 친구 %d마리!" % list.size()
	if kind=="pal":
		txt="%s · %s 뒤 성장"%[who(k),Save.Grow.hm(Save.Grow.left_sec(k))]
	elif kind == "up" and Save.Grow.first_gift(k)>0:
		txt="첫 귀가 났어요! 젤리 +%d"%Save.Grow.first_gift(k)
	elif kind == "awake":
		txt = "%s 빛나고 있어요!" % Mol.josa(who(k), "이", "가")
	elif kind == "talk":
		txt = "%s 말을 걸어요" % Mol.josa(who(k), "이", "가")
	elif list.size() > 1:
		var ups := list.filter(func(e): return e[1] == "up").size()
		txt = "%s 쑥 자랐어요!" % Mol.josa(who(k), "이", "가") if ups == 1 else "쑥 자란 친구 %d마리!" % ups
	pic.texture = DArt.texture(("b:" + k) if k is String else "t:%d" % k)
	UI.set_label(lab, txt, int(lab.get_meta("fs")))
	accessibility_name = txt + " 보러 가기"


func _go() -> void:
	var list := call_list(main.isle)
	if _busy or list.is_empty() or not main._home_clear():
		return
	_busy = true
	visible = false
	var k = list[0][0]
	var kind := str(list[0][1])
	if kind=="pal":
		await main.visit_pal(k)
		_busy=false
		return
	var to := home_of(k)
	if to != main.isle:
		Snd.sfx("ui_tab")
		var ids := ISLES.unlocked(Save)
		await main.switch_isle(to, signi(ids.find(to) - ids.find(main.isle)))
		await get_tree().create_timer(0.7).timeout      # 안개가 걷힌 뒤에
	if kind != "up" and main.isle == to and main._home_clear():
		for m in main.molangs:
			if is_instance_valid(m) and m.visible and not m.shiny and str(m.gkey()) == str(k):
				if kind == "awake": main._awaken(m)
				else: main._first_talk(m)
				break
	elif main.isle == to and main._home_clear():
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
