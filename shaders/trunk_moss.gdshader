// 큰 줄기 — 이끼 모델을 붙이지 않고 재질에서 이끼 얼룩을 만들어요.
// 얼룩은 월드 위치로 정해져서, 같은 줄기를 여러 번 세워도 이끼 자리가 다 달라요.
// 위쪽(과 아래쪽)은 하늘/안개 색으로 사라지게 해서 화면 블러 없이 끝을 가려요.
// 폰 웹(gl_compatibility) 기준: 텍스처 없이도 동작(노멀맵은 선택).
shader_type spatial;
render_mode cull_back;

group_uniforms bark;
uniform vec3 bark_color : source_color = vec3(0.955, 0.935, 0.905);
uniform vec3 bark_shade : source_color = vec3(0.90, 0.83, 0.87);   // 분홍·연보라 기
uniform bool use_vertex_color = false;      // 켜면 정점 색을 바탕색으로 써요
uniform sampler2D albedo_tex : source_color;
uniform bool use_albedo_tex = false;        // 켜면 텍스처를 바탕색으로 써요
uniform bool local_space = false;           // 켜면 월드 대신 모델 자기 좌표로 얼룩 자리를 정해요 (섬이 움직여도 얼룩이 안 미끄러짐)
uniform sampler2D normal_tex : hint_normal;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.0;   // 0 이면 노멀맵 안 씀

group_uniforms moss;
uniform vec3 moss_color : source_color = vec3(0.50, 0.63, 0.24);
uniform vec3 moss_dark : source_color = vec3(0.36, 0.48, 0.20);
uniform float coverage : hint_range(0.0, 1.0) = 0.28;    // 이끼가 덮는 양
uniform float patch_scale = 0.55;                          // 클수록 얼룩이 잘아요
uniform float stretch_y : hint_range(0.2, 3.0) = 0.55;    // 1 보다 작으면 세로로 길쭉한 얼룩
uniform float edge_soft : hint_range(0.005, 0.2) = 0.03;
uniform float up_bias : hint_range(0.0, 1.0) = 0.35;      // 위를 보는 면에 더 끼게

group_uniforms fade;
uniform vec3 fade_color : source_color = vec3(0.86, 0.92, 0.95);   // 하늘·안개 색
uniform float fade_top_start = 6.0;    // 이 높이부터 흐려지기 시작
uniform float fade_top_end = 14.0;     // 이 높이에서 완전히 사라짐
uniform float fade_bottom_start = -2.0;
uniform float fade_bottom_end = -8.0;
uniform float depth_fade : hint_range(0.0, 1.0) = 0.0;   // 원근(거리)으로 전체를 흐리게: 줄기마다 값만 다르게

varying vec3 wpos;
varying vec3 wnrm;

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(hash31(i), hash31(i + vec3(1.0, 0.0, 0.0)), f.x);
	float b = mix(hash31(i + vec3(0.0, 1.0, 0.0)), hash31(i + vec3(1.0, 1.0, 0.0)), f.x);
	float c = mix(hash31(i + vec3(0.0, 0.0, 1.0)), hash31(i + vec3(1.0, 0.0, 1.0)), f.x);
	float d = mix(hash31(i + vec3(0.0, 1.0, 1.0)), hash31(i + vec3(1.0, 1.0, 1.0)), f.x);
	return mix(mix(a, b, f.y), mix(c, d, f.y), f.z);
}

void vertex() {
	wpos = local_space ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = local_space ? NORMAL : normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 p = wpos * patch_scale;
	p.y *= stretch_y;
	float n = vnoise3(p) * 0.62 + vnoise3(p * 2.3 + 7.1) * 0.38;
	// 노이즈 값은 대략 0.2~0.8 에 몰려 있어서, coverage 0→1 을 그 범위에 맞춰요
	float th = mix(0.80, 0.22, coverage);
	float k = smoothstep(th - edge_soft, th + edge_soft, n + up_bias * max(wnrm.y, 0.0) * 0.3);

	vec3 bark = use_vertex_color ? COLOR.rgb : mix(bark_color, bark_shade, vnoise3(wpos * vec3(0.35, 0.08, 0.35)));
	if (use_albedo_tex) {
		bark = texture(albedo_tex, UV).rgb;
	}
	vec3 moss = mix(moss_dark, moss_color, vnoise3(wpos * 3.1));
	vec3 col = mix(bark, moss, k);

	float f = max(smoothstep(fade_top_start, fade_top_end, wpos.y),
			smoothstep(fade_bottom_start, fade_bottom_end, wpos.y));
	f = max(f, depth_fade);

	// 조명 받은 색 × (1-f) + 안개 색 × f
	ALBEDO = col * (1.0 - f);
	EMISSION = fade_color * f;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.5 * (1.0 - f);
	if (normal_strength > 0.001) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength * (1.0 - f);
	}
}
