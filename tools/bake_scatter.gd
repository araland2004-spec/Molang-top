extends SceneTree
## 레벨 안의 흩뿌리기 구역(ScatterArea)을 명령줄에서 굽는 도구. 에디터에서는 구역을 고르고 인스펙터의
## 「흩뿌리기 굽기」 버튼을 누르면 돼요 (이 도구와 결과가 같아요).
##
## 실행 (Godot 에디터를 닫고, 저장소 폴더에서):
##   미리 보기(아무것도 안 바꿈):  godot --headless -s res://tools/bake_scatter.gd
##   실제로 굽고 저장:            godot --headless -s res://tools/bake_scatter.gd -- --apply
##   구역 하나만:                 ... -- --area 구역노드이름 --apply
##   다른 레벨:                   ... -- --scene res://levels/다른_레벨.tscn --apply
## 다시 구우면 그 구역의 "구운 표시(scatter_baked)" 자식만 새로 바뀌고, 나머지 레벨은 그대로예요.
## 씬은 Godot 저장 방식 그대로 다시 써요 (노드 unique_id 유지, ext_resource 번호만 바뀔 수 있음).


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var scene_path := "res://levels/start_settlement.tscn"
	var only := ""
	var apply := args.has("--apply")
	var i := args.find("--scene")
	if i >= 0 and i + 1 < args.size():
		scene_path = args[i + 1]
	i = args.find("--area")
	if i >= 0 and i + 1 < args.size():
		only = args[i + 1]
	var ps := load(scene_path) as PackedScene
	if ps == null:
		printerr("bake_scatter: 씬을 못 열었어요: ", scene_path)
		quit(1)
		return
	var root := ps.instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
	var areas := find_areas(root)
	if only != "":
		areas = areas.filter(func(a): return String(a.name) == only)
	var total := 0
	for a in areas:
		var before := 0
		for c in a.get_children():
			if c.has_meta(ScatterArea.BAKED_META):
				before += 1
		var n: int = a.bake(root)
		total += n
		print("  %s (%s, %.0fx%.0fm): 예전 %d개 → 새로 %d개" % [root.get_path_to(a), a.data.resource_path.get_file() if a.data else "규칙 없음", a.size.x, a.size.y, before, n])
	print("bake_scatter: %s — 구역 %d곳, 자연물 %d개%s" % [scene_path, areas.size(), total, "" if apply else " (미리 보기, --apply 로 실제 저장)"])
	if apply and areas.size() > 0:
		var out := PackedScene.new()
		var err := out.pack(root)
		if err == OK:
			err = ResourceSaver.save(out, scene_path)
		if err != OK:
			printerr("bake_scatter: 저장 실패 ", err)
			root.free()
			quit(1)
			return
		print("bake_scatter: 저장함 → ", scene_path)
	root.free()
	quit()


static func find_areas(root: Node) -> Array:
	var out := []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is ScatterArea:
			out.append(n)
		for c in n.get_children():
			stack.append(c)
	out.sort_custom(func(a, b): return String(root.get_path_to(a)) < String(root.get_path_to(b)))
	return out
