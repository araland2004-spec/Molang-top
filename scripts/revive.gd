extends RefCounted
## 섬 살리기 (스위치 data/features.json `revive`, 수치 data/revive.json) [사용자 결정 2026-12-17]
## 홈 배양관에 젤리를 부으면 단계가 올라 이끼가 퍼지고 · 버섯에 불이 켜지고 · 덩굴이 자라요.
## 단계마다 보상: 무한 모드 아이템 해금(item) 또는 닿으면 끝나는 양쪽 원이 조금 올라감(lift → 판을 더 오래).
## 오늘의 판(랭킹)에는 아무 효과도 없어요.
## 저장 Save.d["rv"] = {s: 깬 단계, p: 지금 단계에 부은 젤리, keep: [예전에 스테이지로 열어 둔 아이템]}. 없으면 migrate 가 만들어요.

static var _c := {}


static func _s():
	return Engine.get_main_loop().root.get_node_or_null("/root/Save")


static func on() -> bool:
	var s = _s()
	return s != null and s.feat("revive", false) and not steps().is_empty()


static func conf() -> Dictionary:
	if _c.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/revive.json"))
		_c = j if j is Dictionary else {"steps": []}
	return _c


static func steps() -> Array:
	return conf().get("steps", [])


static func _e() -> Dictionary:
	var s = _s()
	if s == null:
		return {}
	if not (s.d.get("rv") is Dictionary):
		s.d["rv"] = {"s": 0, "p": 0, "keep": []}
	return s.d["rv"]


static func step() -> int:
	return clampi(int(_e().get("s", 0)), 0, steps().size())


static func done() -> bool:
	return step() >= steps().size()


## 지금 단계를 채우는 데 드는 젤리 · 이미 부은 젤리
static func cost() -> int:
	return 0 if done() else int(steps()[step()].get("cost", 100))


static func poured() -> int:
	return 0 if done() else clampi(int(_e().get("p", 0)), 0, cost())


## 배양관 물 높이 0~1 (다 살린 뒤엔 가득)
static func level() -> float:
	return 1.0 if done() else float(poured()) / maxf(1.0, float(cost()))


## 한 번 누를 때 붓는 양 (한 단계를 taps 번에). 남은 양·가진 젤리보다 많이 안 부어요
static func chunk() -> int:
	var s = _s()
	if done() or s == null:
		return 0
	var one := ceili(float(cost()) / maxf(1.0, float(conf().get("taps", 5))))
	return mini(mini(one, cost() - poured()), maxi(0, int(s.d.get("jelly", 0))))


## 한 번 붓기. {"n": 부은 양, "up": 단계가 올랐나, "step": 새 단계, "row": 그 단계 줄}. 젤리가 없으면 n 0
static func pour() -> Dictionary:
	var n := chunk()
	if n <= 0:
		return {"n": 0, "up": false}
	var s = _s()
	var e := _e()
	var need := cost()
	s.d["jelly"] = int(s.d["jelly"]) - n
	e["p"] = poured() + n
	var out := {"n": n, "up": false, "step": step()}
	if int(e["p"]) >= need:
		out["row"] = steps()[step()]
		e["s"] = step() + 1
		e["p"] = 0
		out["up"] = true
		out["step"] = int(e["s"])
	s.save()
	return out


## 이 아이템이 열리는 단계 (없으면 0)
static func item_step(k: String) -> int:
	var st := steps()
	for i in st.size():
		if str(st[i].get("item", "")) == k:
			return i + 1
	return 0


static func item_open(k: String) -> bool:
	var at := item_step(k)
	return (at > 0 and step() >= at) or (_e().get("keep", []) as Array).has(k)


## 무한 모드에서 양쪽 원이 올라간 만큼 (판 높이 450 기준)
static func lift() -> float:
	if not on():
		return 0.0
	var v := 0.0
	for i in step():
		v += float(steps()[i].get("lift", 0))
	return v


static func lift_max() -> float:
	var v := 0.0
	for r in steps():
		v += float(r.get("lift", 0))
	return v


## 다음 목표: 아직 안 열린 아이템이 열리는 단계, 다 열었으면 마지막 단계.
## {"item": 아이템("" = 끝까지), "step": 그 단계, "have": 여기까지 부은 젤리, "need": 모두 드는 젤리}
static func goal() -> Dictionary:
	if done():
		return {}
	var st := steps()
	var to := st.size()
	var it := ""
	for i in range(step(), st.size()):
		var k := str(st[i].get("item", ""))
		if k != "" and not item_open(k):
			to = i + 1
			it = k
			break
	var from := 0      # 앞 아이템이 열린 단계부터 세요 (막대가 아이템마다 0 부터)
	for i in step():
		if str(st[i].get("item", "")) != "":
			from = i + 1
	var need := 0
	var have := poured()
	for i in range(from, to):
		need += int(st[i].get("cost", 0))
		if i < step():
			have += int(st[i].get("cost", 0))
	return {"item": it, "step": to, "have": have, "need": need}


## 화면: 이끼·꾸밈이 퍼진 정도 0~1 · 버섯 불 0~1 · 덩굴 {마디 이름 앞부분: 나타나는 단계}
static func frac() -> float:
	return float(step()) / maxf(1.0, float(steps().size()))


static func mush() -> float:
	var a: Array = conf().get("mush", [])
	var n := 0
	for v in a:
		if step() >= int(v):
			n += 1
	return float(n) / maxf(1.0, float(a.size()))


static func vines() -> Dictionary:
	return conf().get("vines", {})


## 예전 저장: 스테이지로 열어 둔 아이템은 그대로 열린 채로 시작해요 (꾸밈을 본 개수는 섬 단계에 맞춰 다시)
static func migrate() -> void:
	var s = _s()
	if s == null or s.d.get("rv") is Dictionary:
		return
	if not on():
		return
	var keep := []
	var at: Dictionary = s.data.get("itemUnlock", {}).get("endless", {})
	for k in at:
		if int(s.d.get("prog", 0)) >= int(at[k]):
			keep.append(k)
	s.d["rv"] = {"s": 0, "p": 0, "keep": keep}
	s.d.erase("d1_decor_seen")
