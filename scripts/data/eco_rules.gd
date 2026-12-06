class_name EcoRules
extends Resource
## 월드 성장 단계 목록 (data/rules/eco_stages.tres). 첫 단계는 조건 없음(시작).
## 단계는 내려가지 않아요 — 한 번 오른 단계는 GameState.eco_stage 에 저장돼요.

const PATH := "res://data/rules/eco_stages.tres"

@export var stages: Array[EcoStage] = []


## 지금 기록으로 닿을 수 있는 가장 높은 단계 번호 (0부터). 단계는 순서대로만 올라가요
func reachable(bloom_kinds: int, creatures: int, green_cells: int) -> int:
	var best := 0
	for i in range(1, stages.size()):
		var s := stages[i]
		if bloom_kinds >= s.min_bloom_kinds and creatures >= s.min_creatures and green_cells >= s.min_green_cells:
			best = i
		else:
			break
	return best


## 다음 단계까지 남은 것 (안내용 글). 마지막 단계면 ""
func next_goal_text(cur: int, bloom_kinds: int, creatures: int, green_cells: int) -> String:
	if cur + 1 >= stages.size():
		return ""
	var s := stages[cur + 1]
	var parts: Array = []
	if bloom_kinds < s.min_bloom_kinds:
		parts.append("꽃 종류 %d/%d" % [bloom_kinds, s.min_bloom_kinds])
	if creatures < s.min_creatures:
		parts.append("생명체 %d/%d" % [creatures, s.min_creatures])
	if green_cells < s.min_green_cells:
		parts.append("푸른 땅 %d/%d칸" % [green_cells, s.min_green_cells])
	return "다음 '%s': %s" % [s.stage_name, ", ".join(parts)]
