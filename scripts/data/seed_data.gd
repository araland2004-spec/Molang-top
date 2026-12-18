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
## 좋아하는 물 성분 (data/waters/*.tres 의 id, none = 아무 물이나) [제안 2026-12-09].
## 흙 속성과 물 성분이 둘 다 맞으면 '최고' 등급 꽃이 피고, 그 안에서 생명체가 태어날 수 있어요. 어떤 조합이든 꽃은 피어요.
@export var preferred_water: StringName = &"none"

@export_group("성장")
## 단계별로 걸리는 시간 — **게임 속 분** (60 = 1시간, **1440 = 하루**: 깨어 있는 20시간 + 잠 4시간).
## 물을 주고 흙이 보통일 때 기준. 잠든 동안에도, 행동으로 시간이 흐를 때도 자라요.
## 기준(2026-12-16 사용자 결정): **심어서 피기까지 3~5일**(세 값을 더하면 4320~7200). 꽃마다 며칠인지는 [미정 세부값].
@export var minutes_to_sprout := 1440.0
@export var minutes_to_bud := 2160.0
@export var minutes_to_bloom := 2160.0
## 심을 수 있는 계절 (0 봄 · 1 여름 · 2 가을 · 3 겨울). 비우면 언제든. 플로레처럼 계절 한정 꽃 (2026-12-06 사용자 결정).
## 제철에 심은 꽃은 계절이 바뀌어도 계속 자라요(아래 배율대로). 어느 꽃이 어느 계절인지는 [미정] 임시값.
@export var plant_seasons: PackedInt32Array = []
## 계절별 성장 속도 배율 [봄, 여름, 가을, 겨울] (1 = 보통, 1.2 = 제철로 빨리, 0.5 = 느리게, 0 = 그 계절엔 안 자람).
## [미정] 꽃마다 제철·안 자라는 계절은 기획 결정 전 임시값.
@export var season_multipliers: PackedFloat32Array = [1.0, 1.0, 1.0, 1.0]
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


## 그 계절에 심을 수 있나요
func can_plant_in(season: int) -> bool:
	return plant_seasons.is_empty() or plant_seasons.has(season)


## 그 계절(0 봄 ~ 3 겨울)의 성장 배율
func season_multiplier(season: int) -> float:
	if season < 0 or season >= season_multipliers.size():
		return 1.0
	return maxf(0.0, season_multipliers[season])


## 제철(가장 잘 자라고 보통보다 빠른 계절) 번호들. 없으면 빈 배열
func best_seasons() -> Array[int]:
	var out: Array[int] = []
	if season_multipliers.is_empty():
		return out
	var hi := season_multipliers[0]
	var lo := season_multipliers[0]
	for v in season_multipliers:
		hi = maxf(hi, v)
		lo = minf(lo, v)
	if hi - lo < 0.01 or hi < 1.1:   # 빨리 자라는 계절이 따로 없으면 제철 없음
		return out
	for i in season_multipliers.size():
		if season_multipliers[i] >= hi - 0.01:
			out.append(i)
	return out
