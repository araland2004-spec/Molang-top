# 판 물리 C++ 확장 (MolPhys)

숫자 판(무한·스테이지·오늘의 판)이 몰랑이가 쌓일수록 버벅이던 문제 때문에, 판 물리에서 가장 무거운 계산만 C++(GDExtension)로 옮겼어요. [사용자 요청 2026-12-09]

## 무엇을 옮겼나
`scripts/game_core.gd` 의 아래 계산만 `src/molphys.cpp` 에서 해요. 합쳐지기·점수·소리·쉬기 판정 같은 규칙은 그대로 GDScript 예요.

| C++ (MolPhys) | GDScript 원본 |
|---|---|
| `body_step` | `substep` 의 한 숫자 몫(움직이기) + `internal_constraints` + `walls` |
| `walls` | `walls` |
| `pair_into` | `collide` 안 `points_into(a, b)` → `points_into(b, a)` |
| `pair_push` | `collide` 안 겹침 밀어내기 (`_center_inside`) |
| `bounds` | `bounds` |
| `vel_a` · `vel_b` | `substep` 끝 속도 정리 두 묶음 |

## 꼭 지킬 것
- **결과가 GDScript 와 비트까지 같아요.** 식의 계산 순서를 그대로 옮겼어요(같은 난수로 두 코드를 나란히 돌려 매 프레임 모든 점이 같은지 비교함). `game_core.gd` 의 위 함수를 바꾸면 `molphys.cpp` 도 같이 바꿔야 해요.
- `Vector2(...).length()` 는 Godot 에서 32비트 float 로 계산돼서 C++ 에서도 float 로 계산해요(`v2len`).
- 확장을 못 불러오면(안드로이드·데스크톱·확장 없는 빌드) `game_core.nat` 이 null 이라 예전 GDScript 로 계산해요. 스위치 `data/features.json` `native_phys` 를 false 로 하면 늘 GDScript.
- 웹은 **.wasm 이 잘못되면 엔진이 아예 안 켜져요.** 그래서 CI 가 내보낸 뒤 크롬으로 켜 보고(`tools/web_smoke.js`), 안 켜지면 확장 없이 다시 내보내요.

## 빌드
- godot-cpp `10.0.0-stable` (API 4.7)
- 웹: Emscripten **4.0.20** (공식 4.7.2 웹 템플릿과 같은 버전 — 브라우저 콘솔 `Build configuration` 줄로 확인) · 스레드 끔 · 웹 내보내기 `variant/extensions_support=true`
- CI(`.github/workflows/build.yml`)가 main 배포 때와 `native/` 를 바꾸는 PR 때 웹용으로 빌드해요.
- 리눅스에서 직접(시험용):
  ```
  git clone --depth 1 --branch 10.0.0-stable https://github.com/godotengine/godot-cpp.git /tmp/godot-cpp
  cmake -S native -B /tmp/molphys-build -G Ninja -DGODOTCPP_DIR=/tmp/godot-cpp -DGODOTCPP_TARGET=template_release -DCMAKE_BUILD_TYPE=Release
  cmake --build /tmp/molphys-build
  godot --headless --path . --import   # .godot/extension_list.cfg 에 확장이 들어가요
  ```
  결과(`native/bin/`)는 커밋하지 않아요.

## 잰 값 (2026-12-09, 클라우드 PC · 무한 모드 봇)
- 판 몰랑이 20~29개 프레임 물리: GDScript 평균 8.9ms → C++ 2.5ms
- 같은 난수 나란히 비교: 무한 1판 2.8배, 스테이지 10판(막대·기둥·순간이동·대기줄 포함) 3.1배, 결과 완전히 같음
- 남은 시간은 GDScript 쪽 규칙·연결 코드예요
