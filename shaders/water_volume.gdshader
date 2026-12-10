shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// 물 큐브의 뒤쪽 벽(안쪽 면): 아래는 깊은 청록, 위는 밝은 물빛 — 물이 꽉 찬 덩어리로 보이게 해요
uniform vec3 deep_color : source_color = vec3(0.03, 0.50, 0.60);
uniform vec3 top_color : source_color = vec3(0.16, 0.80, 0.84);
uniform float height = 6.0;
varying float v_y;
varying vec3 v_n;
void vertex() { v_y = VERTEX.y / height + 0.5; v_n = NORMAL; }
void fragment() {
	vec3 c = mix(deep_color, top_color, smoothstep(0.0, 1.0, v_y));
	c *= 0.92 + 0.08 * abs(v_n.x);       // 옆 벽과 뒷벽이 살짝 달라 보이게
	ALBEDO = c;
}
