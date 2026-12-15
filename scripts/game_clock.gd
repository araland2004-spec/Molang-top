class_name GameClock
extends Node
## 게임 속 시간과 달력. 1년 = 4계절 × 14일 [미정].
## 시간은 "분" 단위로 셉니다. 하루는 day_start_hour 에 시작해서 day_end_hour 가 되면 끝나요(잠들기).

signal minute_changed(total_minutes: int)
signal day_ended(forced: bool)   # 하루가 끝남 → main.gd 가 잠들기 처리
signal day_started(day_index: int)
## 깨어 있는 동안 게임 속 시간이 흐를 때마다 (분, 소수 가능). 실시간 흐름 + 행동에 든 시간.
## 화단 성장·마름 같은 시간 규칙은 이걸 받아서 게임 속 시간으로 움직여요 (잠든 동안은 start_next_day 가 돌려주는 분)
signal time_advanced(game_minutes: float)

const RULES_PATH := "res://data/rules/calendar_rules.tres"

var rules: CalendarRules
var year := 1
var day_index := 0          # 1년 안에서 0부터 (0 = 봄 1일)
var minutes := 6 * 60       # 오늘 0시부터 지난 분 (자정 넘으면 24*60 이상)
var _acc := 0.0
var _ending := false


func _ready() -> void:
	rules = load(RULES_PATH) as CalendarRules
	if rules == null:
		rules = CalendarRules.new()
	minutes = rules.day_start_hour * 60


func _process(delta: float) -> void:
	if _ending:
		return
	var dm := delta * 60.0 / maxf(rules.seconds_per_game_hour * Settings.day_length, 0.1)
	if dm > 0.0:
		time_advanced.emit(dm)
	_acc += dm
	if _acc >= 1.0:
		var m := int(_acc)
		_acc -= m
		_add(m)


## 행동에 걸린 시간만큼 시계를 앞으로 (분)
func advance_minutes(m: int) -> void:
	if m > 0 and not _ending:
		var before := minutes
		_add(m)
		time_advanced.emit(float(minutes - before))


func _add(m: int) -> void:
	minutes += m
	minute_changed.emit(minutes)
	if minutes >= rules.day_end_hour * 60:
		minutes = rules.day_end_hour * 60
		_ending = true
		day_ended.emit(true)


## 잠들기 시작 (침대에서 스스로 자거나, 시간이 다 돼서 쓰러짐)
func request_sleep() -> void:
	if not _ending:
		_ending = true
		day_ended.emit(false)


## 다음 날 아침으로. 잠든 동안 흐른 게임 속 분을 돌려줘요 (화단 성장 계산용)
func start_next_day() -> float:
	var until_morning := (24 * 60 + rules.day_start_hour * 60) - minutes
	var skipped := maxf(0.0, float(until_morning))
	day_index += 1
	if day_index >= days_per_year():
		day_index = 0
		year += 1
	minutes = rules.day_start_hour * 60
	_acc = 0.0
	_ending = false
	day_started.emit(day_index)
	minute_changed.emit(minutes)
	return skipped


func days_per_year() -> int:
	return rules.days_per_season * rules.season_names.size()


func season() -> int:
	return int(day_index / rules.days_per_season)


func day_of_season() -> int:
	return day_index % rules.days_per_season + 1


func season_name(i := -1) -> String:
	var s := season() if i < 0 else i
	return rules.season_names[s] if s < rules.season_names.size() else "?"


func hour() -> int:
	return int(minutes / 60) % 24


func time_text() -> String:
	var h := hour()
	var mm := minutes % 60
	var ampm := "오전" if h < 12 else "오후"
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%s %d:%02d" % [ampm, h12, mm]


## 0~26시(24 넘으면 자정 넘은 새벽) → "오전 10시" · "낮 12시" · "새벽 2시"
static func hour_text(h: int) -> String:
	match h:
		12:
			return "낮 12시"
		24:
			return "밤 12시"
	if h > 24 or h < 6:
		return "새벽 %d시" % (h % 24)
	return "오전 %d시" % h if h < 12 else "오후 %d시" % (h - 12)


func date_text() -> String:
	return "%d년차 %s %d일" % [year, season_name(), day_of_season()]


## 0(깊은 밤) ~ 1(한낮) 밝기
func daylight() -> float:
	var h := minutes / 60.0
	if h < 4.0:
		return 0.0
	if h < 6.5:
		return smoothstep(4.0, 6.5, h)
	if h < 17.0:
		return 1.0
	if h < 20.5:
		return 1.0 - smoothstep(17.0, 20.5, h)
	return 0.0


## 해질녘(노을) 정도 0..1
func dusk() -> float:
	var h := minutes / 60.0
	return clampf(1.0 - absf(h - 18.5) / 2.0, 0.0, 1.0) + clampf(1.0 - absf(h - 6.5) / 1.5, 0.0, 1.0) * 0.6


## 하루가 끝나기까지 남은 시간(분)
func minutes_left() -> int:
	return rules.day_end_hour * 60 - minutes


func to_dict() -> Dictionary:
	return {"year": year, "day_index": day_index, "minutes": minutes}


func from_dict(d: Dictionary) -> void:
	year = int(d.get("year", 1))
	day_index = int(d.get("day_index", 0))
	minutes = int(d.get("minutes", rules.day_start_hour * 60))
	minute_changed.emit(minutes)
