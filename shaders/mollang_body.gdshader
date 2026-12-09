shader_type spatial;
// 몰랑이 3D 몸: 흑백 명암 텍스처로 그늘색과 몸색을 섞어요. 색은 scripts/mollang3d.gd 가 넣어요.
uniform sampler2D shade_tex : hint_default_white, filter_linear_mipmap;
uniform vec3 body_color : source_color = vec3(0.96, 0.93, 0.85);
uniform vec3 shadow_color : source_color = vec3(0.55, 0.42, 0.36);
uniform float rainbow = 0.0;   // 1 = 높이에 따라 무지개
varying float v_h;
vec3 rainbow_col(float h){ vec3 k=abs(fract(vec3(h)+vec3(0.0,0.6667,0.3333))*6.0-3.0)-1.0; return mix(vec3(1.0),clamp(k,0.0,1.0),0.42); }
void vertex() { v_h = VERTEX.y; }
void fragment() {
	vec3 base = mix(body_color, rainbow_col(v_h * 0.95 + 0.02), rainbow);
	float s = texture(shade_tex, UV).r;
	ALBEDO = mix(mix(shadow_color, base * 0.55, rainbow), base, s);
	ROUGHNESS = 0.9;
}
