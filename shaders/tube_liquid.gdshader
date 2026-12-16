// 배양관 속 액체 — 모델 대신 고닷에서 만드는 액상. 원기둥 하나에 입혀요.
// 윗면이 천천히 출렁이고, 안에서 공기 방울이 올라가고, 가장자리가 밝게 빛나요. 텍스처 없음 (폰 웹용).
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque, specular_schlick_ggx;

uniform vec3 deep_color : source_color = vec3(0.30, 0.78, 0.28);
uniform vec3 top_color : source_color = vec3(0.62, 0.95, 0.50);
uniform vec3 glow_color : source_color = vec3(0.45, 1.0, 0.40);
uniform float glow : hint_range(0.0, 3.0) = 0.55;
uniform float alpha : hint_range(0.0, 1.0) = 0.86;
uniform float wave : hint_range(0.0, 0.2) = 0.05;       // 윗면 출렁임 (높이에 대한 비율)
uniform float wave_speed = 1.3;
uniform float bubbles : hint_range(0.0, 1.0) = 0.55;
uniform float bubble_speed = 0.22;
uniform float half_h = 0.5;                              // 원기둥 높이의 절반 (만들 때 넣어 줘요)
uniform float phase = 0.0;                               // 관마다 다르게

varying vec3 lp;
varying float topk;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	topk = smoothstep(half_h * 0.6, half_h, VERTEX.y);
	float w = sin(VERTEX.x * 9.0 + TIME * wave_speed + phase) * 0.6 + sin(VERTEX.z * 7.0 - TIME * wave_speed * 1.3 + phase * 1.7) * 0.4;
	VERTEX.y += w * wave * half_h * 2.0 * topk;
	lp = VERTEX;
}

void fragment() {
	float h = clamp(lp.y / (half_h * 2.0) + 0.5, 0.0, 1.0);
	vec3 col = mix(deep_color, top_color, h * h);
	// 올라가는 방울: 옆면을 칸으로 나눠 칸마다 작은 동그라미 하나
	float ang = atan(lp.z, lp.x) / 6.2832 + 0.5;
	vec2 g = vec2(ang * 9.0, (h - TIME * bubble_speed) * 6.0 + phase);
	vec2 id = floor(g);
	vec2 f = fract(g) - 0.5;
	float rnd = hash21(id);
	vec2 off = vec2(rnd - 0.5, fract(rnd * 7.3) - 0.5) * 0.5;
	float rad = 0.07 + 0.11 * fract(rnd * 3.7);
	float b = (1.0 - smoothstep(rad * 0.6, rad, length(f - off))) * step(0.45, rnd) * bubbles * (1.0 - topk);
	col = mix(col, vec3(0.92, 1.0, 0.9), b * 0.75);
	// 수면 가까이 밝은 띠
	float rim = smoothstep(0.80, 0.97, h) * (1.0 - smoothstep(0.97, 1.0, h));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = col;
	EMISSION = glow_color * glow * (0.35 + 0.65 * h) + vec3(0.5, 0.9, 0.5) * (rim * 0.5 + fres * 0.25 + b * 0.4);
	ROUGHNESS = 0.18;
	SPECULAR = 0.6;
	ALPHA = clamp(alpha + b * 0.2 + fres * 0.1, 0.0, 1.0);
}
