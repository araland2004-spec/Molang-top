// 몰랑탑 판 물리 — 가장 무거운 계산만 C++ 로 옮긴 것 (scripts/game_core.gd 와 한 줄씩 같은 순서)
// GDScript 쪽 원본: internal_constraints · walls · points_into · collide(밀어내기) · bounds · substep(속도 정리)
// 결과를 GDScript 와 비트까지 같게 맞추려고 식의 계산 순서를 그대로 두었어요. 바꾸면 game_core.gd 도 같이 바꿔야 해요.
#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>

#include <vector>

namespace godot {

class MolPhys : public RefCounted {
	GDCLASS(MolPhys, RefCounted)

	std::vector<double> bars;   // 5개씩: ax, ay, bx, by, 굵기
	std::vector<double> pegs;   // 3개씩: x, y, 반지름

	// bead_open ~ bead_close 사이에만 쓰는 판 위 숫자들 (x, y, px, py, vx, vy)
	struct Body {
		std::vector<double> v[6];
		double cx = 0.0, cy = 0.0, x0 = 0.0, x1 = 0.0, y0 = 0.0, y1 = 0.0, load = 0.0;
		int bits = 0;      // 1 touch · 2 hit · 4 깨어남
		bool rest = false;
		void fit() {
			x0 = y0 = 1e9;
			x1 = y1 = -1e9;
			for (size_t i = 0; i < v[0].size(); i++) {
				const double a = v[0][i], b = v[1][i];
				if (a < x0) x0 = a;
				if (a > x1) x1 = a;
				if (b < y0) y0 = b;
				if (b > y1) y1 = b;
			}
		}
	};
	std::vector<Body> bd;
	std::vector<double> bd_info, bd_prm, bd_ox, bd_oy, bd_s[4];
	std::vector<double> bd_mean;
	std::vector<int> bd_jl;
	void bead_wall(int i, double *g);
	int bd_n = 0;
	int bd_tick = 0;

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
	// 구슬 고리 물리 (scripts/bead_phys.gd) [2026-12-16]
	void bead_open(const Array &pts, const PackedFloat64Array &info, const PackedFloat64Array &prm);
	PackedFloat64Array bead_shapes(bool last, const PackedFloat64Array &gp);
	PackedInt32Array bead_near(double limit) const;
	Array bead_get(int i) const;
	void bead_put(int i, const PackedFloat64Array &x, const PackedFloat64Array &y, const PackedFloat64Array &px, const PackedFloat64Array &py, bool rest);
	PackedInt32Array bead_contacts(bool last, const PackedInt32Array &skip);
	PackedFloat64Array bead_speed(const PackedFloat64Array &gp, const PackedFloat64Array &visc);
	Array separate_rings(const Array &points, double gap, double weight, double step, double outside, bool fit);
	Array bead_close(const PackedFloat64Array &in);
	PackedVector2Array light_uv(const PackedVector2Array &pts) const;
	PackedVector2Array outline(const PackedFloat64Array &x, const PackedFloat64Array &y, double g) const;
	Array bead_pair(const PackedFloat64Array &ax, const PackedFloat64Array &ay, const PackedFloat64Array &apx, const PackedFloat64Array &apy,
			const PackedFloat64Array &bx, const PackedFloat64Array &by, const PackedFloat64Array &bpx, const PackedFloat64Array &bpy,
			const PackedFloat64Array &p) const;
};

} // namespace godot
