// 풀·잎·꽃이 바람에 살랑살랑 (디자인 보기 섬, scripts/isle_showcase.gd).
// 늘 부는 잔바람 + 가끔 섬을 가로질러 지나가는 돌풍. 모델 아래(줄기·뿌리)는 그대로, 위로 갈수록 크게 흔들려요.
// bob 이 0 보다 크면(구름) 흔들리는 대신 위아래로 둥실둥실.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo : source_color = vec4(1.0);
uniform float use_tex = 1.0;
uniform float alpha_cut = 0.35;
uniform float sway = 0.08;        // 가장 위에서 흔들리는 거리 (월드 단위)
uniform float sway_top = 1.0;     // 모델 높이(로컬 y) — 여기서 가장 크게
uniform float sway_from = 0.0;    // 이 높이(로컬 y) 아래는 안 흔들려요 (나무 줄기)
uniform float flutter = 0.0;      // 잎 떨림 (작고 빠른 흔들림)
uniform float bob = 0.0;          // 구름: 위아래 둥실 거리
uniform vec2 wind_dir = vec2(1.0, 0.35);
uniform float rough = 0.95;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 0.0);      // 잎 색 바꾸기(가을숲·캐노피): 밝기만 남기고 이 색으로, a = 세기
uniform float sat = 1.0;          // 채도 (홈 조명·톤맵에서 흐려 보이지 않게)

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 org = MODEL_MATRIX[3].xyz;
	mat3 inv = inverse(mat3(MODEL_MATRIX));
	if (bob > 0.0) {
		VERTEX += inv * vec3(sin(TIME * 0.35 + org.x * 0.7) * bob * 0.6, sin(TIME * 0.5 + org.z) * bob, 0.0);
	} else {
		float h = clamp((VERTEX.y - sway_from) / max(0.001, sway_top - sway_from), 0.0, 1.0);
		h = h * h;
		vec2 wd = normalize(wind_dir);
		// 돌풍: 섬을 가로질러 지나가는 띠 (약 9초마다)
		float g = sin(TIME * 0.7 - dot(org.xz, wd) * 0.35);
		float gust = smoothstep(0.6, 1.0, g);
		float base = sin(TIME * 1.9 + org.x * 1.3 + org.z * 0.9) * 0.55 + sin(TIME * 3.1 + org.z * 1.7) * 0.25;
		float amt = (0.35 + base * 0.45 + gust * 1.7) * sway * h;
		vec3 off = vec3(wd.x, 0.0, wd.y) * amt;
		off.y -= abs(amt) * 0.25;
		if (flutter > 0.0) {
			off += vec3(sin(TIME * 7.0 + wp.x * 6.0 + wp.y * 4.0), sin(TIME * 6.3 + wp.z * 5.0), cos(TIME * 7.7 + wp.y * 6.0)) * flutter * h * (0.5 + gust);
		}
		VERTEX += inv * off;
	}
}

void fragment() {
	vec4 c = albedo;
	if (use_tex > 0.5) {
		c *= texture(albedo_tex, UV);
	}
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	vec3 col = mix(vec3(l), c.rgb, sat);
	col = mix(col, tint.rgb * clamp(l * 2.4, 0.0, 1.5), tint.a);
	ALBEDO = clamp(col, 0.0, 1.0);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ROUGHNESS = rough;
	SPECULAR = 0.15;
	// 양면 잎: 뒷면도 앞면처럼 밝게
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
