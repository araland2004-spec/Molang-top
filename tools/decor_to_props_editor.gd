@tool
extends EditorScript
## 에디터 안에서 `Decor` GridMap 장식을 `Props` 의 자유 배치 자연물 씬으로 옮겨요 (규칙은 tools/decor_to_props.gd).
## 사용법: 레벨 씬(예: levels/start_settlement.tscn)을 연 채로 이 파일을 스크립트 편집기에서 열고 파일 → 실행 (Ctrl+Shift+X).
## 되돌리기(Ctrl+Z)는 안 돼요 → 마음에 안 들면 씬을 저장하지 말고 "씬 → 저장된 씬으로 되돌리기".

const DecorToProps := preload("res://tools/decor_to_props.gd")


func _run() -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null or root.get_node_or_null("Decor") == null:
		print("decor_to_props: 지금 열린 씬에 Decor GridMap 이 없어요. 레벨 씬을 열고 다시 실행하세요.")
		return
	var moved: Array = DecorToProps.convert_decor(root, true)
	print("decor_to_props: 장식 %d개를 Props 로 옮겼어요. 확인하고 씬을 저장하세요." % moved.size())
	if moved.size() > 0:
		EditorInterface.mark_scene_as_unsaved()
