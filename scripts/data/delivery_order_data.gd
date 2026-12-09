class_name DeliveryOrderData
extends Resource
## 주민 주문 하나 (data/orders/*.tres) — 로드맵 「코인 쓰임」 세 번째 조각 '주민 주문 배달' [제안 2026-12-10].
## 꽃밭의 플로레의 '꽃 키우기 의뢰'(마을 사람이 꽃을 부탁하고 답례로 씨앗·비료를 줌)를 따라,
## 마을 사람에게 말 걸면 '주문 듣기' 로 부탁을 듣고, 정한 날 안에 그 사람에게 직접 건네면 답례를 받아요.
## 광장 의뢰 게시판(매일 바뀌는 그날 하루 의뢰)과 다른 점: 사람이 직접 부탁 · 며칠 기한 · 그 사람에게 건넴 · 호감이 오름.
## 이름·조건·값·글은 모두 [제안] 임시값 — 인스펙터에서 바로 고쳐요.
## 새 주문은 이 폴더에 .tres 하나를 더 넣으면 돼요 (코드 수정 필요 없음).

const DIR := "res://data/orders"

@export var id: StringName = &""
## 부탁하는 마을 사람 (data/npcs.json 의 키: elder · shop · neighbor)
@export var npc_id: StringName = &""
## 주문 이름 (말 걸기 창·수첩 '할 일') [제안]
@export var title := "주문"
## 같은 사람에게 주문이 여럿이면 작은 것부터
@export var order := 0

@export_group("조건")
## 이 퀘스트를 마친 뒤에만 부탁해요 (비우면 언제든)
@export var requires_quest: StringName = &""
## 이 주문을 건넨 뒤에만 (이어지는 주문, 비우면 언제든)
@export var requires_order: StringName = &""
## 호감 ♥ 이 이만큼 넘어야 (0 = 언제든)
@export_range(0, 5, 1) var requires_hearts := 0
## 게임 시작부터 이 날(0 = 1년차 봄 1일) 이후에만
@export_range(0, 999, 1) var first_day := 0

@export_group("원하는 것 [제안]")
## 의뢰 게시판과 같은 적는 법: f:종자id 꽃 · f:any 아무 꽃 · m:재료id(data/items.json) · p:만든 것 id(data/recipes.json)
@export var want := "f:any"
@export_range(1, 99, 1) var count := 1
## 부탁을 들은 날부터 이만큼 날 안에 건네요 (그날 포함 — 7 이면 7일 뒤 밤까지)
@export_range(1, 56, 1) var days := 7
## 기한을 놓치면 이만큼 날 뒤 다시 부탁해요 (0 = 다시 안 함). 플로레 '놓친 건 다음 해에' 처럼
@export_range(0, 56, 1) var retry_after_days := 7

@export_group("답례 [제안]")
@export_range(0, 9999, 1) var reward_coins := 0
## 종자 id(data/seeds) → 개수
@export var reward_seeds: Dictionary = {}
## 아이템 id(data/items.json) → 개수
@export var reward_items: Dictionary = {}
## 오르는 호감 점수 (♥ 하나 = data/npcs.json _friendship.per_heart)
@export_range(0, 500, 1) var friendship := 40

@export_group("글 [제안]")
## '주문 듣기' 에서 하는 말 (한 줄씩)
@export var request_lines: PackedStringArray = []
## 건넸을 때 하는 말
@export var thanks_lines: PackedStringArray = []
## 기한이 지난 아침 알림
@export var missed_text := "주문 기한이 지났어요"
