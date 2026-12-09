extends Node3D
## 몰랑이 3D 모델 (털 카드 · 색 바꾸기 · 표정) — docs/몰랑이-3D-모델.md
## 쓰는 법: var m = preload("res://scripts/mollang3d.gd").new(); add_child(m); m.setup("#DFD496", "#4A3426", 6)
## 재질은 「종류(털색·눈색) × 표정 칸」마다 하나만 만들어 같이 써요(마리 수가 늘어도 재질 수는 그대로).

const DIR := "res://assets/mollang3d/"
const MODELS := {4: DIR + "mollang_lite4.glb", 6: DIR + "mollang_lite6.glb"}  # 4 = 가까이·크게, 6 = 멀리·여러 마리
const GRID := 4
# 표정 칸 번호 (face_atlas.json): 0 기본 · 1~8 눈 굴리기 · 9 눈감음 · 10 윙크 · 11 웃음(입 벌림) · 12 메롱 · 13 웃음 · 14 눈 뜨고 입 벌림
const LOOK := [0, 0, 0, 0, 1, 2, 3, 4, 5, 6, 7, 8]
const SPECIAL := [10, 11, 12, 13, 13, 14]
const BLINK := 9

static var _mats := {}
static var _tex := {}

var expr_auto := true          # false 면 표정이 스스로 안 바뀌어요
var expr_min := 2.5            # 표정이 바뀌는 간격(초) — 마리당 평균 4초에 한 번, 재질만 갈아 끼워서 부담이 거의 없어요
var expr_max := 6.0
var _key := ""
var _eye := Color.BLACK
var _lid := Color.WHITE
var _face: MeshInstance3D
var _timer: Timer
var _back := -1

static func _t(name: String) -> Texture2D:
	if not _tex.has(name): _tex[name] = load(DIR + name)
	return _tex[name]

static func _mat(key: String, shader: String, params: Dictionary) -> ShaderMaterial:
	if _mats.has(key): return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/" + shader + ".gdshader")
	for k in params: m.set_shader_parameter(k, params[k])
	_mats[key] = m
	return m

## 털 색 하나에서 나머지 색을 정하는 규칙 (털 끝은 밝게, 뿌리·그늘은 어둡고 살짝 붉게, 볼터치는 털 색이 붉을수록 진하게)
static func palette(fur: Color) -> Dictionary:
	var warm := Color(0.42, 0.24, 0.30)
	var reddish := fur.h < 0.07 or fur.h > 0.88
	return {
		"body": fur,
		"shadow": fur.darkened(0.42).lerp(warm, 0.22),
		"root": fur.darkened(0.06),
		"tip": fur.lightened(0.30),
		"blush": Color("#E8506A").lerp(fur, 0.15) if reddish else Color("#FF7E6B").lerp(fur, 0.2),
	}

## fur = "#RRGGBB" 또는 "rainbow", eye = 눈동자 색, lod = 4(디테일) 또는 6(가벼움)
func setup(fur: String, eye: String, lod := 6) -> void:
	for c in get_children(): c.queue_free()
	var rainbow := fur == "rainbow"
	var fc := Color("#FFF4E4") if rainbow else Color(fur)
	_eye = Color(eye)
	_key = fur + "|" + eye
	var p := palette(fc)
	_lid = Color("#A9EFEA") if rainbow else p.body.lerp(p.shadow, 0.12)
	var rb := 1.0 if rainbow else 0.0
	var root: Node3D = (load(MODELS.get(lod, MODELS[6])) as PackedScene).instantiate()
	add_child(root)
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var nm := String(mi.name)
		if nm.contains("FurCards"):
			mi.material_override = _mat("fur|" + fur, "mollang_fur", {"fur_tex": _t("fur_packed.png"), "root_color": p.root, "tip_color": p.tip, "rainbow": rb})
		elif nm.contains("Eyes"):
			_face = mi
		elif nm.contains("Blush"):
			mi.material_override = _mat("blush|" + fur, "mollang_blush", {"mask_tex": _t("blush_mask.png"), "blush_color": p.blush})
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			mi.material_override = _mat("body|" + fur, "mollang_body", {"shade_tex": _t("body_shade.png"), "body_color": p.body, "shadow_color": p.shadow, "rainbow": rb})
	set_expression(0)
	if _timer == null:
		_timer = Timer.new()
		_timer.one_shot = true
		_timer.timeout.connect(_tick)
		add_child(_timer)
	if expr_auto: _timer.start(randf_range(0.3, expr_max))

## 표정 칸 번호(0~15)로 표정 바꾸기
func set_expression(i: int) -> void:
	if _face == null: return
	i = clampi(i, 0, GRID * GRID - 1)
	_face.material_override = _mat("face|%s|%d" % [_key, i], "mollang_face", {"face_tex": _t("face_atlas.png"), "grid": Vector2(GRID, GRID), "cell": Vector2(i % GRID, i / GRID), "pupil_color": _eye, "lid_color": _lid})

func _tick() -> void:
	if not expr_auto: return
	if not is_visible_in_tree():      # 안 보이는 동안은 표정을 안 바꾸고 드문드문 확인만
		_timer.start(expr_max)
		return
	if _back >= 0:                    # 깜빡임·특별 표정이 끝나면 보던 표정으로
		set_expression(_back)
		_back = -1
		_timer.start(randf_range(expr_min, expr_max))
		return
	var r := randf()
	if r < 0.30:                      # 깜빡
		_back = LOOK.pick_random()
		set_expression(BLINK)
		_timer.start(randf_range(0.10, 0.16))
	elif r < 0.45:                    # 가끔 웃음·윙크·메롱
		_back = 0
		set_expression(SPECIAL.pick_random())
		_timer.start(randf_range(1.2, 2.2))
	else:                             # 눈 굴리기(정면이 제일 자주)
		set_expression(LOOK.pick_random())
		_timer.start(randf_range(expr_min, expr_max))
