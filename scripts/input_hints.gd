class_name InputHints
extends RefCounted
## 화면에 보이는 키 안내를 마지막으로 쓴 입력 장치(키보드·마우스 ↔ 게임패드)에 맞춰요.
## - note(event): 입력이 들어올 때마다 불러요 (menus.gd 의 _input — 항상 처리되는 곳).
## - key(동작): "interact" → "Space" / "A" 처럼 지금 장치의 버튼 이름.
## - fill(글): 데이터 글 속 {interact}·{notebook}·{pause} 를 버튼 이름으로 바꿔요 (data/quests/quests.json 의 hint).
## 버튼 이름은 Xbox 배치 기준 (Steam Deck 도 같은 자리: A 아래·B 오른쪽·X 왼쪽·Y 위, View·Menu).

static var pad := false
## 마지막으로 쓴 게임패드 번호 (연결이 끊겼을 때 쓰던 것인지 — away_pause.gd)
static var pad_device := 0
## 바뀌면 +1 (HUD 가 보고 글을 다시 그려요)
static var version := 0

const KEYBOARD := {"interact": "Space", "notebook": "Tab", "pause": "Esc", "next_item": "R", "run": "Shift", "cancel": "Esc", "accept": "Enter"}
## 폰(터치) 테스트용
const TOUCH := {"interact": "오른쪽 아래 동그란 버튼", "notebook": "수첩 버튼", "pause": "—", "next_item": "핫바", "run": "조이스틱 끝까지", "cancel": "닫기", "accept": "누르기"}
const GAMEPAD := {"interact": "A", "notebook": "View", "pause": "Menu", "next_item": "십자키 →", "run": "RT", "cancel": "B", "accept": "A"}


static func note(event: InputEvent) -> void:
	var now := pad
	if event is InputEventJoypadButton:
		now = true
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) > 0.5:
			now = true
	elif event is InputEventKey or event is InputEventMouseButton:
		now = false
	if now and (event is InputEventJoypadButton or event is InputEventJoypadMotion):
		pad_device = event.device
	if now != pad:
		pad = now
		version += 1


static func key(action: String) -> String:
	var t: Dictionary = GAMEPAD if pad else (TOUCH if DisplayServer.is_touchscreen_available() else KEYBOARD)
	return String(t.get(action, action))


static func fill(text: String) -> String:
	var out := text
	for a in KEYBOARD:
		out = out.replace("{%s}" % a, key(a))
	return out
