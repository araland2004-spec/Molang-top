shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// 수면에서 물속으로 스며드는 빛줄기: 위는 밝고 아래로 갈수록 사라져요 (UV.y 0 = 수면, 1 = 아래 끝)
uniform vec3 color : source_color = vec3(0.85, 1.0, 0.92);
uniform float strength : hint_range(0.0, 1.0) = 0.30;
uniform float seed = 0.0;
void fragment() {
	float x = UV.x;
	float t = TIME * 0.35 + seed;
	float s = 0.55 + 0.45 * sin(x * 9.0 + seed * 3.1 + sin(t) * 1.5);
	s *= 0.6 + 0.4 * sin(x * 23.0 - t * 1.7 + seed);
	s = smoothstep(0.25, 0.9, s);
	float side = smoothstep(0.0, 0.25, x) * smoothstep(1.0, 0.75, x);
	float down = pow(1.0 - UV.y, 1.6) * smoothstep(0.0, 0.06, UV.y);
	float breathe = 0.7 + 0.3 * sin(TIME * 0.6 + seed * 2.0);
	ALBEDO = color;
	ALPHA = s * side * down * strength * breathe;
}
