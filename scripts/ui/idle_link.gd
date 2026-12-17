extends RefCounted
## 결과 카드 「섬 수입 약 N분치」 한 줄 (로드맵 F2-3, 스위치 data/features.json `result_idle_line`)
## 판에서 받은 젤리를 섬(농장) 시간당 수입으로 나눠 「섬이 그만큼 모으려면 얼마나 걸리나」를 보여 줘요.
## 판 보상과 방치 수입을 한 눈금으로 잇는 표시일 뿐, 젤리 수치는 바꾸지 않아요.
## [자동 결정 2026-12-07 06시] 60분 아래는 분(5분 단위 아님, 그대로), 그 위는 「N시간」 또는 「N시간 M분」(10분 단위 반올림),
## 섬 상한(FARM_CAP_H)보다 길면 「섬 하루치 넘게」 대신 「약 N시간치 (섬이 한 번에 모으는 것보다 많아요)」.
## 섬 수입이 없거나(각성 몰랑이 0) 받은 젤리가 0이면 빈 글자 → 줄을 안 보여요.
## 쓰는 법(game_screen.gd): IdleLink.text(j)


static func text(jelly: int) -> String:
	if not Save.feat("result_idle_line", true) or jelly <= 0:
		return ""
	var rate := Save.farm_rate_f()      # 올림한 정수(시간당 1)로 나누면 새 경제 초반에 「2시간치」처럼 몇 배 짧게 나와요
	if rate <= 0.0:
		return ""
	var mins := int(round(jelly * 60.0 / rate))
	if mins < 1:
		return "섬 수입 1분치도 안 돼요"
	var s := "섬 수입 약 %s치" % dur(mins)
	if mins > int(Save.farm_cap_h() * 60.0):
		s += " · 섬이 한 번에 모으는 양보다 많아요"
	return s


## 분 → 「25분」 · 「2시간」 · 「1시간 30분」 (1시간 위는 10분 단위)
static func dur(mins: int) -> String:
	if mins < 60:
		return "%d분" % mins
	if mins >= 48 * 60:
		return "%d일" % int(round(mins / 1440.0))
	var m10 := int(round(mins / 10.0)) * 10
	var h := m10 / 60
	var m := m10 % 60
	return ("%d시간" % h) if m == 0 else ("%d시간 %d분" % [h, m])
