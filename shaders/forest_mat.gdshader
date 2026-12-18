shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
// 중층 가을숲 맵 재질 (scripts/isle_showcase.gd forest_e4). 블렌더 재질의 「색 섞기」를 그대로 옮겨요:
// 그림 색 → (색1 쪽으로 fac1 만큼) × mul1 → (색2 쪽으로 fac2 만큼) × mul2
// key: 0 = 불투명 · 1 = 그림의 투명도로 오려냄 · 2 = 파란 배경을 지워서 오려냄(직접 뽑은 카드 그림)
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform bool use_tex = false;
uniform vec3 base : source_color = vec3(1.0);
uniform vec3 tint1 : source_color = vec3(1.0);
uniform float fac1 = 0.0;
uniform vec3 mul1 : source_color = vec3(1.0);
uniform vec3 tint2 : source_color = vec3(1.0);
uniform float fac2 = 0.0;
uniform vec3 mul2 : source_color = vec3(1.0);
uniform sampler2D nrm : hint_normal, filter_linear_mipmap;
uniform bool use_nrm = false;
uniform int key = 0;
uniform float glow = 0.0;          // 스스로 내는 빛(낙엽·덩굴 카드가 그늘에서 죽지 않게)
uniform float rough = 0.9;
void fragment() {
	vec4 t = use_tex ? texture(tex, UV) : vec4(base, 1.0);
	if (key == 1) {
		ALPHA = t.a;
		ALPHA_SCISSOR_THRESHOLD = 0.5;
	} else if (key == 2) {
		float k = t.b - max(t.r, t.g);
		ALPHA = 1.0 - smoothstep(0.08, 0.22, k);
		ALPHA_SCISSOR_THRESHOLD = 0.5;
		t.b = min(t.b, max(t.r, t.g));      // 가장자리에 남은 파란 물 빼기
	}
	vec3 c = mix(t.rgb, tint1, fac1) * mul1;
	c = mix(c, tint2, fac2) * mul2;
	ALBEDO = c;
	EMISSION = c * glow;
	ROUGHNESS = rough;
	SPECULAR = 0.15;
	if (use_nrm) { NORMAL_MAP = texture(nrm, UV).rgb; }
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
