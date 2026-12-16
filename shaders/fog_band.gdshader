// 화면 위·아래 가장자리를 안개 색으로 덮는 띠 (화면 블러 대신 — 폰 웹에서 훨씬 가벼워요).
// cover 를 0 → 1 로 올리면 띠가 넓어져 화면 전체를 덮어요 (섬을 바꿀 때 안개를 뚫고 지나가는 느낌).
shader_type canvas_item;

uniform vec4 top_color : source_color = vec4(0.90, 0.95, 0.97, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.88, 0.93, 0.96, 1.0);
uniform float top_size : hint_range(0.0, 1.0) = 0.16;       // 화면 높이에 대한 비율
uniform float bottom_size : hint_range(0.0, 1.0) = 0.10;
uniform float top_alpha : hint_range(0.0, 1.0) = 0.85;
uniform float bottom_alpha : hint_range(0.0, 1.0) = 0.70;
uniform float cover : hint_range(0.0, 1.0) = 0.0;
uniform float wobble : hint_range(0.0, 0.1) = 0.018;        // 띠 경계가 일렁이는 정도
uniform float drift = 0.035;                                 // 일렁임 속도

void fragment() {
	float n = sin(UV.x * 5.7 + TIME * drift * 6.283) * 0.6 + sin(UV.x * 12.3 - TIME * drift * 9.1) * 0.4;
	float ts = mix(top_size, 1.25, cover);
	float bs = mix(bottom_size, 1.25, cover);
	float at = (1.0 - smoothstep(0.0, max(ts, 0.001), UV.y + n * wobble)) * mix(top_alpha, 1.0, cover);
	float ab = (1.0 - smoothstep(0.0, max(bs, 0.001), 1.0 - UV.y + n * wobble)) * mix(bottom_alpha, 1.0, cover);
	float full = smoothstep(0.55, 1.0, cover);
	float a = clamp(max(max(at, ab), full), 0.0, 1.0);
	// 위쪽 띠가 센 곳은 위 색, 아래쪽은 아래 색
	vec3 c = mix(bottom_color.rgb, top_color.rgb, clamp(at / max(at + ab, 0.001), 0.0, 1.0));
	if (at + ab < 0.001) { c = mix(bottom_color.rgb, top_color.rgb, 1.0 - UV.y); }
	COLOR = vec4(c, a);
}
