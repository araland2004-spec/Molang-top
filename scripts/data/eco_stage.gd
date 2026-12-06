class_name EcoStage
extends Resource
## 월드(생태계) 성장 단계 하나. data/rules/eco_stages.tres 의 stages 안에 순서대로 넣어요.
## 기획서 v0.2 '월드 성장 5단계' [제안]: 황무지 → 발아 → 공생 → 생태계 형성 → 새로운 세계.
## 조건을 모두 채우면 이 단계가 돼요. 조건 수치는 [미정] 임시값.

@export var stage_name := "이름 미정"
@export_multiline var description := ""
## 한 번이라도 피워 본 꽃 종류 수
@export var min_bloom_kinds := 0
## 만난 공생 생명체 종류 수
@export var min_creatures := 0
## 푸르러진 땅 칸 수 (푸르름 1단계 이상)
@export var min_green_cells := 0
