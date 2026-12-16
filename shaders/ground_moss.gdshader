// 바닥 이끼 — 블록 위에 이끼 모델을 얹지 않고, 위에서 내려다본 마스크 한 장으로 칠해요.
// 블록은 전부 같은 블록을 깔고(이끼 블록 따로 없음), 이 재질이 윗면에만 이끼 색을 섞어요.
// 폰 웹(gl_compatibility) 기준: 텍스처 2장, 노이즈는 수식 한 번.
shader_type spatial;
render_mode cull_back;

uniform sampler2D albedo_tex : source_color, filter_nearest;   // 블록 텍스처(block_lite_*_atlas)
uniform vec3 tint : source_color = vec3(1.0);
uniform bool use_albedo_tex = true;        // 끄면 tint 색만 (텍스처 없는 바닥)
uniform bool local_space = false;          // 켜면 월드 대신 모델 자기 좌표로 마스크를 읽어요 (섬이 옆으로 밀려도 이끼가 안 미끄러짐)

group_uniforms moss;
uniform sampler2D moss_mask : filter_linear, repeat_disable;   // 흰 곳 = 이끼 (assets/home/home_moss_mask.png)
uniform vec2 mask_center = vec2(0.0);      // 마스크 가운데의 월드 XZ (무대 중심)
uniform float mask_size = 7.36;            // 마스크 한 변의 월드 길이
uniform float grow : hint_range(0.0, 1.0) = 0.5;        // 클수록 이끼가 넓어져요 (몰랑이가 자랄수록 올리면 돼요)
uniform float edge_soft : hint_range(0.005, 0.3) = 0.05; // 경계 부드러움
uniform float edge_wobble : hint_range(0.0, 0.4) = 0.14; // 경계가 꼬불거리는 정도
uniform float wobble_scale = 2.6;
uniform vec3 moss_color : source_color = vec3(0.50, 0.63, 0.24);
uniform vec3 moss_dark : source_color = vec3(0.36, 0.48, 0.20);
uniform float side_amount : hint_range(0.0, 1.0) = 0.35;  // 깎인 모서리·옆면으로 번지는 정도

varying vec3 wpos;
varying vec3 wnrm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
			mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wpos = local_space ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = local_space ? NORMAL : normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 base = use_albedo_tex ? texture(albedo_tex, UV).rgb * tint : tint;
	vec2 muv = (wpos.xz - mask_center) / mask_size + 0.5;
	float m = texture(moss_mask, muv).r;
	float n = vnoise(wpos.xz * wobble_scale) * 0.65 + vnoise(wpos.xz * wobble_scale * 2.7) * 0.35;
	// grow 0 → 이끼 없음, 1 → 마스크의 옅은 곳까지 전부
	float th = 1.0 - grow;
	float k = smoothstep(th - edge_soft, th + edge_soft, m + (n - 0.5) * edge_wobble * 2.0);
	// 윗면은 전부, 옆면은 조금만
	float up = clamp(wnrm.y, 0.0, 1.0);
	float face = mix(side_amount * smoothstep(0.15, 0.6, up + 0.2), 1.0, smoothstep(0.55, 0.9, up));
	k *= face;
	vec3 moss = mix(moss_dark, moss_color, vnoise(wpos.xz * 5.0));
	ALBEDO = mix(base, moss, k);
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}
