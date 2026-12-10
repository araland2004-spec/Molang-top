// 물속 빛 무늬(코스틱): 출렁이는 칸 경계를 밝은 선으로. 텍스처 없이 계산해요. p = 바닥 좌표, t = 시간
vec2 _cz_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}
float _cz_cell(vec2 p, float t) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = 0.5 + 0.42 * sin(t + 6.2831 * _cz_hash(i + g));
			float d = length(g + o - f);
			if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
		}
	}
	return d2 - d1;
}
float caustic(vec2 p, float t) {
	vec2 w = p + 0.18 * vec2(sin(p.y * 1.7 + t * 0.6), cos(p.x * 1.5 - t * 0.5));
	float a = 1.0 - smoothstep(0.0, 0.22, _cz_cell(w * 0.62, t * 0.9));
	float b = 1.0 - smoothstep(0.0, 0.16, _cz_cell(w * 1.15 + 7.3, t * 1.2 + 2.0));
	return a * a * 0.75 + b * b * b * 0.45;
}
