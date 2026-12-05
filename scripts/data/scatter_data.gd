class_name ScatterData
extends Resource
## 흩뿌리기 규칙 (data/scatter/*.tres). 어떤 자연물을 얼마나·어떤 땅에·얼마나 띄워서 놓을지.
## 레벨의 ScatterArea(scenes/scatter_area.tscn)가 이 규칙으로 자연물을 "구워서" 씬에 넣어요
## → 구운 뒤에는 보통 노드처럼 에디터에서 옮기고·지우고·고칠 수 있어요.
## 기획: 시작 지역은 척박한 땅 — 나무는 처음엔 없고 바닥에 풀은 두지 않아요 (기획서 '지역 구분').
## 종류·밀도·크기는 [제안] 임시값.

## 놓을 종류들 (ScatterRule)
@export var rules: Array[ScatterRule] = []
## 밀도: 놓을 수 있는 땅 1m²(=1칸)당 개수. 0.1 이면 10칸에 1개쯤
@export_range(0.0, 3.0, 0.01) var density := 0.1
## 자연물끼리 최소 거리 (m, 가로 방향)
@export_range(0.0, 10.0, 0.05) var min_spacing := 0.9
## 무작위 시드. 같은 시드·같은 땅이면 다시 구워도 같은 결과
@export var random_seed := 1
## 이 이름으로 시작하는 땅 블록 위에만 놓아요 (비우면 걸을 수 있는 모든 땅).
## 초록 블록(Block_Grass_*)은 꽃을 키우는 땅이라 기본값에서 뺐어요.
@export var ground_prefixes: PackedStringArray = ["Block_Dirt_", "Block_Sand_"]
## 게임 물체(화단·종자·물 뜨는 곳·마을 사람·문·시작 위치…) 둘레 이만큼(m)은 비워 둬요
@export_range(0.0, 10.0, 0.1) var keep_clear_radius := 1.5
## 비워 둘 게임 물체가 들어 있는 레벨 노드 이름
@export var keep_clear_nodes: PackedStringArray = ["Plots", "SeedSpots", "WaterSources", "SoilSources", "Npcs", "Doors", "PlayerSpawn", "RestSpot"]
## 땅 높이가 다른 칸(언덕 끝·계단)이나 물·빈 칸과 붙은 칸은 건너뛸지
@export var avoid_edges := false
