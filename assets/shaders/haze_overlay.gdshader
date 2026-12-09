shader_type canvas_item;
// 오염된 공기 속 뿌연 화면 [제안 2026-12-09] — 가장자리일수록 짙은 안개 + 화면 전체 옅은 막.
// amount 0 = 맑음, 1 = 아주 뿌옇게. 값은 hud.gd set_haze() 가 넣어요.
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 haze_color : source_color = vec4(0.62, 0.6, 0.66, 1.0);

void fragment() {
	vec2 uv = UV - vec2(0.5);
	uv.x *= 1.4;
	float edge = smoothstep(0.18, 0.75, length(uv));
	// 천천히 일렁이는 얼룩 (안개가 흐르는 느낌)
	float drift = 0.5 + 0.5 * sin(UV.x * 7.0 + TIME * 0.35) * sin(UV.y * 5.0 - TIME * 0.25);
	float a = amount * (0.22 + 0.55 * edge + 0.08 * drift);
	COLOR = vec4(haze_color.rgb, clamp(a, 0.0, 0.85));
}
