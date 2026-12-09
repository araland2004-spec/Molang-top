shader_type spatial;
render_mode cull_disabled;
// 몰랑이 3D 털 카드. fur_tex: R = 털 모양(알파), G = 명암, B = 뿌리(0) → 끝(1)
// 버텍스 컬러: R = 카드 밝기, G = 뿌리 쪽 투명도, A = 흔들림 세기(얼굴 털은 0)
uniform sampler2D fur_tex : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform vec3 root_color : source_color = vec3(0.86, 0.80, 0.70);
uniform vec3 tip_color : source_color = vec3(1.0, 0.96, 0.88);
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.42;
uniform float shade_strength : hint_range(0.0, 1.0) = 0.45;   // 털 결 명암 세기
uniform float sway_amount = 0.006;
uniform float sway_speed = 1.6;
uniform float rainbow = 0.0;
varying float v_h;
vec3 rainbow_col(float h){ vec3 k=abs(fract(vec3(h)+vec3(0.0,0.6667,0.3333))*6.0-3.0)-1.0; return mix(vec3(1.0),clamp(k,0.0,1.0),0.42); }
void vertex() {
	v_h = VERTEX.y;
	VERTEX += NORMAL * sin(TIME * sway_speed + VERTEX.x * 9.0 + VERTEX.z * 7.0) * sway_amount * COLOR.a;
}
void fragment() {
	vec3 t = texture(fur_tex, UV).rgb;
	ALPHA = t.r * COLOR.g;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }   // 카드 뒷면도 앞면처럼 빛을 받아요
	vec3 rb = rainbow_col(v_h * 0.95 + 0.02);
	vec3 col = mix(mix(root_color, rb * 0.86, rainbow), mix(tip_color, rb * 1.08, rainbow), t.b);
	// 가장자리는 명암 값이 검게 번져 있어서 알파로 나눠 되돌려요(어두운 테두리 방지)
	float sh = clamp(t.g / max(t.r, 0.4), 0.0, 1.0);
	ALBEDO = col * mix(1.0, sh, shade_strength) * mix(1.0, COLOR.r, 0.6);
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}
