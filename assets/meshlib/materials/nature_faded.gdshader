// 흙·모래 블록용: 아틀라스 색을 바래게(채도↓, 살짝 밝게) — 척박한 땅 느낌.
// fade 0 = 원래 색, 1 = 완전 회색.
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform float fade : hint_range(0.0, 1.0) = 0.45;
uniform float lift : hint_range(0.0, 0.5) = 0.06;
uniform vec3 dust = vec3(0.86, 0.82, 0.76);
void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(l), fade);
	c = mix(c, dust, lift);
	ALBEDO = c;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
