class_name FarmData
extends Resource
## 내 밭: 처음 열린 구역과 넓히는 단계들 (data/farm/home_farm.tres)

## 첫 번째가 처음부터 열린 구역, 그다음부터는 팻말에서 차례로 넓혀요
@export var stages: Array[FarmStage] = []
