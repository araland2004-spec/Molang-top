// 새 홈 맵 뒤 배경 그림 — 블렌더 재질 「Plate_*」 (감마 → 채도 → 색 곱 → 밝기) 를 옮긴 것. 빛을 안 받아요.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_prepass_alpha;

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float gamma = 1.0;
uniform float saturation = 1.12;
uniform vec3 tint = vec3(0.78, 0.948, 1.07);
uniform float strength = 1.0;

void fragment() {
	vec4 c = texture(tex, UV);
	vec3 col = pow(max(c.rgb, vec3(0.0)), vec3(gamma));
	float l = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = mix(vec3(l), col, saturation) * tint * strength;
	ALBEDO = max(col, vec3(0.0));
	ALPHA = c.a;
}
