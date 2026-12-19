extends RefCounted
## 디자인 보기 섬 (스위치 isle_showcase, 사용자 요청 2026-12-09)
## 해금 없이 홈 섬 넘기기 뒤쪽에 붙는 「섬 디자인 구경용」 섬들. 몰랑이는 살지 않아요. data/islands.json "showcase".
##   coral : 세계관 섬 — 흰 산호 절벽 + 이끼 윗면 + 흰 돔(흰 요람), 메가킷 풀·꽃
##   kay   : 참고 이미지(KayKit) 느낌 — 초록 계단 + 회색 바위 절벽, 사용자 Nature_Assets 소품
##   mk    : 지브리 숲 — 따뜻한 흙 절벽, Quaternius Stylized Nature MegaKit(CC0)
## 땅은 코드로 지어요: 물결 테두리 층을 쌓고, 윗면 가장자리엔 풀이 흘러내린 띠, 옆면은 띠마다 살짝 들어간 바위층.
## 풀·잎·꽃은 shaders/foliage_wind.gdshader 로 늘 살랑거리고, 가끔 돌풍이 섬을 가로질러 지나가요.

const WIND := preload("res://shaders/foliage_wind.gdshader")
const KA := "res://assets/nature_ka/island_props.glb"
const MK := "res://assets/nature_mk/"

static var _ka_root: Node3D
static var _parts := {}      # "src:name" → [[Mesh(바람 재질), Transform3D], ...]
static var _land_mat: StandardMaterial3D
static var _layouts := {}    # kind → 모양 (한 번 만들면 기억 — 몰랑이 발밑 높이를 매 프레임 물어봐요)
static var blocked := {}     # kind → [[Vector2, 반지름], ...] 나무·바위·덤불·돔 자리 (몰랑이가 피해 다녀요)


# ───────────────────────── 블록 스테이지 섬 "stage_land" (사용자 요청 2026-12-10) ─────────────────────────
## 블렌더에서 블록으로 지은 섬(D:\\Molang\\Modeling\\ground_test\\stage_land_blockout.blend)을 통째로 내보낸 모델.
## 칸 높이는 아래 표(줄 = z 방향 12칸, 글자 = x 방향 12칸, 숫자 = 층 · 0 = 땅 없음). 블록 한 칸 = 1.
const STAGE_GLB := "res://assets/stage_land/stage_land.glb"
const STAGE_ROWS := ["044333333222", "444333332222", "333333332343", "333333332333", "333333332333", "333333332211", "333222222111", "543222221111", "443222211111", "344222111111", "222221111111", "222211111110"]
const STAGE_STAIRS := [Vector2i(5, 6), Vector2i(5, 10), Vector2i(8, 4), Vector2i(10, 5), Vector2i(2, 5)]      # 계단 칸은 반 층 높아요
## 돔·나무·유리병·파이프·산호 자리 (몰랑이가 피해 다녀요): [칸 (a, b), 반지름]
const STAGE_BLOCKED := [[Vector2(5, 3), 2.7], [Vector2(7.6, 2.5), 0.9], [Vector2(1, 1), 0.6], [Vector2(0, 10), 0.6], [Vector2(11, 0), 0.6], [Vector2(1, 6), 0.7], [Vector2(9.3, 3), 0.8], [Vector2(6, 6), 0.5], [Vector2(1, 3), 0.7], [Vector2(10, 6), 0.7], [Vector2(8, 1), 0.4], [Vector2(0, 8), 0.4], [Vector2(3, 9), 0.3], [Vector2(10, 4), 0.3]]


static func _stage_h(p: Vector2) -> float:
	var a := roundi(p.x) + 6
	var b := roundi(p.y) + 6
	if a < 0 or b < 0 or a >= 12 or b >= 12:
		return -INF
	var lv := int(str(STAGE_ROWS[b])[a])
	if lv <= 0:
		return -INF
	return float(lv) + (0.5 if STAGE_STAIRS.has(Vector2i(a, b)) else 0.0)


static func _stage_build() -> Node3D:
	var root := Node3D.new()
	root.name = "Showcase_stage_land"
	var ps := load(STAGE_GLB) as PackedScene
	if ps:
		var n := ps.instantiate() as Node3D
		n.scale = Vector3.ONE / 0.46
		n.position = Vector3(-0.5, 0, -0.5)
		root.add_child(n)
	var bl: Array = []
	for q in STAGE_BLOCKED:
		bl.append([(q[0] as Vector2) - Vector2(6, 6), float(q[1])])
	blocked["stage_land"] = bl
	return root


# ───────────────────────── 새 홈 맵 "home_d1" (사용자 요청 2026-12-16 — 중층 연구소) ─────────────────────────
## 블렌더 D1_Moss.blend 의 「D1 • White Reef」 화면에 보이는 것만 통째로 내보낸 모델 (assets/home_d1/home_d1.glb).
## 땅 16 × 14 칸. 줄 = 뒤 → 앞(z −7 … 6), 글자 = 왼 → 오(x −8 … 7), 숫자 = 층(0 이 맨 아래 단) · "." = 땅 없음. 블록 한 칸 = 1.
const D1_GLB := "res://assets/home_d1/home_d1.glb"
const D1_ROWS := ["....2330........", "...22330000222..", "..2222200002221.", ".02222200001222.", ".02222000001211.", "0022220000011111", "0000000000001111", "0000000000001111", "0000000000000000", ".000000000000000", ".00000000000000.", ".00000000000000.", "..000000000000..", "....00000000...."]
## (아래 자리는 블렌더 칸 기준 — 지을 때 게임 칸으로 돌려요)
## 연구소·배양관·큰 나무·잠든 기계·바위·산호·계단·파이프 자리 (몰랑이가 피해 다녀요): [(x, z), 반지름]
const D1_BLOCKED := [[Vector2(-4.8, -4.1), 2.9], [Vector2(-5.4, -0.4), 1.1], [Vector2(-3.5, -0.6), 0.95], [Vector2(4.9, 1.0), 1.3], [Vector2(3.9, -5.5), 1.0], [Vector2(-6.9, 0.5), 1.0], [Vector2(-5.5, 1.1), 0.7], [Vector2(3.2, 5.0), 0.6], [Vector2(6.4, -0.7), 0.9], [Vector2(2.7, -2.4), 0.5], [Vector2(-1.2, -1.4), 1.3], [Vector2(-4.9, 3.7), 1.2]]
const D1_PLATES := ["Reef_01_Sky", "Reef_02_Forest", "Reef_03_Ruins", "Reef_04_Trees"]      # 뒤 배경 그림 4장
## 색 맞추기 값 (블렌더 화면과 나란히 놓고 맞춘 것 — 여기만 고치면 돼요)
## [승인 시안 2026-12-16] tile·moss·side·line·bark·liquid·cushion·mushroom 은 사용자가 승인한 Godot 홈 D1 시안 값 (색은 sRGB, side 만 linear 곱)
const D1_LOOK := {"tile": Color(0.975, 0.958, 0.922), "moss": Color(0.68, 0.73, 0.405), "moss_dark": Color(0.53, 0.64, 0.28), "tree_moss": 0.06, "plate_gain": 1.0, "haze": 0.115, "back": Color(0.91, 0.92, 0.90),
	"side": Vector3(0.89, 0.90, 0.94), "side_deep": 0.0, "line": 0.05,
	"bark": Color(0.955, 0.931, 0.906), "bark_normal": 0.45, "bark_rough": 0.88,
	"liquid": Color(0.51, 0.84, 0.40, 0.94), "liquid_glow": Color(0.36, 0.67, 0.23), "liquid_energy": 0.36,
	"cushion": Color(0.66, 0.705, 0.36), "mushroom_glow": Color(1.0, 0.96, 0.66), "mushroom_energy": 0.96,
	"sun": 1.0, "sun_color": Color(1.0, 0.97, 0.95), "sun_rot": Vector3(-78, 100, 0), "amb": 0.5, "amb_color": Color(0.84, 0.82, 1.0), "fill": 0.1, "fill_color": Color(0.85, 0.9, 1.0), "rim": 0.0, "exposure": 1.0, "glow": 0.05,
	"fog_top": Color(0.93, 0.90, 0.92), "fog_bottom": Color(0.90, 0.86, 0.90)}
## 배경 그림 재질 값 [감마, 채도, 색 곱, 밝기] — 블렌더 Plate_* 재질에서 읽은 그대로
## [감마, 채도, 색 곱(밝기 포함)]. 감마·채도는 블렌더 Plate_* 재질 값, 색 곱은 참고 이미지(분홍빛 큰 나무 · 따뜻한 흰 하늘)에 맞춘 것
const D1_PLATE_LOOK := {"Plate_01_Sky": [1.03, 1.12, Vector3(1.22, 1.25, 1.2), 1.0], "Plate_02_Forest": [1.16, 0.53, Vector3(0.98, 1.08, 1.1), 1.0], "Plate_03_Ruins": [1.32, 1.13, Vector3(1.1, 1.2, 1.18), 1.0], "Plate_04_Trees": [1.05, 0.34, Vector3(1.14, 1.0, 1.07), 1.0]}
static var d1_plates := true      # false = 배경 그림 4장을 안 보여 줘요 (main.gd 가 스위치 home_d1_plates 로 정해요)
static var d1_grow := 1.0         # 바닥 이끼가 퍼진 정도 0~1 (main.gd 가 몰랑이 수로 정해요 · data/home_stage.json)


## 게임 카메라는 섬을 +x 쪽에서 봐요. 블렌더의 앞(−y)이 그쪽을 보게 모델을 90° 돌려 놓아서, 게임 칸 (x, z) = 블렌더 칸 (−z, x)
static func _d1_base(p: Vector2) -> float:
	var bs := _d1_level(p)
	if bs == -INF:
		return -INF
	if d1_stage_on and _d1_stage_of(Vector2i(roundi(p.x), roundi(p.y))) > d1_stage:
		return -INF      # 아직 안 생긴 땅
	return bs


## 단계와 상관없이 그 칸의 땅 높이 (없으면 -INF)
static func _d1_level(p: Vector2) -> float:
	var a := -roundi(p.y) + 8
	var b := roundi(p.x) + 7
	if a < 0 or b < 0 or a >= 16 or b >= 14:
		return -INF
	var ch := str(D1_ROWS[b])[a]
	if ch == ".":
		return -INF
	return 1.0 + float(int(ch))


# ───────── 5단계로 늘어나는 땅 [사용자 요청 2026-12-16] ─────────
## 바닥은 합친 모델 대신 블록을 낱개(MultiMesh 한 덩어리)로 깔고, 단계가 오를 때마다 칸과 그 위 구조물이 나타나요.
## 어느 칸이 몇 단계인지는 data/home_stage.json (칸 [i, j] → 게임 칸 (6 − j, 8 − i)).
static var d1_stage := 5           # 지금 단계 1~5 (main.gd 가 몰랑이 수로 정해요)
static var d1_stage_on := true     # false = 단계 없이 섬 전체 (스위치 d1_stage_grow)
static var _d1_stage_map := {}     # Vector2i(게임 칸) → 단계
## [사용자 요청 2026-12-16 밤] 땅은 처음부터 다 있고, 몰랑이가 나타날 때마다 섬이 꾸며져요:
## 연구소·계단·큰 나무 같은 구조물은 그대로, 이끼 방석·돌·버섯·작은 산호·뿌리가 연구소 앞에서부터 하나씩 나타나요.
const D1_DECOR := ["D1_Lip", "Edge_Moss", "River_Stone", "SC_mushroom", "Citrus_Cluster", "SC_coral_shrub", "RootCascade", "RootFan", "Pipe_Moss", "SC_sponge_rock"]
const D1_DECOR_FROM := Vector2(-1.5, 4.0)      # 여기(연구소 앞)에서 가까운 것부터 나타나요
static var d1_decor_on := true      # false = 꾸밈도 처음부터 전부 (스위치 d1_decor_grow)
static var d1_decor_frac := 1.0     # 꾸밈이 나타난 정도 0~1 (main.gd 가 몰랑이 수로 정해요)
static var d1_step := 999           # 섬 살리기 단계 (scripts/revive.gd · 999 = 안 씀, 덩굴이 처음부터)
static var d1_vines := {}           # 덩굴 {마디 이름 앞부분: 나타나는 단계}
static var d1_fill := 1.0           # 배양관 물 높이 0~1
static var d1_mush := 1.0           # 버섯 불 0~1
static var d1_merge := true         # 같은 재질 덩어리 합쳐 그리기 (스위치 home_merge)
const D1_FAR_LAYER := 1 << 10      # 먼 바위만 비추는 층: main.gd 의 그림자 없는 해(sun_far)가 비춰요
static var d1_decor_steps := 0      # 섬 살리기 단계 수 (> 0 이면 단계마다 가까이 모인 꾸밈 한 묶음씩 — 카메라가 그 묶음을 비춰요) [사용자 요청 2026-12-18]
static var d1_decor_min := 4        # 첫 몰랑이 때부터 보이는 개수
## 자리로 정하기 어려운 구조물은 이름으로 단계를 정해요 (이름 앞부분 → 단계)
const D1_STAGE_BY_NAME := {"SC_broken_shell": 1, "SC_tube": 1, "Culture_Brace": 1, "SC_sponge_rock": 1, "Return_Pipe": 1,
	"HS_Spiral": 2, "Lab_Return": 2, "Lab_Back_Steps": 2, "Pipe_Moss": 2,
	"Reef_D1_Trunk": 3, "Tree_": 3, "RootFan": 3, "VineRopeCard": 3, "VineLeaves": 3,
	"SC_machine": 4, "Upper_Steps": 4}


static func _d1_stages() -> Dictionary:
	if _d1_stage_map.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/home_stage.json"))
		if d is Dictionary:
			var st: Array = (d as Dictionary).get("stages", [])
			for si in st.size():
				for c in st[si].get("cells", []):
					_d1_stage_map[Vector2i(6 - int(c[1]), 8 - int(c[0]))] = si + 1
		if _d1_stage_map.is_empty():
			_d1_stage_map[Vector2i(999, 999)] = 1
	return _d1_stage_map


static func _d1_stage_of(c: Vector2i) -> int:
	return int(_d1_stages().get(c, 1))


## 땅이 아닌 자리(섬 가장자리 밖으로 걸친 이끼·뿌리)는 가장 가까운 땅 칸의 단계
static func _d1_stage_near(p: Vector2) -> int:
	var best := 5
	var bd := 1e9
	for c in _d1_stages():
		var dd := Vector2(c).distance_squared_to(p)
		if dd < bd:
			bd = dd
			best = int(_d1_stage_map[c])
	return best


## 낱개 블록 바닥을 깔아요 (단계 순으로 줄 세워서, 보이는 개수만 바꾸면 땅이 늘어요)
static func _d1_grid(root: Node3D, model: Node) -> void:
	var gm: ShaderMaterial = null
	var st := [model]
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n is MeshInstance3D:
			for i in (n as MeshInstance3D).get_surface_override_material_count():
				var sm := (n as MeshInstance3D).get_surface_override_material(i) as ShaderMaterial
				if sm and sm.get_shader_parameter("moss_field") != null:
					gm = sm
					(n as MeshInstance3D).visible = false      # 합친 바닥 모델은 숨겨요
					n.set_meta("d1_ground", true)
		for c in n.get_children():
			st.append(c)
	if gm == null:
		return
	var items: Array = []      # [단계, x, y가운데, z]
	for c in _d1_stages():
		var lv := _d1_level(Vector2(c.x, c.y))
		if lv == -INF:
			continue
		for k in range(-1, int(lv)):
			items.append([int(_d1_stage_map[c]), c.x, float(k) + 0.5, c.y])
	items.sort_custom(func(a, b): return a[0] < b[0])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	mm.mesh = box
	mm.instance_count = items.size()
	var counts := [0, 0, 0, 0, 0, 0]
	for i in items.size():
		var it: Array = items[i]
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(it[1], it[2], it[3])))
		mm.set_instance_custom_data(i, Color(it[1], it[2], it[3], float(it[0])))
		counts[int(it[0])] += 1
	var mat := gm.duplicate() as ShaderMaterial
	mat.set_shader_parameter("grid_mode", true)
	mat.set_shader_parameter("cell", 1.0)
	var mi := MultiMeshInstance3D.new()
	mi.name = "D1_GridBlocks"
	mi.multimesh = mm
	mi.material_override = mat
	mi.set_meta("d1_counts", counts)
	root.add_child(mi)


## 구조물마다 몇 단계에 나타날지 적어 둬요 (모델을 처음 지을 때 한 번).
## 모델 안의 묶음(빈 마디)은 건너뛰고, 실제 덩어리마다 — 이름표(D1_STAGE_BY_NAME)가 있으면 그 단계, 없으면 서 있는 칸의 단계.
static func _d1_assign_stage(model: Node3D) -> void:
	_d1_assign_walk(model, model.transform)
	var list := d1_decor_nodes(model, false)      # 가까운 순으로 번호 매기기
	list.sort_custom(func(a, b): return float(a.get_meta("d1_decor_d")) < float(b.get_meta("d1_decor_d")))
	if d1_decor_steps > 0:
		# 단계 묶음: 아직 안 쓴 것 중 연구소 앞에서 가장 가까운 것부터, 그 둘레의 가까운 것들을 한 묶음으로
		var out: Array = list.slice(0, d1_decor_min)
		var rest: Array = list.slice(d1_decor_min)
		for k in range(1, d1_decor_steps + 1):
			var n := d1_decor_count_at(list.size(), float(k) / d1_decor_steps) - out.size()
			var grp: Array = []
			var ctr := Vector2.ZERO
			while grp.size() < n and not rest.is_empty():
				var bi := 0
				if not grp.is_empty():
					for i in rest.size():
						if (rest[i].get_meta("d1_decor_p") as Vector2).distance_to(ctr) < (rest[bi].get_meta("d1_decor_p") as Vector2).distance_to(ctr):
							bi = i
				grp.append(rest[bi])
				rest.remove_at(bi)
				ctr = Vector2.ZERO
				for g in grp:
					ctr += g.get_meta("d1_decor_p") / float(grp.size())
			out.append_array(grp)
		list = out + rest
	for i in list.size():
		list[i].set_meta("d1_decor_i", i)


## 꾸밈 마디들 (sorted = 번호 순)
static func d1_decor_nodes(root: Node, sorted := true) -> Array:
	var out: Array = []
	var st := [root]
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n.has_meta("d1_decor_d"):
			out.append(n)
			continue
		for c in n.get_children():
			st.append(c)
	if sorted:
		out.sort_custom(func(a, b): return int(a.get_meta("d1_decor_i", 0)) < int(b.get_meta("d1_decor_i", 0)))
	return out


## 지금 보여야 하는 꾸밈 개수
static func d1_decor_count(total: int) -> int:
	if not d1_decor_on:
		return total
	return d1_decor_count_at(total, d1_decor_frac)


static func d1_decor_count_at(total: int, frac: float) -> int:
	if d1_decor_steps > 0:      # 처음 d1_decor_min 개 + 단계마다 고르게 (첫 단계부터 새것이 생겨요)
		return clampi(d1_decor_min + int(ceil(float(total - d1_decor_min) * frac - 0.0001)), 0, total)
	return clampi(maxi(d1_decor_min, int(ceil(float(total) * frac))), 0, total)


static func _d1_assign_walk(n: Node, t: Transform3D) -> void:
	for c in n.get_children():
		if not (c is Node3D):
			continue
		var nm := str(c.name)
		if c.has_meta("d1_ground") or nm == "D1_GridBlocks" or (nm.begins_with("Reef_") and not nm.begins_with("Reef_D1")):
			continue
		var ct := t * (c as Node3D).transform
		var s := 0
		for k in D1_STAGE_BY_NAME:
			if nm.begins_with(k):
				s = int(D1_STAGE_BY_NAME[k])
		if s == 0 and c is MeshInstance3D and (c as MeshInstance3D).mesh:
			var pos := ct * (c as MeshInstance3D).mesh.get_aabb().get_center()
			var cell := Vector2i(roundi(pos.x), roundi(pos.z))
			s = _d1_stage_of(cell) if _d1_stages().has(cell) else _d1_stage_near(Vector2(pos.x, pos.z))
		var decor := false
		for k2 in D1_DECOR:
			if nm.begins_with(k2):
				decor = true
		if _d1_vine_at(nm) > 0:
			decor = false      # 덩굴은 섬 살리기 단계로 나타나요 (d1_apply_vines)
		if decor:
			var dp := ct.origin
			if c is MeshInstance3D and (c as MeshInstance3D).mesh:
				dp = ct * (c as MeshInstance3D).mesh.get_aabb().get_center()
			c.set_meta("d1_decor_d", Vector2(dp.x, dp.z).distance_to(D1_DECOR_FROM))
			c.set_meta("d1_decor_p", Vector2(dp.x, dp.z))
			c.set_meta("d1_scale", (c as Node3D).scale)
		if s > 0:
			c.set_meta("d1_stage", s)
		elif not decor:
			_d1_assign_walk(c, ct)


## 지금 단계에 맞게 땅 칸 수와 구조물을 보이거나 숨겨요
static func d1_apply_stage(root: Node) -> void:
	var stg := d1_stage if d1_stage_on else 5
	var st := [root]
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n is MultiMeshInstance3D and n.has_meta("d1_counts"):
			var cnt: Array = n.get_meta("d1_counts")
			var vis := 0
			for i in range(1, stg + 1):
				vis += int(cnt[i])
			(n as MultiMeshInstance3D).multimesh.visible_instance_count = vis
		elif n.has_meta("d1_decor_d"):
			continue
		elif n.has_meta("d1_stage"):
			(n as Node3D).visible = int(n.get_meta("d1_stage")) <= stg
			continue
		for c in n.get_children():
			st.append(c)
	var dl := d1_decor_nodes(root)
	var show_n := d1_decor_count(dl.size())
	for i in dl.size():
		var dn := dl[i] as Node3D
		dn.visible = i < show_n and (not dn.has_meta("d1_stage") or int(dn.get_meta("d1_stage")) <= stg)
		dn.scale = dn.get_meta("d1_scale", dn.scale)
	for v in d1_vine_nodes(root):
		(v as Node3D).visible = int(v.get_meta("d1_vine")) <= d1_step
	d1_set_mush(root, d1_mush)
	d1_set_liquid(root, d1_fill)
	d1_batch_decor(root)


static func _d1_vine_at(nm: String) -> int:
	for k in d1_vines:
		if nm.begins_with(str(k)):
			return int(d1_vines[k])
	return 0


static func _d1_mark_vines(n: Node) -> void:
	var at := _d1_vine_at(str(n.name))
	if at > 0 and n is Node3D:
		n.set_meta("d1_vine", at)
		n.set_meta("d1_scale", (n as Node3D).scale)
	for c in n.get_children():
		_d1_mark_vines(c)


static func d1_vine_nodes(root: Node) -> Array:
	var out: Array = []
	var st := [root]
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n.has_meta("d1_vine"):
			out.append(n)
		for c in n.get_children():
			st.append(c)
	return out


## 버섯 불 세기 0~1 (합친 덩어리도 같은 재질이라 같이 밝아져요)
static func d1_set_mush(root: Node, v: float) -> void:
	for m in root.get_meta("d1_mush_mats", []):
		(m as BaseMaterial3D).emission_energy_multiplier = float(D1_LOOK["mushroom_energy"]) * (0.06 + 0.94 * v if v < 1.0 else 1.0)


## 배양관 물 높이: 지금 단계에 부은 만큼 차올라요 (0~1)
static func d1_set_liquid(root: Node, v: float) -> void:
	var st := [root]
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n is MeshInstance3D and str(n.name).begins_with("D1_Liquid"):
			var l := n as MeshInstance3D
			if not l.has_meta("y0"):
				l.set_meta("y0", l.position.y - (l.mesh as CylinderMesh).height * 0.5)
			var k := lerpf(0.5, 1.0, clampf(v, 0.0, 1.0))
			l.scale.y = k
			l.position.y = float(l.get_meta("y0")) + (l.mesh as CylinderMesh).height * 0.5 * k
		for c in n.get_children():
			st.append(c)


# ───────── 같은 재질끼리 합쳐 그리기 (스위치 home_merge) [사용자 요청 2026-12-17 최적화] ─────────
## 그리기 횟수를 줄여요. 단계로 나타나는 것(꾸밈·덩굴·땅 단계)과 투명한 유리·물·배경 그림은 빼고, 먼 바위는 따로 한 묶음.
static func _d1_merge(root: Node3D, model: Node3D) -> void:
	if not d1_merge or d1_stage_on:
		return
	var near := {}
	var far := {}
	var gone: Array = []
	var st := [[model, model.transform, false]]
	while not st.is_empty():
		var q: Array = st.pop_back()
		var n: Node = q[0]
		if n.has_meta("d1_decor_d") or n.has_meta("d1_vine") or n.has_meta("d1_ground") or D1_PLATES.has(str(n.name)):
			continue
		var is_far: bool = q[2] or (str(n.name).begins_with("Reef_") and not str(n.name).begins_with("Reef_D1"))
		for c in n.get_children():
			if c is Node3D:
				st.append([c, q[1] * (c as Node3D).transform, is_far])
		if not (n is MeshInstance3D) or (n as MeshInstance3D).mesh == null or not (n as MeshInstance3D).visible:
			continue
		var mi := n as MeshInstance3D
		var ok := mi.material_override == null and mi.mesh is ArrayMesh
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			if not (m is BaseMaterial3D) or (m as BaseMaterial3D).transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS]:
				ok = false
		if not ok:
			if is_far:
				mi.layers = D1_FAR_LAYER
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue
		var by := far if is_far else near
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			if not by.has(m):
				by[m] = []
			by[m].append([mi.mesh, i, q[1]])
		gone.append(mi)
	_d1_join(root, near, "D1_Merged", false)
	_d1_join(root, far, "Reef_Merged", true)      # 이름이 Reef_ 라 d1_backdrop 이 같이 숨겨요
	for mi in gone:
		(mi as MeshInstance3D).mesh = null


static func _d1_join(root: Node3D, by: Dictionary, nm: String, is_far: bool) -> Node3D:
	var box := Node3D.new()
	box.name = nm
	root.add_child(box)
	for m in by:
		var tool := SurfaceTool.new()
		for e in by[m]:
			tool.append_from(e[0], e[1], e[2])
		var o := MeshInstance3D.new()
		o.mesh = tool.commit()
		o.material_override = m
		if is_far:
			o.layers = D1_FAR_LAYER
			o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		box.add_child(o)
	return box


## 지금 보이는 꾸밈을 재질마다 한 덩어리로 (upto 번째 앞까지만 — 막 나타나는 것은 연출이 끝난 뒤에 다시 불러요)
static func d1_batch_decor(root: Node, upto := 9999) -> void:
	if not d1_merge or not (root is Node3D):
		return
	var old := root.get_node_or_null("D1_DecorBatch")
	if old:
		root.remove_child(old)
		old.free()
	var list := d1_decor_nodes(root)
	var show_n := mini(d1_decor_count(list.size()), upto)
	var by := {}
	for i in list.size():
		var dn := list[i] as Node3D
		if i >= show_n:
			continue
		dn.visible = false
		var t := dn.transform
		t.basis = Basis(dn.quaternion).scaled_local(dn.get_meta("d1_scale", dn.scale))
		var p := dn.get_parent()
		while p != root and p is Node3D:
			t = (p as Node3D).transform * t
			p = p.get_parent()
		var st := [[dn, t]]
		while not st.is_empty():
			var q: Array = st.pop_back()
			for c in (q[0] as Node).get_children():
				if c is Node3D:
					st.append([c, q[1] * (c as Node3D).transform])
			var mi := q[0] as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			for k in mi.mesh.get_surface_count():
				var m := mi.get_active_material(k)
				if not by.has(m):
					by[m] = []
				by[m].append([mi.mesh, k, q[1]])
	_d1_join(root as Node3D, by, "D1_DecorBatch", false)


## 몰랑이가 밟는 높이: 땅뿐 아니라 계단·이끼 방석·파이프·바위 위도 타고 다녀요 [사용자 요청 2026-12-16]
## 높이 지도 data/home_d1_height.json (모델을 위에서 내려다보고 잰 값). 너무 높은 것(구조체 꼭대기·배양관·큰 나무)은 못 올라가요.
const D1_TREE_BEHIND := [-8, -3, 1]      # 큰 산호 나무: z −8 … −3 줄은 x 1 보다 뒤로 못 가요
static var _d1_hm := {}


static func _d1_hmap() -> Dictionary:
	if _d1_hm.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/home_d1_height.json"))
		_d1_hm = d if d is Dictionary and (d as Dictionary).has("h") else {"h": []}
	return _d1_hm


## 높이 지도 한 눈금 (−1 땅 없음 · 999 못 올라감 · 그 밖엔 높이 × 20). 지도가 없으면 −2
static func _d1_raw(p: Vector2) -> int:
	var m := _d1_hmap()
	var hh: Array = m["h"]
	if hh.is_empty():
		return -2
	var res := float(m["res"])
	var xi := int(floor((p.x - float(m["x0"])) * res))
	var zi := int(floor((p.y - float(m["z0"])) * res))
	if xi < 0 or zi < 0 or xi >= int(m["w"]) or zi >= int(m["hgt"]):
		return -1
	return int(hh[zi * int(m["w"]) + xi])


static func _d1_h(p: Vector2) -> float:
	var bs := _d1_base(p)
	if bs == -INF:
		return -INF
	var v := _d1_raw(p)
	if v < 0 or v == 999:
		return bs
	return maxf(bs, float(v) / 20.0)


## 못 가는 칸: 칸 안에 「못 올라감」 눈금이 4분의 1 넘게 있으면
static func _d1_blocked() -> Array:
	var bl: Array = []
	for x in range(-8, 8):
		for z in range(-8, 9):
			if _d1_base(Vector2(x, z)) == -INF:
				continue
			var n := 0
			for i in 4:
				for j in 4:
					if _d1_raw(Vector2(x - 0.375 + i * 0.25, z - 0.375 + j * 0.25)) == 999:
						n += 1
			if n > 4:
				bl.append([Vector2(x, z), 0.3])
	# 구조물 뒤로는 안 가요 [사용자 요청 2026-12-16]: 카메라는 +x 쪽에 있으니, 같은 줄(z)에서 못 올라가는 칸보다 뒤(x 가 작은) 칸은 전부 막아요.
	# 큰 산호 나무는 가지가 넓어서 줄기 옆 줄들도 같이 막아요 (D1_TREE_BEHIND).
	var front := {}      # z → 그 줄에서 가장 앞에 있는 막힌 칸의 x
	for q in bl:
		var c := q[0] as Vector2
		front[int(c.y)] = maxi(int(front.get(int(c.y), -99)), int(c.x))
	for z in range(D1_TREE_BEHIND[0], D1_TREE_BEHIND[1] + 1):
		front[z] = maxi(int(front.get(z, -99)), D1_TREE_BEHIND[2])
	var have := {}
	for q in bl:
		have[q[0]] = true
	for z in front:
		for x in range(-8, int(front[z])):
			var c2 := Vector2(x, z)
			if _d1_base(c2) != -INF and not have.has(c2):
				bl.append([c2, 0.3])
	return bl


## 섬을 넘길 때마다 모델을 새로 지으면 뚝 끊겨서, 치운 홈 섬은 버리지 않고 여기 뒀다가 다시 써요 (최대 2개: 지금 섬 + 엿보기)
static var _d1_pool: Array = []


## 다 쓴 섬 노드를 치워요. 새 홈 맵이면 버리지 않고 보관.
static func release(n: Node) -> void:
	if str(n.name).begins_with("Showcase_forest_e4") and not n.is_queued_for_deletion() and (_pool.get("forest_e4", []) as Array).size() < 2:
		if n.get_parent():
			n.get_parent().remove_child(n)
		if not _pool.has("forest_e4"):
			_pool["forest_e4"] = []
		_pool["forest_e4"].append(n)
		return
	if str(n.name).begins_with("Showcase_lake_d2") and not n.is_queued_for_deletion() and (_pool.get("lake_d2", []) as Array).size() < 2:
		if n.get_parent():
			n.get_parent().remove_child(n)
		if not _pool.has("lake_d2"):
			_pool["lake_d2"] = []
		_pool["lake_d2"].append(n)
		return
	if str(n.name).begins_with("Showcase_home_d1") and _d1_pool.size() < 2 and not n.is_queued_for_deletion():
		if n.get_parent():
			n.get_parent().remove_child(n)
		_d1_pool.append(n)
	else:
		n.queue_free()


static func _d1_build() -> Node3D:
	while not _d1_pool.is_empty():
		var old: Variant = _d1_pool.pop_back()
		if is_instance_valid(old) and not (old as Node).is_queued_for_deletion():
			var o := old as Node3D
			o.transform = Transform3D.IDENTITY
			o.visible = true
			d1_backdrop(o, true)
			d1_set_grow(o, d1_grow)
			d1_apply_stage(o)
			blocked["home_d1"] = _d1_blocked()
			return o
	var root := Node3D.new()
	root.name = "Showcase_home_d1"
	var ps := load(D1_GLB) as PackedScene
	if ps:
		var n := ps.instantiate() as Node3D
		n.scale = Vector3.ONE / 0.46
		n.rotation.y = PI * 0.5
		n.position = Vector3(-0.5, 1.0, 23.0 / 0.46 + 0.5)      # 블렌더에서 땅 가운데가 x 23 · 맨 아래 단 윗면이 높이 0 (90° 돌린 뒤 자리)
		root.add_child(n)
		var made := {}
		_d1_fix(n, made)
		var mm: Array = []
		for src in made:
			if str((src as Material).resource_name).begins_with("HP_mushroom_glow"):
				mm.append(made[src])
		root.set_meta("d1_mush_mats", mm)
		_d1_grid(root, n)
		_d1_mark_vines(n)
		_d1_assign_stage(n)
		if d1_plates:
			# 하늘 그림 뒤를 받치는 안개 색 판: 좌우로 10° 돌려도 그림 가장자리 밖으로 밤하늘이 안 보이게
			var q := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(520, 360)
			q.mesh = qm
			var bm := StandardMaterial3D.new()
			bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			bm.albedo_color = D1_LOOK["back"]
			q.material_override = bm
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			q.rotation.y = PI * 0.5
			q.position = Vector3(-112, 20, 0)
			q.name = "D1_BackPanel"
			root.add_child(q)
	if Save.feat("home_d1_wide", true):
		_d1_wide(root)
	if root.get_child_count() > 0:
		_d1_merge(root, root.get_child(0) as Node3D)
	d1_apply_stage(root)
	blocked["home_d1"] = _d1_blocked() if not _d1_hmap()["h"].is_empty() else []
	return root


const D1_WATER_W := 0.42      # 뒤쪽 물 판 폭 배수 (1 = 블렌더 원본)
## 폴드 펼친 화면·가로 화면에서 배경 그림 옆이 회색으로 비지 않게: 그림을 좌우로 거울처럼 이어 붙이고 뒤쪽 물 판은 섬 뒤에 숨는 폭으로 줄여요
## (넓은 화면에서 판 끝이 뾰족한 하늘색 세모로 보였어요).
## 세로 폰에서는 화면 밖이라 그리지 않아요. 원본 glb 는 그대로 (스위치 home_d1_wide) [자동 결정 2026-12-17 03시]
static func _d1_wide(root: Node3D) -> void:
	for nm in D1_PLATES:
		var m := root.find_child(nm, true, false) as MeshInstance3D
		if m == null:
			continue
		var box := m.get_aabb()
		var x0 := box.position.x
		var w := box.size.x
		for k in ([-1, 1] if nm == "Reef_04_Trees" else [-2, -1, 1, 2]):
			var c := MeshInstance3D.new()
			c.mesh = m.mesh
			for i in m.mesh.get_surface_count():
				c.set_surface_override_material(i, m.get_active_material(i))
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			c.position.x = w * k if k % 2 == 0 else 2.0 * x0 + w * (k + 1)
			if k % 2 != 0:
				c.scale.x = -1.0
			m.add_child(c)
	var water := root.find_child("Reef_Basin", true, false) as MeshInstance3D
	if water:
		var cx := water.get_aabb().get_center().x
		water.position += water.basis.x * cx * (1.0 - D1_WATER_W)
		water.scale.x *= D1_WATER_W


## 내보내기에 안 실리는 재질(블렌더에서 수식으로 만든 것)을 고닷 재질로 바꿔요
## made = 이번에 지으면서 만든 복사 재질 (원본 재질 → 복사본). 같은 재질을 쓰는 여러 덩어리가 복사본 하나를 같이 써요
static func _d1_fix(n: Node, made: Dictionary = {}) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if D1_PLATES.has(str(mi.name)) and not d1_plates:
			mi.visible = false
		if str(mi.name).begins_with("SC_tube_liquid") and mi.mesh:
			# 배양관 액체: 모델은 숨기고 같은 자리에 고닷 액상(원기둥 + shaders/tube_liquid.gdshader)을 넣어요 [사용자 요청 2026-12-16]
			var bb := mi.mesh.get_aabb()
			var fill_h := bb.size.y * float(D1_LOOK.get("water_fill", 1.6))      # 물 높이: 모델에 있던 것보다 높게 채워요
			var cyl := CylinderMesh.new()
			cyl.top_radius = minf(bb.size.x, bb.size.z) * 0.5
			cyl.bottom_radius = cyl.top_radius
			cyl.height = fill_h
			cyl.radial_segments = 24
			cyl.rings = 4
			var lq := MeshInstance3D.new()
			lq.name = "D1_Liquid"
			lq.mesh = cyl
			lq.position = Vector3(bb.get_center().x, bb.position.y + fill_h * 0.5, bb.get_center().z)
			var lm := ShaderMaterial.new()
			lm.shader = load("res://shaders/tube_liquid.gdshader")
			lm.render_priority = -1      # 유리보다 먼저 그려서 유리 안에 비쳐 보이게
			lm.set_shader_parameter("half_h", fill_h * 0.5)
			lm.set_shader_parameter("radius", cyl.top_radius)
			lm.set_shader_parameter("phase", float(hash(str(mi.name)) % 100) * 0.07)
			var lc: Color = D1_LOOK["liquid"]      # 색은 승인 시안 값에서 (옆은 맑게 비치도록 진하기만 따로)
			lm.set_shader_parameter("top_color", lc.lightened(0.15))
			lm.set_shader_parameter("deep_color", lc.darkened(0.12))
			lm.set_shader_parameter("glow_color", D1_LOOK["liquid_glow"])
			lm.set_shader_parameter("glow", float(D1_LOOK["liquid_energy"]) * 1.4)
			lm.set_shader_parameter("alpha", float(D1_LOOK.get("water_alpha", 0.5)))
			lq.material_override = lm
			lq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.add_child(lq)
			mi.mesh = null
			return
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if m == null:
				continue
			var nm := m.resource_name
			if made.has(m):
				mi.set_surface_override_material(i, made[m])
				continue
			if nm.begins_with("D1 • Ground Growth"):
				var sm := ShaderMaterial.new()      # 바닥: 블렌더 재질 구조 그대로 (아이보리 타일 + UV 이끼 마스크)
				sm.shader = load("res://shaders/d1_ground.gdshader")
				sm.set_shader_parameter("moss_field", m.albedo_texture)
				sm.set_shader_parameter("tile_color", D1_LOOK["tile"])
				sm.set_shader_parameter("moss_color", D1_LOOK["moss"])
				sm.set_shader_parameter("growth", d1_grow)
				sm.set_shader_parameter("side_tint", D1_LOOK["side"])
				sm.set_shader_parameter("side_deep", D1_LOOK["side_deep"])
				sm.set_shader_parameter("line_dark", D1_LOOK["line"])
				mi.set_surface_override_material(i, sm)
			elif nm.begins_with("D1 • Bark Speckle"):
				# 큰 나무: 모델의 색·노멀 텍스처를 그대로 써요 (이끼 얼룩도 텍스처에 있음) · 노멀은 약하게 · 발광 없음
				# [사용자 요청 2026-12-16 밤] 승인 시안에서 뺐던 색 텍스처를 다시 연결 (껍질 단색 D1_LOOK.bark 는 텍스처가 없을 때만)
				# (다른 섬과 같이 쓰는 trunk_moss 셰이더는 안 써요)
				var tm := m.duplicate() as BaseMaterial3D      # 모델 재질(캐시된 공유 리소스)은 그대로 두고 복사본만 고쳐요
				tm.vertex_color_use_as_albedo = false
				tm.albedo_color = Color.WHITE if tm.albedo_texture != null else D1_LOOK["bark"]
				tm.normal_enabled = m.normal_texture != null
				tm.normal_scale = D1_LOOK["bark_normal"]
				tm.roughness = D1_LOOK["bark_rough"]
				tm.roughness_texture = null
				tm.metallic = 0.0
				tm.emission_enabled = false
				tm.cull_mode = BaseMaterial3D.CULL_BACK
				made[m] = tm
				mi.set_surface_override_material(i, tm)
			elif nm.begins_with("Plate_"):
				var pm := ShaderMaterial.new()      # 배경 그림: 블렌더의 감마·채도·색 곱·밝기 그대로, 빛은 안 받음
				pm.shader = load("res://shaders/d1_plate.gdshader")
				pm.set_shader_parameter("tex", m.emission_texture)
				var pv: Array = D1_PLATE_LOOK.get(nm.get_slice(".", 0), [1.0, 1.12, Vector3(0.78, 0.948, 1.07), 1.8])
				pm.set_shader_parameter("gamma", pv[0])
				pm.set_shader_parameter("saturation", pv[1])
				pm.set_shader_parameter("tint", pv[2])
				pm.set_shader_parameter("strength", float(pv[3]) * float(D1_LOOK["plate_gain"]))
				mi.set_surface_override_material(i, pm)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				# 모델 재질은 load() 캐시에 남는 공유 리소스라, 고칠 땐 복사본을 이 섬에만 덮어써요
				# (예전엔 원본을 고쳐서 섬을 다시 지을 때마다 안개 빛 곱이 쌓였어요)
				var dm := m.duplicate() as BaseMaterial3D
				if nm.begins_with("Reef_") and dm.emission_enabled:
					dm.emission_energy_multiplier *= float(D1_LOOK["haze"])      # 블렌더에서 안개 느낌으로 11.5% 섞은 빛
				elif nm.begins_with("Culture_liquid"):
					# 배양관 물 [승인 시안]: 맑은 연두 + 은은한 빛
					var lc: Color = D1_LOOK["liquid"]
					dm.albedo_color = lc
					if lc.a < 1.0 and dm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
						dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					dm.emission_enabled = true
					dm.emission = D1_LOOK["liquid_glow"]
					dm.emission_energy_multiplier = D1_LOOK["liquid_energy"]
				elif nm.begins_with("HP_mushroom_glow"):
					dm.emission_enabled = true      # 버섯 빛 [승인 시안]
					dm.emission = D1_LOOK["mushroom_glow"]
					dm.emission_energy_multiplier = D1_LOOK["mushroom_energy"]
				elif dm.emission_enabled and dm.emission_energy_multiplier > 1.0:
					dm.emission_energy_multiplier = 0.35
				if nm.begins_with("D1 • Cushion"):
					dm.albedo_color = D1_LOOK["cushion"]      # 이끼 방석 [승인 시안]
				if nm.begins_with("HP_coral_shrub"):
					dm.vertex_color_use_as_albedo = true
				if dm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and not nm.begins_with("Reef_"):
					dm.cull_mode = BaseMaterial3D.CULL_BACK
				made[m] = dm
				mi.set_surface_override_material(i, dm)
	for c in n.get_children():
		_d1_fix(c, made)


## 중경·원경(배경 그림 4장 · 뒤쪽 바위 선반과 물 · 안개 색 판)을 보이거나 숨겨요.
## 다른 섬에 가 있을 때 위아래로 엿보이는 홈 섬에는 섬만 남기려고 써요 [사용자 요청 2026-12-16]
static func d1_backdrop(n: Node, on: bool) -> void:
	var nm := str(n.name)
	if n is Node3D and (nm == "D1_BackPanel" or (nm.begins_with("Reef_") and not nm.begins_with("Reef_D1"))):
		(n as Node3D).visible = on and (d1_plates or not D1_PLATES.has(nm))
		return
	for c in n.get_children():
		d1_backdrop(c, on)


## 이미 지어진 섬의 바닥 이끼 퍼진 정도를 바꿔요
static func d1_set_grow(n: Node, g: float) -> void:
	if n is MeshInstance3D:
		for i in (n as MeshInstance3D).get_surface_override_material_count():
			var sm := (n as MeshInstance3D).get_surface_override_material(i) as ShaderMaterial
			if sm and sm.get_shader_parameter("moss_field") != null:
				sm.set_shader_parameter("growth", g)
	if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).material_override is ShaderMaterial:
		((n as MultiMeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("growth", g)
	for c in n.get_children():
		d1_set_grow(c, g)


# ───────────────────────── 호수 맵 "lake_d2" (사용자 요청 2026-12-16 — 블렌더 D2_Water.blend 「E2 • Opal Lake」) ─────────────────────────
## 보이는 것만 내보낸 모델(assets/lake_d2/lake_d2.glb)을 그대로 쓰되:
##  · 모래 블록은 한 덩어리(MultiMesh)로 묶어 깔고 (칸 높이는 data/lake_grid.json)
##  · 수면은 모델(4.9만 삼각형) 대신 고닷 물(shaders/lake_surface.gdshader)
##  · 원경은 사용자가 준 그림(assets/lake_d2/lake_far_bg.webp)
##  · 식생(해면·손가락 산호·해초 잎)은 호수 몰랑이가 늘 때마다 앞쪽부터 하나씩 나타나요
## 블록 한 칸(블렌더 0.72) = 1. 게임 칸 (x, z) = (4 − j, −i) (격자 자료의 [i, j, k]), 윗면 높이 = k + 2.
const LAKE_GLB := "res://assets/lake_d2/lake_d2.glb"
const LAKE_S := 1.0 / 0.72
const LAKE_VIEW := {"yaw": 1.5667, "pitch": -0.115, "pivot": Vector3(-1.5, 7.3, 0.7), "dist": 30.0}      # 블렌더 카메라(Lake_Underwater)에 맞춘 시점
const LAKE_PLANTS := ["Reef_", "Blade_"]      # 식생 (하나씩 나타나는 것)
const LAKE_FX_ADD := ["Lake • Sun through water"]      # 빛줄기: 더하기 섞기
const LAKE_LOOK := {"tint": Color(0.80, 0.96, 0.95), "fog": Color(0.50, 0.83, 0.82), "fog_density": 0.006, "sun": 0.75, "sun_color": Color(0.92, 1.0, 0.97), "amb": 0.85, "amb_color": Color(0.62, 0.92, 0.90), "exposure": 1.0,
	"fog_top": Color(0.66, 0.90, 0.88), "fog_bottom": Color(0.36, 0.66, 0.68), "beam_alpha": 0.10, "bubble_alpha": 0.38, "plant_glow": 0.35}
static var lake_decor_frac := 1.0      # 식생이 나타난 정도 0~1 (main.gd 가 호수 몰랑이 수로 정해요)
static var lake_decor_min := 5
static var _lake_top := {}             # Vector2i(게임 칸) → 윗면 높이
static var _pool := {}                 # 모양 이름 → 치워 둔 섬 마디들 (다시 지으면 뚝 끊겨서 돌려 써요)


static func _lake_grid() -> Dictionary:
	if _lake_top.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/lake_grid.json"))
		if d is Dictionary:
			for c in (d as Dictionary).get("cells", []):
				var k := Vector2i(4 - int(c[1]), -int(c[0]))
				_lake_top[k] = maxf(float(_lake_top.get(k, -99.0)), float(int(c[2]) + 2))
		if _lake_top.is_empty():
			_lake_top[Vector2i(0, 0)] = 1.0
	return _lake_top


static func _lake_h(p: Vector2) -> float:
	var c := Vector2i(roundi(p.x), roundi(p.y))
	if absi(c.y) > 3:      # 몰랑이는 가운데 물길에서만 (양옆은 산호 줄기 벽)
		return -INF
	return float(_lake_grid().get(c, -INF))


static func _lake_build() -> Node3D:
	var pl: Array = _pool.get("lake_d2", [])
	while not pl.is_empty():
		var old: Variant = pl.pop_back()
		if is_instance_valid(old) and not (old as Node).is_queued_for_deletion():
			var o := old as Node3D
			o.transform = Transform3D.IDENTITY
			o.visible = true
			lake_backdrop(o, true)
			lake_apply(o)
			blocked["lake_d2"] = []
			return o
	var root := Node3D.new()
	root.name = "Showcase_lake_d2"
	var ps := load(LAKE_GLB) as PackedScene
	if ps:
		var n := ps.instantiate() as Node3D
		n.scale = Vector3.ONE * LAKE_S
		n.rotation.y = PI * 0.5
		n.position = Vector3(4.5, 1.0, 0.5)
		root.add_child(n)
		_lake_fix(root, n)
	blocked["lake_d2"] = []
	lake_apply(root)
	return root


## 모델을 고닷용으로 손봐요: 블록 → 한 덩어리, 수면·원경 바꾸기, 재질 고치기, 식생 번호 매기기
static func _lake_fix(root: Node3D, model: Node3D) -> void:
	var made := {}
	var block_mesh: Mesh = null
	var block_mats := {}      # 재질 이름 → [재질, [Transform3D ...]]
	var groups := {}          # "메시id:재질id" → [mesh, material, [Transform3D ...]]
	var plants: Array = []
	for c in model.get_children():
		if not (c is MeshInstance3D):
			continue
		var mi := c as MeshInstance3D
		var nm := str(mi.name)
		var m0 := mi.get_active_material(0) as BaseMaterial3D
		var mn := m0.resource_name if m0 else ""
		var t := model.transform * mi.transform      # 섬 기준 자리
		if nm.begins_with("Lake_SandBank"):
			block_mesh = mi.mesh
			if not block_mats.has(mn):
				block_mats[mn] = [m0, []]
			block_mats[mn][1].append(t)
			mi.queue_free()
			continue
		if nm.begins_with("Lake_Surface") or nm.begins_with("Lake_Underwater") or nm.begins_with("Lake_Horizon"):
			mi.queue_free()      # 수면·원경·하늘은 고닷에서 다시 만들어요
			continue
		var plant := false
		for k in LAKE_PLANTS:
			if nm.begins_with(k):
				plant = true
		if m0 and not made.has(m0):
			made[m0] = _lake_mat(m0, mn)
		if plant:
			if m0:
				mi.set_surface_override_material(0, made[m0])
			mi.set_meta("d1_decor_d", Vector2(t.origin.x, t.origin.z).distance_to(Vector2(9.0, 0.0)))      # 화면 앞쪽(카메라 쪽)에서 가까운 것부터
			mi.set_meta("d1_scale", mi.scale)
			plants.append(mi)
			continue
		# 나머지(물방울·반짝임·공기 방울·거품 띠·산호 줄기)는 같은 모델끼리 한 덩어리로
		var key := "%d:%d" % [mi.mesh.get_instance_id(), m0.get_instance_id() if m0 else 0]
		if not groups.has(key):
			groups[key] = [mi.mesh, made.get(m0), []]
		groups[key][2].append(t)
		mi.queue_free()
	plants.sort_custom(func(a, b): return float(a.get_meta("d1_decor_d")) < float(b.get_meta("d1_decor_d")))
	for i in plants.size():
		plants[i].set_meta("d1_decor_i", i)
	for mn2 in block_mats:
		var bm := _lake_mat(block_mats[mn2][0], mn2)
		_lake_mm(root, "LakeBlocks_%d" % block_mats.keys().find(mn2), block_mesh, bm, block_mats[mn2][1])
	var gi := 0
	for key2 in groups:
		_lake_mm(root, "LakeGroup_%d" % gi, groups[key2][0], groups[key2][1], groups[key2][2])
		gi += 1
	# 수면: 물속에서 올려다보는 물결 판
	var surf := MeshInstance3D.new()
	surf.name = "LakeSurface"
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 64)
	pm.subdivide_width = 40
	pm.subdivide_depth = 40
	surf.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/lake_surface.gdshader")
	surf.material_override = sm
	surf.position = Vector3(-24.0, 8.55 * LAKE_S + 1.0, 0.5)
	surf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(surf)
	# 원경: 사용자가 준 그림 한 장 (빛 안 받음)
	var bg := MeshInstance3D.new()
	bg.name = "LakeBack"
	var qm := QuadMesh.new()
	qm.size = Vector2(48, 48)
	bg.mesh = qm
	var bgm := StandardMaterial3D.new()
	bgm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bgm.albedo_texture = load("res://assets/lake_d2/lake_far_bg.webp")
	bgm.disable_fog = true
	bg.material_override = bgm
	bg.rotation.y = PI * 0.5
	bg.position = Vector3(-46.0, 13.0, 0.5)
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bg)


static func _lake_mm(root: Node3D, nm: String, mesh: Mesh, mat: Material, xf: Array) -> void:
	if mesh == null or xf.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var mi := MultiMeshInstance3D.new()
	mi.name = nm
	mi.multimesh = mm
	if mat:
		mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## 블렌더에서 수식으로 만든 재질을 고닷 재질로 (원본은 그대로 두고 복사본)
static func _lake_mat(m: BaseMaterial3D, nm: String) -> BaseMaterial3D:
	var d := m.duplicate() as BaseMaterial3D
	if m.albedo_texture == null and m.albedo_color.v < 0.05 and m.emission_enabled:
		# 빛으로만 그린 것(거품 띠·반짝임·공기 방울·빛줄기): 빛 안 받는 색
		d.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		d.albedo_color = m.emission
		d.emission_enabled = false
		d.cull_mode = BaseMaterial3D.CULL_DISABLED
		if LAKE_FX_ADD.has(nm):
			d.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			d.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			d.albedo_color.a = float(LAKE_LOOK["beam_alpha"])
			d.disable_fog = true
		elif nm.begins_with("Lake • Air pearls"):
			d.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			d.albedo_color.a = float(LAKE_LOOK["bubble_alpha"])
		return d
	d.emission_enabled = false
	d.albedo_color = LAKE_LOOK["tint"]      # 물빛이 살짝 도는 색 곱
	d.metallic = 0.0
	d.roughness = 0.9
	if nm.begins_with("Lake • Individual blades"):
		d.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		d.alpha_scissor_threshold = 0.5
		d.cull_mode = BaseMaterial3D.CULL_DISABLED
		d.albedo_color = Color.WHITE
	elif nm.begins_with("Lake • sponge") or nm.begins_with("Lake • finger"):
		d.emission_enabled = true
		d.emission = m.emission
		d.emission_energy_multiplier = float(LAKE_LOOK["plant_glow"])
	elif nm.begins_with("Lake • Sand"):
		d.albedo_color = Color(1.0, 0.99, 0.96)      # 모래는 따뜻한 색 그대로
		d.cull_mode = BaseMaterial3D.CULL_BACK
	else:
		d.cull_mode = BaseMaterial3D.CULL_BACK
	return d


## 식생을 지금 정도(lake_decor_frac)에 맞게 보이거나 숨겨요
static func lake_apply(root: Node) -> void:
	var dl := d1_decor_nodes(root)
	var show_n := lake_decor_count(dl.size())
	for i in dl.size():
		var dn := dl[i] as Node3D
		dn.visible = i < show_n
		dn.scale = dn.get_meta("d1_scale", dn.scale)


static func lake_decor_count(total: int) -> int:
	return clampi(maxi(lake_decor_min, int(ceil(float(total) * lake_decor_frac))), 0, total)


## 원경·수면은 호수에 있을 때만 (다른 섬에서 엿보일 때는 숨겨요)
static func lake_backdrop(root: Node, on: bool) -> void:
	for nm in ["LakeBack", "LakeSurface"]:
		var n := root.get_node_or_null(nm) as Node3D
		if n:
			n.visible = on


# ───────────────────────── 중층 가을숲 맵 "forest_e4" (사용자 요청 2026-12-18 — 블렌더 D4_Wood_Forest_Amber.blend 「E4 • Amber Forest」) ─────────────────────────
## 보이는 것만 내보낸 모델(assets/forest_e4/forest_e4.glb)을 그대로 쓰되:
##  · 같은 모델(블록·바위·낙엽·나뭇잎 뭉치)은 한 덩어리(MultiMesh)로 묶어 깔고
##  · 블렌더 재질의 색 섞기·오려내기는 모델 파일에 안 실려서 data/forest_e4.json 의 값으로 다시 입혀요 (shaders/forest_mat.gdshader)
##  · 멀리 있는 것(중경 숲 띠·흰 산호 원경·빛줄기)과 천장 블록은 "ForestBack" 아래에 모아, 다른 섬에서 엿보일 때는 숨겨요
## 블록 한 칸(블렌더 0.62) = 1. 게임 칸 (x, z) = (8 − j, 12 − i) (격자 자료의 [i, j, k]), 윗면 높이 = k + 1.
const FOREST_GLB := "res://assets/forest_e4/forest_e4.glb"
const FOREST_S := 1.0 / 0.62
const FOREST_VIEW := {"yaw": 1.5708, "pitch": -0.21, "pivot": Vector3(-5.6, 6.2, 0.5), "dist": 26.0}      # 블렌더 카메라(E4_Portrait)에 맞춘 시점
const FOREST_WALK_X := -5      # 몰랑이는 앞쪽 뜰에서만 (이보다 뒤는 숲 속)
const FOREST_SEE_Z := Vector2i(-5, 3)      # 몰랑이가 노는 좌우 폭 (가운데 오솔길 — 이 밖은 나무 뒤라 안 보여요)
const FOREST_BACK_X := -9.0    # 이보다 뒤에 있는 것은 원경으로 쳐요
const FOREST_TOP_Y := 14.0     # 이보다 위에 있는 것(천장 블록)도 원경과 같이 — 엿보일 때 위층 홈 섬 바닥을 뚫고 올라와 홈을 덮었어요
const FOREST_LOOK := {"sun": 1.35, "sun_color": Color(1.0, 0.83, 0.60), "amb": 0.72, "amb_color": Color(1.0, 0.78, 0.60), "fill": 0.2, "exposure": 1.0, "glow": 0.08,
	"fog": Color(1.0, 0.82, 0.62), "fog_density": 0.0015, "fog_top": Color(0.99, 0.92, 0.82), "fog_bottom": Color(0.95, 0.74, 0.50),
	"card_glow": 0.15, "beam": 0.10, "beam_color": Color(1.0, 0.86, 0.6), "back_bright": 1.0}
static var _forest_top := {}       # Vector2i(게임 칸) → 윗면 높이
static var _forest_block := {}     # Vector2i(게임 칸) → 나무·바위·구조물이 선 칸
static var _forest_mats := {}      # 블렌더 재질 이름 → {"steps": [...]}


static func _forest_grid() -> Dictionary:
	if _forest_top.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/forest_e4.json"))
		if d is Dictionary:
			for c in (d as Dictionary).get("cells", []):
				var k := Vector2i(8 - int(c[1]), 12 - int(c[0]))
				_forest_top[k] = maxf(float(_forest_top.get(k, -99.0)), float(int(c[2]) + 1))
			for b in (d as Dictionary).get("blocked", []):
				_forest_block[Vector2i(8 - int(b[1]), 12 - int(b[0]))] = true
			_forest_mats = (d as Dictionary).get("mats", {})
		if _forest_top.is_empty():
			_forest_top[Vector2i(0, 0)] = 1.0
	return _forest_top


static func _forest_h(p: Vector2) -> float:
	var c := Vector2i(roundi(p.x), roundi(p.y))
	var g := _forest_grid()
	if c.x < FOREST_WALK_X or _forest_block.has(c):
		return -INF
	return float(g.get(c, -INF))


static func _forest_build() -> Node3D:
	var pl: Array = _pool.get("forest_e4", [])
	while not pl.is_empty():
		var old: Variant = pl.pop_back()
		if is_instance_valid(old) and not (old as Node).is_queued_for_deletion():
			var o := old as Node3D
			o.transform = Transform3D.IDENTITY
			o.visible = true
			forest_backdrop(o, true)
			blocked["forest_e4"] = []
			return o
	var root := Node3D.new()
	root.name = "Showcase_forest_e4"
	_forest_grid()
	var ps := load(FOREST_GLB) as PackedScene
	if ps:
		var n := ps.instantiate() as Node3D
		n.scale = Vector3.ONE * FOREST_S
		n.rotation.y = PI * 0.5
		n.position = Vector3(0.5, 1.0, 0.5)
		root.add_child(n)
		_forest_fix(root, n)
	blocked["forest_e4"] = []
	return root


## 모델을 고닷용으로 손봐요: 재질 다시 입히기, 같은 모델끼리 한 덩어리로, 원경 따로 모으기
static func _forest_fix(root: Node3D, model: Node3D) -> void:
	var back := Node3D.new()
	back.name = "ForestBack"
	root.add_child(back)
	var made := {}
	var groups := {}      # "메시:재질:원경" → [mesh, material, [Transform3D ...], 원경?]
	for c in model.get_children():
		if not (c is MeshInstance3D):
			continue
		var mi := c as MeshInstance3D
		if mi.mesh == null:
			continue
		if mi.mesh.get_surface_count() == 0 or mi.mesh.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES:
			mi.queue_free()      # 면 없이 선만 있는 것(길 안내선 같은 작업용 선)은 버려요
			continue
		var m0 := mi.get_active_material(0) as BaseMaterial3D
		if m0 and not made.has(m0):
			made[m0] = _forest_mat(m0, m0.resource_name)
		var t := model.transform * mi.transform      # 섬 기준 자리
		var mn := m0.resource_name if m0 else ""
		var far := t.origin.x < FOREST_BACK_X or t.origin.y > FOREST_TOP_Y or mn.contains("Sunbeams") or _forest_unlit(mn)
		var key := "%d:%d:%d" % [mi.mesh.get_instance_id(), m0.get_instance_id() if m0 else 0, 1 if far else 0]
		if not groups.has(key):
			groups[key] = [mi.mesh, made.get(m0), [], far]
		groups[key][2].append(t)
		mi.queue_free()
	var gi := 0
	for key2 in groups:
		var g: Array = groups[key2]
		var host: Node3D = back if g[3] else root
		if (g[2] as Array).size() >= 2:
			_lake_mm(host, "ForestGroup_%d" % gi, g[0], g[1], g[2])
		else:
			var one := MeshInstance3D.new()
			one.name = "ForestOne_%d" % gi
			one.mesh = g[0]
			one.transform = g[2][0]
			if g[1]:
				one.material_override = g[1]
			one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			host.add_child(one)
		gi += 1


## 빛을 안 받는 원경 그림 재질
static func _forest_unlit(nm: String) -> bool:
	return nm.contains("Forest layer") or nm.contains("Far bridge") or nm.contains("White coral")


## 블렌더 재질 → 고닷 재질 (색 섞기·오려내기는 data/forest_e4.json mats 와 재질 이름으로)
static func _forest_mat(m: BaseMaterial3D, nm: String) -> Material:
	var sm := ShaderMaterial.new()
	var steps: Array = (_forest_mats.get(nm, {}) as Dictionary).get("steps", [])
	if nm.contains("Sunbeams"):
		sm.shader = load("res://shaders/forest_beam.gdshader")
		sm.set_shader_parameter("color", FOREST_LOOK["beam_color"])
		sm.set_shader_parameter("strength", float(FOREST_LOOK["beam"]))
		return sm
	var unlit := _forest_unlit(nm)
	var key := 0
	if nm.contains("Autumn") or nm.contains("Amber leaves") or nm.contains("Forest layer"):
		key = 1
	elif nm.contains("Sagging vine") or nm.contains("Ladder") or nm.contains("Far bridge"):
		key = 2
	sm.shader = load("res://shaders/forest_unlit.gdshader" if unlit else "res://shaders/forest_mat.gdshader")
	var tex: Texture2D = m.albedo_texture if m.albedo_texture else m.emission_texture
	sm.set_shader_parameter("key", key)
	if tex:
		sm.set_shader_parameter("tex", tex)
	if unlit:
		sm.set_shader_parameter("bright", float(FOREST_LOOK["back_bright"]))
	else:
		sm.set_shader_parameter("use_tex", tex != null)
		sm.set_shader_parameter("base", m.albedo_color)
		if m.normal_enabled and m.normal_texture:
			sm.set_shader_parameter("nrm", m.normal_texture)
			sm.set_shader_parameter("use_nrm", true)
		if key != 0:
			sm.set_shader_parameter("glow", float(FOREST_LOOK["card_glow"]))
	var mixes := 0
	var muls := 0
	for st in steps:
		var cc: Array = st[2]
		var col := Color(float(cc[0]), float(cc[1]), float(cc[2])).linear_to_srgb()      # 블렌더 값은 선형, 쉐이더 색 칸은 화면 색으로 받아요
		if str(st[0]) == "mix" and mixes < (1 if unlit else 2):
			mixes += 1
			sm.set_shader_parameter("tint%d" % mixes, col)
			sm.set_shader_parameter("fac%d" % mixes, float(st[1]))
		elif str(st[0]) == "mul" and muls < (1 if unlit else 2):
			muls = maxi(muls + 1, mixes)
			if muls >= 1:
				sm.set_shader_parameter("mul%d" % muls, col)
	return sm


## 원경은 가을숲에 있을 때만 (다른 섬에서 엿보일 때는 숨겨요)
static func forest_backdrop(root: Node, on: bool) -> void:
	var n := root.get_node_or_null("ForestBack") as Node3D
	if n:
		n.visible = on


# ───────────────────────── 물 큐브 섬 "water_cube" (사용자 요청 2026-12-10 — 「물속」 섬) ─────────────────────────
const WCUBE := preload("res://scripts/water_cube.gd")


static func _wc_h(p: Vector2) -> float:
	var lim := WCUBE.W * 0.5 - 0.8
	if absf(p.x) > lim or absf(p.y) > lim:
		return -INF
	return WCUBE.sand_h(p.x, p.y)


static func _wc_build() -> Node3D:
	var root := Node3D.new()
	root.name = "Showcase_water_cube"
	root.add_child(WCUBE.new())
	blocked["water_cube"] = []
	return root

static func layout(kind: String) -> Dictionary:
	if not _layouts.has(kind):
		_layouts[kind] = _layout(kind)
	return _layouts[kind]


## (x, z) 의 땅 높이 (없으면 -INF). m = 테두리에서 안쪽으로 얼마나 떨어져야 하는지
static func height(kind: String, p: Vector2, m := 0.3) -> float:
	if kind == "stage_land":
		return _stage_h(p)
	if kind == "home_d1":
		return _d1_h(p)
	if kind == "lake_d2":
		return _lake_h(p)
	if kind == "forest_e4":
		return _forest_h(p)
	if kind == "water_cube":
		return _wc_h(p)
	return _top_at(layout(kind)["tiers"], p, m)


## 섬 반지름 (카메라 거리용)
static func radius(kind: String) -> float:
	if kind == "stage_land":
		return 7.4
	if kind == "home_d1":
		return 8.4
	if kind == "lake_d2":
		return 12.0
	if kind == "forest_e4":
		return 12.0
	if kind == "water_cube":
		return 9.0      # 큐브(가로 8 · 높이 6)가 화면에 다 들어오게 넉넉히
	var r := 0.0
	for t in layout(kind)["tiers"]:
		r = maxf(r, (t["c"] as Vector2).length() + float(t["r"]) * (1.0 + float(t.get("amp", 0.09))))
	return r


## 몰랑이가 설 수 있는 칸들 (칸 가운데가 윗면 안쪽)
static func cells(kind: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var R := int(ceil(radius(kind)))
	for x in range(-R, R + 1):
		for z in range(-R, R + 1):
			if height(kind, Vector2(x, z), 0.45) != -INF:
				out.append(Vector2i(x, z))
	out.sort_custom(func(a, b): return a.length_squared() < b.length_squared())
	return out


## 섬 하나를 지어서 돌려줘요 (원점 = 섬 가운데, 윗면 높이 ≈ 1)
static func build(kind: String) -> Node3D:
	if kind == "stage_land":
		return _stage_build()
	if kind == "home_d1":
		return _d1_build()
	if kind == "lake_d2":
		return _lake_build()
	if kind == "forest_e4":
		return _forest_build()
	if kind == "water_cube":
		return _wc_build()
	var root := Node3D.new()
	root.name = "Showcase_" + kind
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind) & 0x7fffffff
	var L := layout(kind)
	_terrain(root, L["tiers"], L["pal"])
	var groups := {}
	var taken: Array = []      # [Vector2, 반지름] — 큰 소품끼리 안 겹치게
	if L.has("stream"):      # 개울 자리엔 소품을 안 놓고, 몰랑이도 피해 다녀요
		for q in _stream_pts(L["stream"]):
			taken.append([q, float(L["stream"]["w"]) * 1.1])
	for spec in L["props"]:
		_scatter(groups, taken, rng, L["tiers"], spec)
	_flush(root, groups)
	var bl: Array = taken.duplicate()
	if L.has("dome"):
		bl.append([L["dome"]["at"], float(L["dome"]["r"]) + 0.2])
	blocked[kind] = bl
	if L.has("dome"):
		_dome(root, L["dome"], L["tiers"])
	if L.has("clouds"):
		var cg := {}
		for c in L["clouds"]:
			_add(cg, "ka", c[0], "cloud", c[1], rng.randf() * TAU, c[2])
		_flush(root, cg)
	if L.has("petals"):
		_petals(root, L["petals"])
	if L.has("stream"):
		_stream(root, L["stream"], L["tiers"])
	if L.has("glow"):
		_glow(root, L["glow"], L["tiers"], rng)
	return root


# ───────────────────────── 섬 모양 ─────────────────────────

static func _layout(kind: String) -> Dictionary:
	match kind:
		"kay":
			return {
				"pal": {"top": Color("#66c234"), "top2": Color("#79cf42"), "lip": Color("#4a9e2a"),
					"stone": [Color("#bdbdc4"), Color("#a6a6b0"), Color("#90909c")], "under": Color("#74747f")},
				"tiers": [
					{"c": Vector2(0.3, 0.4), "r": 5.0, "y": 1.0, "h": 1.5, "under": 2.6, "ph": 0.4},
					{"c": Vector2(-1.4, -0.7), "r": 3.1, "y": 1.8, "h": 0.8, "ph": 2.1},
					{"c": Vector2(-2.3, -2.0), "r": 1.7, "y": 2.6, "h": 0.8, "ph": 4.0},
					{"c": Vector2(3.1, -2.3), "r": 1.6, "y": 1.5, "h": 0.5, "ph": 1.2},
				],
				"props": [
					{"src": "ka", "n": ["Tree_Pine_Green_01", "Tree_Pine_Lime_01", "Tree_Pine_Teal_01"], "role": "tree", "k": 6, "s": [1.5, 2.0], "gap": 1.1, "edge": 0.55},
					{"src": "ka", "n": ["Tree_Round_Green_01", "Tree_Round_Lime_01", "Tree_Branching_Green_01"], "role": "tree", "k": 4, "s": [1.5, 1.9], "gap": 1.1},
					{"src": "ka", "n": ["Tree_Branching_Red_01"], "role": "tree", "k": 1, "s": [1.8, 1.8], "gap": 1.2},
					{"src": "ka", "n": ["Rock_Pillar_Gray_Tall_01", "Rock_Pillar_Gray_Short_01"], "role": "rock", "k": 8, "s": [0.32, 0.55], "gap": 0.5, "edge": 0.7},
					{"src": "ka", "n": ["Rock_WarmGray_01", "Rock_WarmGray_02", "Rock_WarmGray_03", "Rock_Gray_01"], "role": "rock", "k": 7, "s": [1.6, 2.6], "gap": 0.4},
					{"src": "ka", "n": ["Plant_Bush_Green_01", "Plant_Bush_Green_02", "Plant_Bush_Lime_01", "Plant_Bush_DarkGreen_01"], "role": "bush", "k": 12, "s": [1.8, 2.6], "gap": 0.35},
					{"src": "ka", "n": ["Grass_Tuft_Green_01", "Grass_Tuft_Green_02", "Grass_Tuft_Green_03", "Grass_Tuft_Lime_01", "Grass_Tuft_Lime_02"], "role": "grass", "k": 90, "s": [1.8, 2.6]},
					{"src": "ka", "n": ["Flower_Round_White_01", "Flower_Round_Yellow_01", "Flower_Star_Teal_01", "Flower_Stem_White_01"], "role": "flower", "k": 16, "s": [1.8, 2.4]},
					{"src": "ka", "n": ["Mushroom_White_01", "Mushroom_Red_WhiteSpots_01"], "role": "plant", "k": 5, "s": [1.4, 1.8], "gap": 0.3},
				],
				"clouds": [["Cloud_Medium_01", Vector3(-6.5, 0.2, 3.5), 0.55], ["Cloud_Small_01", Vector3(6.2, 2.4, 1.5), 0.6], ["Cloud_Large_01", Vector3(1.0, -1.6, 6.5), 0.45]],
			}
		"mk":
			return {
				"pal": {"top": Color("#6fa83a"), "top2": Color("#80b646"), "lip": Color("#55882b"),
					"stone": [Color("#b08458"), Color("#966d47"), Color("#7c5838")], "under": Color("#5c4330")},
				"tiers": [
					{"c": Vector2(0, 0), "r": 5.3, "y": 1.0, "h": 1.6, "under": 3.0, "ph": 1.7},
					{"c": Vector2(-1.1, -1.6), "r": 2.8, "y": 1.85, "h": 0.85, "ph": 3.3},
					{"c": Vector2(2.4, 1.2), "r": 1.4, "y": 1.45, "h": 0.45, "ph": 5.1},
				],
				"props": [
					{"src": "mk", "n": ["TwistedTree_1"], "role": "tree", "k": 1, "s": [0.17, 0.17], "gap": 2.0, "at": Vector2(-1.2, -1.7)},
					{"src": "mk", "n": ["CommonTree_1", "CommonTree_3", "CommonTree_5"], "role": "tree", "k": 4, "s": [0.24, 0.3], "gap": 1.4, "edge": 0.55},
					{"src": "mk", "n": ["Pine_2", "Pine_5"], "role": "tree", "k": 2, "s": [0.22, 0.26], "gap": 1.4, "edge": 0.6},
					{"src": "mk", "n": ["Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3"], "role": "rock", "k": 5, "s": [0.22, 0.34], "gap": 0.7},
					{"src": "mk", "n": ["Bush_Common_Flowers", "Bush_Common"], "role": "bush", "k": 9, "s": [0.32, 0.42], "gap": 0.6},
					{"src": "mk", "n": ["RockPath_Round_Small_1", "RockPath_Round_Small_2"], "role": "rock", "k": 7, "s": [0.4, 0.5], "path": [Vector2(3.6, 3.0), Vector2(-0.4, -0.2)]},
					{"src": "mk", "n": ["Fern_1"], "role": "plant", "k": 6, "s": [0.06, 0.08], "gap": 0.5},
					{"src": "mk", "n": ["Plant_1", "Plant_7_Big"], "role": "plant", "k": 8, "s": [0.3, 0.42]},
					{"src": "mk", "n": ["Grass_Common_Short", "Grass_Common_Tall", "Grass_Wispy_Short", "Grass_Wispy_Tall"], "role": "grass", "k": 110, "s": [0.24, 0.34]},
					{"src": "mk", "n": ["Flower_3_Group", "Flower_4_Group", "Flower_3_Single"], "role": "flower", "k": 18, "s": [0.24, 0.32]},
					{"src": "mk", "n": ["Clover_1"], "role": "grass", "k": 14, "s": [0.3, 0.4]},
					{"src": "mk", "n": ["Mushroom_Laetiporus", "Mushroom_Common"], "role": "plant", "k": 5, "s": [0.4, 0.55], "gap": 0.3},
					{"src": "mk", "n": ["Pebble_Round_1", "Pebble_Round_2", "Pebble_Round_3"], "role": "rock", "k": 10, "s": [0.4, 0.6]},
				],
				"petals": {"names": ["Petal_1", "Petal_2", "Petal_3"], "r": 5.0},
				"clouds": [["Cloud_Medium_01", Vector3(-6.8, 0.6, 2.8), 0.5], ["Cloud_Small_01", Vector3(6.0, -0.8, 3.6), 0.55]],
			}
		"coral_main":      # 홈 처음 섬 = 흰 산호 이끼섬, 넓게 (사용자 요청 2026-12-09)
			return {
				"pal": {"top": Color("#7cc147"), "top2": Color("#8ecd55"), "lip": Color("#5fa236"),
					"stone": [Color("#ece5df"), Color("#ded2d0"), Color("#cfbfc6")], "under": Color("#b8a2b2")},
				"tiers": [
					{"c": Vector2(0, 0), "r": 7.6, "y": 1.0, "h": 1.8, "under": 4.2, "ph": 0.9, "amp": 0.08},
					{"c": Vector2(-2.2, -2.0), "r": 4.2, "y": 1.9, "h": 0.9, "ph": 2.6},
					{"c": Vector2(-3.4, -3.5), "r": 2.1, "y": 2.75, "h": 0.85, "ph": 4.4},
					{"c": Vector2(3.8, -2.8), "r": 2.3, "y": 1.5, "h": 0.5, "ph": 1.4},
				],
				"dome": {"at": Vector2(-1.8, -1.4), "r": 1.25},
				"props": [
					{"src": "mk", "n": ["CommonTree_5", "CommonTree_3", "CommonTree_1"], "role": "tree", "k": 7, "s": [0.22, 0.28], "gap": 1.5, "edge": 0.62},
					{"src": "mk", "n": ["Bush_Common_Flowers", "Bush_Common"], "role": "bush", "k": 12, "s": [0.3, 0.4], "gap": 0.6, "edge": 0.5},
					{"src": "ka", "n": ["Rock_WarmGray_02", "Rock_WarmGray_04", "Rock_WarmGray_03"], "role": "rock", "k": 9, "s": [1.3, 1.9], "gap": 0.5, "edge": 0.7},
					{"src": "mk", "n": ["Fern_1"], "role": "plant", "k": 9, "s": [0.06, 0.075], "gap": 0.5, "edge": 0.6},
					{"src": "mk", "n": ["Grass_Wispy_Short", "Grass_Wispy_Tall", "Grass_Common_Short"], "role": "grass", "k": 230, "s": [0.24, 0.32]},
					{"src": "mk", "n": ["Flower_4_Group", "Flower_3_Group", "Flower_3_Single"], "role": "flower", "k": 42, "s": [0.24, 0.3]},
					{"src": "mk", "n": ["Clover_1", "Plant_7_Big"], "role": "grass", "k": 34, "s": [0.3, 0.4]},
					{"src": "mk", "n": ["Mushroom_Common"], "role": "plant", "k": 10, "s": [0.45, 0.6], "gap": 0.25},
					{"src": "mk", "n": ["Pebble_Round_1", "Pebble_Round_2", "Pebble_Round_3"], "role": "rock", "k": 14, "s": [0.4, 0.6]},
				],
				"petals": {"names": ["Petal_1", "Petal_2"], "r": 7.0},
				"clouds": [["Cloud_Small_01", Vector3(-9.0, 1.4, 3.0), 0.7], ["Cloud_Medium_01", Vector3(8.4, -1.4, 5.0), 0.65]],
			}
		"autumn":      # 중층 가을숲 — 나무가 서로 얽힌 숲 (사용자 요청 2026-12-16)
			var fall := [Color("#f08a2c", 0.9), Color("#e0552b", 0.9), Color("#f2b632", 0.9), Color("#c9402f", 0.85)]
			var dry := [Color("#d9a441", 0.7), Color("#c98a3a", 0.7)]
			return {
				"pal": {"top": Color("#b98a3e"), "top2": Color("#cf9c48"), "lip": Color("#9a6a2c"),
					"stone": [Color("#a9805c"), Color("#8f6a4b"), Color("#75553c")], "under": Color("#573f2e")},
				"tiers": [
					{"c": Vector2(0, 0), "r": 5.3, "y": 1.0, "h": 1.6, "under": 3.0, "ph": 1.7},
					{"c": Vector2(-1.1, -1.6), "r": 2.8, "y": 1.85, "h": 0.85, "ph": 3.3},
					{"c": Vector2(2.4, 1.2), "r": 1.4, "y": 1.45, "h": 0.45, "ph": 5.1},
				],
				"props": [
					{"src": "mk", "n": ["TwistedTree_1"], "role": "tree", "k": 1, "s": [0.17, 0.17], "gap": 0.8, "at": Vector2(-1.5, -1.9), "tint": [fall[0]]},
					{"src": "mk", "n": ["TwistedTree_1"], "role": "tree", "k": 1, "s": [0.14, 0.14], "gap": 0.6, "at": Vector2(0.3, -2.6), "tint": [fall[1]]},
					{"src": "mk", "n": ["TwistedTree_1"], "role": "tree", "k": 1, "s": [0.12, 0.12], "gap": 0.6, "at": Vector2(-3.5, 0.2), "tint": [fall[2]]},
					{"src": "mk", "n": ["CommonTree_1", "CommonTree_3", "CommonTree_5"], "role": "tree", "k": 7, "s": [0.2, 0.28], "gap": 0.8, "edge": 0.55, "tint": fall},
					{"src": "mk", "n": ["Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3"], "role": "rock", "k": 4, "s": [0.2, 0.3], "gap": 0.6},
					{"src": "mk", "n": ["Bush_Common"], "role": "bush", "k": 9, "s": [0.3, 0.4], "gap": 0.5, "tint": fall},
					{"src": "mk", "n": ["RockPath_Round_Small_1", "RockPath_Round_Small_2"], "role": "rock", "k": 7, "s": [0.4, 0.5], "path": [Vector2(3.6, 3.0), Vector2(-0.4, -0.2)]},
					{"src": "mk", "n": ["Fern_1"], "role": "plant", "k": 6, "s": [0.06, 0.08], "gap": 0.4, "tint": dry},
					{"src": "mk", "n": ["Grass_Common_Short", "Grass_Wispy_Short", "Grass_Wispy_Tall"], "role": "grass", "k": 110, "s": [0.22, 0.32], "tint": dry},
					{"src": "mk", "n": ["Mushroom_Laetiporus", "Mushroom_Common"], "role": "plant", "k": 12, "s": [0.45, 0.65], "gap": 0.25},
					{"src": "mk", "n": ["Pebble_Round_1", "Pebble_Round_2", "Pebble_Round_3"], "role": "rock", "k": 8, "s": [0.4, 0.6]},
				],
				"petals": {"names": ["Petal_1", "Petal_2", "Petal_3"], "r": 5.0, "tint": Color("#f08a2c", 1.0)},
			}
		"dark":      # 하층 어두운 숲 — 개울가 (사용자 요청 2026-12-16)
			var deep := [Color("#2f6b5a", 0.8), Color("#27584f", 0.8), Color("#3a7a55", 0.75)]
			return {
				"pal": {"top": Color("#3f6a4a"), "top2": Color("#4a7852"), "lip": Color("#2d5040"),
					"stone": [Color("#5d6170"), Color("#4e5262"), Color("#414554")], "under": Color("#343746")},
				"tiers": [
					{"c": Vector2(0.2, 0.2), "r": 5.3, "y": 1.0, "h": 1.5, "under": 2.8, "ph": 0.4},
					{"c": Vector2(-2.2, -2.2), "r": 2.2, "y": 1.8, "h": 0.8, "ph": 2.1},
				],
				"stream": {"pts": [Vector2(-0.3, -4.6), Vector2(0.9, -2.6), Vector2(0.1, -0.6), Vector2(1.5, 1.3), Vector2(1.0, 3.2), Vector2(2.0, 5.2)], "w": 0.62},
				"glow": {"k": 12},
				"props": [
					{"src": "mk", "n": ["TwistedTree_1"], "role": "tree", "k": 1, "s": [0.16, 0.16], "gap": 1.0, "at": Vector2(-2.6, -2.5), "tint": [Color("#5fae96", 0.9)]},
					{"src": "mk", "n": ["Pine_2", "Pine_5"], "role": "tree", "k": 7, "s": [0.22, 0.3], "gap": 1.0, "edge": 0.5, "tint": deep},
					{"src": "mk", "n": ["CommonTree_1", "CommonTree_3"], "role": "tree", "k": 4, "s": [0.22, 0.28], "gap": 1.1, "edge": 0.55, "tint": deep},
					{"src": "mk", "n": ["Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3"], "role": "rock", "k": 7, "s": [0.18, 0.3], "gap": 0.5},
					{"src": "mk", "n": ["Bush_Common"], "role": "bush", "k": 9, "s": [0.3, 0.4], "gap": 0.5, "tint": deep},
					{"src": "mk", "n": ["Fern_1"], "role": "plant", "k": 14, "s": [0.06, 0.085], "gap": 0.35, "tint": deep},
					{"src": "mk", "n": ["Grass_Common_Short", "Grass_Wispy_Short", "Grass_Wispy_Tall"], "role": "grass", "k": 90, "s": [0.22, 0.32], "tint": deep, "dry": true},
					{"src": "mk", "n": ["Pebble_Round_1", "Pebble_Round_2", "Pebble_Round_3"], "role": "rock", "k": 14, "s": [0.4, 0.7], "dry": true},
				],
			}
		"canopy":      # 최상층 화이트 캐노피 — 하얀 층 꼭대기 (사용자 요청 2026-12-16)
			var pale := [Color("#f4f1ff", 0.9), Color("#e3f2f4", 0.9), Color("#fbeef4", 0.9)]
			return {
				"pal": {"top": Color("#dcebe0"), "top2": Color("#eaf4ea"), "lip": Color("#bcd6c9"),
					"stone": [Color("#f7f3ef"), Color("#eae2e2"), Color("#dccfd8")], "under": Color("#c9b8c8")},
				"tiers": [
					{"c": Vector2(0, 0), "r": 5.1, "y": 1.0, "h": 1.6, "under": 3.2, "ph": 0.9},
					{"c": Vector2(-1.3, -1.2), "r": 3.0, "y": 1.9, "h": 0.9, "ph": 2.6},
					{"c": Vector2(-2.1, -2.3), "r": 1.5, "y": 2.7, "h": 0.8, "ph": 4.4},
				],
				"dome": {"at": Vector2(-1.0, -0.7), "r": 1.05},
				"props": [
					{"src": "mk", "n": ["TwistedTree_1"], "role": "tree", "k": 1, "s": [0.12, 0.12], "gap": 0.6, "at": Vector2(-2.3, -2.5), "tint": [pale[0]]},
					{"src": "mk", "n": ["CommonTree_5", "CommonTree_3"], "role": "tree", "k": 4, "s": [0.22, 0.27], "gap": 1.3, "edge": 0.6, "tint": pale},
					{"src": "mk", "n": ["Bush_Common"], "role": "bush", "k": 8, "s": [0.3, 0.4], "gap": 0.6, "tint": pale},
					{"src": "ka", "n": ["Rock_WarmGray_02", "Rock_WarmGray_04", "Rock_WarmGray_03"], "role": "rock", "k": 4, "s": [1.3, 1.9], "gap": 0.5, "edge": 0.7},
					{"src": "mk", "n": ["Grass_Wispy_Short", "Grass_Common_Short"], "role": "grass", "k": 70, "s": [0.22, 0.3], "tint": [Color("#cfe8da", 0.8)]},
					{"src": "mk", "n": ["Flower_4_Group", "Flower_3_Group", "Flower_3_Single"], "role": "flower", "k": 16, "s": [0.24, 0.3]},
					{"src": "mk", "n": ["Mushroom_Common"], "role": "plant", "k": 6, "s": [0.45, 0.6], "gap": 0.25},
				],
				"petals": {"names": ["Petal_1", "Petal_2"], "r": 4.8},
				"clouds": [["Cloud_Small_01", Vector3(-6.4, 1.4, 2.4), 0.6], ["Cloud_Medium_01", Vector3(5.8, -1.0, 4.2), 0.6], ["Cloud_Large_01", Vector3(0.5, -2.4, 6.0), 0.5]],
			}
		_:      # coral — 세계관 섬
			return {
				"pal": {"top": Color("#7cc147"), "top2": Color("#8ecd55"), "lip": Color("#5fa236"),
					"stone": [Color("#ece5df"), Color("#ded2d0"), Color("#cfbfc6")], "under": Color("#b8a2b2")},
				"tiers": [
					{"c": Vector2(0, 0), "r": 5.1, "y": 1.0, "h": 1.6, "under": 3.2, "ph": 0.9},
					{"c": Vector2(-1.3, -1.2), "r": 3.0, "y": 1.9, "h": 0.9, "ph": 2.6},
					{"c": Vector2(-2.1, -2.3), "r": 1.5, "y": 2.7, "h": 0.8, "ph": 4.4},
				],
				"dome": {"at": Vector2(-1.0, -0.7), "r": 1.05},
				"props": [
					{"src": "mk", "n": ["CommonTree_5", "CommonTree_3"], "role": "tree", "k": 3, "s": [0.22, 0.27], "gap": 1.5, "edge": 0.6},
					{"src": "mk", "n": ["Bush_Common_Flowers", "Bush_Common"], "role": "bush", "k": 7, "s": [0.3, 0.4], "gap": 0.6},
					{"src": "ka", "n": ["Rock_WarmGray_02", "Rock_WarmGray_04", "Rock_WarmGray_03"], "role": "rock", "k": 5, "s": [1.3, 1.9], "gap": 0.5, "edge": 0.7},
					{"src": "mk", "n": ["Fern_1"], "role": "plant", "k": 5, "s": [0.06, 0.075], "gap": 0.5},
					{"src": "mk", "n": ["Grass_Wispy_Short", "Grass_Wispy_Tall", "Grass_Common_Short"], "role": "grass", "k": 100, "s": [0.24, 0.32]},
					{"src": "mk", "n": ["Flower_4_Group", "Flower_3_Group", "Flower_3_Single"], "role": "flower", "k": 20, "s": [0.24, 0.3]},
					{"src": "mk", "n": ["Clover_1", "Plant_7_Big"], "role": "grass", "k": 16, "s": [0.3, 0.4]},
					{"src": "mk", "n": ["Mushroom_Common"], "role": "plant", "k": 6, "s": [0.45, 0.6], "gap": 0.25},
				],
				"petals": {"names": ["Petal_1", "Petal_2"], "r": 4.8},
				"clouds": [["Cloud_Small_01", Vector3(-6.4, 1.4, 2.4), 0.55], ["Cloud_Medium_01", Vector3(5.8, -1.2, 4.2), 0.5]],
			}


## 층 테두리 반지름 (각도 a 에서). 사인 몇 개를 섞은 물결 모양
static func _rad(t: Dictionary, a: float) -> float:
	var ph: float = t.get("ph", 0.0)
	var w := 0.6 * sin(3.0 * a + ph) + 0.4 * sin(5.0 * a + ph * 2.0 + 1.3) + 0.22 * sin(9.0 * a + ph * 3.0)
	return float(t["r"]) * (1.0 + float(t.get("amp", 0.09)) * w)


## (x, z) 의 윗면 높이 — 가장 높은 층. 테두리에서 m 만큼 안쪽이어야 해요. 없으면 -INF
static func _top_at(tiers: Array, p: Vector2, m := 0.35) -> float:
	var best := -INF
	for t in tiers:
		var d: Vector2 = p - (t["c"] as Vector2)
		if d.length() < _rad(t, d.angle()) - m and float(t["y"]) > best:
			best = float(t["y"])
	return best


## 테두리까지 얼마나 가까운가 (0 = 가운데, 1 = 테두리) — 그 점이 올라앉은 층 기준
static func _edge_k(tiers: Array, p: Vector2) -> float:
	var y := _top_at(tiers, p, 0.0)
	for t in tiers:
		if is_equal_approx(float(t["y"]), y):
			var d: Vector2 = p - (t["c"] as Vector2)
			return d.length() / maxf(0.01, _rad(t, d.angle()))
	return 1.0


static func _land_material() -> StandardMaterial3D:
	if _land_mat == null:
		_land_mat = StandardMaterial3D.new()
		_land_mat.vertex_color_use_as_albedo = true
		_land_mat.roughness = 1.0
		_land_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _land_mat


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, hint: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-10:
		return
	n = n.normalized()
	# Godot 앞면 = 시계 방향. 기하 법선(반시계 기준)이 바깥(hint)을 보면 순서를 뒤집어요
	if n.dot(hint) > 0.0:
		var tmp := b
		b = c
		c = tmp
	else:
		n = -n
	for v in [a, b, c]:
		st.set_color(col)
		st.set_normal(n)
		st.add_vertex(v)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, hint: Vector3) -> void:
	_tri(st, a, b, c, col, hint)
	_tri(st, a, c, d, col, hint)


## 층을 쌓아 땅을 지어요: 윗면(살짝 볼록) · 풀이 흘러내린 띠 · 바위층 옆면 · 맨 아래층은 뾰족한 밑바닥
static func _terrain(root: Node3D, tiers: Array, pal: Dictionary) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var N := 72
	var stones: Array = pal["stone"]
	for t in tiers:
		var c3 := Vector3((t["c"] as Vector2).x, 0.0, (t["c"] as Vector2).y)
		var y: float = t["y"]
		var h: float = t["h"]
		var ph: float = t.get("ph", 0.0)
		var rs: Array[float] = []
		for i in N + 1:
			rs.append(_rad(t, TAU * i / N))
		var dirs: Array[Vector3] = []
		for i in N + 1:
			var a := TAU * i / N
			dirs.append(Vector3(cos(a), 0.0, sin(a)))
		# 윗면: 가운데가 살짝 볼록, 얼룩 두 톤
		var ctr := c3 + Vector3(0, y + 0.06, 0)
		for i in N:
			var p0 := c3 + dirs[i] * rs[i] * 0.97 + Vector3(0, y, 0)
			var p1 := c3 + dirs[i + 1] * rs[i + 1] * 0.97 + Vector3(0, y, 0)
			var m0 := c3 + dirs[i] * rs[i] * 0.55 + Vector3(0, y + 0.04, 0)
			var m1 := c3 + dirs[i + 1] * rs[i + 1] * 0.55 + Vector3(0, y + 0.04, 0)
			var tone: Color = pal["top2"] if (i / 6) % 3 == 1 else pal["top"]
			_tri(st, ctr, m0, m1, pal["top2"], Vector3.UP)
			_quad(st, m0, p0, p1, m1, tone, Vector3.UP)
		# 풀 띠(위 가장자리에서 흘러내린 풀): 둥근 턱 + 물결 끝
		var drip := func(i: int) -> float:
			var a := TAU * i / N
			return 0.13 + 0.12 * pow(maxf(0.0, sin(7.0 * a + ph * 2.0)), 2.0) + 0.05 * maxf(0.0, sin(17.0 * a + ph))
		for i in N:
			var A0 := c3 + dirs[i] * rs[i] * 0.97 + Vector3(0, y, 0)
			var A1 := c3 + dirs[i + 1] * rs[i + 1] * 0.97 + Vector3(0, y, 0)
			var B0 := c3 + dirs[i] * rs[i] * 1.025 + Vector3(0, y - 0.05, 0)
			var B1 := c3 + dirs[i + 1] * rs[i + 1] * 1.025 + Vector3(0, y - 0.05, 0)
			var C0 := c3 + dirs[i] * rs[i] * 1.03 + Vector3(0, y - float(drip.call(i)), 0)
			var C1 := c3 + dirs[i + 1] * rs[i + 1] * 1.03 + Vector3(0, y - float(drip.call(i + 1)), 0)
			var D0 := c3 + dirs[i] * rs[i] * 0.965 + Vector3(0, y - float(drip.call(i)) - 0.02, 0)
			var D1 := c3 + dirs[i + 1] * rs[i + 1] * 0.965 + Vector3(0, y - float(drip.call(i + 1)) - 0.02, 0)
			var out := (dirs[i] + dirs[i + 1]).normalized()
			_quad(st, A0, B0, B1, A1, pal["top"], (out + Vector3.UP).normalized())
			_quad(st, B0, C0, C1, B1, pal["lip"], out)
			_quad(st, C0, D0, D1, C1, (pal["lip"] as Color).darkened(0.15), -Vector3.UP)
		# 바위층 옆면: 띠마다 조금씩 안으로 들어가고, 띠 사이에 작은 턱
		var nb := maxi(1, int(round(h / 0.5)))
		var top_y := y - 0.1
		for b in nb:
			var y0 := top_y - h * float(b) / nb
			var y1 := top_y - h * float(b + 1) / nb
			var k0 := 0.97 - 0.03 * b
			var k1 := k0 - 0.015
			var col: Color = stones[b % stones.size()]
			for i in N:
				var j0 := 1.0 + 0.025 * sin(13.0 * TAU * i / N + b * 1.7 + ph)
				var j1 := 1.0 + 0.025 * sin(13.0 * TAU * (i + 1) / N + b * 1.7 + ph)
				var P0 := c3 + dirs[i] * rs[i] * k0 * j0 + Vector3(0, y0, 0)
				var P1 := c3 + dirs[i + 1] * rs[i + 1] * k0 * j1 + Vector3(0, y0, 0)
				var Q0 := c3 + dirs[i] * rs[i] * k1 * j0 + Vector3(0, y1, 0)
				var Q1 := c3 + dirs[i + 1] * rs[i + 1] * k1 * j1 + Vector3(0, y1, 0)
				var shade := col.darkened(0.06) if (i / 3) % 2 == 0 else col
				_quad(st, P0, Q0, Q1, P1, shade, (dirs[i] + dirs[i + 1]).normalized())
				if b < nb - 1:      # 다음 띠로 내려가는 턱
					var k2 := k1 - 0.03 + 0.015
					var R0 := c3 + dirs[i] * rs[i] * (k0 - 0.03) * j0 + Vector3(0, y1, 0)
					var R1 := c3 + dirs[i + 1] * rs[i + 1] * (k0 - 0.03) * j1 + Vector3(0, y1, 0)
					if k2 < k1:
						_quad(st, Q0, R0, R1, Q1, col.darkened(0.12), -Vector3.UP)
		# 밑바닥: 아래로 갈수록 좁아지는 바위 뿌리 (맨 아래 층만)
		var uh: float = t.get("under", 0.0)
		if uh > 0.0:
			var yb := top_y - h
			var kb := 0.97 - 0.03 * (nb - 1) - 0.015
			var rings := [[kb, yb], [kb * 0.78, yb - uh * 0.35], [kb * 0.48, yb - uh * 0.7]]
			for ri in rings.size() - 1:
				var ka: float = rings[ri][0]
				var ya: float = rings[ri][1]
				var kc: float = rings[ri + 1][0]
				var yc: float = rings[ri + 1][1]
				for i in N:
					var lump0 := 1.0 + 0.12 * sin(5.0 * TAU * i / N + ri * 2.0 + ph)
					var lump1 := 1.0 + 0.12 * sin(5.0 * TAU * (i + 1) / N + ri * 2.0 + ph)
					var U0 := c3 + dirs[i] * rs[i] * ka * (1.0 if ri == 0 else lump0) + Vector3(0, ya, 0)
					var U1 := c3 + dirs[i + 1] * rs[i + 1] * ka * (1.0 if ri == 0 else lump1) + Vector3(0, ya, 0)
					var V0 := c3 + dirs[i] * rs[i] * kc * lump0 + Vector3(0, yc, 0)
					var V1 := c3 + dirs[i + 1] * rs[i + 1] * kc * lump1 + Vector3(0, yc, 0)
					var col2: Color = (pal["under"] as Color).lerp(stones[stones.size() - 1], 0.4 if ri == 0 else 0.0)
					_quad(st, U0, V0, V1, U1, col2.darkened(0.05 * (i % 2)), ((dirs[i] + dirs[i + 1]).normalized() - Vector3.UP * 0.6).normalized())
			var tip := c3 + Vector3(0.2, yb - uh, -0.1)
			var kl: float = rings[2][0]
			var yl: float = rings[2][1]
			for i in N:
				var lump0 := 1.0 + 0.12 * sin(5.0 * TAU * i / N + 4.0 + ph)
				var lump1 := 1.0 + 0.12 * sin(5.0 * TAU * (i + 1) / N + 4.0 + ph)
				var W0 := c3 + dirs[i] * rs[i] * kl * lump0 + Vector3(0, yl, 0)
				var W1 := c3 + dirs[i + 1] * rs[i + 1] * kl * lump1 + Vector3(0, yl, 0)
				_tri(st, W0, tip, W1, (pal["under"] as Color).darkened(0.12), -Vector3.UP)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _land_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(mi)


## 흰 돔(흰 요람 조각) + 따뜻한 문빛 + 이끼 덩이
static func _dome(root: Node3D, d: Dictionary, tiers: Array) -> void:
	var at: Vector2 = d["at"]
	var r: float = d["r"]
	var base := Vector3(at.x, _top_at(tiers, at, 0.0), at.y)
	var sp := SphereMesh.new()
	sp.radius = r
	sp.height = r * 1.05
	sp.is_hemisphere = true
	sp.radial_segments = 24
	sp.rings = 10
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#f4efe8")
	m.roughness = 0.8
	var dome := MeshInstance3D.new()
	dome.mesh = sp
	dome.material_override = m
	dome.position = base
	root.add_child(dome)
	var door := CapsuleMesh.new()
	door.radius = r * 0.24
	door.height = r * 0.8
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color("#ffd9a0")
	dm.emission_enabled = true
	dm.emission = Color("#ffd9a0")
	dm.emission_energy_multiplier = 1.4
	var dn := MeshInstance3D.new()
	dn.mesh = door
	dn.material_override = dm
	dn.position = base + Vector3(r * 0.66, r * 0.2, r * 0.66)
	root.add_child(dn)
	for k in [[Vector3(-r * 0.25, r * 0.92, r * 0.3), 0.36], [Vector3(r * 0.5, r * 0.72, -r * 0.45), 0.3]]:
		var ms := SphereMesh.new()
		ms.radius = r * float(k[1])
		ms.height = r * float(k[1]) * 1.1
		var mm := StandardMaterial3D.new()
		mm.albedo_color = Color("#8fcf63")
		mm.roughness = 1.0
		var mn := MeshInstance3D.new()
		mn.mesh = ms
		mn.material_override = mm
		mn.position = base + (k[0] as Vector3)
		root.add_child(mn)


# ───────────────────────── 소품 ─────────────────────────

## 소품 한 종류를 섬 위에 흩어 놓아요. spec: n(이름들) · role · k(개수) · s(크기 범위) · gap(다른 큰 소품과 거리) · edge(테두리 쪽 선호) · at(정한 자리) · path(두 점 사이 징검돌)
static func _scatter(groups: Dictionary, taken: Array, rng: RandomNumberGenerator, tiers: Array, spec: Dictionary) -> void:
	var names: Array = spec["n"]
	var k: int = spec["k"]
	var s: Array = spec["s"]
	var gap: float = spec.get("gap", 0.0)
	var edge: float = spec.get("edge", 0.0)
	var placed := 0
	var tries := 0
	while placed < k and tries < k * 40:
		tries += 1
		var p: Vector2
		if spec.has("at"):
			p = spec["at"]
		elif spec.has("path"):
			var a: Vector2 = spec["path"][0]
			var b: Vector2 = spec["path"][1]
			p = a.lerp(b, (placed + 0.5) / k) + Vector2(rng.randf_range(-0.25, 0.25), rng.randf_range(-0.25, 0.25))
		else:
			p = Vector2(rng.randf_range(-9.0, 9.0), rng.randf_range(-9.0, 9.0))
		var y := _top_at(tiers, p, 0.3 if gap < 0.8 else 0.6)
		if y == -INF:
			if spec.has("at") or spec.has("path"):
				placed += 1
			continue
		if edge > 0.0 and _edge_k(tiers, p) < edge and rng.randf() < 0.85:
			continue
		var ok := true
		if gap > 0.0 or spec.get("dry", false):
			for q in taken:
				if p.distance_to(q[0]) < gap + float(q[1]):
					ok = false
					break
		if not ok:
			if spec.has("at"):
				placed += 1
			continue
		if gap > 0.0:
			taken.append([p, gap * 0.5])
		var sc := rng.randf_range(float(s[0]), float(s[1]))
		_add(groups, spec["src"], str(names[rng.randi() % names.size()]), spec["role"], Vector3(p.x, y - 0.02, p.y), rng.randf() * TAU, sc, (spec["tint"][rng.randi() % spec["tint"].size()] if spec.has("tint") else Color(1, 1, 1, 0)))
		placed += 1


static func _add(groups: Dictionary, src: String, nm: String, role: String, pos: Vector3, rot: float, sc: float, tint := Color(1, 1, 1, 0)) -> void:
	var xf := Transform3D(Basis(Vector3.UP, rot).scaled(Vector3.ONE * sc), pos)
	for part in _get_parts(src, nm, role, tint):
		var key: Mesh = part[0]
		if not groups.has(key):
			groups[key] = {"xs": [], "role": role}
		groups[key]["xs"].append(xf * (part[1] as Transform3D))


## 모은 자리들을 메시 종류마다 MultiMesh 하나로 (그리기 몇 번으로 끝나요)
static func _flush(root: Node3D, groups: Dictionary) -> void:
	for mesh in groups:
		var xs: Array = groups[mesh]["xs"]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = xs.size()
		for i in xs.size():
			mm.set_instance_transform(i, xs[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var role: String = groups[mesh]["role"]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if role in ["tree", "rock"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)


## 모델 안의 메시들 (바람 재질로 바꾼 사본 + 모델 기준 변환). 한 번 꺼내면 기억해요
static func _get_parts(src: String, nm: String, role: String, tint := Color(1, 1, 1, 0)) -> Array:
	var key := src + ":" + nm + ("" if tint.a <= 0.0 else ":" + tint.to_html())
	if _parts.has(key):
		return _parts[key]
	var node: Node3D = null
	var free_after := false
	if src == "ka":
		if _ka_root == null and ResourceLoader.exists(KA):
			_ka_root = (load(KA) as PackedScene).instantiate() as Node3D
		if _ka_root:
			node = _ka_root.find_child(nm, true, false) as Node3D
	elif ResourceLoader.exists(MK + nm + ".gltf"):
		node = (load(MK + nm + ".gltf") as PackedScene).instantiate() as Node3D
		free_after = true
	var raw := []
	if node:
		_collect(node, Transform3D(node.transform.basis, Vector3.ZERO), raw)
		if free_after:
			node.free()
	var out := []
	for p in raw:
		out.append([_windify(p[0], p[2], role, key, tint), p[1]])
	_parts[key] = out
	return out


static func _collect(n: Node, xf: Transform3D, out: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mi := n as MeshInstance3D
		var mats := []
		for i in mi.mesh.get_surface_count():
			mats.append(mi.get_active_material(i))
		out.append([mi.mesh, xf, mats])
	for c in n.get_children():
		var cx := xf
		if c is Node3D:
			cx = xf * (c as Node3D).transform
		_collect(c, cx, out)


## 메시 사본을 만들어 면마다 바람 재질을 입혀요 (바위·나무 줄기는 원래 재질)
static func _windify(mesh: Mesh, mats: Array, role: String, key: String, tint := Color(1, 1, 1, 0)) -> Mesh:
	var m2 := mesh.duplicate() as Mesh
	var ab := mesh.get_aabb()
	for i in m2.get_surface_count():
		var src: Material = mats[i] if i < mats.size() else null
		var nm := str(src.resource_name) if src else ""
		var windy := role in ["grass", "flower", "bush", "plant"]
		var p := {"sway": 0.06, "from": 0.0, "flutter": 0.0}
		match role:
			"grass": p = {"sway": 0.07, "from": 0.0, "flutter": 0.004}
			"flower": p = {"sway": 0.09, "from": 0.0, "flutter": 0.006}
			"bush": p = {"sway": 0.025, "from": 0.2, "flutter": 0.006}
			"plant": p = {"sway": 0.03, "from": 0.1, "flutter": 0.0}
			"tree":
				p = {"sway": 0.10, "from": 0.4, "flutter": 0.012}
				windy = key.begins_with("ka:") or nm.contains("Leaves") or nm.contains("Leaf")
			"cloud":
				windy = true
		if not windy or src == null:
			if src:
				m2.surface_set_material(i, src)
			continue
		var sm := ShaderMaterial.new()
		sm.shader = WIND
		sm.set_shader_parameter("tint", tint)
		if src is BaseMaterial3D:
			var b := src as BaseMaterial3D
			sm.set_shader_parameter("albedo", b.albedo_color)
			if b.albedo_texture:
				sm.set_shader_parameter("albedo_tex", b.albedo_texture)
				sm.set_shader_parameter("use_tex", 1.0)
			else:
				sm.set_shader_parameter("use_tex", 0.0)
			var cut := 0.0
			if b.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR or b.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
				cut = maxf(0.3, b.alpha_scissor_threshold)
			sm.set_shader_parameter("alpha_cut", cut)
		if role == "cloud":
			sm.set_shader_parameter("bob", 0.25)
		else:
			sm.set_shader_parameter("sway", p["sway"])
			sm.set_shader_parameter("sway_from", ab.position.y + ab.size.y * float(p["from"]))
			sm.set_shader_parameter("sway_top", ab.position.y + ab.size.y)
			sm.set_shader_parameter("flutter", p["flutter"])
		m2.surface_set_material(i, sm)
	return m2


## 바람에 날리는 꽃잎 (메가킷 꽃잎 모델)
static func _petals(root: Node3D, d: Dictionary) -> void:
	for nm in d["names"]:
		var parts := _get_parts("mk", str(nm), "flower" if d.has("tint") else "rock", d.get("tint", Color(1, 1, 1, 0)))
		if parts.is_empty():
			continue
		var cp := CPUParticles3D.new()
		cp.mesh = parts[0][0]
		cp.amount = 8
		cp.lifetime = 8.0
		cp.preprocess = 8.0
		cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		var r: float = d["r"]
		cp.emission_box_extents = Vector3(r, 0.8, r)
		cp.position = Vector3(-1.5, 2.6, -0.5)
		cp.direction = Vector3(1.0, 0.15, 0.35)
		cp.spread = 25.0
		cp.initial_velocity_min = 0.35
		cp.initial_velocity_max = 0.8
		cp.gravity = Vector3(0, -0.12, 0)
		cp.angular_velocity_min = -90.0
		cp.angular_velocity_max = 90.0
		cp.particle_flag_rotate_y = true
		cp.scale_amount_min = 0.12
		cp.scale_amount_max = 0.2
		cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(cp)


## 개울: 섬을 가로지르는 물길 (점들을 부드럽게 이은 띠 + 짙은 물가). 풀·나무는 그 위에 안 놓여요(build 가 taken 에 먼저 넣음)
static func _stream_pts(d: Dictionary) -> Array[Vector2]:
	var P: Array = d["pts"]
	var out: Array[Vector2] = []
	for i in P.size() - 1:
		var a: Vector2 = P[maxi(0, i - 1)]
		var e: Vector2 = P[mini(P.size() - 1, i + 2)]
		for k in 8:
			out.append((P[i] as Vector2).cubic_interpolate(P[i + 1], a, e, k / 8.0))
	out.append(P[P.size() - 1])
	return out


static func _stream(root: Node3D, d: Dictionary, tiers: Array) -> void:
	var pts := _stream_pts(d)
	for layer in 2:
		var w: float = float(d["w"]) * (1.35 if layer == 0 else 1.0)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var last_ok := false
		var l0 := Vector3.ZERO
		var r0 := Vector3.ZERO
		var run := 0.0
		for i in pts.size():
			var t: Vector2 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
			var n := Vector2(-t.y, t.x) * w * (1.0 + 0.16 * sin(i * 0.9))
			var ya := _top_at(tiers, pts[i], 0.0)
			var okk := ya != -INF and _top_at(tiers, pts[i] + n, -0.05) != -INF and _top_at(tiers, pts[i] - n, -0.05) != -INF
			var y := 1.0 + 0.075 + 0.012 * layer      # 윗면(가운데가 살짝 볼록)보다 조금 위
			var l1 := Vector3(pts[i].x + n.x, y, pts[i].y + n.y)
			var r1 := Vector3(pts[i].x - n.x, y, pts[i].y - n.y)
			if okk and last_ok:
				run += pts[i].distance_to(pts[i - 1])
				for q in [[l0, 0.0, 0.0], [r0, 1.0, 0.0], [r1, 1.0, 1.0], [l0, 0.0, 0.0], [r1, 1.0, 1.0], [l1, 0.0, 1.0]]:
					st.set_normal(Vector3.UP)
					st.set_uv(Vector2(q[1], run * 0.6 + (0.0 if q[2] > 0.5 else -0.6 * pts[i].distance_to(pts[i - 1]))))
					st.add_vertex(q[0])
			l0 = l1; r0 = r1; last_ok = okk
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if layer == 0:
			var bank := StandardMaterial3D.new()
			bank.albedo_color = Color("#39434b")
			bank.roughness = 1.0
			bank.cull_mode = BaseMaterial3D.CULL_DISABLED
			mi.material_override = bank
		else:
			var wm := ShaderMaterial.new()
			wm.shader = Shader.new()
			wm.shader.code = """
shader_type spatial;
render_mode cull_disabled;
void fragment() {
	float a = sin(UV.y * 9.0 - TIME * 2.2 + sin(UV.x * 7.0) * 1.2);
	float b = sin(UV.y * 17.0 - TIME * 3.1 + UV.x * 11.0);
	float foam = smoothstep(0.72, 1.0, a * 0.65 + b * 0.35);
	float edge = smoothstep(0.34, 0.5, abs(UV.x - 0.5));
	ALBEDO = mix(vec3(0.16, 0.47, 0.60), vec3(0.62, 0.90, 0.94), max(foam * 0.7, edge * 0.45));
	EMISSION = vec3(0.03, 0.12, 0.16);
	ROUGHNESS = 0.25;
	SPECULAR = 0.4;
}
"""
			mi.material_override = wm
		root.add_child(mi)


## 어두운 숲: 은은하게 빛나는 버섯 + 떠다니는 빛 알갱이 (진짜 조명은 안 써서 가벼워요)
static func _glow(root: Node3D, d: Dictionary, tiers: Array, rng: RandomNumberGenerator) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#8ff5e0")
	mat.emission_enabled = true
	mat.emission = Color("#4fe3cf")
	mat.emission_energy_multiplier = 1.3
	var stem := StandardMaterial3D.new()
	stem.albedo_color = Color("#d7efe6")
	var cap := SphereMesh.new()
	cap.radius = 0.13; cap.height = 0.17; cap.is_hemisphere = true; cap.radial_segments = 10; cap.rings = 4
	cap.material = mat
	var leg := CylinderMesh.new()
	leg.top_radius = 0.035; leg.bottom_radius = 0.05; leg.height = 0.16; leg.radial_segments = 6; leg.rings = 1
	leg.material = stem
	var xs: Array = []
	var tries := 0
	while xs.size() < int(d["k"]) * 3 and tries < 600:
		tries += 1
		var p := Vector2(rng.randf_range(-5, 5), rng.randf_range(-5, 5))
		var y := _top_at(tiers, p, 0.4)
		if y == -INF or _edge_k(tiers, p) < 0.45:
			continue
		for q in 3:      # 세 송이씩 모여서
			var o := Vector3(p.x + rng.randf_range(-0.2, 0.2), y, p.y + rng.randf_range(-0.2, 0.2))
			xs.append([o, rng.randf_range(0.7, 1.5)])
	for part in [[cap, 0.15], [leg, 0.08]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = part[0]
		mm.instance_count = xs.size()
		for i in xs.size():
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * float(xs[i][1])), (xs[i][0] as Vector3) + Vector3(0, float(part[1]) * float(xs[i][1]), 0)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	var cp := CPUParticles3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.035; sp.height = 0.07; sp.radial_segments = 6; sp.rings = 3
	sp.material = mat
	cp.mesh = sp
	cp.amount = 14
	cp.lifetime = 7.0
	cp.preprocess = 7.0
	cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	cp.emission_box_extents = Vector3(4.2, 0.7, 4.2)
	cp.position = Vector3(0, 2.2, 0)
	cp.direction = Vector3(0.3, 1, 0.2)
	cp.spread = 70.0
	cp.initial_velocity_min = 0.08
	cp.initial_velocity_max = 0.25
	cp.gravity = Vector3.ZERO
	cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(cp)
