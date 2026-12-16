shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 물 큐브 윗면 [2026-12-10 손봄 — 사용자가 준 글(고도 갤러리 「이쁜 물 표면 쉐이더」)의 세 가지를 폰 웹용으로]
//  1) 큰 노이즈로 꼭짓점 높이를 바꿔 출렁임   2) 작은 노이즈를 노멀맵처럼 써서 잔물결
//  3) 가짜 굴절: 화면을 노멀로 흔들어 물속이 일렁여 보이고, 물이 깊을수록 물색이 짙게 배요
//  + 비스듬히 볼수록 하늘빛이 비침(프레넬) · 해 반짝임 · 물결 마루 무늬 · 큐브 가장자리 흰 띠  (글의 화면 반사 탐색은 무거워서 뺐어요)
#include "res://shaders/caustic.gdshaderinc"
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D wave_tex : filter_linear, repeat_enable;          // 큰 노이즈 (높이)
uniform sampler2D ripple_tex : filter_linear_mipmap, repeat_enable;      // 작은 노이즈 (노멀맵)
uniform vec3 shallow_color : source_color = vec3(0.50, 0.93, 0.88);
uniform vec3 deep_color : source_color = vec3(0.10, 0.62, 0.80);
uniform vec3 sky_color : source_color = vec3(0.80, 0.91, 0.97);
uniform vec3 sun_dir = vec3(-0.35, 0.82, -0.45);       // 해가 있는 쪽
uniform float wave_h = 0.15;
uniform float wave_scale = 0.085;
uniform float wave_speed = 0.035;
uniform float ripple_scale = 0.33;
uniform float ripple_strength = 0.16;
uniform float refraction = 0.022;
uniform float depth_fade = 3.2;         // 이만큼 깊으면 물색이 다 배요
uniform float half_size = 4.0;
varying vec3 w_pos;
varying vec2 l_pos;        // 큐브 가운데에서 본 자리 — 섬을 옆·아래로 옮겨도(홈 섬 넘기기) 가장자리·물결이 그대로
varying vec3 w_nrm;
varying float v_h;

float wave(vec2 p) {
	float t = TIME * wave_speed;
	return textureLod(wave_tex, p * wave_scale + vec2(t, t * 0.6), 0.0).r + textureLod(wave_tex, p * wave_scale * 1.9 - vec2(t * 0.8, -t * 1.1), 0.0).r * 0.5 - 0.75;
}
void vertex() {
	vec2 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - MODEL_MATRIX[3].xz;
	l_pos = p;
	float pin = smoothstep(half_size, half_size - 1.0, max(abs(p.x), abs(p.y)));       // 가장자리는 유리에 붙어 있게
	float e = 0.22;
	float h = wave(p) * wave_h * 2.0 * pin;
	float hx = (wave(p + vec2(e, 0.0)) - wave(p - vec2(e, 0.0))) * wave_h * 2.0 * pin;
	float hz = (wave(p + vec2(0.0, e)) - wave(p - vec2(0.0, e))) * wave_h * 2.0 * pin;
	VERTEX.y += h;
	v_h = h;
	w_nrm = normalize(vec3(-hx, 2.0 * e, -hz));
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float lin_depth(vec2 uv, mat4 inv_proj) {
	float d = textureLod(depth_tex, uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, d) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, d);
#endif
	vec4 v = inv_proj * vec4(ndc, 1.0);
	return -v.z / v.w;
}
void fragment() {
	vec2 p = l_pos;
	float t = TIME;
	vec2 r1 = texture(ripple_tex, p * ripple_scale + vec2(t * 0.045, t * 0.03)).rg * 2.0 - 1.0;
	vec2 r2 = texture(ripple_tex, p * ripple_scale * 1.7 - vec2(t * 0.035, -t * 0.05)).rg * 2.0 - 1.0;
	vec2 rip = (r1 + r2) * ripple_strength;
	vec3 n = normalize(vec3(w_nrm.x + rip.x, w_nrm.y, w_nrm.z + rip.y));
	vec3 v = normalize(CAMERA_POSITION_WORLD - w_pos);
	if (!FRONT_FACING) { n = -n; }
	float ndv = clamp(dot(n, v), 0.0, 1.0);

	// 가짜 굴절 + 깊이에 따른 물색
	float surf = -VERTEX.z;
	vec2 off = n.xz * refraction * clamp(2.0 / max(surf, 0.5), 0.15, 1.0) * 6.0;
	vec2 uv = SCREEN_UV + off;
	float sd = lin_depth(uv, INV_PROJECTION_MATRIX);
	if (sd < surf) {                 // 흔든 자리가 수면보다 앞이면(앞에 있는 물체) 흔들지 않아요
		uv = SCREEN_UV;
		sd = lin_depth(uv, INV_PROJECTION_MATRIX);
	}
	float wd = clamp((sd - surf) / depth_fade, 0.0, 1.0);
	vec3 under = texture(screen_tex, uv).rgb;
	vec3 body = mix(shallow_color, deep_color, smoothstep(0.0, 1.0, wd));
	vec3 col = mix(under, body, 0.16 + 0.46 * wd);      // 맑게: 얕은 곳은 속이 거의 그대로 비쳐요

	// 물결 마루 무늬(밝은 그물) + 높은 곳은 살짝 밝게
	float net = caustic(p * 0.5 + rip * 0.6, t * 0.55);       // 만화풍 물 무늬: 느리게 일렁이는 밝은 그물
	col = mix(col, vec3(0.74, 0.97, 0.95), clamp(net, 0.0, 1.0) * 0.42);
	col += shallow_color * clamp(v_h * 0.9, -0.08, 0.14);

	// 비스듬히 볼수록 하늘빛 반사
	float fres = 0.03 + 0.97 * pow(1.0 - ndv, 4.5);
	col = mix(col, sky_color, clamp(fres, 0.0, 0.5));

	// 해 반짝임
	vec3 hv = normalize(normalize(sun_dir) + v);
	float spec = pow(clamp(dot(n, hv), 0.0, 1.0), 420.0);
	col += vec3(1.0, 0.99, 0.93) * smoothstep(0.45, 0.85, spec) * 0.95;          // 드문드문 또렷한 반짝임
	// 작은 별빛 점 (천천히 깜빡)
	vec2 cell = floor(p * 3.2);
	vec2 hh = _cz_hash(cell);
	float tw = smoothstep(0.985, 1.0, sin(t * (0.7 + hh.x) + hh.y * 40.0) * 0.5 + 0.5) * step(0.72, hh.x);
	col += vec3(1.0) * tw * (1.0 - smoothstep(0.0, 0.16, length(fract(p * 3.2) - 0.5 - (hh - 0.5) * 0.5))) * 0.9;

	// 큐브 가장자리 흰 띠 (유리에 닿는 물)
	float eg = max(abs(p.x), abs(p.y));
	// 유리에 닿는 물가 거품: 넓은 띠가 밀려왔다 빠지며 일렁이고, 안쪽에 끊어진 가는 줄이 한 겹 더 따라와요
	float d = half_size - eg;                                   // 가장자리에서 안쪽으로 떨어진 거리
	float lobes = texture(wave_tex, p * 0.16 + vec2(t * 0.020, -t * 0.014)).r;      // 들쭉날쭉한 모양
	float lobes2 = texture(wave_tex, p * 0.37 - vec2(t * 0.03, t * 0.022)).r;
	float wash = 0.5 + 0.5 * sin(t * 0.7 + (p.x - p.y) * 0.45);                    // 밀려왔다 빠지는 박자
	float wdt = 0.16 + 0.50 * lobes * (0.55 + 0.45 * wash) + 0.10 * (lobes2 - 0.5);
	float foam = 1.0 - smoothstep(wdt - 0.05, wdt + 0.02, d);
	float line_d = wdt + 0.20 + 0.12 * wash;
	float line = (1.0 - smoothstep(0.0, 0.045, abs(d - line_d))) * step(0.48, lobes2) * 0.8;
	col = mix(col, vec3(0.97, 1.0, 0.98), clamp(foam * 0.94 + line, 0.0, 0.96));
	ALBEDO = col;
}
