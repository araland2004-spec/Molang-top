class_name SeedData
extends Resource
## 종자 한 종류의 데이터. data/seeds/*.tres 로 저장해서 에디터 인스펙터에서 고쳐요.
## 이름·수치는 아직 [미정] — 기획이 정해지면 .tres 만 바꾸면 돼요.

@export var id: StringName = &""
@export var display_name := "이름 미정"
@export_multiline var description := ""
## true 면 특수 꽃 (첫 프로토타입의 '특수 꽃 1종'). 나중에 생명체 탄생과 연결.
@export var is_special := false

## 좋아하는 흙 특성 (none / water / earth / wind / fire / light). none 이면 어떤 흙이든 보통. [미정]
@export var preferred_soil: StringName = &"none"

@export_group("성장")
## 단계별로 걸리는 시간 — **게임 속 분** (60 = 1시간, 1200 = 깨어 있는 하루 6시~새벽 2시).
## 물을 주고 흙이 보통일 때 기준. 잠든 동안에도, 행동으로 시간이 흐를 때도 자라요.
## [미정] 지금 값은 예전 실제 초 값을 그대로 옮긴 것(1초 = 2.5분)이라 한두 시간이면 피어요.
@export var minutes_to_sprout := 30.0
@export var minutes_to_bud := 35.0
@export var minutes_to_bloom := 40.0
## 수확하면 돌려받는 종자 수
@export var seeds_on_harvest := 2
## 수확하면 얻는 꽃 수
@export var flowers_on_harvest := 1

@export_group("겉모습 (팔레트 아이템 이름)")
@export var sprout_item := "Plant_Sprout_Green_01"
@export var bud_item := "Plant_Rosette_Tan_01"
@export var bloom_item := "Flower_Round_White_01"
## 꽃이 피었을 때 크기 배율
@export var bloom_scale := 1.4
## 인벤토리·도감에 쓰는 색
@export var tint := Color(1, 1, 1)
