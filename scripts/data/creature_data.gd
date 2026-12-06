class_name CreatureData
extends Resource
## 공생 생명체 한 종류 (data/creatures/*.tres). 꽃에서 태어나는 생물 — 마법·날개·지팡이 없음 (기획서 [확정]).
## 이름·탄생 조건·모습은 [미정] 임시값. 인스펙터에서 고쳐요.

@export var id: StringName = &""
@export var display_name := "이름 미정 (가칭)"
@export_multiline var description := ""
## 아직 못 만났을 때 도감에 보이는 단서
@export_multiline var dex_hint := ""

@export_group("탄생 조건 [미정]")
## 이 종자의 꽃이 피면 태어나요
@export var birth_seed: StringName = &""
## true 면 그 꽃이 좋아하는 흙(SeedData.preferred_soil)에서 피었을 때만
@export var needs_preferred_soil := true

@export_group("모습 (임시 더미)")
@export var body_color := Color(0.45, 0.78, 0.70)
@export var sprout_color := Color(0.79, 0.90, 0.68)
@export var foot_color := Color(0.61, 0.85, 0.76)
## 도감 색
@export var tint := Color(0.37, 0.78, 0.75)
