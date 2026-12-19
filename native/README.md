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
| `bead_open` → (`bead_shapes` → `bead_contacts`) × iters → `bead_speed` → `bead_close` | 무한 구슬 물리 `bead_phys.gd` `_solve_nat`·`finish`: 판 위 숫자를 서브스텝마다 한 번만 올려 두고 움직이기·모양·벽·모든 쌍의 부딪힘·속도 정리까지. GDScript 는 합치기 판정·낀 짝·대기줄만 (`bead_near`·`bead_get`·`bead_put` 으로 잠깐 꺼냄) [2026-12-17] |
| `bead_pair` | `_pair`: 판 위 숫자 ↔ 대기줄 한 쌍 |
| `light_uv` | 그리기 빛 그림 좌표 (`draw_blob`) |
| `outline` | 그리기 둘레 점 `blob_points` + `_inset` |

## 꼭 지킬 것
- **손맛 값(data/physics.json, 스위치 soft_phys)** [12-11]: `body_step` 의 p[22] shape_k · p[23] shape_free · p[24] pressure · p[25] flat(physics.json flat × 숫자마다 퍼진 정도 Blob.fl, 없으면 0 = 동그란 그대로) 를 GDScript 가 넘겨요(없으면 예전). jiggle·visc·contact 는 GDScript 에서 계산해 `vel_a`·`vel_b` 에 넘기니 C++ 를 안 고쳐도 돼요.
- **구슬 물리(무한)는 2026-12-17 부터 식은 같지만 비트까지 같지는 않아요** — C++ 쪽은 합치기로 정해진 숫자도 그 서브스텝 끝까지 부딪혀요. 아래 「비트까지 같음」은 스테이지·오늘의 판(`body_step` 등)만이에요.
- **결과가 GDScript 와 비트까지 같아요.** 식의 계산 순서를 그대로 옮겼어요(같은 난수로 두 코드를 나란히 돌려 매 프레임 모든 점이 같은지 비교함). `game_core.gd` 의 위 함수를 바꾸면 `molphys.cpp` 도 같이 바꿔야 해요.
- `Vector2(...).length()` 는 Godot 에서 32비트 float 로 계산돼서 C++ 에서도 float 로 계산해요(`v2len`).
- 확장을 못 불러오면(안드로이드·데스크톱·확장 없는 빌드) `game_core.nat` 이 null 이라 예전 GDScript 로 계산해요. 스위치 `data/features.json` `native_phys` 를 false 로 하면 늘 GDScript.
- 웹은 **.wasm 이 잘못되면 엔진이 아예 안 켜져요.** 그래서 CI 가 내보낸 뒤 크롬으로 켜 보고(`tools/web_smoke.js`), 안 켜지면 확장 없이 다시 내보내요.

## 빌드
- godot-cpp `10.0.0-stable` (API 4.7)
- 웹: **SCons**(`native/SConstruct`, godot-cpp 기본 빌드) · Emscripten **4.0.20**(공식 4.7.2 웹 템플릿과 같은 버전 — 브라우저 콘솔 `Build configuration` 줄로 확인) · `threads=no` · 예외 끔 · 웹 내보내기 `variant/extensions_support=true`
  - CMake 로 웹 빌드했을 땐 예외가 켜져 엔진에 없는 `__cxa_throw` 를 찾고, 시작하다 「function signature mismatch」로 멈췄어요. SCons 로 바꾼 뒤 정상
  - 확장이 엔진에서 못 찾는 함수 진단: `python3 native/wasm_check.py libmolphys.wasm index.wasm index.side.wasm`
- CI(`.github/workflows/build.yml`)가 main 배포 때 웹용으로 빌드해요. 확인만 하려면 Actions 에서 main 이 아닌 브랜치로 「Run workflow」 → `native-check`(웹 빌드 + 크롬에서 켜기 + `#bench`)
- 폰·PC 브라우저에서 비교: 게임 주소 끝에 `#bench`(C++) / `#benchgd`(GDScript) → 1200프레임 뒤 개발자 도구 콘솔에서 `window.__bench`
- 리눅스에서 직접(시험용, CMake):
  ```
  git clone --depth 1 --branch 10.0.0-stable https://github.com/godotengine/godot-cpp.git /tmp/godot-cpp
  cmake -S native -B /tmp/molphys-build -G Ninja -DGODOTCPP_DIR=/tmp/godot-cpp -DGODOTCPP_TARGET=template_release -DCMAKE_BUILD_TYPE=Release
  cmake --build /tmp/molphys-build
  godot --headless --path . --import   # .godot/extension_list.cfg 에 확장이 들어가요
  ```
  결과(`native/bin/`)는 커밋하지 않아요.
  - 1분 안에 만들기(클라우드 시험용): 쓰는 클래스만 남기면 1,094개 → 72개 파일, 약 30초. `{"enabled_classes":["RefCounted","Object","OS","ClassDBSingleton","Engine","EditorPlugin","WorkerThreadPool","Image","FileAccess","XMLParser","RenderingServer","RenderingDevice"]}` 를 파일로 두고 위 cmake 줄에 `-DGODOTCPP_BUILD_PROFILE=<그 파일>` 을 더해요. 무한 봇 한 판이 약 40초 → 9초 [2026-12-20]

## 잰 값 (2026-12-09, 클라우드 PC · 무한 모드 봇)
- 판 몰랑이 20~29개 프레임 물리: GDScript 평균 8.9ms → C++ 2.5ms
- 같은 난수 나란히 비교: 무한 1판 2.8배, 스테이지 10판(막대·기둥·순간이동·대기줄 포함) 3.1배, 결과 완전히 같음
- 웹(CI 크롬, `#bench` 1200프레임): GDScript 4.99ms → C++ 2.17ms (2.3배)
- 남은 시간은 GDScript 쪽 규칙·연결 코드예요
- 웹 내려받기: dlink 템플릿으로 엔진이 압축 기준 약 1MB 커지고, libmolphys.wasm 이 약 1.1MB(압축 전) 더해져요
