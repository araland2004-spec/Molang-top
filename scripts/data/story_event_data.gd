class_name StoryEventData
extends Resource
## 날짜 이야기 이벤트 하나 (data/events/*.tres) — 꽃밭의 플로레처럼 "그 날, 그 시각에" 일어나는 이야기.
## 언제(해·계절·날짜·시각) + 어떻게(아침에 일어날 때 / 그 사람에게 말 걸 때 / 그 장소에 갈 때) + 무엇을(글 여러 장).
## 이야기 내용·NPC·사건은 사용자가 정해요. 지금 들어 있는 글은 [제안] 임시 문장이에요.

@export var id: StringName = &""
## 수첩·글상자 제목에 보이는 이름 (비우면 말하는 사람 이름)
@export var title := ""
## 만든 사람 메모 (게임에 안 보여요). 예: "[제안] 임시 글 — 사용자 확인 전"
@export_multiline var note := ""

@export_group("언제")
## 몇 년차에 (0 = 해마다)
@export_range(0, 99) var year := 0
## 계절 (-1 = 아무 계절, 0 봄 · 1 여름 · 2 가을 · 3 겨울)
@export_range(-1, 3) var season := -1
## 그 계절의 며칠에 (0 = 아무 날, 1~14)
@export_range(0, 31) var day := 0
## 이 시각부터 (시, 0~26 — 24 넘으면 자정 넘은 새벽)
@export_range(0, 26) var hour_from := 6
## 이 시각 전까지 (시)
@export_range(0, 26) var hour_to := 26

@export_group("어떻게")
## wake = 그 날 아침 잠에서 깰 때 · npc = 그 시각에 그 사람에게 말 걸면 평소 대사 대신
## place = 그 시각에 그 장소(레벨 EventPlaces 의 EventPlace)에 들어가면 저절로
## sleep = 그 날 잠들 때 (잠자리에서 자거나 새벽 2시에 쓰러질 때, 시각 범위는 안 봐요 — 플로레의 '잠들 때' 이벤트, 2026-12-08)
@export_enum("wake", "npc", "place", "sleep") var trigger := "wake"
## trigger 가 npc 일 때 말 거는 사람 (Npc.npc_id: elder · shop · neighbor …)
@export var npc_id: StringName = &""
## trigger 가 place 일 때 장소 (EventPlace.place_id: plaza · north_ruins …)
@export var place_id: StringName = &""
## 이 퀘스트를 끝낸 뒤에만 (비우면 상관없음, data/quests/quests.json 의 id)
@export var requires_quest: StringName = &""
## 이 이벤트를 본 뒤에만 (비우면 상관없음)
@export var requires_event: StringName = &""
## true = 한 번 보면 끝 · false = 조건이 맞는 날마다 하루 한 번
@export var once := true
## 같은 때 여러 개가 맞으면 큰 것부터
@export var priority := 0

@export_group("화단 조건")
## 꽃밭의 플로레의 '화단 조건 이벤트' 자리 (예: 어느 화단의 꽃이 일정만큼 피면 다음 날 아침).
## 아래 조건을 모두 채워야 일어나요 (0·빈칸 = 상관없음). trigger 가 wake 면 조건을 채운 다음 날 아침에 일어나요.
## 이 꽃을 한 번이라도 피워 본 뒤에만 (종자 id: basic_a · basic_b · basic_c · special_a …)
@export var requires_bloomed_seed: StringName = &""
## 이 흙의 지정 화단에서 (earth · water · light · fire, 비우면 지정 화단 전부)
@export var bed_soil: StringName = &""
## … 올해 꽃을 피운 칸이 이만큼 이상일 때 (0 = 상관없음)
@export_range(0, 99) var bed_bloom_count := 0
## 올해 개화도(지정 화단 중 꽃 피운 칸 %)가 이만큼 이상일 때 (0 = 상관없음)
@export_range(0, 100) var requires_bloom_percent := 0

@export_group("글")
## 말하는 사람 (글상자 위 이름, 비우면 그 NPC 이름 / 아침 이벤트는 비워 두면 내레이션)
@export var speaker := ""
## 한 장씩 넘기는 글. {interact}·{notebook} 같은 자리표시를 써도 돼요
@export_multiline var lines: PackedStringArray = PackedStringArray()


## 지금(해·계절·날짜·시각) 조건이 맞는가. hour 는 그 날 0시부터 지난 시간(24 넘을 수 있음)
func matches_time(y: int, s: int, d: int, hour: float) -> bool:
	if year > 0 and year != y:
		return false
	if season >= 0 and season != s:
		return false
	if day > 0 and day != d:
		return false
	return hour >= hour_from and hour < hour_to


## 화단 조건이 하나라도 있는가
func has_bed_condition() -> bool:
	return requires_bloomed_seed != &"" or bed_bloom_count > 0 or requires_bloom_percent > 0


## 수첩 등에 보일 때 글자 ("봄 3일 오후" 같은)
func when_text(season_names: PackedStringArray) -> String:
	var parts: Array = []
	if year > 0:
		parts.append("%d년차" % year)
	parts.append(season_names[season] if season >= 0 and season < season_names.size() else "어느 계절")
	parts.append(("%d일" % day) if day > 0 else "아무 날")
	return " ".join(parts)
