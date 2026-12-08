#!/usr/bin/env python3
"""홈 v2 아이콘: home_atlas.png 에서 아이콘만 오려 배경(버튼 유리색)을 투명하게 → assets/ui/jelly26/home_icons.png

    python3 tools/make_home_icons.py

ICONS 의 자리(시안 좌표)에서 테두리 색을 배경으로 보고, 그 색과 얼마나 다른지로 투명도를 정해요.
결과는 가로로 한 줄(칸마다 CELL×CELL). scripts/ui/home_v2.gd 의 IC_* 순서와 같아요.
"""
import os
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets/ui/jelly26/home_atlas.png")
OUT = os.path.join(ROOT, "assets/ui/jelly26/home_icons.png")
CELL = 160
# 이름: (x, y, w, h) — 순서 = 칸 번호
ICONS = [("jelly", (54, 1126, 142, 100)), ("calendar", (46, 1266, 88, 84)), ("flag", (52, 1428, 104, 112)),
         ("infinity", (470, 1442, 115, 76)), ("friends", (610, 168, 98, 98))]      # friends 는 둥근 버튼이라 동그라미로 오려요


def main():
    im = np.asarray(Image.open(SRC).convert("RGB")).astype(np.float32)
    out = Image.new("RGBA", (CELL * len(ICONS), CELL), (0, 0, 0, 0))
    for i, (name, (x, y, w, h)) in enumerate(ICONS):
        c = im[y:y + h, x:x + w]
        # 배경은 버튼 유리의 그러데이션이라, 네 변의 색으로 칸 안 배경을 이어 그려요(쿤스 면)
        hh, ww = c.shape[:2]
        v = np.linspace(0, 1, hh)[:, None, None]
        u = np.linspace(0, 1, ww)[None, :, None]
        top, bot = c[0][None], c[-1][None]
        lef, rig = c[:, 0][:, None], c[:, -1][:, None]
        c00, c01, c10, c11 = c[0, 0], c[0, -1], c[-1, 0], c[-1, -1]
        bg = (1 - v) * top + v * bot + (1 - u) * lef + u * rig - ((1 - u) * (1 - v) * c00 + u * (1 - v) * c01 + (1 - u) * v * c10 + u * v * c11)
        d = np.sqrt(((c - bg) ** 2).sum(axis=2))
        a = np.clip((d - 26.0) / 36.0, 0, 1)
        if name == "friends":
            yy, xx = np.mgrid[0:hh, 0:ww]
            r = np.sqrt((xx - ww / 2 + 0.5) ** 2 + (yy - hh / 2 + 0.5) ** 2)
            a = np.clip((min(ww, hh) / 2 - 3.0 - r) / 1.5, 0, 1)
        rgba = np.dstack([c, a * 255]).astype(np.uint8)
        icon = Image.fromarray(rgba, "RGBA")
        icon.thumbnail((CELL, CELL), Image.LANCZOS)
        out.paste(icon, (i * CELL + (CELL - icon.width) // 2, (CELL - icon.height) // 2))
    out.save(OUT, optimize=True)
    print("saved", OUT)


if __name__ == "__main__":
    main()
