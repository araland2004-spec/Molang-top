class_name AwayPause
extends Node
## 플레이어가 자리를 비운 것 같으면 게임을 잠시 멈춰요 (PC·Steam 준비, 2026-12-16).
## - 다른 창으로 넘어갔을 때(Alt+Tab 등): 설정 '다른 창을 볼 때' 가 '멈춤' 이면. 게임패드 입력도 그동안 안 받아요
## - 쓰던 게임패드의 연결이 끊겼을 때(배터리·선): 늘
## 잠드는 중·화면이 어두운 동안·글상자가 열린 동안이면 기다렸다가, 놀이로 돌아오는 순간 멈춰요.
## 이미 멈춰 있으면(수첩·창·글상자) 시간이 안 흐르니 그대로 둬요.

## 이만큼(초) 넘게 다른 창에 있어야 멈춰요 — 전체화면을 바꿀 때처럼 잠깐 창을 벗어났다 돌아오는 것은 넘어가게
const AWAY_DELAY := 0.3
const MOVE_ACTIONS := ["move_left", "move_right", "move_forward", "move_back", "sprint", "zoom_in", "zoom_out"]

var _main: Node
var _unfocused := false
var _pad_lost := false
var _away_t := 0.0


func setup(main: Node) -> void:
	_main = main
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(_on_joy_changed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_unfocused = true
		_away_t = 0.0
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_unfocused = false


func _on_joy_changed(device: int, connected: bool) -> void:
	if connected:
		_pad_lost = false
		return
	if not InputHints.pad or device != InputHints.pad_device:
		return   # 안 쓰던 게임패드
	_pad_lost = true
	# 스틱을 민 채 끊겨도 계속 걷지 않게
	for a in MOVE_ACTIONS:
		if InputMap.has_action(a):
			Input.action_release(a)


func _process(delta: float) -> void:
	if _main == null or not (_unfocused or _pad_lost):
		return
	_away_t += delta
	if _pad_lost and not InputHints.pad:
		_pad_lost = false   # 키보드·마우스로 이어서 하는 중
	if get_tree().paused or bool(_main.call("_input_locked")):
		return
	if _pad_lost:
		_pad_lost = false
		_main.call("open_pause_menu", "게임패드 연결이 끊겨서 멈췄어요.")
	elif _unfocused and _away_t >= AWAY_DELAY and Settings.pause_when_away:
		_main.call("open_pause_menu", "다른 창을 보는 동안 멈춰 뒀어요.")
