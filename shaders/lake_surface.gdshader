// 호수 수면 — 물속에서 올려다본 물결. 평평한 판 한 장을 정점에서 출렁이게 하고, 밝은 물결 무늬(코스틱)를 수식으로 그려요.
// 블렌더의 4.9만 삼각형 수면 모델 대신 써요 (폰 웹용 · 텍스처 없음).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_opaque;

uniform vec3 deep_color : source_color = vec3(0.28, 0.72, 0.74);
uniform vec3 light_color : source_color = vec3(0.62, 0.93, 0.90);
uniform vec3 line_color : source_color = vec3(0.96, 1.0, 0.98);
uniform float scale = 0.22;            // 물결 무늬 크기 (작을수록 큼직)
uniform float speed = 0.35;
uniform float wave = 0.18;             // 출렁임 높이
uniform float line_width : hint_range(0.01, 0.3) = 0.07;
uniform float alpha : hint_range(0.0, 1.0) = 0.92;

varying vec2 wp;

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

// 보로노이 칸 경계까지의 거리 (물결 그물 무늬)
float cell_edge(vec2 p, float t) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = hash22(i + g);
			o = 0.5 + 0.42 * sin(t + 6.2831 * o);
			float d = length(g + o - f);
			if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
		}
	}
	return d2 - d1;
}

void vertex() {
	wp = VERTEX.xz;
	VERTEX.y += (sin(VERTEX.x * 0.55 + TIME * 1.1) * 0.6 + sin(VERTEX.z * 0.42 - TIME * 0.8) * 0.4) * wave;
}

void fragment() {
	float e = cell_edge(wp * scale + vec2(TIME * speed * 0.15, 0.0), TIME * speed);
	float ln = 1.0 - smoothstep(0.0, line_width, e);
	float shade = 0.5 + 0.5 * sin(wp.x * 0.3 + wp.y * 0.21 + TIME * 0.4);
	vec3 col = mix(deep_color, light_color, shade * 0.6 + 0.2);
	ALBEDO = mix(col, line_color, ln * 0.85);
	ALPHA = alpha;
}
