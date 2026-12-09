class_name ShopUpgradeData
extends Resource
## 마을 사람 가게 늘리기 하나 (data/shop_upgrades/*.tres) — 로드맵 「코인 쓰임」 두 번째 조각 [제안 2026-12-10].
## 상점 '가게 보기' 목록 아래에 '가게 늘리기' 줄로 보이고, 코인·재료를 내고 부탁하면
## 정한 날수가 지난 아침부터 상점에 새 물건(종자·아이템)이 늘어요. 한 번 늘린 것은 계속 팔아요.
## 이름·값·조건·글은 모두 [제안] 임시값 — 인스펙터에서 바로 고쳐요.
## 새 '가게 늘리기' 는 이 폴더에 .tres 하나를 더 넣으면 돼요 (코드 수정 필요 없음).

const DIR := "res://data/shop_upgrades"

@export var id: StringName = &""
@export var display_name := "이름 미정"
## 가게 목록에 보이는 설명 [제안 문장]
@export_multiline var description := ""
## 목록 순서 (작을수록 위)
@export var order := 0

@export_group("드는 것 [제안]")
## 내는 코인
@export_range(0, 9999, 1) var coins := 100
## 내는 재료: 아이템 id(data/items.json) → 개수
@export var materials: Dictionary = {}
## 부탁하고 이만큼 날이 지난 아침부터 팔아요 (1 = 다음 날 아침)
@export_range(1, 28, 1) var days := 1

@export_group("조건")
## 이 퀘스트를 마친 뒤에만 부탁할 수 있어요 (비우면 언제든)
@export var requires_quest: StringName = &""
## 이 종자를 한 번이라도 손에 넣은 뒤에만 (도감에 있는 것, 비우면 언제든)
@export var requires_discovered: StringName = &""
## 조건을 못 채웠을 때 안내 [제안 문장]
@export var locked_text := ""
## 조건을 못 채웠으면 목록에 아예 안 보이게 (스포일러 막기)
@export var hidden_until_unlocked := false

@export_group("늘어나는 물건 [제안]")
## 새로 파는 종자: 종자 id(data/seeds) → 값(코인)
@export var adds_seeds: Dictionary = {}
## 새로 파는 아이템: 아이템 id(data/items.json) → 값(코인)
@export var adds_items: Dictionary = {}

@export_group("글 [제안]")
## 부탁했을 때 알림
@export var ordered_text := "상점 주인이 물건을 들여오기로 했어요"
## 물건이 들어온 아침 알림
@export var done_text := "상점에 새 물건이 들어왔어요"
