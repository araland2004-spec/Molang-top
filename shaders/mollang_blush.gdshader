shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;
// 몰랑이 3D 볼터치: 색 값 × 흑백 마스크
uniform sampler2D mask_tex : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform vec3 blush_color : source_color = vec3(0.97, 0.55, 0.45);
uniform float blush_strength : hint_range(0.0, 1.0) = 0.9;
void fragment() {
	ALBEDO = blush_color;
	ALPHA = texture(mask_tex, UV).r * blush_strength;
	ROUGHNESS = 0.85;
}
