shader_type spatial;
// 몰랑이 3D 눈·입 판. face_atlas.png 는 4×4 칸 표정 아틀라스(칸 정보: assets/mollang3d/face_atlas.json)
// 눈: R = 눈동자, G = 흰자, B = 하이라이트 / 입: R = 입 안, G = 혀, B = 안쪽 선 / R·G·B 가 없고 A 만 있으면 선
uniform sampler2D face_tex : hint_default_transparent, filter_linear, repeat_disable;
uniform vec2 grid = vec2(4.0, 4.0);
uniform vec2 cell = vec2(0.0, 0.0);      // 표정 칸 (열, 행) — 맨 위 왼쪽이 (0,0)
uniform vec3 pupil_color : source_color = vec3(0.05, 0.04, 0.05);
uniform vec3 sclera_color : source_color = vec3(0.97, 0.97, 0.98);
uniform vec3 highlight_color : source_color = vec3(1.0);
uniform vec3 lid_color : source_color = vec3(0.93, 0.88, 0.76);   // 눈을 감았을 때 눈구멍을 메우는 눈꺼풀 색(몸 색)
uniform vec3 line_color : source_color = vec3(0.30, 0.14, 0.10);
uniform vec3 mouth_in_color : source_color = vec3(0.55, 0.16, 0.18);
uniform vec3 tongue_color : source_color = vec3(0.98, 0.56, 0.58);
void fragment() {
	if (UV.x < 0.0 || UV.x > 1.0 || UV.y < 0.0 || UV.y > 1.0) { discard; }
	vec4 t = texture(face_tex, (clamp(UV, vec2(0.003), vec2(0.997)) + cell) / grid);
	bool mouth = UV.x > 0.37 && UV.x < 0.65;
	ALPHA = mouth ? t.a : 1.0;      // 눈 쪽은 빈 곳을 눈꺼풀 색으로 채워서 구멍이 비어 보이지 않게
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	float ln = clamp(t.a - t.r - t.g - t.b, 0.0, 1.0);
	vec3 col = mouth
		? mouth_in_color * t.r + tongue_color * t.g + line_color * (t.b + ln)
		: pupil_color * t.r + sclera_color * t.g + highlight_color * t.b + line_color * ln;
	col /= max(t.a, 0.001);
	ALBEDO = mouth ? col : mix(lid_color, col, t.a);
	ROUGHNESS = 0.5;
	SPECULAR = 0.15;
}
