// 배양관 속 물 — 모델 대신 고닷에서 만드는 물. 원기둥 하나에 입혀요.
// 맑고 비치는 물: 옆은 반투명, 가장자리는 밝게, 수면은 출렁이며 반짝이고, 안에서 공기 방울이 올라가요. 텍스처 없음 (폰 웹용).
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never, specular_schlick_ggx;

uniform vec3 deep_color : source_color = vec3(0.36, 0.74, 0.34);
uniform vec3 top_color : source_color = vec3(0.62, 0.92, 0.52);
uniform vec3 glow_color : source_color = vec3(0.45, 0.90, 0.38);
uniform float glow : hint_range(0.0, 3.0) = 0.5;
uniform float alpha : hint_range(0.0, 1.0) = 0.55;       // 옆에서 본 물의 진하기 (낮을수록 맑아요)
uniform float wave : hint_range(0.0, 0.2) = 0.045;       // 수면 출렁임 (높이에 대한 비율)
uniform float wave_speed = 1.4;
uniform float bubbles : hint_range(0.0, 1.0) = 0.7;
uniform float bubble_speed = 0.16;
uniform float half_h = 0.5;                              // 원기둥 높이의 절반 (만들 때 넣어 줘요)
uniform float radius = 0.15;
uniform float phase = 0.0;                               // 관마다 다르게

varying vec3 lp;
varying float is_top;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	is_top = step(0.5, NORMAL.y);
	float topk = smoothstep(half_h * 0.7, half_h, VERTEX.y);
	float w = sin(VERTEX.x / radius * 2.6 + TIME * wave_speed + phase) * 0.6 + sin(VERTEX.z / radius * 2.1 - TIME * wave_speed * 1.3 + phase * 1.7) * 0.4;
	VERTEX.y += w * wave * half_h * 2.0 * topk;
	lp = VERTEX;
}

void fragment() {
	float h = clamp(lp.y / (half_h * 2.0) + 0.5, 0.0, 1.0);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	vec3 col = mix(deep_color, top_color, h);
	float a = alpha;
	vec3 emi = glow_color * glow * (0.4 + 0.6 * h);
	if (is_top > 0.5) {
		// 수면: 밝은 막 + 천천히 퍼지는 물결 고리 + 가장자리 테
		float r = length(lp.xz) / radius;
		float ring = sin(r * 9.0 - TIME * 2.2 + phase) * 0.5 + 0.5;
		float edge = smoothstep(0.78, 0.98, r);
		col = mix(top_color, vec3(0.93, 1.0, 0.90), 0.35 + ring * 0.25 + edge * 0.3);
		a = clamp(alpha + 0.28 + edge * 0.15, 0.0, 1.0);
		emi += vec3(0.7, 1.0, 0.7) * (0.18 + ring * 0.14 + edge * 0.2);
	} else {
		// 옆면: 올라가는 방울 (칸마다 작은 동그라미 하나) + 수면 바로 아래 밝은 띠 + 가장자리 빛
		float ang = atan(lp.z, lp.x) / 6.2832 + 0.5;
		vec2 g = vec2(ang * 8.0, (h - TIME * bubble_speed) * 5.0 + phase);
		vec2 id = floor(g);
		vec2 f = fract(g) - 0.5;
		float rnd = hash21(id);
		vec2 off = vec2(rnd - 0.5, fract(rnd * 7.3) - 0.5) * 0.5;
		float rad = 0.06 + 0.10 * fract(rnd * 3.7);
		float b = (1.0 - smoothstep(rad * 0.55, rad, length(f - off))) * step(0.4, rnd) * bubbles;
		float band = smoothstep(0.86, 0.98, h);
		col = mix(col, vec3(0.95, 1.0, 0.93), b * 0.85 + band * 0.45);
		a = clamp(alpha * (0.75 + 0.5 * fres) + b * 0.4 + band * 0.25, 0.0, 1.0);
		emi += vec3(0.6, 1.0, 0.6) * (b * 0.5 + band * 0.25 + fres * 0.3);
	}
	ALBEDO = col;
	EMISSION = emi;
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
	ALPHA = a;
}
