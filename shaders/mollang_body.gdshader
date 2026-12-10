shader_type spatial;
render_mode diffuse_lambert_wrap;   // [12-09 손봄] 빛이 뒤쪽까지 감싸 돌아 봉제인형처럼 부드럽게 (거칠기 0.9 라 많이 감쌈)
// 몰랑이 3D 몸: 흑백 명암 텍스처로 그늘색과 몸색을 섞어요. 색은 scripts/mollang3d.gd 가 넣어요.
uniform sampler2D shade_tex : hint_default_white, filter_linear_mipmap;
uniform vec3 body_color : source_color = vec3(0.96, 0.93, 0.85);
uniform vec3 shadow_color : source_color = vec3(0.55, 0.42, 0.36);
uniform vec3 body_color2 : source_color = vec3(0.97, 0.93, 0.85);    // 배 색
uniform vec3 shadow_color2 : source_color = vec3(0.6, 0.48, 0.4);
uniform float rainbow = 0.0;
uniform float underwater = 0.0;   // 1 = 물속: 빛 무늬가 몸 위로 지나가요 (scripts/mollang3d.gd setup 의 underwater)
uniform vec3 water_light : source_color = vec3(1.0, 0.98, 0.85);   // 1 = 높이에 따라 무지개
#include "res://shaders/caustic.gdshaderinc"
varying float v_h;
varying vec3 w_pos;
varying vec3 w_nrm;
varying float v_b;
// 위(등) 색 ↔ 아래(배·얼굴 밑) 색: 아래쪽·앞쪽일수록 배 색
float belly_w(vec3 p) { return smoothstep(0.50, 0.28, p.y / 0.9 - max(p.z, 0.0) * 0.22 + abs(p.x) * 0.10); }

vec3 rainbow_col(float h){ vec3 k=abs(fract(vec3(h)+vec3(0.0,0.6667,0.3333))*6.0-3.0)-1.0; return mix(vec3(1.0),clamp(k,0.0,1.0),0.42); }
void vertex() {
	v_h = VERTEX.y;
	v_b = belly_w(VERTEX);
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 base = mix(mix(body_color, body_color2, v_b), mix(rainbow_col(v_h * 0.95 + 0.02), body_color2, v_b * 0.6), rainbow);
	float s = texture(shade_tex, UV).r;
	ALBEDO = mix(mix(mix(shadow_color, shadow_color2, v_b), base * 0.55, rainbow), base, s);
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	EMISSION = base * rim * 0.10;
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
	if (underwater > 0.5) {
		EMISSION += water_light * caustic(w_pos.xz + w_pos.y * 0.35, TIME) * 0.34 * smoothstep(-0.1, 0.7, w_nrm.y);
	}
}
