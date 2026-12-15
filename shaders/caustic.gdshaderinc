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
// [2026-12-16 물속 섬 끊김] 예전엔 화소마다 칸 9개 × 2겹을 돌며 계산했어요(물 윗면·모래·몰랑이 털 전부) → 폰에서 무거움.
// 같은 무늬를 미리 구운 그림(assets/water/caustic.png: R = 굵은 그물, G = 가는 그물, 8칸이 이어 붙는 무늬) 두 겹을
// 서로 다른 쪽으로 흘리고 일렁임을 줘서 읽기 2번으로 끝내요. 모양·밝기는 예전 식 그대로(a² × 0.75 + b³ × 0.45).
global uniform sampler2D caustic_tex : repeat_enable, filter_linear_mipmap;
float caustic(vec2 p, float t) {
	vec2 w = p + 0.18 * vec2(sin(p.y * 1.7 + t * 0.6), cos(p.x * 1.5 - t * 0.5));
	vec2 wob = 0.035 * vec2(sin(w.y * 2.3 + t * 0.9), cos(w.x * 2.1 - t * 0.8));      // 칸 안 점이 맴돌던 느낌
	float a = texture(caustic_tex, w * 0.62 / 8.0 + wob + vec2(t * 0.006, t * 0.004)).r;
	float b = texture(caustic_tex, (w * 1.15 + 7.3) / 8.0 - wob * 1.4 - vec2(t * 0.007, -t * 0.005)).g;
	return a * a * 0.75 + b * b * b * 0.45;
}
