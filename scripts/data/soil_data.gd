class_name SoilData
extends Resource
## 흙(속성 땅) 한 종류. data/soils/*.tres 에서 인스펙터로 고쳐요.
## 세계관에서는 '속성'이 아니라 생태적 특성이에요 (물=수분, 대지=뿌리·균사, 빛=발광, 불=열, 바람=부유, 무=적응).
## 이름·블록·수치는 [미정] 임시값.

@export var id: StringName = &""
@export var display_name := "이름 미정 흙"
@export_multiline var description := ""
## 생태 특성: none / water / earth / wind / fire / light
@export var element: StringName = &"none"
## 화단 블록으로 쓰는 팔레트 아이템 이름
@export var ground_item := "Block_Dirt_Solid_01"
## 칩·UI 색
@export var tint := Color(0.6, 0.5, 0.4)
## 수분이 마르는 속도 배율 (1 = 보통, 작을수록 촉촉하게 오래감)
@export var drain_multiplier := 1.0
