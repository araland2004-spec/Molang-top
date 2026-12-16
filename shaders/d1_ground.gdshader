// 새 홈 맵 바닥 — 블렌더 재질 「D1 • Ground Growth」 를 그대로 옮긴 것.
// 아이보리 타일 + 위에서 본 이끼 마스크(UV). growth 를 올리면 이끼가 넓어져요 (블렌더의 Growth 값과 같은 뜻).
shader_type spatial;
render_mode cull_back;

uniform sampler2D moss_field : filter_linear, repeat_disable;   // 블렌더 D1_Moss_Field (모델에 같이 들어 있어요)
// [승인 시안 2026-12-16] 아이보리 타일 · 연한 이끼 · 옆면은 살짝 차가운 곱만 (보랏빛·깊이 어둠 없음) · 줄눈 약하게
uniform vec3 tile_color : source_color = vec3(0.975, 0.958, 0.922);
uniform vec3 moss_color : source_color = vec3(0.68, 0.73, 0.405);
uniform float growth : hint_range(0.0, 1.0) = 0.5;
uniform float rough : hint_range(0.0, 1.0) = 0.83;
uniform vec3 side_tint = vec3(0.89, 0.90, 0.94);                  // 옆면 색 곱 (linear — source_color 아님)
uniform float side_deep : hint_range(0.0, 1.0) = 0.0;             // 아래로 갈수록 어둡게 (승인 시안은 0)
uniform float cell = 0.46;                                         // 블록 한 칸 (모델 자기 좌표)
uniform float line_dark : hint_range(0.0, 0.5) = 0.05;            // 타일 사이 줄눈

uniform bool grid_mode = false;       // 블록을 낱개로 깔 때(MultiMesh): 칸 자리는 INSTANCE_CUSTOM.xyz (섬 기준 블록 가운데), cell 은 1.0

varying float ny;
varying vec3 lp;
varying vec2 muv;

void vertex() {
	ny = NORMAL.y;
	lp = VERTEX;
	muv = UV;
	if (grid_mode) {
		vec3 g = INSTANCE_CUSTOM.xyz + VERTEX;      // 섬 기준 자리 (게임 칸 단위)
		lp = vec3(g.x + 0.5, g.y - 1.0, g.z + 0.5);  // 칸 경계·층 경계가 정수에 오게
		// 합친 바닥 모델의 UV 와 같은 자리: 이끼 마스크는 섬 가운데 8칸(블렌더 단위) 정사각
		muv = vec2(0.5 - 0.0575 * (g.z - 0.5), 0.5 + 0.0575 * (g.x + 0.5));
	}
}

void fragment() {
	float m = texture(moss_field, muv).r + growth * 0.44;
	float k = smoothstep(0.68, 0.76, m) * smoothstep(0.2, 0.84, ny);
	vec3 tile = tile_color;
	// 줄눈: 칸 경계에서 살짝 어둡게 (윗면만)
	vec2 f = abs(fract(lp.xz / cell + 0.5) - 0.5);
	float ln = 1.0 - smoothstep(0.0, 0.035, min(f.x, f.y));
	tile *= 1.0 - line_dark * ln * step(0.5, ny);
	// 옆면: 색 곱 (+ side_deep 만큼 아래로 갈수록 어둡게)
	float side = 1.0 - smoothstep(0.3, 0.7, ny);
	vec2 fy = vec2(abs(fract(lp.y / cell + 0.5) - 0.5), 0.0);
	float lny = 1.0 - smoothstep(0.0, 0.035, fy.x);
	vec3 sc = tile_color * side_tint * (1.0 - side_deep * clamp(-lp.y / (cell * 2.0), 0.0, 1.0)) * (1.0 - line_dark * lny);
	tile = mix(tile, sc, side);
	ALBEDO = mix(tile, moss_color, k);
	ROUGHNESS = rough;
	METALLIC = 0.0;
}
