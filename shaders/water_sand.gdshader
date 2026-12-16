shader_type spatial;
// 물 큐브 바닥 모래: 위에서 내려온 빛 무늬가 일렁이고, 깊을수록 물색이 배요. 잘린 옆면은 어둡게.
#include "res://shaders/caustic.gdshaderinc"
uniform vec3 sand_color : source_color = vec3(0.93, 0.86, 0.66);
uniform vec3 deep_color : source_color = vec3(0.10, 0.62, 0.66);
uniform vec3 light_color : source_color = vec3(1.0, 0.98, 0.82);
uniform float caustic_power = 1.0;
uniform float tint_top = 2.4;      // 이 높이에서 물색이 가장 옅어요
varying vec3 w_pos;
varying vec3 w_nrm;
void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - MODEL_MATRIX[3].xyz;      // 큐브 기준 자리 (섬을 옮겨도 깊이 색이 그대로)
	w_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float up = smoothstep(0.35, 0.8, w_nrm.y);
	float grain = fract(sin(dot(floor(w_pos.xz * 40.0), vec2(12.9898, 78.233))) * 43758.5453);
	vec3 col = sand_color * (0.94 + grain * 0.08);
	float depth = clamp(1.0 - w_pos.y / tint_top, 0.0, 1.0);
	col = mix(col, deep_color, 0.06 + depth * 0.30);
	col = mix(mix(sand_color, deep_color, 0.6) * 0.42, col, up);          // 잘린 옆면
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = light_color * caustic(w_pos.xz, TIME) * caustic_power * up * (0.55 + 0.45 * (1.0 - depth));
}
