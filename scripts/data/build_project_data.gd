class_name BuildProjectData
extends Resource
## 마을 짓기 의뢰 하나 (data/builds/*.tres) — 코인 쓰임 첫 조각 [제안 2026-12-10, 로드맵 「코인 쓰임」 사용자 결정].
## 레벨의 짓기 터(scenes/build_site.tscn)에 이 리소스를 넣으면, 그 터에서 코인과 재료를 내고 의뢰해요.
## 정한 날수가 지난 아침에 터의 `Built` 아래에 놓아 둔 것(화단·장식)이 나타나요.
## 이름·글·값은 모두 [제안] 임시값 — 인스펙터에서 바로 고쳐요.

@export var id: StringName = &""
@export var display_name := "이름 미정"
## 의뢰 창에 보이는 설명 [제안 문장]
@export_multiline var description := ""

@export_group("드는 것 [제안]")
## 내는 코인
@export_range(0, 9999, 1) var coins := 100
## 내는 재료: 아이템 id(data/items.json) → 개수
@export var materials: Dictionary = {}
## 의뢰하고 이만큼 날이 지난 아침에 완성 (1 = 다음 날 아침)
@export_range(1, 28, 1) var days := 2

@export_group("조건")
## 이 퀘스트를 마친 뒤에만 의뢰할 수 있어요 (비우면 언제든)
@export var requires_quest: StringName = &""
## 조건을 못 채웠을 때 안내 [제안 문장]
@export var locked_text := ""

@export_group("글 [제안]")
## 의뢰했을 때 알림
@export var ordered_text := "마을 사람들이 짓기 시작했어요"
## 완성된 아침 알림
@export var done_text := "완성됐어요"
