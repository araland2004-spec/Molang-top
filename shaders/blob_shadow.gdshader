shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;
// 발밑 둥근 그림자 (진짜 그림자 대신 — 가볍고 어느 기기에서나 같아요)
uniform vec3 color : source_color = vec3(0.02, 0.30, 0.36);
uniform float strength : hint_range(0.0, 1.0) = 0.45;
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	ALBEDO = color;
	ALPHA = (1.0 - smoothstep(0.35, 1.0, d)) * strength;
}
