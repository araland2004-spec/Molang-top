// 흰 산호 섬 기둥: 위에서 아래로 갈수록 살짝 분홍 그늘, 옆면엔 작은 구멍 점, moss = 1 이면 윗면과 윗가장자리에 이끼.
// 기둥 하나 = 상자 하나(세로로 늘림). main._put_coral 이 써요. 그림 파일 없음.
shader_type spatial;
render_mode cull_back;

uniform float moss = 1.0;
uniform vec3 coral_top : source_color = vec3(0.96, 0.93, 0.90);
uniform vec3 coral_deep : source_color = vec3(0.74, 0.62, 0.70);
uniform vec3 moss_a : source_color = vec3(0.62, 0.83, 0.42);
uniform vec3 moss_b : source_color = vec3(0.50, 0.74, 0.36);
uniform vec3 moss_side : source_color = vec3(0.42, 0.66, 0.33);

varying vec3 wpos;
varying vec3 lnorm;
varying float from_top;

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lnorm = NORMAL;
	from_top = (0.5 - VERTEX.y) * length(MODEL_MATRIX[1].xyz);
}

void fragment() {
	vec3 c = mix(coral_top, coral_deep, smoothstep(0.2, 3.6, from_top));
	if (lnorm.y > 0.5) {
		if (moss > 0.5) {
			// 이끼: 큰 얼룩 두 톤 + 드문 작은 꽃 점
			vec2 g = floor(wpos.xz * 4.0);
			float n = h21(floor(wpos.xz * 1.5)) * 0.6 + h21(g) * 0.4;
			c = mix(moss_a, moss_b, step(0.55, n));
			float f = h21(g + 17.0);
			if (f > 0.975) { c = vec3(1.0, 0.86, 0.92); }
			else if (f > 0.955) { c = vec3(0.98, 0.95, 0.72); }
		} else {
			c = mix(c, c * 0.94, step(0.8, h21(floor(wpos.xz * 3.0))));
		}
	} else if (lnorm.y > -0.5) {
		// 옆면: 산호 구멍(둥근 점) + 이끼가 늘어진 윗가장자리
		vec2 uv = vec2(wpos.x + wpos.z, wpos.y) * 2.6;
		vec2 cell = floor(uv);
		vec2 o = vec2(h21(cell), h21(cell + 5.0)) * 0.5 + 0.25;
		float r = 0.10 + 0.16 * h21(cell + 9.0);
		float hole = step(length(fract(uv) - o), r) * step(0.45, h21(cell + 3.0));
		c = mix(c, c * 0.80, hole * step(0.3, from_top));
		float lip = 0.10 + 0.10 * h21(vec2(floor((wpos.x + wpos.z) * 5.0), 1.0));
		if (moss > 0.5 && from_top < lip) { c = moss_side; }
	} else {
		c = coral_deep * 0.8;
	}
	ALBEDO = c;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
}
