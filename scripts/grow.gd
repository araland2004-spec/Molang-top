extends RefCounted
## 「만들면 바가 차고 → 데려오면 자란다」 (스위치 features.json meet_grow, 수치 growth.json meet · grow) [사용자 결정 2026-12-16]
## ① 같은 숫자를 만들 때마다 그 종의 「데려오기」 바가 한 칸씩 차요. 다 차면 데려오기(= Lv.1) → 홈에 한 마리. 젤리는 안 들어요.
## ② 데려온 아이는 털뭉치로 시작해 앱을 꺼 둔 동안에도 자라요: 귀(1) → 꼬리(2). 다 자라 반짝일 때 홈에서 톡 누르면 공개돼요.
##    공개해야 다음 성장이 시작돼요. 평소에 누르는 건 반응만 — 연타 보상은 없어요.
## 저장: 도감 칸 dex[t] 에 "g" 성장 단계(0~2) · "gt" 이번 성장이 시작된 시각 · "gq" 첫 아이(빠르게 자람). 없으면 예전 저장 → migrate() 가 채워요.

const NAMES := ["털뭉치", "귀", "꼬리"]
const LAST := 2


static func on() -> bool:
	return Save.feat("meet_grow")


static func conf() -> Dictionary:
	var c = Save.growth.get("grow", {})
	return c if c is Dictionary else {}


## t = 숫자 단계(int) 또는 상자 몰랑이 id(String). 상자 몰랑이는 Save.d["boxg"][id] = {"g", "gt"} — 없으면 다 큰 것(예전에 모은 아이 그대로)
static func _e(t) -> Dictionary:
	if t is String:
		var b = Save.d.get("boxg", {})
		return b.get(t, {}) if b is Dictionary else {}
	return Save.dex().get(str(t), {})


static func _put(t, e: Dictionary) -> void:
	if t is String:
		if not (Save.d.get("boxg") is Dictionary):
			Save.d["boxg"] = {}
		Save.d["boxg"][t] = e
	else:
		Save.dex()[str(t)] = e


static func box_on() -> bool:
	return on() and Save.feat("box_grow")


static func stage(t) -> int:
	if t is String and (not box_on() or _e(t).is_empty()):
		return LAST
	return clampi(int(_e(t).get("g", 0)), 0, LAST) if on() else 0


## 이번 성장에 걸리는 시간(초)
static func need_sec(t) -> float:
	var e := _e(t)
	var s := stage(t)
	if s == 0 and int(e.get("gq", 0)) == 1:
		return float(conf().get("first_min", 3)) * 60.0
	var h: Array = conf().get("hours", [4, 12])
	return float(h[mini(s, h.size() - 1)]) * 3600.0


static func growing(t) -> bool:
	if t is String:
		return stage(t) < LAST and int(Save.boxmol().get(t, 0)) > 0
	return on() and Save.mol_lv(t) >= 1 and stage(t) < LAST


static func left_sec(t) -> float:
	if not growing(t):
		return 0.0
	var now := Time.get_unix_time_from_system()
	return maxf(0.0, need_sec(t) - (now - float(_e(t).get("gt", now))))


static func ready(t) -> bool:
	return growing(t) and left_sec(t) <= 0.0


## 데려온 순간부터 자라기 시작 (첫 아이는 금방 — 처음 온 날 「자란다」를 보게)
static func start(t) -> void:
	if not on() or (t is String and not box_on()):
		return
	var e := _e(t)
	e["g"] = 0
	e["gt"] = Time.get_unix_time_from_system()
	if not (t is String) and Save.mol_awake_count() <= 1:
		e["gq"] = 1
	_put(t, e)


## 반짝일 때 톡: 다음 모습 공개. 공개한 단계(1 귀 · 2 꼬리), 아직이면 0
static func reveal(t) -> int:
	if not ready(t):
		return 0
	var e := _e(t)
	# 첫 단계를 늦게 확인해도 다음 성장에 초과 시간을 인정한다.
	var now := Time.get_unix_time_from_system()
	var due := float(e.get("gt",now)) + need_sec(t)
	var gift := first_gift(t)
	e["g"] = stage(t) + 1
	e["gt"] = minf(now,due)
	if gift > 0:
		Save.d["ear_paid"] = true
		Save.d["jelly"] = int(Save.d["jelly"]) + gift
	e.erase("gq")
	_put(t, e)
	Save.save()
	if gift > 0: Save.jelly_changed.emit()
	return int(e["g"])


## 바가 다 차서 데려올 수 있는 아이 (가장 작은 숫자부터, 없으면 0)
static func first_gift(t) -> int:
	if t is String or stage(t) != 0 or Save.d.get("ear_paid",false): return 0
	return Save.econ_i("growth","ear_reward",10)

static func waiting() -> Array:
	var a := []
	if on():
		for t in range(Save.DEX_FROM,Save.DEX_TO+1):
			if Save.mol_lv(t)==0 and Save.mol_block(t)=="":
				a.append(t)
	return a

static func bring_group() -> int:
	var count := 0
	var born: Array = Save.d.get("born",[]) if Save.d.get("born") is Array else []
	for t in waiting():
		if Save.mol_cost(t,0)!=0: continue
		if Save.mol_lvup(t):
			# 한 번만 탄생을 연출한다. 각각의 첫 대화는 그대로 남긴다.
			var key := Save.Story.key_of(t)
			if count>0 and not born.has(key): born.append(key)
			count+=1
	if count>0:
		Save.d["born"]=born
		Save.save()
	return count

static func bring_ready() -> int:
	if on():
		for t in range(Save.DEX_FROM, Save.DEX_TO + 1):
			if Save.mol_lv(t) == 0 and Save.mol_block(t) == "":
				return t
	return 0


## 예전 저장: 이미 만난 숫자 몰랑이는 그대로 데려온 걸로(Lv.1, 홈에서 사라지지 않게). 성장은 한 시간 간격으로 하나씩 반짝이게
static func migrate() -> void:
	if not on() or int(Save.d.get("meet_v", 0)) >= 1:
		return
	var now := Time.get_unix_time_from_system()
	var gap := float(conf().get("old_gap_h", 1)) * 3600.0
	var i := 0
	for t in range(Save.DEX_FROM, Save.DEX_TO + 1):
		var e := _e(t)
		if int(e.get("n", 0)) <= 0:
			continue
		e["lv"] = maxi(1, int(e.get("lv", 0)))
		e["g"] = 0
		e["gt"] = now
		Save.dex()[str(t)] = e
		e["gt"] = now - need_sec(t) + gap * i
		i += 1
	Save.d["meet_v"] = 1
	if i > 0:
		Save.save()


static func hm(sec: float) -> String:
	var m := ceili(sec / 60.0)
	if m < 60:
		return "%d분" % maxi(1, m)
	return "%d시간" % (m / 60) if m % 60 == 0 else "%d시간 %d분" % [m / 60, m % 60]


## 카드 한 줄
static func text(t) -> String:
	var s := stage(t)
	if t is String and s < LAST and not ready(t):
		return "%s까지 %s  ·  꺼 둬도 자라요" % [["제 모습", "다 클 때"][s], hm(left_sec(t))]
	if t is String and s >= LAST:
		return "다 자랐어요"
	if ready(t):
		if first_gift(t)>0: return "첫 귀가 났어요 · 홈에서 톡! 젤리 +%d" % first_gift(t)
		return "다 자라서 반짝여요! 홈에서 톡 눌러 봐요"
	if s >= LAST:
		return "성장 기록  털뭉치 · 귀 · 꼬리  다 자랐어요"
	return "%s까지 %s  ·  꺼 둬도 자라요" % [NAMES[s + 1], hm(left_sec(t))]


static func reveal_text(t, s: int) -> String:
	if t is String:
		return "%s 제 모습이 나왔어요!" % Mol.josa(str(Save.box_mol(t).get("n", "몰랑이")), "의", "의") if s == 1 else "%s 다 자랐어요!" % Mol.josa(str(Save.box_mol(t).get("n", "몰랑이")), "이", "가")
	var who := str(Save.species(t).get("animal", "몰랑이"))
	return "%s에게 %s 나왔어요! 도감에 기록했어요" % [who, "귀가 뽁" if s == 1 else "꼬리가 뿅"]
