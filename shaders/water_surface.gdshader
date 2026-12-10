shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, shadows_disabled, specular_schlick_ggx;
// 물 큐브 윗면: 출렁이는 물결 + 반짝임
uniform vec3 shallow : source_color = vec3(0.10, 0.50, 0.88);
uniform vec3 deep : source_color = vec3(0.03, 0.24, 0.70);
uniform float wave_h = 0.16;
uniform float alpha : hint_range(0.0, 1.0) = 0.78;
varying vec3 w_pos;
float wave(vec2 p, float t) {
	return sin(p.x * 0.9 + t * 1.1) * 0.5 + sin(p.y * 1.3 - t * 0.9) * 0.35 + sin((p.x + p.y) * 2.1 + t * 1.7) * 0.15;
}
void vertex() {
	vec2 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float e = 0.15;
	float h = wave(p, TIME);
	VERTEX.y += h * wave_h;
	NORMAL = normalize(vec3((wave(p - vec2(e, 0.0), TIME) - wave(p + vec2(e, 0.0), TIME)) * wave_h, 2.0 * e, (wave(p - vec2(0.0, e), TIME) - wave(p + vec2(0.0, e), TIME)) * wave_h));
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = w_pos.xz;
	float r = sin(p.x * 5.0 + sin(p.y * 3.0 + TIME) * 1.5 + TIME * 1.3) * sin(p.y * 4.3 + sin(p.x * 2.7 - TIME * 0.8) * 1.4);
	float streak = smoothstep(0.55, 0.95, r);
	ALBEDO = mix(deep, shallow, 0.5 + 0.5 * sin(p.x * 0.8 + p.y * 0.6 + TIME * 0.5)) + vec3(0.55, 0.75, 0.9) * streak * 0.25;
	EMISSION = vec3(1.0) * smoothstep(0.95, 1.0, r) * 0.6;
	ROUGHNESS = 0.12;
	SPECULAR = 0.8;
	ALPHA = alpha;
}
