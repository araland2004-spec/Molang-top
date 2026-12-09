# 몰랑탑 판 물리 C++ 확장 (GDExtension)
# 빌드: cmake -S native -B build -DGODOTCPP_DIR=<godot-cpp 경로> -DGODOTCPP_TARGET=template_release && cmake --build build
# 웹: emcmake cmake ... (Emscripten 4.0.11 — Godot 4.7.2 웹 템플릿과 같은 버전) — .github/workflows/build.yml
cmake_minimum_required(VERSION 3.17)
set(GODOTCPP_DIR "${CMAKE_CURRENT_SOURCE_DIR}/godot-cpp" CACHE PATH "godot-cpp 경로 (10.0.0-stable)")
# Emscripten 은 cmake 의 SHARED 라이브러리를 막아 둬서, godot-cpp 의 우회 설정을 이 프로젝트에도 써요 (웹 사이드 모듈)
set(CMAKE_PROJECT_molphys_INCLUDE "${GODOTCPP_DIR}/cmake/emsdkHack.cmake")
project(molphys LANGUAGES CXX)

set(GODOTCPP_API_VERSION "4.7" CACHE STRING "")
add_subdirectory(${GODOTCPP_DIR} godot-cpp)

add_library(molphys SHARED src/molphys.cpp src/register_types.cpp)
target_link_libraries(molphys PRIVATE godot::cpp)
# GDScript 와 계산 결과를 비트까지 같게: 곱하고 더하기를 한 번에 하는(FMA) 최적화 끔
target_compile_options(molphys PRIVATE -ffp-contract=off -fno-fast-math)
set_target_properties(molphys PROPERTIES PREFIX "lib" OUTPUT_NAME "molphys" LIBRARY_OUTPUT_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/bin"
	RUNTIME_OUTPUT_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/bin")
if(EMSCRIPTEN)
	set_target_properties(molphys PROPERTIES SUFFIX ".wasm")
	# 브라우저 오류 줄에 함수 이름이 나오게 (크기는 조금만 늘어요)
	target_link_options(molphys PRIVATE --profiling-funcs)
endif()
