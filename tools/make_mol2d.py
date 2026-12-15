#!/usr/bin/env python3
"""몰랑이 2D 캐릭터 그림 만들기 (도감 칸 · 도감 상세 · 프로필 사진)

[사용자 요청 2026-12-15] 「도감 안쪽 그림이 너무 2D — 올려 둔 3D 몰랑이를 정면으로 찍어서 더 귀엽게 2D 캐릭터로」
밑그림: 3D 털 모델(assets/mollang3d) 정면 사진 — 동그란 털뭉치 · 위는 털색 / 아래(얼굴 밑)는 크림 배 색 · 큰 눈 · 볼터치 · 작은 ^ 입.
그걸 2D 로 옮기면서 더 귀엽게: 털끝이 둥근 테두리 · 조금 더 크고 반짝이는 눈(하이라이트 2개) · 머리 위 털 한 가닥 · 부드러운 진한 외곽선.

색은 data/species.json 의 fur(위) · belly(배) · eye(눈동자) 를 그대로 써요(3D 와 같은 값). 색 계산은 scripts/mollang3d.gd palette() 와 같은 규칙.
쓰는 법:  python3 tools/make_mol2d.py   → assets/mollang2d/t1.png … t14.png, b_cat.png … (SVG → rsvg-convert, 320px)
"""
import colorsys
import json
import math
import os
import random
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "mollang2d")
SIZE = 320


def hexc(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def tohex(c):
    return "#%02x%02x%02x" % tuple(max(0, min(255, round(v * 255))) for v in c)


def hsv_adj(c, dh, sm, sa, vm):
    h, s, v = colorsys.rgb_to_hsv(*c)
    return colorsys.hsv_to_rgb((h + dh) % 1.0, max(0, min(1, s * sm + sa)), max(0, min(1, v * vm)))


def palette(fur):
    """scripts/mollang3d.gd palette() 와 같은 규칙"""
    h, s, v = colorsys.rgb_to_hsv(*fur)
    warm = h < 0.2 or h > 0.9
    d = (-0.025 if warm else 0.03) if s > 0.06 else 0.0
    base = fur
    if s < 0.08:
        base = colorsys.hsv_to_rgb(0.09, 0.07, v)
        d = -0.01
    bh, bs, _ = colorsys.rgb_to_hsv(*base)
    reddish = bs > 0.15 and (bh < 0.07 or bh > 0.86)
    return {
        "body": hsv_adj(base, d * 0.4, 1.04, 0.0, 0.98),
        "shadow": hsv_adj(base, d * 2.0, 1.30, 0.08, 0.62),
        "root": hsv_adj(base, d, 1.14, 0.03, 0.86),
        "tip": hsv_adj(base, -d * 0.5, 0.84, 0.0, 1.07),
        "blush": hexc("#F0567A") if reddish else hexc("#FF7A6E"),
    }


def fluffy_path(cx, cy, rx, ry, bumps, amp, seed, top_only=False, flat=0.0):
    """털끝이 둥글게 올록볼록한 테두리 (작은 원호를 이어 붙임)"""
    rnd = random.Random(seed)
    pts = []
    for i in range(bumps):
        a = -math.pi / 2 + 2 * math.pi * i / bumps
        y = math.sin(a)
        k = amp * (0.75 + 0.5 * rnd.random())
        if top_only and y > 0.35:
            k *= 0.25          # 아래(바닥 쪽)는 거의 매끈하게
        r_y = ry * (1 - flat * max(0, y) ** 3)      # 바닥을 살짝 납작하게 (말랑하게 앉은 느낌)
        pts.append((cx + math.cos(a) * rx, cy + math.sin(a) * r_y, k))
    d = []
    n = len(pts)
    for i in range(n):
        x0, y0, _ = pts[i]
        x1, y1, k = pts[(i + 1) % n]
        if i == 0:
            d.append("M%.2f %.2f" % (x0, y0))
        # 두 점 사이를 바깥으로 볼록한 곡선 (털 끝)
        mx, my = (x0 + x1) / 2, (y0 + y1) / 2
        nx, ny = mx - cx, my - cy
        ln = math.hypot(nx, ny) or 1
        qx, qy = mx + nx / ln * k * 2.0, my + ny / ln * k * 2.0
        d.append("Q%.2f %.2f %.2f %.2f" % (qx, qy, x1, y1))
    d.append("Z")
    return " ".join(d)


def fur_strokes(cx, cy, rx, ry, col, seed, n=26):
    """몸 위쪽 털결 (짧은 곡선, 옅게)"""
    rnd = random.Random(seed)
    out = []
    for _ in range(n):
        a = rnd.uniform(-math.pi * 0.95, -math.pi * 0.05)
        rr = rnd.uniform(0.45, 0.9)
        x = cx + math.cos(a) * rx * rr
        y = cy + math.sin(a) * ry * rr
        L = rnd.uniform(7, 12)
        ang = a + rnd.uniform(-0.35, 0.35)
        x2, y2 = x + math.cos(ang) * L, y + math.sin(ang) * L
        bx, by = (x + x2) / 2 + math.cos(ang + 1.57) * 2.5, (y + y2) / 2 + math.sin(ang + 1.57) * 2.5
        out.append('<path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f" stroke="%s" stroke-width="2.2" stroke-linecap="round" fill="none" opacity="0.22"/>' % (x, y, bx, by, x2, y2, col))
    return "\n".join(out)


def ears(kind, fur, inner, line, cx, cy):
    """상자 몰랑이 귀 (cat · bunny · bear) — 몸보다 먼저 그려 뒤에 두어요"""
    s = []
    if kind == "cat":
        for sx in (-1, 1):
            x = cx + sx * 48
            s.append('<path d="M%.1f %.1f L%.1f %.1f L%.1f %.1f Z" fill="%s" stroke="%s" stroke-width="5" stroke-linejoin="round"/>' % (x - sx * 22, cy - 40, x + sx * 6, cy - 82, x + sx * 26, cy - 28, fur, line))
            s.append('<path d="M%.1f %.1f L%.1f %.1f L%.1f %.1f Z" fill="%s"/>' % (x - sx * 10, cy - 44, x + sx * 5, cy - 70, x + sx * 16, cy - 38, inner))
    elif kind == "bunny":
        for sx in (-1, 1):
            x = cx + sx * 30
            rot = sx * 12
            s.append('<g transform="rotate(%d %.1f %.1f)"><ellipse cx="%.1f" cy="%.1f" rx="16" ry="38" fill="%s" stroke="%s" stroke-width="4.5"/><ellipse cx="%.1f" cy="%.1f" rx="7.5" ry="27" fill="%s"/></g>' % (rot, x, cy - 40, x, cy - 70, fur, line, x, cy - 68, inner))
    elif kind == "bear":
        for sx in (-1, 1):
            x = cx + sx * 56
            s.append('<circle cx="%.1f" cy="%.1f" r="20" fill="%s" stroke="%s" stroke-width="5"/><circle cx="%.1f" cy="%.1f" r="10" fill="%s"/>' % (x, cy - 52, fur, line, x, cy - 50, inner))
    return "\n".join(s)


def svg_for(fur_hex, belly_hex, eye_hex, seed, ear="none", hat="none", stripe=None, rainbow=False):
    fur = hexc("#FFF4E4") if rainbow else hexc(fur_hex)
    p = palette(fur)
    q = palette(hexc(belly_hex)) if belly_hex else p
    body, shadow, tip = tohex(p["body"]), tohex(p["shadow"]), tohex(p["tip"])
    line = tohex(hsv_adj(p["shadow"], 0, 1.0, 0.04, 0.92))      # 외곽선: 그늘색 정도 (너무 진하면 딱딱해 보여요)
    bbody, bshadow = tohex(q["body"]), tohex(q["shadow"])
    blush = tohex(q["blush"])
    eye = hexc(eye_hex)
    eye_dark = tohex(hsv_adj(eye, 0, 1.1, 0.05, 0.55))
    eye_mid = tohex(eye)
    eye_light = tohex(hsv_adj(eye, 0, 0.8, 0.0, 1.55))
    inner_ear = tohex(hexc("#F7A9B6"))
    cx, cy = 100, 116
    rx, ry = 80, 70
    body_path = fluffy_path(cx, cy, rx, ry, 34, 4.0, seed, top_only=True, flat=0.18)
    belly_path = fluffy_path(cx, cy + 34, 66, 42, 24, 3.0, seed + 7)
    tuft = 'M%.1f %.1f Q%.1f %.1f %.1f %.1f Q%.1f %.1f %.1f %.1f Q%.1f %.1f %.1f %.1f Z' % (
        cx - 9, cy - ry + 6, cx - 8, cy - ry - 16, cx + 2, cy - ry - 22, cx + 0, cy - ry - 10, cx + 12, cy - ry - 14, cx + 10, cy - ry + 2, cx - 9, cy - ry + 6)
    grad_fur = (
        '<linearGradient id="rb" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#ffd1e8"/><stop offset=".3" stop-color="#fff3b8"/>'
        '<stop offset=".55" stop-color="#c8f7dc"/><stop offset=".8" stop-color="#c9ddff"/><stop offset="1" stop-color="#e6ccff"/></linearGradient>'
        if rainbow else "")
    fill_top = "url(#rb)" if rainbow else "url(#fur)"
    s = []
    s.append('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 200" width="%d" height="%d">' % (SIZE, SIZE))
    s.append('<defs>')
    s.append('<linearGradient id="fur" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset=".5" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % (tohex(hsv_adj(p["tip"], 0, 0.9, 0, 1.05)), tip, body))
    s.append(grad_fur)
    s.append('<radialGradient id="belly" cx=".5" cy=".35" r=".7"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></radialGradient>' % (tohex(hsv_adj(q["body"], 0, 0.9, 0, 1.04)), bbody))
    s.append('<radialGradient id="shade" cx=".5" cy=".2" r=".85"><stop offset=".62" stop-color="%s" stop-opacity="0"/><stop offset="1" stop-color="%s" stop-opacity=".3"/></radialGradient>' % (shadow, shadow))
    s.append('<radialGradient id="shine" cx=".5" cy=".5" r=".5"><stop offset="0" stop-color="#fff" stop-opacity=".75"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient>')
    s.append('<filter id="belly_soft" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="2.2"/></filter>')
    s.append('<filter id="soft" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="3.2"/></filter>')
    s.append('<clipPath id="bodyclip"><path d="%s"/></clipPath>' % body_path)
    s.append('</defs>')
    # 바닥 그림자
    s.append('<ellipse cx="100" cy="188" rx="58" ry="7" fill="#000" opacity=".12" filter="url(#soft)"/>')
    s.append(ears(ear, fill_top if not rainbow else "#ffe4f2", inner_ear, line, cx, cy))
    # 머리 위 털 한 가닥
    s.append('<path d="%s" fill="%s" stroke="%s" stroke-width="4" stroke-linejoin="round"/>' % (tuft, tip if not rainbow else "#ffd1e8", line))
    # 몸 (외곽선 → 채우기)
    s.append('<path d="%s" fill="%s" stroke="%s" stroke-width="4.5" stroke-linejoin="round"/>' % (body_path, fill_top, line))
    s.append('<g clip-path="url(#bodyclip)">')
    if stripe:
        for i, sx in enumerate((-34, 0, 34)):
            s.append('<path d="M%.1f %.1f q6 16 0 28" stroke="%s" stroke-width="7" stroke-linecap="round" fill="none" opacity=".85"/>' % (cx + sx, cy - ry + 4, stripe))
    s.append(fur_strokes(cx, cy, rx, ry, shadow, seed))
    s.append('<path d="%s" fill="url(#belly)" filter="url(#belly_soft)"/>' % belly_path)
    s.append('<path d="%s" fill="url(#belly)" transform="translate(100 150) scale(.88) translate(-100 -150)"/>' % belly_path)
    s.append('<rect x="0" y="0" width="200" height="200" fill="url(#shade)"/>')
    s.append('<ellipse cx="72" cy="70" rx="26" ry="13" fill="url(#shine)" transform="rotate(-22 72 70)"/>')
    s.append('</g>')
    # 볼터치
    for bx in (48, 152):
        s.append('<ellipse cx="%d" cy="138" rx="14" ry="9" fill="%s" opacity=".6" filter="url(#soft)"/>' % (bx, blush))
    # 눈 (3D 정면처럼 크게 · 흰자 테두리 + 눈동자 + 하이라이트 둘)
    for ex in (66, 134):
        ey = 118
        s.append('<ellipse cx="%d" cy="%d" rx="20" ry="21" fill="#fff" stroke="%s" stroke-width="2.6"/>' % (ex, ey, line))
        s.append('<ellipse cx="%d" cy="%d" rx="15.5" ry="17" fill="%s"/>' % (ex + 1, ey + 2, eye_mid))
        s.append('<ellipse cx="%d" cy="%d" rx="15.5" ry="9" fill="%s" opacity=".55"/>' % (ex + 1, ey - 5, eye_dark))
        s.append('<ellipse cx="%d" cy="%d" rx="9" ry="5" fill="%s" opacity=".6"/>' % (ex + 1, ey + 11, eye_light))
        s.append('<circle cx="%d" cy="%d" r="7.5" fill="%s"/>' % (ex + 1, ey + 2, tohex(hsv_adj(eye, 0, 1.1, 0.05, 0.32))))
        s.append('<ellipse cx="%d" cy="%d" rx="6" ry="6.5" fill="#fff"/>' % (ex - 5, ey - 6))
        s.append('<circle cx="%d" cy="%d" r="2.8" fill="#fff"/>' % (ex + 7, ey + 8))
    # 입 (작은 ω)
    s.append('<path d="M92 138 q4 5 8 0 q4 5 8 0" stroke="%s" stroke-width="3" stroke-linecap="round" stroke-linejoin="round" fill="none"/>' % tohex(hexc("#5a3326")))
    if hat == "santa":
        s.append('<path d="M60 58 Q98 6 148 46 Q132 58 60 58 Z" fill="#e8434f" stroke="%s" stroke-width="5" stroke-linejoin="round"/>' % line)
        s.append('<rect x="54" y="50" width="98" height="16" rx="8" fill="#fff" stroke="%s" stroke-width="4"/>' % line)
        s.append('<circle cx="150" cy="40" r="10" fill="#fff" stroke="%s" stroke-width="4"/>' % line)
    if rainbow:
        for (x, y, r) in ((38, 66, 5), (160, 76, 4), (150, 158, 3.5)):
            s.append('<path d="M%.1f %.1f l%.1f %.1f l%.1f %.1f l%.1f %.1f l%.1f %.1f Z" fill="#fff8c4" stroke="#f3c94f" stroke-width="1.5"/>' % (x, y - r * 2, r * 0.6, r * 1.4, r * 1.4, r * 0.6, -r * 1.4, r * 0.6, -r * 0.6, r * 1.4))
    s.append('</svg>')
    return "\n".join(s)


BOX_LOOK = {      # scripts/save.gd BOX_MOLS 의 귀·모자 (3D 털 색이 있는 6종)
    "cat": ("cat", "none"), "bunny": ("bunny", "none"), "bear": ("bear", "none"),
    "tiger": ("cat", "none"), "rainbow": ("bunny", "none"), "santa": ("none", "santa"),
}


def main():
    os.makedirs(OUT, exist_ok=True)
    sp = json.load(open(os.path.join(ROOT, "data", "species.json"), encoding="utf-8"))
    jobs = []
    for e in sp["list"]:
        jobs.append(("t%d" % e["t"], svg_for(e["fur"], e.get("belly", ""), e["eye"], 100 + e["t"])))
    for i, b in enumerate(sp.get("box_furry", [])):
        ear, hat = BOX_LOOK.get(b["id"], ("none", "none"))
        jobs.append(("b_" + b["id"], svg_for(b["fur"], b.get("belly", ""), b["eye"], 300 + i, ear, hat, b.get("stripe"), b["fur"] == "rainbow")))
    only = sys.argv[1:]
    tmp = os.path.join(OUT, "_tmp.svg")
    for name, svg in jobs:
        if only and name not in only:
            continue
        open(tmp, "w", encoding="utf-8").write(svg)
        subprocess.run(["rsvg-convert", "-w", str(SIZE), "-h", str(SIZE), "-o", os.path.join(OUT, name + ".png"), tmp], check=True)
        print("made", name)
    os.remove(tmp)


if __name__ == "__main__":
    main()
