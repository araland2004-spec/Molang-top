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
@export var needs_preferred_soil := true   # (2026-12-09) true = 최고 등급 꽃(좋아하는 흙·물 모두 맞음)에서만 태어나요

@export_group("동행 움직임 [제안]")
## 플레이어가 지나온 길에서 이만큼(m) 뒤를 따라와요
@export_range(0.5, 4.0, 0.1) var follow_distance := 1.3
## 걷는 빠르기 (m/초). 멀어지면 더 빨라져요
@export_range(1.0, 10.0, 0.1) var move_speed := 4.2
## 플레이어가 이만큼(초) 멈춰 있으면 근처를 돌아다녀요
@export_range(0.5, 20.0, 0.5) var idle_delay := 2.5
## 멈춰 있을 때 돌아다니는 반경 (플레이어 둘레, m)
@export_range(0.5, 4.0, 0.1) var wander_radius := 1.6
## 이만큼(m) 넘게 떨어지면 길을 찾아 뛰어와요 (길이 없으면 플레이어 뒤로 순간 이동)
@export_range(3.0, 30.0, 0.5) var teleport_distance := 9.0
## 이만큼(m) 넘게 떨어지면(집 안·잠·먼 곳) 길을 찾지 않고 바로 순간 이동. 돌아가는 길이 이것의 1.5배보다 길어도 순간 이동
@export_range(5.0, 60.0, 1.0) var path_search_distance := 24.0
## 걸을 때 콩콩 뛰는 높이 (m)
@export_range(0.0, 0.4, 0.01) var hop_height := 0.09

@export_group("능력 [제안 2026-12-08]")
## 물 머금기(자동): 이 반경(m) 안의 화단은 덜 말라요. 0 이면 이 능력 없음
@export_range(0.0, 8.0, 0.1) var moisture_keep_radius := 0.0
## 그때 마르는 빠르기 배율 (0.5 = 절반 빠르기)
@export_range(0.0, 1.0, 0.05) var moisture_keep_factor := 1.0
## 물길 건너기(시키기): 이 능력 이름이 맞는 '생명체 물길'(scenes/creature_crossing.tscn)을 열 수 있어요. 비우면 없음
@export var crossing_ability: StringName = &""

@export_group("모습 (임시 더미)")
@export var body_color := Color(0.45, 0.78, 0.70)
@export var sprout_color := Color(0.79, 0.90, 0.68)
@export var foot_color := Color(0.61, 0.85, 0.76)
## 도감 색
@export var tint := Color(0.37, 0.78, 0.75)
