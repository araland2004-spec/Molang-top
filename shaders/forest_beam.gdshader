shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;
// 중층 가을숲 맵의 빛줄기 — 위에서 아래로 옅어지는 따뜻한 빛 (scripts/isle_showcase.gd forest_e4)
uniform vec3 color : source_color = vec3(1.0, 0.86, 0.6);
uniform float strength = 0.10;
varying float v_y;
void vertex() { v_y = VERTEX.y; }
void fragment() {
	float side = 1.0 - abs(UV.x - 0.5) * 2.0;
	ALBEDO = color;
	ALPHA = strength * smoothstep(0.0, 0.5, side) * smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.6, UV.y);
}
