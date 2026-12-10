shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled;
// 물 큐브의 앞쪽 면: 안이 비치는 옅은 물빛 + 모서리 밝은 선 (윗면은 water_surface 가 그려요)
uniform vec3 tint : source_color = vec3(0.10, 0.70, 0.80);
uniform float alpha : hint_range(0.0, 1.0) = 0.13;
uniform vec3 size = vec3(8.0, 6.0, 8.0);
varying vec3 v_p;
varying vec3 v_n;
void vertex() { v_p = VERTEX; v_n = NORMAL; }
void fragment() {
	if (v_n.y > 0.5) { discard; }
	vec3 q = abs(v_p) / (size * 0.5);
	vec3 e = smoothstep(vec3(0.985), vec3(1.0), q);
	float edge = max(max(e.x * e.y, e.y * e.z), e.x * e.z);
	float lower = clamp(0.5 - v_p.y / size.y, 0.0, 1.0);       // 아래로 갈수록 살짝 진하게
	ALBEDO = mix(tint, vec3(1.0), edge * 0.8);
	ALPHA = clamp(alpha + lower * 0.10 + edge * 0.5, 0.0, 1.0);
}
