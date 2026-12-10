shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_back;
// 공기방울: 속은 비치고 테두리가 밝은 동그라미 + 왼쪽 위 반짝 점 + 아래쪽 옅은 물빛
uniform vec3 rim_color : source_color = vec3(0.92, 1.0, 1.0);
uniform vec3 tint : source_color = vec3(0.55, 0.95, 0.95);
void fragment() {
	vec3 n = normalize(NORMAL);
	float ndv = clamp(dot(n, normalize(VIEW)), 0.0, 1.0);
	float rim = smoothstep(0.55, 0.05, ndv);
	float hi = smoothstep(0.90, 0.97, dot(n, normalize(vec3(-0.45, 0.6, 0.66))));         // 반짝 점
	float hi2 = smoothstep(0.965, 0.99, dot(n, normalize(vec3(0.5, -0.45, 0.74)))) * 0.6;   // 맞은편 작은 점
	ALBEDO = mix(tint, rim_color, clamp(rim + hi + hi2, 0.0, 1.0));
	ALPHA = clamp(0.14 + rim * 0.9 + hi + hi2, 0.0, 1.0);
}
