class_name ScatterRule
extends Resource
## 흩뿌리기 한 종류 (ScatterData 의 rules 안에 넣어요). 인스펙터에서 고쳐요.
## 예: "작은 자갈 — prop_rock, Rock_Gray_01~05, 크기 0.5~0.9, 막지 않음"

## 놓을 자연물 씬 (scenes/props/*.tscn — NatureProp)
@export var prop_scene: PackedScene
## 팔레트 아이템 이름 후보. 하나씩 무작위로 골라요 (예: Rock_Gray_01, Rock_Beige_03)
@export var items: PackedStringArray = []
## 다른 종류에 비해 얼마나 자주 나올지 (상대값)
@export_range(0.0, 100.0, 0.1) var weight := 1.0
## 크기 범위 (가로세로 같게)
@export_range(0.1, 4.0, 0.01) var scale_min := 0.8
@export_range(0.1, 4.0, 0.01) var scale_max := 1.2
## 땅에 묻는 깊이 범위 (m)
@export_range(0.0, 1.0, 0.01) var sink_min := 0.0
@export_range(0.0, 1.0, 0.01) var sink_max := 0.05
## 비스듬히 기울이는 최대 각도 (도). 0 이면 똑바로
@export_range(0.0, 30.0, 0.5) var tilt_max_deg := 0.0
## 그림자 (작은 자갈·풀은 꺼도 돼요)
@export var cast_shadow := true
## 0 보다 크면 막는 원기둥(`Body`, 반지름 m)을 붙여요. 씬에 이미 `Body` 가 있으면 그것을 써요.
## 길을 막지 않게 작은 것은 0 으로 두는 걸 권장.
@export_range(0.0, 3.0, 0.01) var block_radius := 0.0
