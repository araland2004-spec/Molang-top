// 몰랑탑 판 물리 — 가장 무거운 계산만 C++ 로 옮긴 것 (scripts/game_core.gd 와 한 줄씩 같은 순서)
// GDScript 쪽 원본: internal_constraints · walls · points_into · collide(밀어내기) · bounds · substep(속도 정리)
// 결과를 GDScript 와 비트까지 같게 맞추려고 식의 계산 순서를 그대로 두었어요. 바꾸면 game_core.gd 도 같이 바꿔야 해요.
#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>

#include <vector>

namespace godot {

class MolPhys : public RefCounted {
	GDCLASS(MolPhys, RefCounted)

	std::vector<double> bars;   // 5개씩: ax, ay, bx, by, 굵기
	std::vector<double> pegs;   // 3개씩: x, y, 반지름

protected:
	static void _bind_methods();

public:
	void set_obstacles(const Array &p_bars, const Array &p_pegs);
	String version() const;
	Array body_step(const PackedFloat64Array &x, const PackedFloat64Array &y, const PackedFloat64Array &px, const PackedFloat64Array &py,
			const PackedFloat64Array &vx, const PackedFloat64Array &vy, const PackedFloat64Array &rx, const PackedFloat64Array &ry,
			const PackedFloat64Array &sx, const PackedFloat64Array &sy, const PackedFloat64Array &p, int flags);
	Array walls(const PackedFloat64Array &x, const PackedFloat64Array &y, const PackedFloat64Array &px, const PackedFloat64Array &py,
			const PackedFloat64Array &vx, const PackedFloat64Array &vy, const PackedFloat64Array &p, int flags);
	PackedFloat64Array bounds(const PackedFloat64Array &x, const PackedFloat64Array &y) const;
	Array pair_into(const PackedFloat64Array &ax, const PackedFloat64Array &ay, const PackedFloat64Array &apx, const PackedFloat64Array &apy,
			const PackedFloat64Array &bx, const PackedFloat64Array &by, const PackedFloat64Array &bpx, const PackedFloat64Array &bpy,
			const PackedFloat64Array &p, int flags) const;
	Array pair_push(const PackedFloat64Array &ax, const PackedFloat64Array &ay, const PackedFloat64Array &bx, const PackedFloat64Array &by,
			const PackedFloat64Array &p, int flags) const;
	Array vel_a(const PackedFloat64Array &x, const PackedFloat64Array &y, const PackedFloat64Array &px, const PackedFloat64Array &py,
			const PackedFloat64Array &vx, const PackedFloat64Array &vy, double h, double cx, double cy, double visc) const;
	Array vel_b(const PackedFloat64Array &vx, const PackedFloat64Array &vy, double mx, double my, double mx_out, double my_out,
			double jg, double vmax) const;
	// 구슬 고리 물리 (scripts/bead_phys.gd)
	Array bead_move(const PackedFloat64Array &x, const PackedFloat64Array &y, const PackedFloat64Array &vx, const PackedFloat64Array &vy,
			double gx, double gy, double damp, double h) const;
	Array bead_body(const PackedFloat64Array &px, const PackedFloat64Array &py, const PackedFloat64Array &p, int flags) const;
	Array bead_pair(const PackedFloat64Array &pax, const PackedFloat64Array &pay, const PackedFloat64Array &papx, const PackedFloat64Array &papy,
			const PackedFloat64Array &pbx, const PackedFloat64Array &pby, const PackedFloat64Array &pbpx, const PackedFloat64Array &pbpy,
			const PackedFloat64Array &p) const;
};

} // namespace godot
