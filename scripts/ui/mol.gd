class_name Mol
extends RefCounted
const Cool = preload("res://scripts/ui/cool.gd")
## 몰랑팝 UI 리뉴얼 v4 공통 — 글꼴·색·스타일박스·아이콘·선 장식.
## 시안 기준 360×780 → 고닷 기준 화면 720 너비라서 시안 숫자 × 2.

# ── 색 (mol_ui.gd / tokens.json 과 같은 값)
const BG_TOP := Color(0.043, 0.133, 0.149)
const BG_BOTTOM := Color(0.071, 0.208, 0.220)
const GAME_CENTER := Color("#12343A")
const GAME_MID := Color("#0B2125")
const GAME_EDGE := Color("#08191C")
const PANEL := Color(0.031, 0.094, 0.106, 0.55)
const PANEL_SOLID := Color(0.047, 0.137, 0.149, 0.96)
const PANEL_LINE := Color(0.494, 0.941, 0.784, 0.14)
const LINE := Color("#4CC6B1")
const LINE_STRONG := Color(0.494, 0.941, 0.784, 0.28)
const TEXT := Color("#E9F2EE")
const TEXT_SUB := Color(0.624, 0.737, 0.714)
const TEXT_DIM := Color(0.427, 0.549, 0.525)
const DAY_PANEL := Color(1, 1, 1, 0.82)
const DAY_PANEL_LINE := Color(0.184, 0.561, 0.502, 0.18)
const DAY_LINE := Color(0.184, 0.561, 0.502)
const DAY_TEXT := Color(0.071, 0.188, 0.173)
const DAY_TEXT_SUB := Color(0.310, 0.435, 0.412)
const DAY_PRIMARY_TEXT := Color(0.478, 0.267, 0.039)
const AMBER := Color("#FFC171")
const AMBER_LIGHT := Color("#FFD08F")
const MINT := Color("#7EF0C8")
const VIOLET := Color("#B9A2FF")
const JELLY := Color("#FF9DBB")
const STAR := Color("#FFD76A")
const ALERT := Color("#FF7A6B")
const INK := Color("#101214")
# 시안(젤리 팝) 버튼 색: 크림·오렌지·민트 + 바닥 두께
const CREAM := Color("#FFF5E5")
const CREAM_TEXT := Color("#3B2E26")
const CREAM_UNDER := Color("#D2BD98")
const ORANGE := Color("#FFB547")
const ORANGE_TEXT := Color("#4A2A08")
const ORANGE_UNDER := Color("#D9822B")
const MINT_TEXT := Color("#0F3A33")
const MINT_UNDER := Color("#3FB894")
const OUTLINE := Color("#0B1416")
# 숫자 몰랑이 색은 한 곳에서만: game_core.gd COLORS (tier_color). 예전 BLOB 표는 판 색과 달라서 지웠어요.

# ── 글자 크기 (화면 너비 720 기준 = 시안 360의 2배) — docs/아트-UI-가이드.md 「글자」
## 가장 작은 글씨는 T_CAPTION 18. 빽빽한 칸 안의 꼬리표(희귀·NEW 등)만 T_MICRO 16
const T_SCORE := 64      # 게임 점수
const T_TITLE := 40      # 큰 창 제목 (스테이지 팝업)
const T_H2 := 32         # 창 제목
const T_H3 := 26         # 카드·줄 제목
const T_BODY := 22       # 본문
const T_LABEL := 20      # 버튼 아래 이름·설명
const T_CAPTION := 18    # 보조 설명 (가장 작게)
const T_MICRO := 16      # 빽빽한 칸 꼬리표만

# ── 간격·모서리·높이
const GAP_S := 8
const GAP := 12
const GAP_L := 20
const MARGIN := 48       # 화면 가장자리 (아래 묶음은 56)
const R_BTN := 28        # 버튼 (시안 14)
const R_CARD := 36       # 카드
const R_SHEET := 40      # 창
const R_PILL := 999      # 칩·알림·탭
const H_BTN := 88        # 주 버튼 높이
const H_BTN_S := 72      # 창 안 버튼
const H_TOUCH := 88      # 가장 작은 누를 곳 (44pt)

static var _f := {}


static func font(k: String) -> Font:
	if _f.is_empty():
		var kr_r: FontFile = load("res://assets/fonts/NotoSansKR-Regular-ui.otf")
		var kr_m: FontFile = load("res://assets/fonts/NotoSansKR-Medium-ui.otf")
		var kr_b: FontFile = load("res://assets/fonts/NotoSansKR-Bold-ui.otf")
		var pb: FontFile = load("res://assets/fonts/Poppins-Bold.ttf")
		var pm: FontFile = load("res://assets/fonts/Poppins-Medium.ttf")
		# 숫자 글꼴에 한글이 섞여도 되게 (Poppins → Noto 대체)
		var nb := FontVariation.new()
		nb.base_font = pb
		nb.fallbacks = [kr_b]
		var nm := FontVariation.new()
		nm.base_font = pm
		nm.fallbacks = [kr_m]
		_f = {"r": kr_r, "m": kr_m, "b": kr_b, "num": nb, "num_m": nm}
	return _f[k]


static var day_override := -1     # 테스트용: 1 낮 · 0 밤 · -1 실제 시간


static func is_day() -> bool:
	if day_override >= 0:
		return day_override == 1
	# 시안(젤리 팝)은 밝은 하늘이 기본이라 늘 낮 모양 (밤 모양은 day_override = 0 으로만)
	return true


# ── 탭(여러 개 중 하나 고르기): 고른 것만 민트 테두리·옅은 민트 바탕. 등불색(주 버튼)은 쓰지 않아요 (빛은 한 화면에 하나)
## 지금 페이지 테마 ("" 기본 청록 · dex 크림 정원 · shop 캔디 · rank 스카이 민트) — home_menus._page 가 정해요
static var page_theme := ""
const REWARDS := preload("res://assets/ui/jelly26/rewards.png")

static func reward(index:int) -> AtlasTexture:
	var img:=AtlasTexture.new()
	img.atlas=REWARDS
	var cell:=REWARDS.get_width()/4.0
	img.region=Rect2(Vector2(index%4,floori(index/4.0))*cell,Vector2.ONE*cell)
	img.filter_clip=true
	return img

static func hero(index:int, height:float) -> TextureRect:
	var pic:=TextureRect.new()
	pic.texture=reward(index)
	pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter=Control.MOUSE_FILTER_IGNORE
	pic.custom_minimum_size=Vector2(height,height)
	return pic

static func glass(key: String, pad:=Vector2(16,12)) -> StyleBox:
	# 진한 보라 판은 글이 짙은 색으로 바뀐 뒤(12-18 화면 개편) 글이 안 보여요 → 밝은 카드로 (12-19 QA)
	if key in ["toolbar","slot"]:
		return Cool.surface(26,pad,Cool.ICE)
	var st:=StyleBoxTexture.new()
	# Nine-slice borders must fit the smallest 58-unit button without clipping.
	var cache_key:="glass_"+key
	if not _tx.has(cache_key):
		var source:Texture2D=load("res://assets/ui/jelly26/%s.png"%key)
		var img:=source.get_image()
		if img.is_compressed(): img.decompress()
		img.resize(roundi(68.0*img.get_width()/img.get_height()),68,Image.INTERPOLATE_LANCZOS)
		_tx[cache_key]=ImageTexture.create_from_image(img)
	st.texture=_tx[cache_key]
	var cut:=32
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		st.set_texture_margin(side,cut)
		st.set_content_margin(side,pad.x if side in [SIDE_LEFT,SIDE_RIGHT] else pad.y)
		st.set_expand_margin(side,8)
	return st

static func jelly_tab(on: bool) -> StyleBoxFlat:
	var tab := Cool.surface(26,Vector2(10,9),Cool.SELECT if on else Cool.ICE)
	if not on: tab.border_color = Cool.EDGE
	return tab


static func jelly_sheet(pad:=Vector2(44,40)) -> StyleBoxFlat:
	var st:=Cool.surface(42,pad,Cool.SHEET)
	st.border_width_top=5
	st.shadow_color=Color("#0b042e",0.55)
	st.shadow_size=15
	st.shadow_offset=Vector2(0,9)
	return st


static func ribbon(l:Label):
	l.add_theme_stylebox_override("normal",jelly_tab(false))
	l.add_theme_color_override("font_color",Cool.INK)
	l.add_theme_font_override("font",preload("res://assets/fonts/Jua-Regular.ttf"))
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.custom_minimum_size.y=72


static func tabs(items: Array, selected: String, cb: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GAP_S)
	for it in items:
		var key: String = it[0]
		var on := key == selected
		var b := Button.new()
		b.text = str(it[1])
		b.set_meta("snd", "ui_tab")
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = H_BTN_S
		b.add_theme_font_override("font", font("b" if on else "m"))
		b.add_theme_font_size_override("font_size", T_LABEL)
		var fg := Cool.INK
		for c in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
			b.add_theme_color_override(c,fg)
		var st := jelly_tab(on)
		for k in ["normal","hover","focus","pressed","hover_pressed"]:
			b.add_theme_stylebox_override(k,st)
		b.pressed.connect(func(): cb.call(key))
		press(b, "soft")
		row.add_child(b)
	return row


# ── 알림(토스트): 홈·게임 공통. 어두운 알약 + 옅은 민트 테두리 (가이드: docs/아트-UI-가이드.md)
static func toast_sb() -> StyleBoxFlat:
	return Cool.surface(42,Vector2(32,14))


# ── 스타일박스
static func sb(bg: Color, line := Color(0, 0, 0, 0), radius := 28, pad := Vector2(28, 18), bw := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	if line.a > 0:
		s.border_color = line
		s.set_border_width_all(bw)
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	s.anti_aliasing = true
	return s


## 젤리 팝 두께: 아래로 6px 짙은 그림자 + 위 테두리 밝은 선
static func bevel(s: StyleBoxFlat, under: Color, hi := Color(1, 1, 1, 0.7)) -> StyleBoxFlat:
	s.shadow_color = under
	s.shadow_size = 1
	s.shadow_offset = Vector2(0, 6)
	s.border_color = hi
	s.set_border_width_all(0)
	s.border_width_top = 3
	s.expand_margin_bottom = 0
	return s


## 리소스 팩 버튼 배경 (assets/ui/pack/btn_*.png) — 가장자리 곡선은 그대로, 가운데만 늘어나요
static var _tx := {}
## HD 리소스 (assets/ui/hd/btn_<색>_<상태>.png · 384×96). kind: gold mint cream teal pink (+ _pressed 등 상태)
static func tex(kind: String, pad := Vector2(30, 16)) -> StyleBoxTexture:
	var key := kind
	if not key.contains("_"):
		key += "_normal"
	if key == "disabled_normal":
		key = "cream_disabled"
	if not _tx.has(key):
		_tx[key] = load("res://assets/ui/hd/btn_%s.png" % key)
	var t: Texture2D = _tx[key]
	var s := StyleBoxTexture.new()
	s.texture = t
	s.texture_margin_left = 44
	s.texture_margin_right = 44
	s.texture_margin_top = 28
	s.texture_margin_bottom = 30
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y + 4
	return s


static func tex_pressed(kind: String, pad := Vector2(30, 16)) -> StyleBoxTexture:
	return tex(kind + "_pressed", pad)


## HD 판 (cream · ocean · blush, 256×256 둥근 판)
static func panel_tex(kind := "cream", pad := Vector2(22, 16)) -> StyleBoxTexture:
	var key := "panel_" + kind
	if not _tx.has(key):
		_tx[key] = load("res://assets/ui/hd/%s.png" % key)
	var s := StyleBoxTexture.new()
	s.texture = _tx[key]
	s.texture_margin_left = 34
	s.texture_margin_right = 34
	s.texture_margin_top = 34
	s.texture_margin_bottom = 34
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	return s


## 버튼 하나에 리소스 팩 배경 입히기 (평소·눌림·꺼짐)
static func skin(b: BaseButton, kind: String, pad := Vector2(30, 16)) -> void:
	var primary:=kind in ["gold","mint"]
	var st := Cool.surface(30,pad,Cool.SELECT if primary else Cool.ICE)
	var down := Cool.surface(30,pad,st.bg_color.darkened(0.13))
	down.shadow_size = 1
	var disabled := Cool.surface(30,pad,Cool.TRACK)
	disabled.border_color = Cool.EDGE
	for k in ["normal","hover","focus","pressed","hover_pressed","disabled"]:
		b.add_theme_stylebox_override(k,disabled if k=="disabled" else (down if k.contains("pressed") else st))
	for k in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
		b.add_theme_color_override(k,Cool.INK)
	b.add_theme_color_override("font_disabled_color",Cool.SUB)


## 닫기 X: 글꼴의 ✕ 대신 HD 그림 (크림 둥근 버튼)
## 한국어 조사: 앞말 끝 글자 받침에 맞춰 (은/는 · 이/가 · 을/를 · 으로/로 — ㄹ 받침은 「로」) [자동 결정 2026-12-09]
static func josa(word: String, with_b: String, without_b: String) -> String:
	if word.is_empty():
		return word + without_b
	var c := word.unicode_at(word.length() - 1)
	if c < 0xAC00 or c > 0xD7A3:
		return word + without_b if c < 48 or c > 57 else word + (with_b if "013678".contains(char(c)) else without_b)
	var jong := (c - 0xAC00) % 28
	if with_b == "으로" and jong == 8:
		return word + "로"
	return word + (with_b if jong != 0 else without_b)


## [사용자 요청 2026-12-09] 창의 X 를 오른쪽 위 모서리 테두리에 걸쳐서(절반은 창 안, 절반은 밖) — 스위치 data/features.json `x_corner`
static func x_corner_on() -> bool:
	return Save.feat("x_corner", true)


## panel(PanelContainer) 의 바깥 오른쪽 위 모서리에 X 를 붙여요. 창이 커지고 작아져도 따라가요.
static func corner_close(panel: PanelContainer, cb: Callable, sz := 60) -> Button:
	var st: StyleBox = panel.get_theme_stylebox("panel")
	var mr: float = st.content_margin_right if st else 0.0
	var mt: float = st.content_margin_top if st else 0.0
	var holder := Control.new()      # 판 안쪽(여백 뺀 칸)에 깔리는 빈 칸 — X 는 여기서 바깥 모서리로 나가요
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(holder)
	var x := close_btn(sz)
	x.anchor_left = 1.0
	x.anchor_right = 1.0
	x.anchor_top = 0.0
	x.anchor_bottom = 0.0
	var inset := sz * 0.12      # 둥근 모서리라 살짝 안쪽으로
	x.offset_left = mr - sz * 0.5 - inset
	x.offset_right = mr + sz * 0.5 - inset
	x.offset_top = -mt - sz * 0.5 + inset
	x.offset_bottom = -mt + sz * 0.5 + inset
	x.mouse_filter = Control.MOUSE_FILTER_STOP
	x.set_meta("keep_stop", true)
	x.pressed.connect(cb)
	holder.add_child(x)
	return x


static func close_btn(sz := 76) -> Button:
	var x := Button.new()
	x.set_meta("snd", "ui_close")
	x.focus_mode = Control.FOCUS_NONE
	var st := sb(CREAM, Color(0, 0, 0, 0), 999, Vector2(sz * 0.27, sz * 0.27))
	st.shadow_color = Color(0, 0, 0, 0.25)
	st.shadow_size = 1
	st.shadow_offset = Vector2(0, 4)
	for k in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
		x.add_theme_stylebox_override(k, st)
	x.icon = load("res://assets/ui/hd/ic_close.png")
	x.expand_icon = false
	x.add_theme_constant_override("icon_max_width", int(sz * 0.42))
	x.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	x.custom_minimum_size = Vector2(sz, sz)
	press(x, "icon")
	return x


## 진행바 (시작 리소스 bars: gold / mint / opal). 0~1
static func bar(kind: String, frac: float, h := 40) -> TextureProgressBar:
	var b := TextureProgressBar.new()
	if kind == "cream":      # 도감(크림 정원): 베이지 트랙 + 노란 채움
		b.texture_under = load("res://assets/ui/kit/cg_bar_track.png")
		b.texture_progress = load("res://assets/ui/kit/cg_bar_fill.png")
	else:
		b.texture_under = load("res://assets/ui/hd/bar_track.png")
		b.texture_progress = load("res://assets/ui/hd/bar_%s.png" % ("gold" if kind == "gold" else "mint"))
	b.nine_patch_stretch = true
	b.stretch_margin_left = 16
	b.stretch_margin_right = 16
	b.stretch_margin_top = 8
	b.stretch_margin_bottom = 8
	b.max_value = 1000
	b.value = clampf(frac, 0, 1) * 1000
	b.custom_minimum_size = Vector2(0, h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


## 켜기/끄기 줄 (설정): 크림 버튼 + 오른쪽 토글 그림
static func toggle_row(text: String, on: bool, cb: Callable) -> Button:
	var b := row_btn(text, "켜짐" if on else "꺼짐", on)
	b.set_meta("snd", "ui_toggle")
	b.pressed.connect(cb)
	return b


## 피그마 줄 버튼 (26 아이템 · 44 설정 · 45 곡 목록): 크림 줄에 왼쪽 이름 · 오른쪽 값, on 이면 민트 줄
static func row_btn(text: String, value: String, on := false, h := 70) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.set_meta("wide", true)
	b.custom_minimum_size.y = h
	var st:=glass("mint" if on else "toolbar",Vector2(24,12))
	for k in ["normal","hover","focus","disabled","pressed","hover_pressed"]:
		b.add_theme_stylebox_override(k,st)
	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 24
	hb.offset_right = -24
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(hb)
	var col := MINT_TEXT if on else Color.WHITE
	var a := lbl(text, 22, col, "b")
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(a)
	var v := lbl(value, 22, col, "b")
	v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(v)
	press(b, "soft")
	return b


## 살랑살랑 떠다니기 (로고·캐릭터)
static func bob(c: Control, amp := 8.0, sec := 1.6) -> void:
	var y0 := c.position.y
	var tw := c.create_tween().set_loops()
	tw.tween_property(c, "position:y", y0 - amp, sec / 2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(c, "position:y", y0, sec / 2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## 아래에서 톡 튀어 오르며 나타나기
static func pop_in(c: Control, delay := 0.0) -> void:
	c.modulate.a = 0.0
	c.scale = Vector2.ONE * 0.85
	(func():
		c.pivot_offset = c.size / 2
		var tw := c.create_tween().set_parallel()
		tw.tween_property(c, "modulate:a", 1.0, 0.22).set_delay(delay)
		tw.tween_property(c, "scale", Vector2.ONE, 0.32).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)).call_deferred()


static func cream_btn(radius := 28) -> StyleBoxFlat:
	return bevel(sb(CREAM, Color(0, 0, 0, 0), radius, Vector2(28, 20)), CREAM_UNDER, Color.WHITE)


static func mint_btn(radius := 28) -> StyleBoxFlat:
	return bevel(sb(MINT, Color(0, 0, 0, 0), radius, Vector2(28, 20)), MINT_UNDER, Color("#C9FFEA"))


static func panel(day := false, radius := 28) -> StyleBoxFlat:
	return sb(DAY_PANEL if day else PANEL, DAY_PANEL_LINE if day else PANEL_LINE, radius)


## 피그마 리소스 라이브러리(02 · 03 Missing screen resources)에서 가져온 판·칸 그림을 9칸으로 늘려 써요
static func tex9(name: String, ml: int, mt: int, mr: int, mb: int, pad := Vector2(22, 16)) -> StyleBoxTexture:
	var key := "t9_" + name
	if not _tx.has(key):
		# "kit:이름" = 시안 색에 맞춰 코드로 만든 투명 PNG (assets/ui/kit · tools/ui_kit/make.js)
		_tx[key] = load("res://assets/ui/kit/%s.png" % name.substr(4)) if name.begins_with("kit:") else load("res://assets/ui/hd/%s.png" % name)
	var s := StyleBoxTexture.new()
	s.texture = _tx[key]
	s.texture_margin_left = ml
	s.texture_margin_top = mt
	s.texture_margin_right = mr
	s.texture_margin_bottom = mb
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	return s


## Twilight Opal 유리 조각 (빛 번짐 14px 은 칸 밖으로 내보내요). kind: pill · glass · nav_on · daily · card_stage · card_endless
static func tw(kind: String, pad := Vector2(18, 10)) -> StyleBoxTexture:
	var m: Array = {"pill": [54, 46], "daily": [60, 56]}.get(kind, [50, 50])
	var s := tex9("kit:tw_" + kind, m[0], m[1], m[0], m[1], pad)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		s.set_expand_margin(side, 14)
	return s


static func popup(pad := Vector2(44,40)) -> StyleBoxFlat:
	return jelly_sheet(pad)


static func card(_radius := 40) -> StyleBox:
	return jelly_sheet(Vector2(40,36))


static func chip(day := false) -> StyleBoxFlat:
	return sb(DAY_PANEL if day else PANEL, DAY_PANEL_LINE if day else LINE_STRONG, 999, Vector2(24, 10))


static func primary(radius := 32) -> StyleBoxFlat:
	var s := sb(Color(1.0, 0.757, 0.443, 0.16), Color(1.0, 0.757, 0.443, 0.40), radius, Vector2(36, 24))
	s.shadow_color = Color(1.0, 0.757, 0.443, 0.14)
	s.shadow_size = 24
	return s


static func primary_solid(radius := 28) -> StyleBoxFlat:
	return bevel(sb(ORANGE, Color(0, 0, 0, 0), radius, Vector2(36, 24)), ORANGE_UNDER, Color("#FFE0A3"))


static func secondary(day := false, radius := 28) -> StyleBoxFlat:
	return cream_btn(radius)


## 한글 낱말이 줄 끝에서 쪼개지지 않게(「돌덩/이가」) 한글 글자 사이에 안 보이는 이음 글자(U+2060)를 넣어요. 띄어쓰기에서만 줄이 바뀌어요.
## 보여 주기만 하는 글에 써요(글자를 비교하는 곳엔 쓰지 않기). 스위치 `kr_wrap` (끄면 예전) [자동 결정 2026-12-16 05시]
static func keep(t: String) -> String:
	if not Save.feat("kr_wrap"):
		return t
	var out := ""
	for i in t.length():
		out += t[i]
		if i + 1 < t.length() and _kr(t.unicode_at(i)) and (_kr(t.unicode_at(i + 1)) or t[i + 1] in ".,!?)」"):
			out += "\u2060"
	return out


static func _kr(c: int) -> bool:
	return c >= 0xAC00 and c <= 0xD7A3


# ── 글자·버튼
static func lbl(text: String, size: int, col := TEXT, f := "r") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(f))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Cool.ink(col))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## kind: "primary"(등불 채움) / "glow"(등불 반투명) / "sec"(유리) / "ghost"(테두리 없음)
static func btn(text: String, kind := "sec", size := 28, day := false) -> Button:
	var b := Button.new()
	b.text = text
	if kind == "primary" or kind == "glow":
		b.set_meta("snd", "ui_tap_big")      # 큰 버튼 소리 (Snd)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font("m"))
	b.add_theme_font_size_override("font_size", size)
	var fg := TEXT
	var st: StyleBoxFlat
	match kind:
		"primary":
			st = primary_solid()
			fg = ORANGE_TEXT
			b.add_theme_font_override("font", font("b"))
		"glow":
			st = mint_btn()
			fg = MINT_TEXT
			b.add_theme_font_override("font", font("b"))
		"ghost":
			st = sb(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 28, Vector2(20, 14))
			fg = Cool.SUB
		_:
			st = secondary(day)
			fg = CREAM_TEXT
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, fg)
	b.add_theme_color_override("font_disabled_color", Color(fg, 0.35))
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	b.add_theme_stylebox_override("focus", st)
	var pr := st.duplicate() as StyleBoxFlat
	pr.bg_color = pr.bg_color.lightened(0.12)
	b.add_theme_stylebox_override("pressed", pr)
	b.add_theme_stylebox_override("hover_pressed", pr)
	var ds := st.duplicate() as StyleBoxFlat
	ds.bg_color.a *= 0.5
	b.add_theme_stylebox_override("disabled", ds)
	b.custom_minimum_size.y = 88
	match kind:
		"primary": skin(b, "gold")
		"glow": skin(b, "mint")
		"sec": skin(b, "cream")
	press(b, "primary" if kind in ["primary", "glow"] else "soft")
	return b


# ── 눌림·반응 효과 (인터랙션 제안서 v1 · A/B): 누르는 순간 빠르게 작아지고 어두워짐(70ms) + 진동 8ms + 「톡」,
## 떼면 살짝 넘쳤다가(1.02~1.06배) 말랑하게 돌아옴. 주 버튼은 뗄 때 위에서 빛이 한 번 스침.
const PRESS := {"soft": [0.96, 1.03, 0.92], "primary": [0.97, 1.02, 0.90], "icon": [0.92, 1.06, 0.90]}
static var _tok_player: AudioStreamPlayer


static func press(b: BaseButton, kind := "soft") -> void:
	var v: Array = PRESS.get(kind, PRESS["soft"])
	var center := func(): b.pivot_offset = b.size / 2
	b.resized.connect(center)
	center.call()
	b.button_down.connect(func():
		if b.has_meta("_fx"):
			var t0: Tween = b.get_meta("_fx")
			if t0 and t0.is_valid():
				t0.kill()
		var tw := b.create_tween().set_parallel(true)
		tw.tween_property(b, "scale", Vector2.ONE * float(v[0]), 0.07).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "modulate", Color(v[2], v[2], v[2]), 0.07)
		b.set_meta("_fx", tw)
		_tok(1.0 if kind != "primary" else 1.35)
		var sv = b.get_tree().root.get_node_or_null("Save") if b.is_inside_tree() else null
		if sv and sv.has_method("buzz"):
			sv.buzz(12 if kind == "primary" else 8))
	b.button_up.connect(func():
		if b.has_meta("_fx"):
			var t0: Tween = b.get_meta("_fx")
			if t0 and t0.is_valid():
				t0.kill()
		var tw := b.create_tween()
		tw.tween_property(b, "modulate", Color.WHITE, 0.07)
		tw.tween_property(b, "scale", Vector2.ONE * float(v[1]), 0.09).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		b.set_meta("_fx", tw)
		if kind == "primary":
			_shine(b))


## 주 버튼 위로 빛이 한 번 스침 (0.5초)
static func _shine(b: Control) -> void:
	if not b.is_inside_tree() or b.size.x < 20:
		return
	var clip := Control.new()
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.size = b.size
	b.add_child(clip)
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0, 0.5, 1])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 64
	gt.height = 4
	var band := TextureRect.new()
	band.texture = gt
	band.stretch_mode = TextureRect.STRETCH_SCALE
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.size = Vector2(b.size.x * 0.35, b.size.y * 1.6)
	band.rotation = 0.35
	band.position = Vector2(-band.size.x * 1.5, -b.size.y * 0.3)
	clip.add_child(band)
	var tw := clip.create_tween()
	tw.tween_property(band, "position:x", b.size.x + band.size.x * 0.5, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(clip.queue_free)


## 버튼 누름 「톡」 (30ms, 나무·플라스틱 느낌). 효과음 끄기를 따름.
static func _tok(pitch := 1.0) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var sv = tree.root.get_node_or_null("Save")
	if sv and bool(sv.d.get("muted", false)):
		return
	if _tok_player == null or not is_instance_valid(_tok_player):
		var rate := 22050
		var n := int(rate * 0.035)
		var data := PackedByteArray()
		data.resize(n * 2)
		for i in n:
			var tt := float(i) / rate
			var env := exp(-tt * 140.0)
			var v2 := (sin(TAU * 1250.0 * tt) * 0.6 + sin(TAU * 2600.0 * tt) * 0.25) * env * 0.5
			data.encode_s16(i * 2, int(clampf(v2, -1, 1) * 32767))
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = rate
		wav.data = data
		_tok_player = AudioStreamPlayer.new()
		_tok_player.stream = wav
		_tok_player.volume_db = -10.0
		tree.root.add_child(_tok_player)
	_tok_player.pitch_scale = pitch
	_tok_player.play()


## 시안에서 뽑은 컬러 리소스 (assets/ui/art). px: 화면에 보일 크기
## 줄인 그림은 이름·크기마다 한 번만 만들어 두고 다시 써요 (예전엔 부를 때마다 LANCZOS 로 줄여서 한 번에 약 0.5ms)
static var _art_cache := {}


static func art(name: String, px := 0) -> Texture2D:
	var key := "%s@%d" % [name, px]
	if px > 0 and _art_cache.has(key):
		return _art_cache[key]
	var t: Texture2D = load("res://assets/ui/art/%s.png" % name)
	if px <= 0 or t == null:
		return t
	var img := t.get_image()
	var k := float(px) / maxf(img.get_width(), img.get_height())
	img.resize(maxi(1, int(img.get_width() * k)), maxi(1, int(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	var out := ImageTexture.create_from_image(img)
	_art_cache[key] = out
	return out


## 작은 리소스를 k배 키워서 (LANCZOS) — 확대 흐림을 줄여요
static func art_up(path: String, k := 2.0) -> Texture2D:
	var key := "%s*%.2f" % [path, k]
	if _art_cache.has(key):
		return _art_cache[key]
	var t: Texture2D = load(path)
	if t == null:
		return null
	var img := t.get_image()
	img.resize(int(img.get_width() * k), int(img.get_height() * k), Image.INTERPOLATE_LANCZOS)
	var out := ImageTexture.create_from_image(img)
	_art_cache[key] = out
	return out


static func icon(name: String, day := false) -> Texture2D:
	return load("res://assets/ui/icons_%s/ic_%s.png" % ["day" if day else "night", name])


## 아이콘 + 글자 세로 버튼 (독·아이템 칸)
static func icon_btn(ic: String, text: String, day := false, h := 132) -> Button:
	var b := btn("", "sec", 24, day)
	b.custom_minimum_size = Vector2(0, h)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var t := TextureRect.new()
	var nav := "res://assets/ui/pack/nav_%s.png" % ic
	t.texture = load(nav) if ResourceLoader.exists(nav) else icon(ic, true)
	t.custom_minimum_size = Vector2(48, 48)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.name = "Icon"
	v.add_child(t)
	if text != "":
		var l := lbl(text, 26, CREAM_TEXT, "b")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.name = "Text"
		v.add_child(l)
	return b


## 정사각 아이콘 버튼 (게임 상단 42×42 → 84)
static func square_icon(ic: String, filled := false) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	var st := cream_btn(28) if filled else sb(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 28, Vector2(16, 16))
	st.content_margin_left = 16
	st.content_margin_right = 16
	st.content_margin_top = 16
	st.content_margin_bottom = 16
	for s in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(s, st)
	b.icon = icon(ic, filled)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(84, 84)
	press(b, "icon")
	return b


# ── 선 장식
## 양끝이 흐려지는 1px 선 (점 2개 선택)
class GradLine extends Control:
	var col := Color(0.494, 0.941, 0.784, 0.28)
	var dots := false
	func _init(c := Color(0.494, 0.941, 0.784, 0.28), with_dots := false) -> void:
		col = c
		dots = with_dots
		custom_minimum_size.y = 12
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var y := size.y / 2
		var n := 24
		for i in n:
			var t0 := float(i) / n
			var t1 := float(i + 1) / n
			var a := 1.0 - absf((t0 + t1) - 1.0)
			draw_line(Vector2(size.x * t0, y), Vector2(size.x * t1, y), Color(col, col.a * a), 2)
		if dots:
			for t in [0.16, 0.84]:
				draw_circle(Vector2(size.x * t, y), 5, Color(col, minf(1, col.a * 3)))


class DashLine extends Control:
	var col := Color(0.494, 0.941, 0.784, 0.28)
	var vertical := false
	func _init(c := Color(0.494, 0.941, 0.784, 0.28), vert := false) -> void:
		col = c
		vertical = vert
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if vert:
			custom_minimum_size.x = 4
		else:
			custom_minimum_size.y = 4
	func _draw() -> void:
		if vertical:
			draw_dashed_line(Vector2(size.x / 2, 0), Vector2(size.x / 2, size.y), col, 2, 8)
		else:
			draw_dashed_line(Vector2(0, size.y / 2), Vector2(size.x, size.y / 2), col, 2, 8)


## 메인 화면 바깥 둥근 모서리 브래킷 (메인만)
class Brackets extends Control:
	var col := Color("#4CC6B1")
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
	func _corner(o: Vector2, dx: float, dy: float) -> void:
		var L := 52.0
		var r := 17.0
		var pts := PackedVector2Array()
		pts.append(o + Vector2(0, dy * L))
		pts.append(o + Vector2(0, dy * r))
		for k in range(1, 8):
			var a := PI / 2 * k / 8.0
			pts.append(o + Vector2(dx * (r - r * sin(a)), dy * (r - r * cos(a))))
		pts.append(o + Vector2(dx * r, 0))
		pts.append(o + Vector2(dx * L, 0))
		draw_polyline(pts, col, 3.2, true)
	func _draw() -> void:
		var m := 24.0
		var w := size.x
		var h := size.y
		_corner(Vector2(m, m), 1, 1)
		_corner(Vector2(w - m, m), -1, 1)
		_corner(Vector2(m, h - m), 1, -1)
		_corner(Vector2(w - m, h - m), -1, -1)
		# 브래킷 사이 위·아래 흐려지는 선
		for y in [m, h - m]:
			var n := 30
			for i in n:
				var t0 := float(i) / n
				var t1 := float(i + 1) / n
				var a := 1.0 - absf((t0 + t1) - 1.0)
				draw_line(Vector2(88 + (w - 176) * t0, y), Vector2(88 + (w - 176) * t1, y), Color(col, 0.35 * a), 2)
		# 왼쪽 눈금
		for i in 12:
			draw_line(Vector2(40, 330 + i * 14), Vector2(40 + (14 if i == 0 else 9), 330 + i * 14), Color(col, 0.6 if i == 0 else 0.35), 3 if i == 0 else 2)
		# 오른쪽 점선 자
		for i in 14:
			draw_circle(Vector2(w - 40, 330 + i * 16), 2, Color(col, 0.35))
