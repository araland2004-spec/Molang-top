extends Panel
## 아래 탭 「도감」 칸 빨간 점 — 젤리·만든 수가 다 차서 각성할 수 있는 몰랑이가 있으면 켜져요 (로드맵 F7, 스위치 data/features.json `dex_lv_dot`)
## 처음 30분에 젤리가 1,000 넘게 쌓여도 각성 퀘스트가 올 때까지 도감을 안 열던 흐름(밸런스-기준 12-15 04시)을
## 퀘스트 순서는 그대로 두고(저장 호환) 점 하나로 알려 줘요. 도감 안에서는 그 칸에 「각성 가능!」이 이미 떠요.
## [자동 결정 2026-12-15 06시] 각성(Lv0 → 1)만 — 레벨 업까지 켜면 젤리가 넉넉한 뒤로는 늘 켜져 있어서 뜻이 없어져요.
## 저장 키 없음. 0.5초마다 도감 20칸 정도만 봐요.

var _t := 0.0
var kind := "dex"      # "shop" = 상점 칸: 오늘의 무료 선물을 안 받았으면 켜져요 (스위치 act_mark) [사용자 요청 2026-12-16]


static func on() -> bool:
	return Save.feat("dex_lv_dot", true)


## 각성할 수 있는 몰랑이가 하나라도 있나
static func ready_any() -> bool:
	for t in range(Save.DEX_FROM, Save.DEX_TO + 1):
		if Save.mol_lv(t) == 0 and Save.mol_block(t) == "":
			return true
	return false


static func attach(btn: Control, what := "dex") -> void:
	if not (on() if what == "dex" else preload("res://scripts/ui/act_mark.gd").on()) or not is_instance_valid(btn) or btn.has_node("DexDot"):
		return
	var d := new()
	d.name = "DexDot"
	d.kind = what
	btn.add_child(d)


func _ready() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#ff506c")      # 홈 빨간 점(home_v2._dot)과 같은 색·테두리
	sb.set_corner_radius_all(99)
	sb.border_color = Color.WHITE
	sb.set_border_width_all(2)
	add_theme_stylebox_override("panel", sb)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -36; offset_right = -12; offset_top = -2; offset_bottom = 22
	visible = _want()


func _process(dt: float) -> void:
	_t += dt
	if _t < 0.5:
		return
	_t = 0.0
	visible = _want()


func _want() -> bool:
	return preload("res://scripts/ui/act_mark.gd").shop_gift() if kind == "shop" else ready_any()
