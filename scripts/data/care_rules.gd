class_name CareRules
extends Resource
## 꽃 돌보기 규칙 (꽃밭의 플로레 비슷하게: 물 주기·잡초·흙 궁합). data/rules/care_rules.tres
## 모든 수치는 [미정] 임시값 — 나중에 바꿀 예정이라 한곳에 모아 뒀어요.
## 시간은 **게임 속 분**(60 = 1시간, 1440 = 하루), 확률은 **게임 속 1시간당**.
## 기준(2026-12-16 사용자 결정): 플로레의 약 9일은 너무 길어서 **3~5일**로. 밭이 35칸까지 넓어지니 돌보기 빈도도 그에 맞춤.
## → 물 하루에 한 번쯤, 하루 반 더 말라 있으면 시듦, 잡초는 한 칸에 닷새에 한 번쯤, 벌레는 드물게(하루 반 두면 죽음), 핀 꽃은 이틀 안에 거둠.

## [테스트용] 화단 시간 전체 빠르기 (1 = 보통). 며칠을 기다리지 않고 확인하고 싶을 때 20~100 으로 올려요. 출시 값은 1.
@export var growth_speed := 1.0

@export_group("물")
## 심은 화단의 수분이 0 이 될 때까지 걸리는 시간(게임 속 분, 흙 배율 1 기준)
@export var minutes_to_dry := 1440.0
## 이 아래로 떨어지면 '목말라요' 표시, 물 주기 안내
@export var thirsty_threshold := 0.35
## 수분 0 이면 성장이 멈춰요. 이 시간(게임 속 분) 넘게 말라 있으면 시들어서 사라져요 (0 이면 안 시듦)
@export var minutes_dry_to_wither := 2160.0
## 물뿌리개 최대 횟수
@export var watering_can_capacity := 12

@export_group("잡초")
## 화단 한 칸에 잡초가 날 확률 (게임 속 1시간당)
@export var weed_chance_per_hour := 0.008
## 잡초가 있으면 성장 속도 배율
@export var weed_growth_multiplier := 0.5

@export_group("개화 뒤")
## 꽃이 핀 뒤 이 시간(게임 속 분) 안에 수확하지 않으면 시들어요 (0 이면 안 시듦). 2880분 = 이틀
@export var minutes_bloom_to_wither := 2880.0
## 이 시간(게임 속 분)이 남으면 '곧 시들어요' 안내
@export var bloom_warning_minutes := 720.0

@export_group("병·벌레")
## 심은 화단에 벌레가 꼬일 확률 (게임 속 1시간당). 잡초가 있으면 2배
@export var pest_chance_per_hour := 0.002
## 벌레가 있으면 성장이 멈추고, 이 시간(게임 속 분)이 지나면 식물이 죽어요
@export var minutes_pest_to_kill := 2160.0

@export_group("흙 궁합")
## 종자가 좋아하는 흙에 심으면 성장 속도 배율
@export var preferred_soil_multiplier := 1.3
## 척박한 흙(특성 없음)에 심으면
@export var barren_soil_multiplier := 1.0
## 맞지 않는 특성 흙에 심으면
@export var mismatched_soil_multiplier := 0.75

## 흙·계절·푸른 땅·비료가 겹쳐도 이보다 빨라지지 않아요 (가장 빨라도 이틀 남짓) [제안]
@export var max_growth_multiplier := 1.5

@export_group("흙 채집")
## 흙 더미 한 곳에서 한 번에 얻는 양
@export var soil_per_gather := 2
## 다 캔 흙 더미가 다시 차는 시간(게임 속 분, 잠든 동안에도 차요)
@export var soil_source_regrow_minutes := 1440.0
