extends Control
## 기록 기계 얼굴 — 홈 맵 뒤편의 이끼 덮인 외눈 기계(home_d1 SC_machine)를 찍은 그림 + 살아 있는 렌즈 [사용자 결정 2026-12-17]
## 말하는 동안(talking) 렌즈가 깜빡이고 몸이 살짝 까딱여요. 가끔 눈을 감아요.
const TEX := preload("res://assets/ui/story/rec_machine.png")
const EYE := Vector2(0.362, 0.475)      # 그림 안 렌즈 자리 (비율)
const EYE_R := 0.104

var talking := false
var _t := 0.0
var _blink := 2.0


func _process(dt: float) -> void:
	_t += dt
	_blink -= dt
	if _blink < -0.16:
		_blink = randf_range(2.2, 4.8)
	queue_redraw()


func _draw() -> void:
	var w := minf(size.x, size.y)
	var nod := sin(_t * 11.0) * w * 0.012 if talking else sin(_t * 1.6) * w * 0.006
	var o := (size - Vector2(w, w)) * 0.5 + Vector2(0, nod)
	draw_texture_rect(TEX, Rect2(o, Vector2(w, w)), false)
	var c := o + EYE * w
	var r := EYE_R * w
	draw_circle(c, r * 1.16, Color("#c9cbe6"), true, -1, true)
	draw_circle(c, r, Color("#0c2b33"), true, -1, true)
	if _blink < 0.0:      # 감은 눈: 가로 빛줄 하나
		draw_line(c - Vector2(r * 0.7, 0), c + Vector2(r * 0.7, 0), Color("#7ef0c8"), r * 0.16, true)
		return
	var p := 0.5 + 0.5 * sin(_t * (16.0 if talking else 2.2))
	draw_circle(c, r * 0.86, Color(0.49, 0.94, 0.78, 0.22 + 0.2 * p), true, -1, true)
	draw_circle(c, r * (0.48 + 0.08 * p), Color("#7ef0c8"), true, -1, true)
	draw_circle(c, r * 0.22, Color("#eafff7"), true, -1, true)
	draw_circle(c - Vector2(r, r) * 0.42, r * 0.13, Color(1, 1, 1, 0.85), true, -1, true)


## 말하는 동안 흔들리는 소리 물결 (이름표 옆)
class Wave extends Control:
	var talking := false
	var _t := 0.0
	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()
	func _draw() -> void:
		var n := 9
		var step := size.x / n
		for i in n:
			var k := (0.25 + 0.75 * absf(sin(_t * 9.0 + i * 1.7) * cos(_t * 5.3 + i * 0.9))) if talking else 0.14
			var h := size.y * k
			draw_line(Vector2((i + 0.5) * step, (size.y - h) * 0.5), Vector2((i + 0.5) * step, (size.y + h) * 0.5), Color("#7ef0c8", 0.9 if talking else 0.45), maxf(2.0, step * 0.42), true)
