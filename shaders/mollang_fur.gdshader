shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;   // [12-09 손봄] 부드럽게 감싸는 빛
// 몰랑이 3D 털 카드. fur_tex: R = 털 모양(알파), G = 명암, B = 뿌리(0) → 끝(1)
// 버텍스 컬러: R = 카드 밝기, G = 뿌리 쪽 투명도, A = 흔들림 세기(얼굴 털은 0)
uniform sampler2D fur_tex : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform vec3 root_color : source_color = vec3(0.86, 0.80, 0.70);
uniform vec3 tip_color : source_color = vec3(1.0, 0.96, 0.88);
uniform vec3 root_color2 : source_color = vec3(0.90, 0.84, 0.74);   // 배 쪽 털
uniform vec3 tip_color2 : source_color = vec3(1.0, 0.97, 0.90);
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.42;
uniform float shade_strength : hint_range(0.0, 1.0) = 0.32;   // 털 결 명암 세기
uniform float sway_amount = 0.006;
uniform float sway_speed = 1.6;
uniform float rainbow = 0.0;
uniform float underwater = 0.0;   // 1 = 물속: 빛 무늬가 몸 위로 지나가요 (scripts/mollang3d.gd setup 의 underwater)
uniform vec3 water_light : source_color = vec3(1.0, 0.98, 0.85);
uniform float glow : hint_range(0.0, 1.0) = 0.35;
uniform float edge_sharp : hint_range(0.0, 1.0) = 1.0;   // [12-09 손봄] 1 = 작게 보일 때도 털 가장자리가 지글거리지 않게(알파를 화면 픽셀 폭으로 다듬음) · 0 = 예전   // 가장자리 털이 빛을 머금은 느낌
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
	w_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_b = clamp(belly_w(VERTEX) + (COLOR.r - 0.4) * 0.5 * step(0.02, belly_w(VERTEX)) * step(belly_w(VERTEX), 0.98), 0.0, 1.0);   // 경계는 카드마다 들쭉날쭉
	VERTEX += NORMAL * sin(TIME * sway_speed + VERTEX.x * 9.0 + VERTEX.z * 7.0) * sway_amount * COLOR.a;
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 t = texture(fur_tex, UV).rgb;
	float a = t.r * COLOR.g;
	// 작게 보일수록(밉맵) 털 알파가 옅어져 듬성듬성 지글거리던 것: 문턱 근처를 화면 픽셀 폭으로 다듬어 또렷하게
	float a_sharp = clamp((a - alpha_cut) / max(fwidth(a), 0.0001) + 0.5, 0.0, 1.0);
	ALPHA = mix(a, a_sharp, edge_sharp);
	ALPHA_SCISSOR_THRESHOLD = mix(alpha_cut, 0.5, edge_sharp);
	if (!FRONT_FACING) { NORMAL = -NORMAL; }   // 카드 뒷면도 앞면처럼 빛을 받아요
	vec3 rb = rainbow_col(v_h * 0.95 + 0.02);
	vec3 rc = mix(root_color, root_color2, v_b);
	vec3 tc = mix(tip_color, tip_color2, v_b);
	rb = mix(rb, tip_color2, v_b * 0.6);
	vec3 col = mix(mix(rc, rb * 0.86, rainbow), mix(tc, rb * 1.08, rainbow), clamp(t.b * 0.75 + (COLOR.r - 0.35) * 0.5, 0.0, 1.0));   // 카드마다 뿌리색↔끝색 쪽으로 조금씩 달라요(어둡게 곱하지 않아서 탁해지지 않음)
	// 가장자리는 명암 값이 검게 번져 있어서 알파로 나눠 되돌려요(어두운 테두리 방지)
	float sh = clamp(t.g / max(t.r, 0.4), 0.0, 1.0);
	ALBEDO = col * mix(1.0, sh, shade_strength);
	// 아래쪽은 뿌리색 쪽으로 살짝 가라앉히고, 윤곽 쪽 털은 끝색으로 밝혀 폭신하게
	float low = smoothstep(0.45, 0.0, v_h);
	ALBEDO = mix(ALBEDO, ALBEDO * mix(vec3(1.0), rc / max(tc, vec3(0.05)), 0.6), low * (1.0 - rainbow));
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.5);
	EMISSION = mix(tc, rb, rainbow) * rim * glow * 0.35;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
	if (underwater > 0.5) {
		EMISSION += water_light * caustic(w_pos.xz + w_pos.y * 0.35, TIME) * 0.4 * smoothstep(-0.1, 0.7, w_nrm.y);
	}
}
