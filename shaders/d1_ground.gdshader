// 새 홈 맵 바닥 — 블렌더 재질 「D1 • Ground Growth」 를 그대로 옮긴 것.
// 분홍빛 타일 + 위에서 본 이끼 마스크(UV). growth 를 올리면 이끼가 넓어져요 (블렌더의 Growth 값과 같은 뜻).
shader_type spatial;
render_mode cull_back;

uniform sampler2D moss_field : filter_linear, repeat_disable;   // 블렌더 D1_Moss_Field (모델에 같이 들어 있어요)
uniform vec3 tile_color : source_color = vec3(0.93, 0.78, 0.76);
uniform vec3 moss_color : source_color = vec3(0.60, 0.69, 0.33);
uniform float growth : hint_range(0.0, 1.0) = 0.5;
uniform float rough : hint_range(0.0, 1.0) = 0.83;
uniform vec3 side_tint : source_color = vec3(0.80, 0.72, 0.84);   // 옆면은 보랏빛으로 어둡게
uniform float side_deep : hint_range(0.0, 1.0) = 0.35;            // 아래로 갈수록 더 어둡게
uniform float cell = 0.46;                                         // 블록 한 칸 (모델 자기 좌표)
uniform float line_dark : hint_range(0.0, 0.5) = 0.10;            // 타일 사이 줄눈

varying float ny;
varying vec3 lp;

void vertex() {
	ny = NORMAL.y;
	lp = VERTEX;
}

void fragment() {
	float m = texture(moss_field, UV).r + growth * 0.44;
	float k = smoothstep(0.68, 0.76, m) * smoothstep(0.2, 0.84, ny);
	vec3 tile = tile_color;
	// 줄눈: 칸 경계에서 살짝 어둡게 (윗면만)
	vec2 f = abs(fract(lp.xz / cell + 0.5) - 0.5);
	float ln = 1.0 - smoothstep(0.0, 0.035, min(f.x, f.y));
	tile *= 1.0 - line_dark * ln * step(0.5, ny);
	// 옆면: 보랏빛 + 아래로 갈수록 어둡게
	float side = 1.0 - smoothstep(0.3, 0.7, ny);
	vec2 fy = vec2(abs(fract(lp.y / cell + 0.5) - 0.5), 0.0);
	float lny = 1.0 - smoothstep(0.0, 0.035, fy.x);
	vec3 sc = tile_color * side_tint * (1.0 - side_deep * clamp(-lp.y / (cell * 2.0), 0.0, 1.0)) * (1.0 - line_dark * lny);
	tile = mix(tile, sc, side);
	ALBEDO = mix(tile, moss_color, k);
	ROUGHNESS = rough;
	METALLIC = 0.0;
}
