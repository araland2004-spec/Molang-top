class_name CombatRules
extends Resource
## 부드러운 전투 규칙 [제안 2026-12-08 — 사용자 결정 "부드러운 전투로 넣기"]. data/rules/combat_rules.tres
## 쓰러뜨리기보다 '쫓아내기·가라앉히기'에 가까운 전투: 마을 밖 척박한 땅에서 생긴 생물 장애물(포자뭉치 등)이
## 다가오면 도구로 쳐서 흩어 버려요. 기운이 다하면 쓰러져 집 앞에서 깨어나요(잃는 것 없음). 수치는 임시값.

## 주인공 기운 칸 수 (잠자고 나면 다 차요)
@export_range(1, 20) var player_max_hp := 5
## 맞은 뒤 다시 맞지 않는 시간 (초)
@export_range(0.1, 5.0, 0.1) var invulnerable_seconds := 1.2
## 맞으면 밀려나는 빠르기 (m/초)
@export_range(0.0, 15.0, 0.5) var knockback_speed := 6.0
## 쓰러지면 흐르는 게임 속 시간 (분)
@export var faint_minutes := 180
## 쓰러졌을 때 잃는 코인 비율 (0 = 잃지 않음)
@export_range(0.0, 1.0, 0.05) var faint_coin_loss := 0.0

@export_group("나타나는 곳")
## 하루에 생기는 수
@export_range(0, 40) var per_day := 6
## 마을 광장에서 이만큼(m) 넘게 떨어진 곳에만 생겨요
@export var min_town_distance := 16.0
## 집에서 이만큼(m) 넘게 떨어진 곳에만
@export var min_home_distance := 9.0
## 나타나는 생물 종류 (data/critters/*.tres)
@export var kinds: Array[Resource] = []
