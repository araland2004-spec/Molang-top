shader_type spatial;
render_mode unshaded, cull_disabled;
// 중층 가을숲 맵의 빛 안 받는 그림(중경 숲 띠 · 먼 다리 · 원경 흰 산호) — scripts/isle_showcase.gd forest_e4
// key: 0 = 불투명 · 1 = 그림의 투명도로 오려냄 · 2 = 파란 배경을 지워서 오려냄
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint1 : source_color = vec3(1.0);
uniform float fac1 = 0.0;
uniform vec3 mul1 : source_color = vec3(1.0);
uniform int key = 0;
uniform float bright = 1.0;
void fragment() {
	vec4 t = texture(tex, UV);
	if (key == 1) {
		ALPHA = t.a;
		ALPHA_SCISSOR_THRESHOLD = 0.5;
	} else if (key == 2) {
		float k = t.b - max(t.r, t.g);
		ALPHA = 1.0 - smoothstep(0.08, 0.22, k);
		ALPHA_SCISSOR_THRESHOLD = 0.5;
		t.b = min(t.b, max(t.r, t.g));
	}
	ALBEDO = mix(t.rgb * mul1, tint1, fac1) * bright;
}
