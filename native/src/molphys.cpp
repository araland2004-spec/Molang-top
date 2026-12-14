// 몰랑탑 판 물리 (C++). 식은 scripts/game_core.gd 와 같은 순서 — 결과가 비트까지 같아야 해요.
#include "molphys.h"

#include <godot_cpp/core/class_db.hpp>

#include <cmath>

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
	const double chamfer = b.chamfer;
	const double H = b.H;
	const size_t nbars = w.bars.size() / 5;
	const size_t npegs = w.pegs.size() / 3;
	for (int i = 0; i < n; i++) {
		if (y[i] > H) {
			y[i] = H;
			x[i] -= (x[i] - px[i]) * 0.18;
			b.touch = true;
		} else if (y[i] < 0) {
			y[i] = 0;
			x[i] -= (x[i] - px[i]) * 0.12;
			b.touch = true;
		}
		double dl = chamfer - (x[i] + H - y[i]);
		if (dl > 0) {
			x[i] += dl / 2;
			y[i] -= dl / 2;
			b.touch = true;
		}
		double dr = chamfer - (W - x[i] + H - y[i]);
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
				double R = wb[4] / 2.0;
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
				double pr = p[2];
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
			if (dy2 > -MEM_B && dy2 < MEM_B) {
				int side = x[i] < W / 2 ? 0 : 1;
				double dx2 = side == 1 ? x[i] - W : x[i];
				double off = MEM_TRAVEL * b.gauge[side];
				double ma = MEM_A - off;
				double sx = side == 1 ? dx2 - off : dx2 + off;
				double q2 = sx * sx / (MEM_A * MEM_A) + dy2 * dy2 / (MEM_B * MEM_B);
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
				} else if (b.age > 0.8 && std::fabs(dx2) < ma + 1.5 && std::fabs(dy2) < MEM_B * 0.85) {
					b.press[side] += 0.15;
				}
			}
		}
		if (b.entering) {
			continue;
		}
		if (x[i] < 0) {
			x[i] = 0;
			y[i] -= (y[i] - py[i]) * 0.06;
		} else if (x[i] > W) {
			x[i] = W;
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
}

String MolPhys::version() const {
	return "molphys 1";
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
