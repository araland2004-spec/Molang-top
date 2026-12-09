class_name PollutionRules
extends Resource
## 오염된 공기·물과 정화 규칙 [제안 2026-12-09 — 사용자 요청]. data/rules/pollution_rules.tres
## 세계관: 마을 주민(주인공 포함)과 둘레의 동물은 모두 오염된 물과 공기를 맑게 하는 능력이 있어요.
## 싸움은 없고, 오염된 공기 속에서는 걸음이 느려지고 화면이 뿌예지는 '불편함' 만 있어요.
## 마을 한가운데·집 둘레는 처음부터 맑고, 그 바깥 땅과 물은 처음에 오염돼 있어요. 수치는 모두 [미정] 임시값.

## 끄면 오염·정화가 모두 없어요 (예전처럼)
@export var enabled := true

@export_group("처음 오염")
## 마을 바깥 땅·물의 처음 오염 정도 (0 ~ 1)
@export_range(0.0, 1.0, 0.05) var start_level := 1.0
## 마을 한가운데(어르신 처음 자리)에서 이만큼(m) 안은 처음부터 맑아요
@export var clean_town_radius := 13.0
## 집 문에서 이만큼(m) 안도 처음부터 맑아요
@export var clean_home_radius := 6.0
## 맑은 곳에서 오염된 곳까지 점점 짙어지는 폭 (m)
@export var ramp_width := 4.0
## 물(Block_Ice) 칸도 오염되는가
@export var pollute_water := true

@export_group("주인공이 맑게 하기")
## 상호작용 한 번에 맑아지는 반지름 (m)
@export var player_purify_radius := 2.5
## 한가운데에서 줄어드는 오염 (가장자리로 갈수록 적게)
@export_range(0.0, 1.0, 0.05) var player_purify_amount := 1.0
## 맑게 하는 데 드는 게임 속 시간 (분)
@export var player_purify_minutes := 15
## 이 값보다 오염된 곳에서만 '맑게 하기' 안내가 떠요
@export_range(0.0, 1.0, 0.05) var player_prompt_threshold := 0.3

@export_group("마을 사람이 맑게 하기")
## 마을 사람 둘레에서 저절로 맑아지는 반지름 (m)
@export var resident_radius := 2.5
## 한가운데에서 게임 속 1시간에 줄어드는 오염
@export var resident_rate_per_hour := 0.6

@export_group("꽃이 맑게 하기")
## 핀 꽃 둘레에서 저절로 맑아지는 반지름 (m) [보통, 좋음, 최고]
@export var bloom_purify_radius: PackedFloat32Array = [3.0, 4.0, 5.5]
## 한가운데에서 게임 속 1시간에 줄어드는 오염 [보통, 좋음, 최고] — 마을 사람(0.6)보다 강해요
@export var bloom_purify_rate_per_hour: PackedFloat32Array = [0.8, 1.2, 2.0]
## 맑음의 향(최고 등급 꽃으로 만드는 것)을 피우면 맑아지는 반지름 (m)
@export var incense_radius := 7.0
## 맑음의 향 아이템 id (data/items.json)
@export var incense_item := "clear_incense"

@export_group("짙은 탁기 · 푸른 땅 넓히기 (2026-12-09)")
## 탁함이 이 값보다 크면 지나갈 수 없는 벽 (보통 탁함은 최대 1, 짙은 탁기 구역 HazeZone 은 1 보다 큼)
@export_range(1.0, 4.0, 0.05) var wall_above := 1.2
## 꽃이 피면 쌓이는 '푸른 땅 점수' (최고 등급은 2배) — 아침마다 그만큼 집 둘레부터 푸른 땅이 넓어져요
@export var green_points_per_bloom := 3
## 꽃을 거두면 쌓이는 점수 (최고 등급은 2배)
@export var green_points_per_harvest := 4
## 하루에 넓어지는 칸 수 한도
@export var green_max_per_day := 40
## 이만큼 맑은(탁함 이하) 칸으로만 푸른 땅이 넓어져요
@export_range(0.0, 1.0, 0.05) var green_needs_clean := 0.3
## 아침마다 푸른 땅 둘레가 맑아지는 반지름 (m) — 짙은 탁기도 맑혀요
@export var green_purify_radius := 2.0
## 아침마다 푸른 땅 둘레에서 줄어드는 탁함
@export var green_purify_per_day := 0.5

@export_group("불편함")
## 이 값보다 오염이 짙으면 불편함이 시작돼요
@export_range(0.0, 1.0, 0.05) var discomfort_threshold := 0.15
## 오염이 가장 짙을 때 걸음 배율
@export_range(0.1, 1.0, 0.05) var slow_at_full := 0.55
## 이 값보다 짙으면 달릴 수 없어요
@export_range(0.0, 1.0, 0.05) var no_run_above := 0.5
## 오염이 가장 짙을 때 화면 뿌연 정도 (0 ~ 1)
@export_range(0.0, 1.0, 0.05) var haze_at_full := 0.8
@export var haze_color := Color(0.62, 0.6, 0.66)

@export_group("모습 (임시)")
## 땅 위 오염된 공기(안개 조각) 색 — 알파가 가장 짙을 때의 불투명도
@export var air_color := Color(0.56, 0.52, 0.6, 0.42)
## 오염된 물 색
@export var water_color := Color(0.42, 0.44, 0.3, 0.6)

@export_group("동물")
## 둘레를 돌아다니며 맑게 하는 동물 종류 (data/animals/*.tres)
@export var animals: Array[Resource] = []
