// 몰랑탑 판 물리 (C++). 식은 scripts/game_core.gd 와 같은 순서 — 결과가 비트까지 같아야 해요.
#include "molphys.h"

#include <godot_cpp/core/class_db.hpp>

#include <cmath>
#include <cstring>

using namespace godot;

namespace {

const double W = 360.0;
const double H = 360.0 * 1.3;
const double MEM_A = 21.0;
const double MEM_B = 32.0;
const double MEM_TRAVEL = 21.0;

inline double minf(double a, double b) { return a < b ? a : b; }
inline double maxf(double a, double b) { return a > b ? a : b; }
inline double clampf(double v, double lo, double hi) { return v < lo ? lo : (v > hi ? hi : v); }
inline double signf(double v) { return v > 0.0 ? 1.0 : (v < 0.0 ? -1.0 : 0.0); }
// Godot 의 Vector2(a, b).length() 는 float(32비트)로 계산돼요 — GDScript 와 같게
inline double v2len(double a, double b) {
	float fa = (float)a;
	float fb = (float)b;
	return (double)std::sqrt(fa * fa + fb * fb);
}

struct Pts {
	PackedFloat64Array x, y;
	double *X;
	double *Y;
	int n;
	Pts(const PackedFloat64Array &px, const PackedFloat64Array &py) : x(px), y(py) {
		X = x.ptrw();
		Y = y.ptrw();
		n = (int)x.size();
	}
};

struct World {
	const std::vector<double> &bars;
	const std::vector<double> &pegs;
};

struct WallIn {
	double cx, r, s, age, chamfer, sensor_y;
	int64_t id;
	bool row, lane, entering;
	double gauge[2];
	double press[2];
	bool touch;
	double H = 360.0 * 1.3;   // 판 높이 (body_step p[29] · walls p[11], 없으면 예전 468) [12-14 sobosuba 판 비율]
	// 구슬 고리 물리(bead_phys.gd): 점이 구슬 가운데라 벽에서 구슬 반지름만큼 떨어져요 (walls p[12..14], 0 = 예전 물리와 같은 계산) [2026-12-16]
	double wr = 0.0;          // 구슬 반지름 (Blob.bead)
	double top_room = 0.0;    // 판 위로 더 올라갈 수 있는 높이
	double floor_fric = 0.18; // 바닥 마찰
};

// game_core.gd internal_constraints
struct Shape {
	double s, L, r, sq, ga, gb, wob, load, A0, af, age;
	double kmul = 1.0;      // data/physics.json shape_k (p[22], 없으면 1)
	double freem = 1.0;
	double press = 1.0;      // data/physics.json pressure (p[24], 없으면 1)
	double flat = 0.0;       // data/physics.json flat × 숫자마다 퍼진 정도 (p[25], 없으면 0 = 동그란 그대로) [12-11]
	double ten = 1.0;        // 껍질 줄 세기 1 - (1 - physics.json tension) × Blob.fl (p[26], 없으면 1) [12-12]
	double hydro = 0.0;      // physics.json hydro × Blob.fl (p[28], 없으면 0) — 넓이 보정을 아래로 [12-12]
	double heavy = 1.0;      // data/physics.json heavy (p[27], 없으면 1) — 깔린 숫자 버티는 힘 배수 [12-12]
	double freem_unused_ = 0.0;      // data/physics.json shape_free (p[23], 없으면 1)
	bool row, lane, is_sel;
};

void internal_constraints(double *x, double *y, int n, const double *rx, const double *ry, const double *sx, const double *sy,
		const Shape &b, double &out_cx, double &out_cy) {
	double s = b.s;
	double L = b.L * s;
	// 납작하게 퍼지기 (game_core.gd 와 같은 식): 넓이 그대로 위아래 vs · 옆 hs 타원, 둘레도 그만큼
	double fl = (b.row || b.lane) ? 0.0 : b.flat;
	double vs = 1.0;
	double hs = 1.0;
	if (fl > 0.0) {
		vs = 1.0 - fl;
		hs = 1.0 / vs;
		L *= (3.0 * (hs + vs) - std::sqrt((3.0 * hs + vs) * (hs + 3.0 * vs))) / 2.0;
	}
	int edges = ((b.row && !b.is_sel) || b.lane) ? 0 : n;
	for (int i = 0; i < edges; i++) {
		int j = (i + 1 == n) ? 0 : i + 1;
		double dx = x[j] - x[i];
		double dy = y[j] - y[i];
		double d = std::sqrt(dx * dx + dy * dy);
		if (d == 0.0) {
			d = 1e-6;
		}
		double c = (d - L) / d * 0.5 * 0.11 * b.ten;
		x[i] += dx * c;
		y[i] += dy * c;
		x[j] -= dx * c;
		y[j] -= dy * c;
	}
	double cx = 0.0;
	double cy = 0.0;
	for (int i = 0; i < n; i++) {
		cx += x[i];
		cy += y[i];
	}
	cx /= n;
	cy /= n;
	out_cx = cx;
	out_cy = cy;
	if (b.row || b.lane) {
		double k = b.is_sel ? 0.025 : 0.05;
		double q = b.sq;
		double cw = (1.0 - q) / b.r;
		for (int i = 0; i < n; i++) {
			double ux = rx[i] * cw + sx[i] * q;
			double uy = ry[i] * cw + sy[i] * q;
			x[i] += (cx + ux * b.ga - x[i]) * k;
			y[i] += (cy + uy * b.gb - y[i]) * k;
		}
	} else {
		double A = 0.0;
		double B = 0.0;
		for (int i = 0; i < n; i++) {
			double qx = x[i] - cx;
			double qy = y[i] - cy;
			A += qy * rx[i] - qx * ry[i];
			B += qx * rx[i] + qy * ry[i];
		}
		double ang = std::atan2(A, B);
		double ca = std::cos(ang);
		double sa = std::sin(ang);
		double k = (0.002 * minf(1.0, (36.0 / b.r) * (36.0 / b.r)) + 0.006 * maxf(0.0, (34.0 - b.r) / 17.0)) * (b.wob > 0 ? 0.3 : 1.0) * b.kmul;
		double small = maxf(0.0, (42.0 - b.r) / 25.0);
		double dev = 0.0;
		std::vector<double> gxs(n), gys(n);
		double cas = ca * s;
		double sas = sa * s;
		for (int i = 0; i < n; i++) {
			double gx = cx + rx[i] * cas - ry[i] * sas;
			double gy = cy + rx[i] * sas + ry[i] * cas;
			if (fl > 0.0) {
				gx = cx + (gx - cx) * hs;
				gy = cy + (gy - cy) * vs;
			}
			gxs[i] = gx;
			gys[i] = gy;
			dev += std::fabs(gx - x[i]) + std::fabs(gy - y[i]);
		}
		dev = dev / n / (b.r * s);
		double kk = k + (small * 0.3 + (b.wob > 0 ? 0.0 : 0.03)) * b.kmul * maxf(0.0, dev - (small > 0 ? 0.15 : 0.4) * b.freem);
		double heavy = minf(0.12, b.load / (b.r * b.r) * 0.01) * b.heavy;
		if (heavy > 0.0 && b.wob <= 0) {
			kk += heavy * maxf(0.0, dev - 0.22);
		}
		for (int i = 0; i < n; i++) {
			x[i] += (gxs[i] - x[i]) * kk;
			y[i] += (gys[i] - y[i]) * kk;
		}
	}
	double area = 0.0;
	double gg = 0.0;
	for (int i = 0; i < n; i++) {
		int j = (i + 1 == n) ? 0 : i + 1;
		int h = (i == 0) ? n - 1 : i - 1;
		area += x[i] * y[j] - x[j] * y[i];
		double gx = 0.5 * (y[j] - y[h]);
		double gy = 0.5 * (x[h] - x[j]);
		gg += gx * gx + gy * gy;
	}
	area *= 0.5;
	double lam = (b.A0 * s * s * b.af - area) / (gg != 0.0 ? gg : 1.0) * 0.5 * b.press;
	std::vector<double> ox(x, x + n), oy(y, y + n);
	// 물 압력 (game_core.gd 와 같은 식): 넓이 보정을 아래 점일수록 크게 [12-12]
	double hy = (b.row || b.lane) ? 0.0 : b.hydro;
	if (hy > 0.0) {
		double Rh = b.r * s;
		std::vector<double> wv(n);
		double gw = 0.0;
		for (int i = 0; i < n; i++) {
			int j = (i + 1 == n) ? 0 : i + 1;
			int h = (i == 0) ? n - 1 : i - 1;
			double w = maxf(0.05, 1.0 + hy * (y[i] - cy) / Rh);
			wv[i] = w;
			double gx = 0.5 * (y[j] - y[h]);
			double gy = 0.5 * (x[h] - x[j]);
			gw += w * (gx * gx + gy * gy);
		}
		lam = (b.A0 * s * s * b.af - area) / (gw != 0.0 ? gw : 1.0) * 0.5 * b.press;
		for (int i = 0; i < n; i++) {
			int j = (i + 1 == n) ? 0 : i + 1;
			int h = (i == 0) ? n - 1 : i - 1;
			x[i] += lam * wv[i] * 0.5 * (oy[j] - oy[h]);
			y[i] += lam * wv[i] * 0.5 * (ox[h] - ox[j]);
		}
	} else {
		for (int i = 0; i < n; i++) {
			int j = (i + 1 == n) ? 0 : i + 1;
			int h = (i == 0) ? n - 1 : i - 1;
			x[i] += lam * 0.5 * (oy[j] - oy[h]);
			y[i] += lam * 0.5 * (ox[h] - ox[j]);
		}
	}
	if (!(b.row || b.lane || b.age < 0.2)) {
		ox.assign(x, x + n);
		oy.assign(y, y + n);
		double R = b.r * s;
		double lo = R * 0.55;
		double hi = R * (b.wob > 0 ? 1.75 : 1.62);
		double LL = b.L * b.L * 0.09;
		for (int i = 0; i < n; i++) {
			int j = (i + 1 == n) ? 0 : i + 1;
			int h = (i == 0) ? n - 1 : i - 1;
			double lx = (ox[h] + ox[j]) / 2.0 - ox[i];
			double ly = (oy[h] + oy[j]) / 2.0 - oy[i];
			double sm = (lx * lx + ly * ly > LL) ? 0.25 : 0.1;
			x[i] += lx * sm;
			y[i] += ly * sm;
			double dx = x[i] - cx;
			double dy = y[i] - cy;
			double d = std::sqrt(dx * dx + dy * dy);
			if (d == 0.0) {
				d = 0.01;
			}
			double e = d < lo ? lo - d : (d > hi ? hi - d : 0.0);
			if (e != 0.0) {
				x[i] += dx / d * e * 0.6;
				y[i] += dy / d * e * 0.6;
			}
		}
	}
}

// game_core.gd walls
void walls(double *x, double *y, int n, const double *px, const double *py, const double *bvx, const double *bvy, WallIn &b, const World &w) {
	const double H = b.H;
	const double wr = b.wr;
	const double top_y = wr - (wr > 0.0 ? b.top_room : 0.0);
	const double floor_fr = wr > 0.0 ? b.floor_fric : 0.18;
	const double top_fr = wr > 0.0 ? floor_fr : 0.12;
	const double Hb = H - wr;
	const double chb = b.chamfer + wr * 1.4142;
	const double ma_b = MEM_A + wr;
	const double mb_b = MEM_B + wr;
	const size_t nbars = w.bars.size() / 5;
	const size_t npegs = w.pegs.size() / 3;
	for (int i = 0; i < n; i++) {
		if (y[i] > Hb) {
			y[i] = Hb;
			x[i] -= (x[i] - px[i]) * floor_fr;
			b.touch = true;
		} else if (y[i] < top_y) {
			y[i] = top_y;
			x[i] -= (x[i] - px[i]) * top_fr;
			b.touch = true;
		}
		double dl = chb - (x[i] + H - y[i]);
		if (dl > 0) {
			x[i] += dl / 2;
			y[i] -= dl / 2;
			b.touch = true;
		}
		double dr = chb - (W - x[i] + H - y[i]);
		if (dr > 0) {
			x[i] -= dr / 2;
			y[i] -= dr / 2;
			b.touch = true;
		}
		if (!b.row) {
			for (size_t q = 0; q < nbars; q++) {
				const double *wb = &w.bars[q * 5];
				double ax = wb[0];
				double ay = wb[1];
				double dx = wb[2] - ax;
				double dy = wb[3] - ay;
				double L2 = dx * dx + dy * dy;
				double R = wb[4] / 2.0 + wr;
				double t = ((x[i] - ax) * dx + (y[i] - ay) * dy) / L2;
				t = clampf(t, 0.0, 1.0);
				double qx = ax + dx * t;
				double qy = ay + dy * t;
				double ex = x[i] - qx;
				double ey = y[i] - qy;
				double d2 = ex * ex + ey * ey;
				double l = std::sqrt(L2);
				double lnx = -dy / l;
				double lny = dx / l;
				double s_now = (x[i] - ax) * lnx + (y[i] - ay) * lny;
				double s_was = (px[i] - ax) * lnx + (py[i] - ay) * lny;
				if (t > 0 && t < 1 && s_now * s_was < 0 && std::fabs(s_was) >= R * 0.5) {
					double sg = signf(s_was);
					x[i] = qx + lnx * sg * R;
					y[i] = qy + lny * sg * R;
					b.touch = true;
					continue;
				}
				if (d2 < R * R) {
					double d = std::sqrt(d2);
					double nx, ny;
					if (d < 0.001) {
						nx = lnx;
						ny = lny;
						if (s_was < 0 || (s_was == 0 && ny > 0)) {
							nx = -nx;
							ny = -ny;
						}
					} else {
						nx = ex / d;
						ny = ey / d;
					}
					x[i] = qx + nx * R;
					y[i] = qy + ny * R;
					b.touch = true;
					x[i] -= (x[i] - px[i]) * 0.015 * std::fabs(ny);
				}
			}
			for (size_t q = 0; q < npegs; q++) {
				const double *p = &w.pegs[q * 3];
				double ex = x[i] - p[0];
				double ey = y[i] - p[1];
				double d2 = ex * ex + ey * ey;
				double pr = p[2] + wr;
				if (d2 < pr * pr) {
					double d = std::sqrt(d2);
					if (d == 0.0) {
						d = 0.01;
					}
					double k = pr / d;
					x[i] = p[0] + ex * k;
					y[i] = p[1] + ey * k;
					b.touch = true;
					if (ey < 0) {
						double side = (b.cx == p[0]) ? ((b.id % 2) ? 1.0 : -1.0) : signf(b.cx - p[0]);
						x[i] += side * 0.35;
					}
				}
			}
			double dy2 = y[i] - b.sensor_y;
			if (dy2 > -mb_b && dy2 < mb_b) {
				int side = x[i] < W / 2 ? 0 : 1;
				double dx2 = side == 1 ? x[i] - W : x[i];
				double off = MEM_TRAVEL * b.gauge[side];
				double ma = ma_b - off;
				double sx = side == 1 ? dx2 - off : dx2 + off;
				double q2 = sx * sx / (ma_b * ma_b) + dy2 * dy2 / (mb_b * mb_b);
				if (q2 < 1) {
					double q = q2 > 0.0004 ? 1.0 / std::sqrt(q2) : 1.02;
					double ox = sx * q;
					double oy = dy2 * q;
					double depth = v2len(ox - sx, oy - dy2);
					x[i] += ox - sx;
					y[i] += oy - dy2;
					b.touch = true;
					y[i] -= (y[i] - py[i]) * 0.05;
					if (b.age > 0.8) {
						b.press[side] += depth;
					}
					double hit_sp = v2len(bvx[i], bvy[i]);
					if (hit_sp > 150) {
						b.gauge[side] = maxf(b.gauge[side], minf(0.22, hit_sp / 3500.0));
					}
				} else if (b.age > 0.8 && std::fabs(dx2) < ma + 1.5 && std::fabs(dy2) < mb_b * 0.85) {
					b.press[side] += 0.15;
				}
			}
		}
		if (b.entering) {
			continue;
		}
		if (x[i] < wr) {
			x[i] = wr;
			y[i] -= (y[i] - py[i]) * 0.06;
		} else if (x[i] > W - wr) {
			x[i] = W - wr;
			y[i] -= (y[i] - py[i]) * 0.06;
		}
	}
	if (!b.row && !b.lane && (nbars || npegs)) {
		double mx = 0.0, my = 0.0, qx0 = 0.0, qy0 = 0.0;
		for (int i = 0; i < n; i++) {
			mx += x[i];
			my += y[i];
			qx0 += px[i];
			qy0 += py[i];
		}
		mx /= n;
		my /= n;
		qx0 /= n;
		qy0 /= n;
		double core = b.r * b.s * 0.62;
		for (size_t q = 0; q < nbars; q++) {
			const double *wb = &w.bars[q * 5];
			double ax = wb[0];
			double ay = wb[1];
			double dx = wb[2] - ax;
			double dy = wb[3] - ay;
			double L2 = dx * dx + dy * dy;
			double R = wb[4] / 2.0 + core;
			double t = clampf(((mx - ax) * dx + (my - ay) * dy) / L2, 0.0, 1.0);
			double qx = ax + dx * t;
			double qy = ay + dy * t;
			double ex = mx - qx;
			double ey = my - qy;
			double d = std::sqrt(ex * ex + ey * ey);
			if (d >= R) {
				continue;
			}
			double l = std::sqrt(L2);
			double lnx = -dy / l;
			double lny = dx / l;
			double side = (qx0 - ax) * lnx + (qy0 - ay) * lny;
			double nx, ny;
			if (t > 0 && t < 1) {
				double sg = side != 0 ? signf(side) : (lny > 0 ? -1.0 : 1.0);
				nx = lnx * sg;
				ny = lny * sg;
			} else if (d > 0.01) {
				nx = ex / d;
				ny = ey / d;
			} else {
				nx = 0;
				ny = -1;
			}
			double along = (mx - qx) * nx + (my - qy) * ny;
			double sxx = nx * (R - along);
			double syy = ny * (R - along);
			for (int i = 0; i < n; i++) {
				x[i] = clampf(x[i] + sxx, 0, W);
				y[i] = clampf(y[i] + syy, 0, H);
			}
			mx += sxx;
			my += syy;
			b.touch = true;
		}
		for (size_t q = 0; q < npegs; q++) {
			const double *pg = &w.pegs[q * 3];
			double ex = mx - pg[0];
			double ey = my - pg[1];
			double d = std::sqrt(ex * ex + ey * ey);
			double R = pg[2] + core;
			if (d >= R) {
				continue;
			}
			double nx = d > 0.01 ? ex / d : 0.0;
			double ny = d > 0.01 ? ey / d : -1.0;
			if (d < pg[2] * 0.5) {
				double ox = qx0 - pg[0];
				double oy = qy0 - pg[1];
				double od = std::sqrt(ox * ox + oy * oy);
				if (od > 0.01) {
					nx = ox / od;
					ny = oy / od;
				}
			}
			double sxx = nx * (R - d);
			double syy = ny * (R - d);
			for (int i = 0; i < n; i++) {
				x[i] = clampf(x[i] + sxx, 0, W);
				y[i] = clampf(y[i] + syy, 0, H);
			}
			mx += sxx;
			my += syy;
			b.touch = true;
		}
	}
}

// game_core.gd points_into(A, B, true) 한 방향
struct Pen {
	double *x;
	double *y;
	const double *px;
	const double *py;
	int n;
	double w, cx, cy, x0, x1, y0, y1;
	bool launch, launch_up, row, rest;
	bool touch = false, hit = false;
};

bool points_into(Pen &A, Pen &B) {
	const int n = A.n;
	const int m = B.n;
	double *ax = A.x;
	double *ay = A.y;
	double *bx = B.x;
	double *by = B.y;
	bool row_shove = (A.launch && B.row) || (B.launch && A.row);
	double wp = A.w * ((A.launch && B.row) ? (A.launch_up ? 0.2 : 0.03) : 1.0);
	double we = B.w * ((B.launch && A.row) ? (B.launch_up ? 0.2 : 0.03) : 1.0);
	if (A.rest) {
		wp = 0.0;
	}
	if (B.rest) {
		we = 0.0;
	}
	if (wp == 0.0 && we == 0.0) {
		return false;
	}
	double grip = (A.row != B.row) ? ((A.launch_up || B.launch_up) ? 0.14 : 0.005) : 0.11;
	bool hit = false;
	const double *apx = A.px;
	const double *apy = A.py;
	const double *bpx = B.px;
	const double *bpy = B.py;
	for (int i = 0; i < n; i++) {
		double X = ax[i];
		double Y = ay[i];
		if (X < B.x0 || X > B.x1 || Y < B.y0 || Y > B.y1) {
			continue;
		}
		bool inside = false;
		int k = m - 1;
		for (int j = 0; j < m; j++) {
			if ((by[j] > Y) != (by[k] > Y) && X < (bx[k] - bx[j]) * (Y - by[j]) / (by[k] - by[j]) + bx[j]) {
				inside = !inside;
			}
			k = j;
		}
		if (!inside) {
			continue;
		}
		hit = true;
		A.touch = true;
		B.touch = true;
		if (!row_shove || A.launch_up || B.launch_up) {
			A.hit = true;
			B.hit = true;
		}
		double best_d = 1e12;
		int be = 0;
		double bt = 0.0;
		double qx = 0.0;
		double qy = 0.0;
		for (int j = 0; j < m; j++) {
			int kk = (j + 1 == m) ? 0 : j + 1;
			double ex = bx[kk] - bx[j];
			double ey = by[kk] - by[j];
			double den = ex * ex + ey * ey;
			double t = ((X - bx[j]) * ex + (Y - by[j]) * ey) / (den != 0.0 ? den : 1e-9);
			t = clampf(t, 0.0, 1.0);
			double cx = bx[j] + ex * t;
			double cy = by[j] + ey * t;
			double dd = (cx - X) * (cx - X) + (cy - Y) * (cy - Y);
			if (dd < best_d) {
				best_d = dd;
				be = j;
				bt = t;
				qx = cx;
				qy = cy;
			}
		}
		int k2 = (be + 1 == m) ? 0 : be + 1;
		double u = 1.0 - bt;
		double v = bt;
		double dx = qx - X;
		double dy = qy - Y;
		double dep = std::sqrt(best_d);
		if (dep > 7) {
			double ox = X - B.cx;
			double oy = Y - B.cy;
			double ol = std::sqrt(ox * ox + oy * oy);
			if (ol == 0.0) {
				ol = 1.0;
			}
			dx = ox / ol * dep;
			dy = oy / ol * dep;
		}
		double lam = 1.0 / (wp + we * (u * u + v * v));
		ax[i] += dx * wp * lam;
		ay[i] += dy * wp * lam;
		int ip = (i + 1 == n) ? 0 : i + 1;
		int im = (i == 0) ? n - 1 : i - 1;
		double sp = 0.4 * wp * lam;
		ax[ip] += dx * sp;
		ay[ip] += dy * sp;
		ax[im] += dx * sp;
		ay[im] += dy * sp;
		bx[be] -= dx * u * we * lam;
		by[be] -= dy * u * we * lam;
		bx[k2] -= dx * v * we * lam;
		by[k2] -= dy * v * we * lam;
		if (dep > 1e-5) {
			double tx = -dy / dep;
			double ty = dx / dep;
			double rx = (ax[i] - apx[i]) - u * (bx[be] - bpx[be]) - v * (bx[k2] - bpx[k2]);
			double ry = (ay[i] - apy[i]) - u * (by[be] - bpy[be]) - v * (by[k2] - bpy[k2]);
			double f = (rx * tx + ry * ty) * grip * lam;
			ax[i] -= tx * f * wp;
			ay[i] -= ty * f * wp;
			bx[be] += tx * f * u * we;
			by[be] += ty * f * u * we;
			bx[k2] += tx * f * v * we;
			by[k2] += ty * f * v * we;
		}
	}
	return hit;
}

bool center_inside(double X, double Y, const double *bx, const double *by, int m, double x0, double x1, double y0, double y1) {
	if (X < x0 || X > x1 || Y < y0 || Y > y1) {
		return false;
	}
	bool inside = false;
	int k = m - 1;
	for (int j = 0; j < m; j++) {
		if ((by[j] > Y) != (by[k] > Y) && X < (bx[k] - bx[j]) * (Y - by[j]) / (by[k] - by[j]) + bx[j]) {
			inside = !inside;
		}
		k = j;
	}
	return inside;
}

} // namespace

void MolPhys::_bind_methods() {
	ClassDB::bind_method(D_METHOD("version"), &MolPhys::version);
	ClassDB::bind_method(D_METHOD("set_obstacles", "bars", "pegs"), &MolPhys::set_obstacles);
	ClassDB::bind_method(D_METHOD("body_step", "x", "y", "px", "py", "vx", "vy", "rx", "ry", "sx", "sy", "p", "flags"), &MolPhys::body_step);
	ClassDB::bind_method(D_METHOD("walls", "x", "y", "px", "py", "vx", "vy", "p", "flags"), &MolPhys::walls);
	ClassDB::bind_method(D_METHOD("bounds", "x", "y"), &MolPhys::bounds);
	ClassDB::bind_method(D_METHOD("pair_into", "ax", "ay", "apx", "apy", "bx", "by", "bpx", "bpy", "p", "flags"), &MolPhys::pair_into);
	ClassDB::bind_method(D_METHOD("pair_push", "ax", "ay", "bx", "by", "p", "flags"), &MolPhys::pair_push);
	ClassDB::bind_method(D_METHOD("vel_a", "x", "y", "px", "py", "vx", "vy", "h", "cx", "cy", "visc"), &MolPhys::vel_a);
	ClassDB::bind_method(D_METHOD("vel_b", "vx", "vy", "mx", "my", "mx_out", "my_out", "jg", "vmax"), &MolPhys::vel_b);
	ClassDB::bind_method(D_METHOD("outline", "x", "y", "g"), &MolPhys::outline);
	ClassDB::bind_method(D_METHOD("bead_open", "pts", "info", "prm"), &MolPhys::bead_open);
	ClassDB::bind_method(D_METHOD("bead_shapes", "last", "gp"), &MolPhys::bead_shapes);
	ClassDB::bind_method(D_METHOD("bead_near", "limit"), &MolPhys::bead_near);
	ClassDB::bind_method(D_METHOD("bead_get", "i"), &MolPhys::bead_get);
	ClassDB::bind_method(D_METHOD("bead_put", "i", "x", "y", "px", "py", "rest"), &MolPhys::bead_put);
	ClassDB::bind_method(D_METHOD("bead_contacts", "last", "skip"), &MolPhys::bead_contacts);
	ClassDB::bind_method(D_METHOD("bead_speed", "gp", "visc"), &MolPhys::bead_speed);
	ClassDB::bind_method(D_METHOD("separate_rings", "points", "gap", "weight", "step", "outside", "fit"), &MolPhys::separate_rings);
	ClassDB::bind_method(D_METHOD("bead_close", "out"), &MolPhys::bead_close);
	ClassDB::bind_method(D_METHOD("light_uv", "pts"), &MolPhys::light_uv);
	ClassDB::bind_method(D_METHOD("bead_pair", "ax", "ay", "apx", "apy", "bx", "by", "bpx", "bpy", "p"), &MolPhys::bead_pair);
}

String MolPhys::version() const {
	return "molphys 2";
}

void MolPhys::set_obstacles(const Array &p_bars, const Array &p_pegs) {
	bars.clear();
	pegs.clear();
	for (int64_t i = 0; i < p_bars.size(); i++) {
		Array w = p_bars[i];
		for (int k = 0; k < 5; k++) {
			bars.push_back((double)w[k]);
		}
	}
	for (int64_t i = 0; i < p_pegs.size(); i++) {
		Array p = p_pegs[i];
		for (int k = 0; k < 3; k++) {
			pegs.push_back((double)p[k]);
		}
	}
}

// p: 0 h, 1 gx, 2 gy, 3 damp, 4 s, 5 L, 6 r, 7 sq, 8 ga, 9 gb, 10 wob, 11 load, 12 A0, 13 af, 14 age, 15 id,
//    16 chamfer, 17 sensor_y, 18 gauge0, 19 gauge1, 20 press0, 21 press1, 22 shape_k, 23 shape_free, 24 pressure (physics.json — 없으면 1), 25 flat × 숫자 퍼짐(없으면 0)
// flags: 1 row, 2 lane, 4 sel, 8 entering
// 돌려줌: [x, y, px, py, vx, vy, cx, cy, touch, gauge0, gauge1, press0, press1]
Array MolPhys::body_step(const PackedFloat64Array &x, const PackedFloat64Array &y, const PackedFloat64Array &px, const PackedFloat64Array &py,
		const PackedFloat64Array &vx, const PackedFloat64Array &vy, const PackedFloat64Array &rx, const PackedFloat64Array &ry,
		const PackedFloat64Array &sx, const PackedFloat64Array &sy, const PackedFloat64Array &p, int flags) {
	const double *P = p.ptr();
	Pts xy(x, y);
	PackedFloat64Array opx = px, opy = py, ovx = vx, ovy = vy;
	double *PX = opx.ptrw();
	double *PY = opy.ptrw();
	double *VX = ovx.ptrw();
	double *VY = ovy.ptrw();
	const int n = xy.n;
	const double h = P[0], gx = P[1], gy = P[2], damp = P[3];
	for (int i = 0; i < n; i++) {
		VY[i] += gy;
		VX[i] += gx;
		VX[i] *= damp;
		VY[i] *= damp;
		PX[i] = xy.X[i];
		PY[i] = xy.Y[i];
		xy.X[i] += VX[i] * h;
		xy.Y[i] += VY[i] * h;
	}
	Shape sh;
	sh.s = P[4];
	sh.L = P[5];
	sh.r = P[6];
	sh.sq = P[7];
	sh.ga = P[8];
	sh.gb = P[9];
	sh.wob = P[10];
	sh.load = P[11];
	sh.A0 = P[12];
	sh.af = P[13];
	sh.age = P[14];
	sh.kmul = p.size() > 22 ? P[22] : 1.0;
	sh.freem = p.size() > 23 ? P[23] : 1.0;
	sh.flat = p.size() > 25 ? P[25] : 0.0;
	sh.press = p.size() > 24 ? P[24] : 1.0;
	sh.ten = p.size() > 26 ? P[26] : 1.0;
	sh.heavy = p.size() > 27 ? P[27] : 1.0;
	sh.hydro = p.size() > 28 ? P[28] : 0.0;
	sh.row = flags & 1;
	sh.lane = flags & 2;
	sh.is_sel = flags & 4;
	double cx = 0.0, cy = 0.0;
	internal_constraints(xy.X, xy.Y, n, rx.ptr(), ry.ptr(), sx.ptr(), sy.ptr(), sh, cx, cy);
	WallIn wi;
	wi.cx = cx;
	wi.r = sh.r;
	wi.s = sh.s;
	wi.age = sh.age;
	wi.id = (int64_t)P[15];
	wi.chamfer = P[16];
	wi.sensor_y = P[17];
	if (p.size() > 29) wi.H = P[29];
	wi.gauge[0] = P[18];
	wi.gauge[1] = P[19];
	wi.press[0] = P[20];
	wi.press[1] = P[21];
	wi.row = sh.row;
	wi.lane = sh.lane;
	wi.entering = flags & 8;
	wi.touch = false;
	World wd{ bars, pegs };
	::walls(xy.X, xy.Y, n, PX, PY, VX, VY, wi, wd);
	Array out;
	out.resize(13);
	out[0] = xy.x;
	out[1] = xy.y;
	out[2] = opx;
	out[3] = opy;
	out[4] = ovx;
	out[5] = ovy;
	out[6] = cx;
	out[7] = cy;
	out[8] = wi.touch;
	out[9] = wi.gauge[0];
	out[10] = wi.gauge[1];
	out[11] = wi.press[0];
	out[12] = wi.press[1];
	return out;
}

// p: 0 cx, 1 r, 2 s, 3 age, 4 id, 5 chamfer, 6 sensor_y, 7 gauge0, 8 gauge1, 9 press0, 10 press1 · flags: 1 row, 2 lane, 8 entering
// 돌려줌: [x, y, touch, gauge0, gauge1, press0, press1]
Array MolPhys::walls(const PackedFloat64Array &x, const PackedFloat64Array &y, const PackedFloat64Array &px, const PackedFloat64Array &py,
		const PackedFloat64Array &vx, const PackedFloat64Array &vy, const PackedFloat64Array &p, int flags) {
	const double *P = p.ptr();
	Pts xy(x, y);
	WallIn wi;
	wi.cx = P[0];
	wi.r = P[1];
	wi.s = P[2];
	wi.age = P[3];
	wi.id = (int64_t)P[4];
	wi.chamfer = P[5];
	wi.sensor_y = P[6];
	if (p.size() > 11) wi.H = P[11];
	if (p.size() > 14) {      // 구슬 고리 물리 [2026-12-16]
		wi.wr = P[12];
		wi.top_room = P[13];
		wi.floor_fric = P[14];
	}
	wi.gauge[0] = P[7];
	wi.gauge[1] = P[8];
	wi.press[0] = P[9];
	wi.press[1] = P[10];
	wi.row = flags & 1;
	wi.lane = flags & 2;
	wi.entering = flags & 8;
	wi.touch = false;
	World wd{ bars, pegs };
	::walls(xy.X, xy.Y, xy.n, px.ptr(), py.ptr(), vx.ptr(), vy.ptr(), wi, wd);
	Array out;
	out.resize(7);
	out[0] = xy.x;
	out[1] = xy.y;
	out[2] = wi.touch;
	out[3] = wi.gauge[0];
	out[4] = wi.gauge[1];
	out[5] = wi.press[0];
	out[6] = wi.press[1];
	return out;
}

PackedFloat64Array MolPhys::bounds(const PackedFloat64Array &x, const PackedFloat64Array &y) const {
	double a = 1e9, c = -1e9, d = 1e9, e = -1e9;
	const double *X = x.ptr();
	const double *Y = y.ptr();
	const int64_t n = x.size();
	for (int64_t i = 0; i < n; i++) {
		double xi = X[i];
		double yi = Y[i];
		if (xi < a) a = xi;
		if (xi > c) c = xi;
		if (yi < d) d = yi;
		if (yi > e) e = yi;
	}
	PackedFloat64Array out;
	out.resize(4);
	double *O = out.ptrw();
	O[0] = a;
	O[1] = c;
	O[2] = d;
	O[3] = e;
	return out;
}

// p: A 0 w, 1 cx, 2 cy, 3 x0, 4 x1, 5 y0, 6 y1 · B 7 w, 8 cx, 9 cy, 10 x0, 11 x1, 12 y0, 13 y1
// flags: A 1 launch, 2 launch_up, 4 row, 8 rest · B 16, 32, 64, 128
// 돌려줌: [ax, ay, bx, by, h1, h2, 닿음 비트(1 A.touch · 2 B.touch · 4 A.hit · 8 B.hit)]
Array MolPhys::pair_into(const PackedFloat64Array &ax, const PackedFloat64Array &ay, const PackedFloat64Array &apx, const PackedFloat64Array &apy,
		const PackedFloat64Array &bx, const PackedFloat64Array &by, const PackedFloat64Array &bpx, const PackedFloat64Array &bpy,
		const PackedFloat64Array &p, int flags) const {
	const double *P = p.ptr();
	Pts a(ax, ay);
	Pts b(bx, by);
	Pen A, B;
	A.x = a.X; A.y = a.Y; A.px = apx.ptr(); A.py = apy.ptr(); A.n = a.n;
	A.w = P[0]; A.cx = P[1]; A.cy = P[2]; A.x0 = P[3]; A.x1 = P[4]; A.y0 = P[5]; A.y1 = P[6];
	A.launch = flags & 1; A.launch_up = flags & 2; A.row = flags & 4; A.rest = flags & 8;
	B.x = b.X; B.y = b.Y; B.px = bpx.ptr(); B.py = bpy.ptr(); B.n = b.n;
	B.w = P[7]; B.cx = P[8]; B.cy = P[9]; B.x0 = P[10]; B.x1 = P[11]; B.y0 = P[12]; B.y1 = P[13];
	B.launch = flags & 16; B.launch_up = flags & 32; B.row = flags & 64; B.rest = flags & 128;
	bool h1 = points_into(A, B);
	bool h2 = points_into(B, A);
	int64_t bits = (A.touch ? 1 : 0) | (B.touch ? 2 : 0) | (A.hit ? 4 : 0) | (B.hit ? 8 : 0);
	Array out;
	out.resize(7);
	out[0] = a.x;
	out[1] = a.y;
	out[2] = b.x;
	out[3] = b.y;
	out[4] = h1;
	out[5] = h2;
	out[6] = bits;
	return out;
}

// game_core.gd collide 의 겹침 밀어내기 (중심선 따라)
// p: A 0 cx, 1 cy, 2 r, 3 s · B 4 cx, 5 cy, 6 r, 7 s · 8..11 A x0 x1 y0 y1 · 12..15 B x0 x1 y0 y1
// flags: 1 A.row, 2 A.rest, 4 B.row, 8 B.rest · 돌려줌: 밀었으면 [ax, ay, bx, by], 아니면 빈 배열
Array MolPhys::pair_push(const PackedFloat64Array &ax, const PackedFloat64Array &ay, const PackedFloat64Array &bx, const PackedFloat64Array &by,
		const PackedFloat64Array &p, int flags) const {
	const double *P = p.ptr();
	const double acx = P[0], acy = P[1], ar = P[2], as = P[3];
	const double bcx = P[4], bcy = P[5], br = P[6], bs = P[7];
	const bool arow = flags & 1, arest = flags & 2, brow = flags & 4, brest = flags & 8;
	double dx = bcx - acx;
	double dy = bcy - acy;
	double d = std::sqrt(dx * dx + dy * dy);
	if (d == 0.0) {
		d = 0.01;
	}
	double lim = 0.42 * maxf(ar * as, br * bs);
	const bool a_big = ar >= br;
	const double big_r = a_big ? ar : br, big_s = a_big ? as : bs;
	const double small_r = a_big ? br : ar, small_s = a_big ? bs : as;
	double deep = lim;
	if (d < big_r * big_s && !(arow || brow)) {
		bool ins;
		if (a_big) {
			ins = center_inside(bcx, bcy, ax.ptr(), ay.ptr(), (int)ax.size(), P[8], P[9], P[10], P[11]);
		} else {
			ins = center_inside(acx, acy, bx.ptr(), by.ptr(), (int)bx.size(), P[12], P[13], P[14], P[15]);
		}
		if (ins) {
			deep = big_r * big_s + small_r * small_s * 0.5;
			if (d < 0.5) {
				dy = a_big ? 1.0 : -1.0;     // b 가 작은 쪽이면 1
				dx = 0.0;
				d = 1.0;
			}
		}
	}
	Array out;
	if (d < deep) {
		double push = (deep - d) * (deep == lim ? 0.25 : 0.18);
		double ma = ar * ar;
		double mb = br * br;
		double fa = mb / (ma + mb);
		double fb = ma / (ma + mb);
		if (arest) {
			fa = 0.0;
			fb = 1.0;
		} else if (brest) {
			fb = 0.0;
			fa = 1.0;
		}
		double ux = dx / d * push;
		double uy = dy / d * push;
		Pts a(ax, ay);
		Pts b(bx, by);
		for (int k = 0; k < a.n; k++) {
			a.X[k] -= ux * fa;
			a.Y[k] -= uy * fa;
		}
		for (int k = 0; k < b.n; k++) {
			b.X[k] += ux * fb;
			b.Y[k] += uy * fb;
		}
		out.resize(4);
		out[0] = a.x;
		out[1] = a.y;
		out[2] = b.x;
		out[3] = b.y;
	}
	return out;
}

// substep 끝 속도 정리 앞부분 · 돌려줌: [x, y, vx, vy, mx, my]
Array MolPhys::vel_a(const PackedFloat64Array &x, const PackedFloat64Array &y, const PackedFloat64Array &px, const PackedFloat64Array &py,
		const PackedFloat64Array &vx, const PackedFloat64Array &vy, double h, double cx, double cy, double visc) const {
	Pts xy(x, y);
	PackedFloat64Array ovx = vx, ovy = vy;
	double *VX = ovx.ptrw();
	double *VY = ovy.ptrw();
	const double *PX = px.ptr();
	const double *PY = py.ptr();
	const int n = xy.n;
	double mx = 0.0;
	double my = 0.0;
	for (int i = 0; i < n; i++) {
		double ux = (xy.X[i] - PX[i]) / h;
		double uy = (xy.Y[i] - PY[i]) / h;
		if (std::isnan(ux) || std::isnan(uy)) {
			ux = 0;
			uy = 0;
			xy.X[i] = cx;
			xy.Y[i] = cy;
		}
		VX[i] = ux;
		VY[i] = uy;
		mx += ux;
		my += uy;
	}
	mx /= n;
	my /= n;
	std::vector<double> ox(VX, VX + n), oy(VY, VY + n);
	for (int i = 0; i < n; i++) {
		int j = (i + 1 == n) ? 0 : i + 1;
		int k = (i == 0) ? n - 1 : i - 1;
		VX[i] = ox[i] + visc * ((ox[k] + ox[j]) / 2 - ox[i]);
		VY[i] = oy[i] + visc * ((oy[k] + oy[j]) / 2 - oy[i]);
	}
	Array out;
	out.resize(6);
	out[0] = xy.x;
	out[1] = xy.y;
	out[2] = ovx;
	out[3] = ovy;
	out[4] = mx;
	out[5] = my;
	return out;
}

// substep 끝 속도 정리 뒷부분 (흔들림 줄이기 + 최고 속도) · 돌려줌: [vx, vy]
Array MolPhys::vel_b(const PackedFloat64Array &vx, const PackedFloat64Array &vy, double mx, double my, double mx_out, double my_out,
		double jg, double vmax) const {
	PackedFloat64Array ovx = vx, ovy = vy;
	double *VX = ovx.ptrw();
	double *VY = ovy.ptrw();
	const int64_t n = ovx.size();
	for (int64_t i = 0; i < n; i++) {
		double wx = mx_out + (VX[i] - mx) * jg;
		double wy = my_out + (VY[i] - my) * jg;
		double sp = wx * wx + wy * wy;
		if (sp > vmax * vmax) {
			double f = vmax / std::sqrt(sp);
			wx *= f;
			wy *= f;
		}
		VX[i] = wx;
		VY[i] = wy;
	}
	Array out;
	out.resize(2);
	out[0] = ovx;
	out[1] = ovy;
	return out;
}

// ───── 구슬 고리 물리 (scripts/bead_phys.gd, 무한 모드) [2026-12-16 막 던질 때 끊김] ─────
// 식·순서가 bead_phys.gd 와 한 줄씩 같아요(결과 비트까지 같음). bead_phys.gd 를 바꾸면 여기도 같이 바꿔야 해요.

namespace godot {

// bead_phys.gd _shape + _walls_light 의 값
struct BeadP {
	double skin, skin_out, press, fold_at, fold_k, W, H, chamfer, top_room, near, pop, fric, deep_k, floor_fric, sensor_y, wake;
};

// bead_phys.gd _shape: 껍질(이웃 거리) → 넓이 압력 → 접힌 곳 펴기 → 둘레 고르기
static void bead_shape1(double *x, double *y, int n, double L, double A, double R, double age, double sm, const BeadP &q, std::vector<double> &ox, std::vector<double> &oy,
		double &out_cx, double &out_cy) {
	for (int i = 0; i < n; i++) {
		int j = (i + 1 == n) ? 0 : i + 1;
		double dx = x[j] - x[i];
		double dy = y[j] - y[i];
		double d = std::sqrt(dx * dx + dy * dy);
		if (d < 1e-6) {
			d = 1e-6;
		}
		double c = (d - L) / d * 0.5 * (d > L ? q.skin_out : q.skin);
		x[i] += dx * c;
		y[i] += dy * c;
		x[j] -= dx * c;
		y[j] -= dy * c;
	}
	double area = 0.0;
	double gg = 0.0;
	for (int i = 0; i < n; i++) {
		int j = (i + 1 == n) ? 0 : i + 1;
		int k = (i == 0) ? n - 1 : i - 1;
		area += x[i] * y[j] - x[j] * y[i];
		double gx = 0.5 * (y[j] - y[k]);
		double gy = 0.5 * (x[k] - x[j]);
		gg += gx * gx + gy * gy;
	}
	area *= 0.5;
	double lam = (A - area) / (gg != 0.0 ? gg : 1.0) * q.press;
	ox.assign(x, x + n);
	oy.assign(y, y + n);
	for (int i = 0; i < n; i++) {
		int j = (i + 1 == n) ? 0 : i + 1;
		int k = (i == 0) ? n - 1 : i - 1;
		x[i] += lam * 0.5 * (oy[j] - oy[k]);
		y[i] += lam * 0.5 * (ox[k] - ox[j]);
	}
	double cx = 0.0, cy = 0.0;
	for (int i = 0; i < n; i++) {
		cx += x[i];
		cy += y[i];
	}
	cx /= n;
	cy /= n;
	if (q.fold_k > 0.0) { // 뾰족하게 접힌 곳만 펴요 [2026-12-17]
		for (int i = 0; i < n; i++) {
			int j = (i + 1 == n) ? 0 : i + 1;
			int k = (i == 0) ? n - 1 : i - 1;
			double mx = (x[k] + x[j]) * 0.5 - x[i];
			double my = (y[k] + y[j]) * 0.5 - y[i];
			double bend = std::sqrt(mx * mx + my * my) / L - q.fold_at;
			if (bend > 0.0) {
				double f = minf(0.4, bend * q.fold_k);
				mx *= f;
				my *= f;
				x[i] += mx;
				y[i] += my;
				x[k] -= mx * 0.5;
				y[k] -= my * 0.5;
				x[j] -= mx * 0.5;
				y[j] -= my * 0.5;
			}
		}
	}
	if (age > 0.1) {
		ox.assign(x, x + n);
		oy.assign(y, y + n);
		const double lo = R * 0.4;
		const double hi = R * 2.0;
		for (int i = 0; i < n; i++) {
			int j = (i + 1 == n) ? 0 : i + 1;
			int k = (i == 0) ? n - 1 : i - 1;
			x[i] += ((ox[k] + ox[j]) * 0.5 - ox[i]) * sm;
			y[i] += ((oy[k] + oy[j]) * 0.5 - oy[i]) * sm;
			double ex = x[i] - cx;
			double ey = y[i] - cy;
			double d = std::sqrt(ex * ex + ey * ey);
			if (d < 0.01) {
				d = 0.01;
			}
			double e = d < lo ? lo - d : (d > hi ? hi - d : 0.0);
			if (e != 0.0) {
				x[i] += ex / d * e * 0.5;
				y[i] += ey / d * e * 0.5;
			}
		}
	}
	out_cx = cx;
	out_cy = cy;
}

// bead_phys.gd _walls_light
static bool bead_walls1(double *x, double *y, int n, double r, bool entering, const BeadP &q) {
	bool touch = false;
	const double s2 = std::sqrt(2.0);
	for (int i = 0; i < n; i++) {
		if (y[i] > q.H - r) {
			y[i] = q.H - r;
			touch = true;
		}
		double dl = q.chamfer - (x[i] + q.H - y[i]) + r * s2;
		if (dl > 0) {
			x[i] += dl / 2;
			y[i] -= dl / 2;
			touch = true;
		}
		double dr = q.chamfer - (q.W - x[i] + q.H - y[i]) + r * s2;
		if (dr > 0) {
			x[i] -= dr / 2;
			y[i] -= dr / 2;
			touch = true;
		}
		if (y[i] < r - q.top_room) {
			y[i] = r - q.top_room;
		}
		if (!entering) {
			if (x[i] < r) {
				x[i] = r;
			} else if (x[i] > q.W - r) {
				x[i] = q.W - r;
			}
		}
	}
	return touch;
}

// 구슬 쌍 밀어내기 한 번 (bead_phys.gd _pair 의 식). 0 안 닿음 · 1 가까이만 · 2 밀어냄
struct BeadIn {
	double ra, rb, fa, fb, near, pop_max, fric, acx, acy, bcx, bcy;
	const double *abox;   // x0 x1 y0 y1
	const double *bbox;
};

static int bead_push(double *ax, double *ay, double *apx, double *apy, int n, double *bx, double *by, double *bpx, double *bpy, int m,
		const BeadIn &q, std::vector<int> &jl) {
	const double fa = q.fa, fb = q.fb, pop_max = q.pop_max, fric = q.fric;
	const double dmin = q.ra + q.rb;
	const double d2min = dmin * dmin;
	const double dn = dmin * q.near;
	const double d2n = dn * dn;
	const double ax0 = q.abox[0] - dn, ax1 = q.abox[1] + dn, ay0 = q.abox[2] - dn, ay1 = q.abox[3] + dn;
	const double x0 = q.bbox[0] - dn, x1 = q.bbox[1] + dn, y0 = q.bbox[2] - dn, y1 = q.bbox[3] + dn;
	jl.clear();
	for (int j = 0; j < m; j++) {
		if (bx[j] >= ax0 && bx[j] <= ax1 && by[j] >= ay0 && by[j] <= ay1) {
			jl.push_back(j);
		}
	}
	int hit = 0;
	if (jl.empty()) {
		return hit;
	}
	for (int i = 0; i < n; i++) {
		double X = ax[i];
		double Y = ay[i];
		if (X < x0 || X > x1 || Y < y0 || Y > y1) {
			continue;
		}
		for (int j : jl) {
			double dx = X - bx[j];
			double dy = Y - by[j];
			double d2 = dx * dx + dy * dy;
			if (d2 >= d2min) {
				if (d2 < d2n && hit == 0) {
					hit = 1;
				}
				continue;
			}
			hit = 2;
			double d = std::sqrt(d2);
			double nx, ny;
			if (d < 1e-4) {
				nx = q.acx - q.bcx;
				ny = q.acy - q.bcy;
				double l = std::sqrt(nx * nx + ny * ny);
				if (l < 1e-4) {
					nx = 0.0;
					ny = -1.0;
				} else {
					nx /= l;
					ny /= l;
				}
				d = 0.0;
			} else {
				nx = dx / d;
				ny = dy / d;
			}
			double pen = dmin - d;
			ax[i] += nx * pen * fa;
			ay[i] += ny * pen * fa;
			bx[j] -= nx * pen * fb;
			by[j] -= ny * pen * fb;
			if (pen > pop_max) {      // 깊은 겹침: 넘친 만큼은 이전 자리도 같이 옮겨 속도가 안 생기게
				double ex = pen - pop_max;
				apx[i] += nx * ex * fa;
				apy[i] += ny * ex * fa;
				bpx[j] -= nx * ex * fb;
				bpy[j] -= ny * ex * fb;
			}
			if (fric > 0.0) {
				double rx = (ax[i] - apx[i]) - (bx[j] - bpx[j]);
				double ry = (ay[i] - apy[i]) - (by[j] - bpy[j]);
				double tn = rx * -ny + ry * nx;
				double f = tn * fric;
				ax[i] -= -ny * f * fa;
				ay[i] -= nx * f * fa;
				bx[j] += -ny * f * fb;
				by[j] += nx * f * fb;
			}
			X = ax[i];
			Y = ay[i];
		}
	}
	return hit;
}

// 한 쌍만 (판 위 숫자 ↔ 대기줄, bead_phys.gd _pair)
// p: 0 ra, 1 rb, 2 fa, 3 fb, 4 near, 5 pop_max, 6 fric, 7 a.cx, 8 a.cy, 9 b.cx, 10 b.cy, 11..14 a x0 x1 y0 y1, 15..18 b x0 x1 y0 y1
// 돌려줌: 안 밀었으면 [0 또는 1], 밀었으면 [2, ax, ay, apx, apy, bx, by, bpx, bpy]
Array MolPhys::bead_pair(const PackedFloat64Array &pax, const PackedFloat64Array &pay, const PackedFloat64Array &papx, const PackedFloat64Array &papy,
		const PackedFloat64Array &pbx, const PackedFloat64Array &pby, const PackedFloat64Array &pbpx, const PackedFloat64Array &pbpy,
		const PackedFloat64Array &p) const {
	const double *P = p.ptr();
	PackedFloat64Array v[8] = { pax, pay, papx, papy, pbx, pby, pbpx, pbpy };
	double *d[8];
	for (int q = 0; q < 8; q++) {
		d[q] = v[q].ptrw();
	}
	BeadIn in{ P[0], P[1], P[2], P[3], P[4], P[5], P[6], P[7], P[8], P[9], P[10], P + 11, P + 15 };
	std::vector<int> jl;
	int hit = bead_push(d[0], d[1], d[2], d[3], (int)pax.size(), d[4], d[5], d[6], d[7], (int)pbx.size(), in, jl);
	Array out;
	out.resize(hit < 2 ? 1 : 9);
	out[0] = hit;
	if (hit == 2) {
		for (int q = 0; q < 8; q++) {
			out[q + 1] = v[q];
		}
	}
	return out;
}

// ── bead_phys.gd _solve_nat: 판 위 숫자를 서브스텝마다 한 번만 올려 두고(bead_open) 모양·벽(bead_shapes) → 모든 쌍의 부딪힘(bead_contacts)을
// 되풀이한 뒤 한 번에 돌려줘요(bead_close). 쌍마다 GDScript 와 주고받던 값이 계산보다 비쌌어요 [2026-12-17 버벅임]
// pts: 숫자마다 x, y, px, py, vx, vy
// info: 숫자마다 19개 — 0 구슬 반지름 1 L 2 목표 넓이 3 R 4 age 5 smooth 6 밀리는 몫(w × punch) 7 w 8 깃발(1 rest 2 launch 4 launch_up 8 entering)
//       9 빠르기 10 r×s 11 r 12 load 13 id 14 같은 숫자 번호(−1 돌, 1000 ×2 별) 15 s 16·17 이번에 더할 속도 18 옆으로 옮길 거리(_slide)
// prm: 0 skin 1 skin_out 2 press 3 fold_at 4 fold_k 5 W 6 H 7 chamfer 8 top_room 9 near 10 pop_max 11 fric 12 deep_k 13 floor_fric 14 sensor_y 15 WAKE_SPD 16 damp 17 h
static const int BK = 19;
static BeadP bead_prm(const std::vector<double> &p) {
	return BeadP{ p[0], p[1], p[2], p[3], p[4], p[5], p[6], p[7], p[8], p[9], p[10], p[11], p[12], p[13], p[14], p[15] };
}

void MolPhys::bead_open(const Array &pts, const PackedFloat64Array &info, const PackedFloat64Array &prm) {
	bd_info.assign(info.ptr(), info.ptr() + info.size());
	bd_prm.assign(prm.ptr(), prm.ptr() + prm.size());
	bd_n = (int)(info.size() / BK);
	if ((int)bd.size() < bd_n) {
		bd.resize(bd_n);
	}
	for (int i = 0; i < bd_n; i++) {
		Body &o = bd[i];
		for (int q = 0; q < 6; q++) {
			const PackedFloat64Array a = pts[i * 6 + q];
			o.v[q].assign(a.ptr(), a.ptr() + a.size());
		}
		o.bits = 0;
		o.load = 0.0;
		const double *I = bd_info.data() + i * BK;
		o.rest = (int)I[8] & 1;
		if (!o.rest) {      // 움직이기 (game_core.gd substep 첫머리)
			const double damp = bd_prm[16], h = bd_prm[17];
			o.v[2] = o.v[0];
			o.v[3] = o.v[1];
			for (size_t k = 0; k < o.v[0].size(); k++) {
				o.v[5][k] = (o.v[5][k] + I[17]) * damp;
				o.v[4][k] = (o.v[4][k] + I[16]) * damp;
				o.v[0][k] += o.v[4][k] * h + I[18];
				o.v[1][k] += o.v[5][k] * h;
			}
		}
		double cx = 0.0, cy = 0.0;
		const int n = (int)o.v[0].size();
		for (int k = 0; k < n; k++) {
			cx += o.v[0][k];
			cy += o.v[1][k];
		}
		o.cx = cx / n;
		o.cy = cy / n;
		o.fit();
	}
}

// 진짜 벽 한 번 (game_core.gd walls) · g = gauge 2 + press 2
void MolPhys::bead_wall(int i, double *g) {
	const BeadP q = bead_prm(bd_prm);
	Body &o = bd[i];
	const double *I = bd_info.data() + i * BK;
	World wd{ bars, pegs };
	WallIn wi;
	wi.cx = o.cx;
	wi.r = I[11];
	wi.s = I[15];
	wi.age = I[4];
	wi.id = (int64_t)I[13];
	wi.chamfer = q.chamfer;
	wi.sensor_y = q.sensor_y;
	wi.H = q.H;
	wi.wr = I[0];
	wi.top_room = q.top_room;
	wi.floor_fric = q.floor_fric;
	wi.gauge[0] = g[0];
	wi.gauge[1] = g[1];
	wi.press[0] = g[2];
	wi.press[1] = g[3];
	wi.row = false;
	wi.lane = false;
	wi.entering = (int)I[8] & 8;
	wi.touch = false;
	::walls(o.v[0].data(), o.v[1].data(), (int)o.v[0].size(), o.v[2].data(), o.v[3].data(), o.v[4].data(), o.v[5].data(), wi, wd);
	g[0] = wi.gauge[0];
	g[1] = wi.gauge[1];
	g[2] = wi.press[0];
	g[3] = wi.press[1];
	if (wi.touch) {
		o.bits |= 1;
	}
}

// gp: 반원 gauge 2 · press 2 → 바뀐 값 (last 일 때만 진짜 벽 — 반원 센서·막대·기둥 포함)
PackedFloat64Array MolPhys::bead_shapes(bool last, const PackedFloat64Array &gp) {
	const BeadP q = bead_prm(bd_prm);
	double g[4] = { gp[0], gp[1], gp[2], gp[3] };
	for (int i = 0; i < bd_n; i++) {
		Body &o = bd[i];
		if (o.rest) {
			continue;
		}
		const double *I = bd_info.data() + i * BK;
		const int n = (int)o.v[0].size();
		double *x = o.v[0].data(), *y = o.v[1].data();
		bead_shape1(x, y, n, I[1], I[2], I[3], I[4], I[5], q, bd_ox, bd_oy, o.cx, o.cy);
		const bool entering = (int)I[8] & 8;
		if (last) {
			bead_wall(i, g);
		} else if (bead_walls1(x, y, n, I[0], entering, q)) {
			o.bits |= 1;
		}
		o.fit();
	}
	PackedFloat64Array out;
	out.resize(4);
	for (int k = 0; k < 4; k++) {
		out[k] = g[k];
	}
	return out;
}

// 위쪽(대기줄 근처, y0 − 구슬 < limit)에 있는 숫자 번호
PackedInt32Array MolPhys::bead_near(double limit) const {
	PackedInt32Array out;
	for (int i = 0; i < bd_n; i++) {
		if (bd[i].y0 - bd_info[i * BK] < limit) {
			out.push_back(i);
		}
	}
	return out;
}

static PackedFloat64Array pack(const std::vector<double> &v) {
	PackedFloat64Array a;
	a.resize((int64_t)v.size());
	if (!v.empty()) {
		memcpy(a.ptrw(), v.data(), v.size() * sizeof(double));
	}
	return a;
}

Array MolPhys::bead_get(int i) const {
	const Body &o = bd[i];
	Array out;
	for (int q = 0; q < 4; q++) {
		out.push_back(pack(o.v[q]));
	}
	out.push_back(o.cx);
	out.push_back(o.cy);
	return out;
}

void MolPhys::bead_put(int i, const PackedFloat64Array &x, const PackedFloat64Array &y, const PackedFloat64Array &px, const PackedFloat64Array &py, bool rest) {
	Body &o = bd[i];
	o.rest = rest;
	const PackedFloat64Array *a[4] = { &x, &y, &px, &py };
	for (int q = 0; q < 4; q++) {
		o.v[q].assign(a[q]->ptr(), a[q]->ptr() + a[q]->size());
	}
	o.fit();
}

// 모든 쌍 (bead_phys.gd _contact). skip = 떼는 중인 짝 [i, j, …]
// 돌려줌: GDScript 가 봐야 할 쌍만 [i, j, 깃발, …] — 1 같은 숫자가 닿음(합치기 판정) · 2 깊이 겹쳐 빼냄(낀 짝 세기)
PackedInt32Array MolPhys::bead_contacts(bool last, const PackedInt32Array &skip) {
	const BeadP q = bead_prm(bd_prm);
	PackedInt32Array out;
	const int ns = (int)skip.size();
	for (int i = 0; i < bd_n; i++) {
		Body &a = bd[i];
		const double *A = bd_info.data() + i * BK;
		for (int j = i + 1; j < bd_n; j++) {
			Body &b = bd[j];
			const double *B = bd_info.data() + j * BK;
			const double m = A[0] + B[0];
			if (a.x1 + m < b.x0 || b.x1 + m < a.x0 || a.y1 + m < b.y0 || b.y1 + m < a.y0 || (a.rest && b.rest)) {
				continue;
			}
			bool sk = false;
			for (int k = 0; k < ns; k += 2) {
				if ((skip[k] == i && skip[k + 1] == j) || (skip[k] == j && skip[k + 1] == i)) {
					sk = true;
					break;
				}
			}
			if (sk) {
				continue;
			}
			if (a.rest != b.rest) {
				const double *M = a.rest ? B : A;
				if (M[9] > q.wake || ((int)M[8] & 2)) {
					Body &r = a.rest ? a : b;
					r.rest = false;
					r.bits |= 4;
					r.v[2] = r.v[0];
					r.v[3] = r.v[1];
				}
			}
			const double wa = a.rest ? 0.0 : A[6];
			const double wb = b.rest ? 0.0 : B[6];
			if (wa + wb <= 0.0) {
				continue;
			}
			const double abox[4] = { a.x0, a.x1, a.y0, a.y1 };
			const double bbox[4] = { b.x0, b.x1, b.y0, b.y1 };
			BeadIn in{ A[0], B[0], wa / (wa + wb), wb / (wa + wb), q.near, q.pop, q.fric, a.cx, a.cy, b.cx, b.cy, abox, bbox };
			int res = bead_push(a.v[0].data(), a.v[1].data(), a.v[2].data(), a.v[3].data(), (int)a.v[0].size(),
					b.v[0].data(), b.v[1].data(), b.v[2].data(), b.v[3].data(), (int)b.v[0].size(), in, bd_jl);
			int ev = 0;
			const double ovx = minf(a.x1, b.x1) - maxf(a.x0, b.x0);
			const double ovy = minf(a.y1, b.y1) - maxf(a.y0, b.y0);
			const double dlim = q.deep_k * minf(A[10], B[10]);
			if (last && ovx > dlim && ovy > dlim) {
				for (int k = 0; k < 2; k++) {
					bd_s[k] = a.v[k];
					bd_s[k + 2] = b.v[k];
				}
				Pen P, Q;
				P.x = a.v[0].data(); P.y = a.v[1].data(); P.px = a.v[2].data(); P.py = a.v[3].data(); P.n = (int)a.v[0].size();
				P.w = A[7]; P.cx = a.cx; P.cy = a.cy; P.x0 = a.x0; P.x1 = a.x1; P.y0 = a.y0; P.y1 = a.y1;
				P.launch = (int)A[8] & 2; P.launch_up = (int)A[8] & 4; P.row = false; P.rest = a.rest;
				Q.x = b.v[0].data(); Q.y = b.v[1].data(); Q.px = b.v[2].data(); Q.py = b.v[3].data(); Q.n = (int)b.v[0].size();
				Q.w = B[7]; Q.cx = b.cx; Q.cy = b.cy; Q.x0 = b.x0; Q.x1 = b.x1; Q.y0 = b.y0; Q.y1 = b.y1;
				Q.launch = (int)B[8] & 2; Q.launch_up = (int)B[8] & 4; Q.row = false; Q.rest = b.rest;
				const bool h1 = points_into(P, Q);
				const bool h2 = points_into(Q, P);
				if (h1 || h2) {      // 몸 안에서 꺼낸 건 자리만 옮김 (속도로 남기면 퍽 튀어 나가요)
					for (int k = 0; k < 2; k++) {
						for (int c = 0; c < P.n; c++) {
							a.v[k + 2][c] += a.v[k][c] - bd_s[k][c];
						}
						for (int c = 0; c < Q.n; c++) {
							b.v[k + 2][c] += b.v[k][c] - bd_s[k + 2][c];
						}
					}
					ev |= 2;
					res = 2;
				}
			}
			if (res == 0) {
				continue;
			}
			if (res == 2) {
				a.bits |= 3;
				b.bits |= 3;
				if (last) {
					const bool up = a.cy < b.cy;
					(up ? b : a).load += (up ? A[11] * A[11] + A[12] * 0.6 : B[11] * B[11] + B[12] * 0.6);
				}
			}
			const double ta = A[14], tb = B[14];
			if (ta >= 0.0 && tb >= 0.0 && (ta == 1000.0 ? tb != 1000.0 : (tb == 1000.0 || ta == tb))) {
				ev |= 1;
			}
			if (ev) {
				out.push_back(i);
				out.push_back(j);
				out.push_back(ev);
			}
		}
	}
	return out;
}

// 둘레가 스스로 엇갈렸나 (고리처럼 꼬이면 저절로 안 풀려요 → game_core.unknot 이 바깥 둘레로 펴요)
static bool bead_knot(const std::vector<double> &x, const std::vector<double> &y) {
	const int n = (int)x.size();
	for (int i = 0; i + 2 < n; i++) {
		const double ax = x[i], ay = y[i], bx = x[i + 1], by = y[i + 1];
		const double lx = minf(ax, bx), hx = maxf(ax, bx), ly = minf(ay, by), hy = maxf(ay, by);
		for (int j = i + 2; j < n; j++) {
			const int k = (j + 1 == n) ? 0 : j + 1;
			if (k == i) {
				continue;
			}
			const double cx = x[j], cy = y[j], dx = x[k], dy = y[k];
			if (maxf(cx, dx) < lx || minf(cx, dx) > hx || maxf(cy, dy) < ly || minf(cy, dy) > hy) {
				continue;
			}
			const double s1 = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax);
			const double s2 = (bx - ax) * (dy - ay) - (by - ay) * (dx - ax);
			const double s3 = (dx - cx) * (ay - cy) - (dy - cy) * (ax - cx);
			const double s4 = (dx - cx) * (by - cy) - (dy - cy) * (bx - cx);
			if (s1 * s2 < 0.0 && s3 * s4 < 0.0) {
				return true;
			}
		}
	}
	return false;
}

// 되풀이가 끝난 뒤: 벽 한 번 더 + 자리 차이 → 속도 (game_core.gd substep 끝, vel_a 와 같은 식). visc = 숫자마다 잔물결 고르기
// 돌려줌: 숫자마다 10개 — 깃발(1 touch 2 hit 4 깨어남 8 둘레가 꼬임) · load_next 더할 값 · cx cy · x0 x1 y0 y1 · 평균 속도 mx my — 그 뒤에 gauge 2 · press 2
PackedFloat64Array MolPhys::bead_speed(const PackedFloat64Array &gp, const PackedFloat64Array &visc) {
	double g[4] = { gp[0], gp[1], gp[2], gp[3] };
	const double h = bd_prm[17];
	bd_tick++;
	bd_mean.assign(bd_n * 2, 0.0);
	PackedFloat64Array out;
	out.resize(bd_n * 10 + 4);
	double *O = out.ptrw();
	for (int i = 0; i < bd_n; i++) {
		Body &o = bd[i];
		double mx = 0.0, my = 0.0;
		if (!o.rest) {
			bead_wall(i, g);
			const int n = (int)o.v[0].size();
			bd_ox.resize(n);
			bd_oy.resize(n);
			for (int k = 0; k < n; k++) {
				double ux = (o.v[0][k] - o.v[2][k]) / h;
				double uy = (o.v[1][k] - o.v[3][k]) / h;
				if (std::isnan(ux) || std::isnan(uy)) {
					ux = 0;
					uy = 0;
					o.v[0][k] = o.cx;
					o.v[1][k] = o.cy;
				}
				bd_ox[k] = ux;
				bd_oy[k] = uy;
				mx += ux;
				my += uy;
			}
			mx /= n;
			my /= n;
			const double v = visc[i];
			for (int c = 0; c < n; c++) {
				int j = (c + 1 == n) ? 0 : c + 1;
				int k = (c == 0) ? n - 1 : c - 1;
				o.v[4][c] = bd_ox[c] + v * ((bd_ox[k] + bd_ox[j]) / 2 - bd_ox[c]);
				o.v[5][c] = bd_oy[c] + v * ((bd_oy[k] + bd_oy[j]) / 2 - bd_oy[c]);
			}
			if ((bd_tick + i) % 2 == 0 && bead_knot(o.v[0], o.v[1])) {
				o.bits |= 8;
			}
			o.fit();
		}
		bd_mean[i * 2] = mx;
		bd_mean[i * 2 + 1] = my;
		const double r[10] = { (double)o.bits, o.load, o.cx, o.cy, o.x0, o.x1, o.y0, o.y1, mx, my };
		memcpy(O + i * 10, r, sizeof(r));
	}
	memcpy(O + bd_n * 10, g, sizeof(g));
	return out;
}

// 속도 마무리(vel_b) 뒤 돌려주기. in = 숫자마다 4개: mx_out my_out 흔들림 남기기(jg) 최고 속도(0 이면 멈춤 → 쉼)
// 돌려줌: 숫자마다 [x, y, px, py, vx, vy]. 내내 쉰 숫자는 바뀐 게 없어서 null
Array MolPhys::bead_close(const PackedFloat64Array &in) {
	Array out;
	out.resize(bd_n * 6);
	for (int i = 0; i < bd_n; i++) {
		Body &o = bd[i];
		if (o.rest) {
			continue;
		}
		const double *I = in.ptr() + i * 4;
		const double mx = bd_mean[i * 2], my = bd_mean[i * 2 + 1], vmax = I[3];
		for (size_t k = 0; k < o.v[0].size(); k++) {
			double wx = I[0] + (o.v[4][k] - mx) * I[2];
			double wy = I[1] + (o.v[5][k] - my) * I[2];
			const double sp = wx * wx + wy * wy;
			if (sp > vmax * vmax) {
				const double f = vmax / std::sqrt(sp);
				wx *= f;
				wy *= f;
			}
			o.v[4][k] = wx;
			o.v[5][k] = wy;
		}
		for (int q = 0; q < 6; q++) {
			out[i * 6 + q] = pack(o.v[q]);
		}
	}
	return out;
}

// 그리기용: 둘레 점을 감싸는 네모에 맞춘 그림 좌표 (game_core.gd draw_blob 의 uv_light)
PackedVector2Array MolPhys::light_uv(const PackedVector2Array &pts) const {
	const int64_t n = pts.size();
	PackedVector2Array out;
	if (n == 0) {
		return out;
	}
	const Vector2 *p = pts.ptr();
	Vector2 lo = p[0], hi = p[0];
	for (int64_t i = 1; i < n; i++) {
		lo = lo.min(p[i]);
		hi = hi.max(p[i]);
	}
	const Vector2 sp = (hi - lo).max(Vector2(1, 1));
	out.resize(n);
	Vector2 *o = out.ptrw();
	for (int64_t i = 0; i < n; i++) {
		o[i] = (p[i] - lo) / sp;
	}
	return out;
}

// 그리기용 둘레 점: game_core.gd blob_points(점마다 곡선 세 점) → _inset(안쪽으로 g, 음수면 바깥). 물리와 상관없어요
PackedVector2Array MolPhys::outline(const PackedFloat64Array &px, const PackedFloat64Array &py, double g) const {
	const double *x = px.ptr();
	const double *y = py.ptr();
	const int n = (int)px.size();
	PackedVector2Array out;
	const int N = n * 3;
	std::vector<Vector2> p(N);
	for (int i = 0, k = 0; i < n; i++) {
		int j = (i + 1 == n) ? 0 : i + 1;
		int h = (i == 0) ? n - 1 : i - 1;
		Vector2 a((x[h] + x[i]) / 2, (y[h] + y[i]) / 2);
		Vector2 c(x[i], y[i]);
		Vector2 e((x[i] + x[j]) / 2, (y[i] + y[j]) / 2);
		p[k++] = a;
		p[k++] = a * 0.25 + c * 0.5 + e * 0.25;
		p[k++] = a.lerp(c, 0.75).lerp(c.lerp(e, 0.75), 0.75);
	}
	out.resize(N);
	Vector2 *o = out.ptrw();
	if (N < 3 || g == 0.0) {
		for (int i = 0; i < N; i++) {
			o[i] = p[i];
		}
		return out;
	}
	double ar = 0.0;
	for (int i = 0; i < N; i++) {
		int j = (i + 1 == N) ? 0 : i + 1;
		ar += p[i].x * p[j].y - p[j].x * p[i].y;
	}
	const double sg = ar > 0.0 ? 1.0 : -1.0;
	for (int i = 0; i < N; i++) {
		Vector2 d = p[(i + 1 == N) ? 0 : i + 1] - p[(i == 0) ? N - 1 : i - 1];
		double l = d.length();
		o[i] = l > 0.0001 ? p[i] + Vector2(-d.y, d.x) * (real_t)(sg * g / l) : p[i];
	}
	return out;
}

} // namespace godot

// bead_phys.gd의 _soft_pair와 같은 두 방향 순서. 현재 위치와 직전 위치를 함께 옮겨 속도는 유지한다.
Array MolPhys::separate_rings(const Array &points, double gap, double weight, double step, double outside, bool fit) {
	if (points.size() != 8) return Array();
	PackedFloat64Array data[8];
	double *v[8];
	for (int i = 0; i < 8; ++i) {
		data[i] = points[i];
		if (data[i].size() < 3 || data[i].size() != data[i / 4 * 4].size()) return Array();
		v[i] = data[i].ptrw();
	}
	double deep = 0, inside_depth = 0;
	Vector2 axis;
	for (int side = 0; side < 2; ++side) {
		const int a = 4 * side, b = 4 - a;
		const int n = data[a].size(), m = data[b].size();
		double *x = v[a], *y = v[a + 1], *u = v[b], *w = v[b + 1];
		for (int i = 0; i < n; ++i) {
			const double X = x[i], Y = y[i];
			bool inside = false;
			int edge = 0;
			double best = 1e12, t = 0;
			for (int j = 0, k = m - 1; j < m; k = j++) {
				if ((w[j] > Y) != (w[k] > Y) && X < (u[k] - u[j]) * (Y - w[j]) / (w[k] - w[j]) + u[j]) inside = !inside;
				const double dx = u[j] - u[k], dy = w[j] - w[k];
				const double q = clampf(((X - u[k]) * dx + (Y - w[k]) * dy) / maxf(1e-9, dx * dx + dy * dy), 0, 1);
				const double rx = u[k] + dx * q - X, ry = w[k] + dy * q - Y;
				const double d2 = rx * rx + ry * ry;
				if (d2 < best) { best = d2; edge = k; t = q; }
			}
			const double dist = std::sqrt(best), pen = inside ? gap + dist : gap - dist;
			if (pen <= 0 || dist < 1e-6) continue;
			deep = maxf(deep, pen);
			const int next = (edge + 1) % m;
			const double nx = (u[edge] + (u[next] - u[edge]) * t - X) / dist * (inside ? 1 : -1);
			const double ny = (w[edge] + (w[next] - w[edge]) * t - Y) / dist * (inside ? 1 : -1);
			if (inside) {
				axis += Vector2(nx, ny) * (float)dist * (side ? -1.0f : 1.0f);
				inside_depth = maxf(inside_depth, dist);
			}
			const double mv = inside || !fit ? minf(pen, step) : minf(pen * 0.5, outside);
			const double ma = mv * (side ? 1 - weight : weight), mb = mv * (side ? weight : 1 - weight);
			for (int k = 0; k < 4; ++k) {
				const double normal = k % 2 ? ny : nx;
				v[a + k][i] += normal * ma;
				v[b + k][edge] -= normal * mb * (1 - t);
				v[b + k][next] -= normal * mb * t;
			}
		}
	}
	Array result;
	for (auto &arr : data) result.push_back(arr);
	result.push_back(axis);
	result.push_back(inside_depth);
	result.push_back(deep);
	return result;
}
