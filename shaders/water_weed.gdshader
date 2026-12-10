shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// 물풀·산호 가지: 물살에 느리게 흔들려요 (UV.y = 0 뿌리 → 1 끝)
uniform vec3 color : source_color = vec3(0.08, 0.42, 0.46);
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = UV.y * UV.y;
	VERTEX.x += sin(TIME * 1.2 + w.x * 1.3 + w.z) * 0.16 * k;
	VERTEX.z += cos(TIME * 0.9 + w.z * 1.1) * 0.10 * k;
}
void fragment() {
	ALBEDO = color * (0.7 + 0.5 * UV.y);
	ROUGHNESS = 1.0;
}
