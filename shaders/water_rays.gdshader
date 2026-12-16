shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// 수면에서 물속으로 스며드는 빛줄기. 판이 제 축을 중심으로 카메라 쪽을 보게 돌아서 어느 각도에서나 보이고,
// 가장자리·위아래·큐브 벽 근처는 부드럽게 사라져요. UV.y 0 = 수면 → 1 = 아래 끝, COLOR.r = 너비, COLOR.g = 무늬 씨앗
uniform vec3 color : source_color = vec3(0.85, 1.0, 0.92);
uniform float strength : hint_range(0.0, 1.0) = 0.30;
uniform vec3 axis = vec3(0.23, -0.96, 0.14);      // 빛이 내려가는 방향
uniform vec3 box_half = vec3(4.0, 3.0, 4.0);
uniform vec3 box_center = vec3(0.0, 3.0, 0.0);
varying vec3 w_pos;
varying float v_seed;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 side = normalize(cross(normalize(axis), CAMERA_POSITION_WORLD - w));
	w += side * (UV.x - 0.5) * COLOR.r * 6.0 * (1.0 + UV.y * 0.7);      // 아래로 갈수록 퍼져요
	w_pos = w - MODEL_MATRIX[3].xyz;      // 큐브 기준 자리
	v_seed = COLOR.g * 20.0;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}
void fragment() {
	float x = UV.x;
	float t = TIME * 0.3 + v_seed;
	float s = 0.6 + 0.4 * sin(x * 6.0 + v_seed * 3.1 + sin(t) * 1.3);
	s *= 0.7 + 0.3 * sin(x * 15.0 - t * 1.5 + v_seed);
	float side = sin(clamp(x, 0.0, 1.0) * 3.14159);
	side *= side;
	float down = smoothstep(0.0, 0.10, UV.y) * pow(1.0 - UV.y, 1.05);
	vec3 q = (box_half - abs(w_pos - box_center)) / 0.45;          // 큐브 벽·수면·바닥에 가까우면 사라져요
	float inbox = clamp(min(q.x, q.z), 0.0, 1.0) * clamp((box_half.y + box_center.y - w_pos.y) / 0.25, 0.0, 1.0);
	float breathe = 0.75 + 0.25 * sin(TIME * 0.5 + v_seed * 2.0);
	ALBEDO = color;
	ALPHA = s * side * down * inbox * strength * breathe;
}
