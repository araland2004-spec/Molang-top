#!/usr/bin/env python3
"""홈 화면 리소스 만들기 (디렉터 시안 2026-12-08 → assets/ui/jelly26/home_atlas.png)

    python3 tools/make_home_atlas.py

시안 그림(tools/ui_kit/src/home_20261208.png, 841x1870)에서
 1) 게임이 바꿔 쓰는 글자 자리(젤리·보석 수, 이름, 스테이지 번호 …)를 옆 유리 면으로 덮고
 2) 버튼마다 둥근 모양으로 오려 배경을 투명하게 (하늘이 버튼 사이로 이어져 보이게)
 3) 퀘스트 빨간 점은 따로 떼어 (DOT 자리) 받을 보상이 있을 때만 보이게
한 장으로 저장해요. 좌표는 scripts/ui/island_home.gd 와 같아요. 새 시안이 오면 SRC 와 좌표만 바꿔 다시 돌려요.
"""
import os
import random
import numpy as np
import cv2
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "tools/ui_kit/src/home_20261208.png")
OUT = os.path.join(ROOT, "assets/ui/jelly26/home_atlas.png")
OUT_BG = os.path.join(ROOT, "assets/ui/jelly26/home_bg.jpg")
# 아래 탭의 다른 상태 (시안엔 홈 = 민트(고른 탭), 나머지 = 보라만 있어서 색을 돌려 만들어요). 아틀라스 빈 가운데에 둬요
ALT_Y = 460
ALT = {"nav_home": 14, "nav_dex": 227, "nav_rank": 429, "nav_shop": 631}     # 같은 x, y 는 ALT_Y + (원래 y − 1582)
ISLAND = (70, 540, 778, 1036)      # 시안 속 섬 그림 (배경을 만들 때 지워요 — 게임은 진짜 3D 섬을 그려요)

# 버튼 모양: (x0, y0, x1, y1, 모서리 반지름)
SHAPES = {
    "jelly": (24, 58, 278, 140, 41), "gem": (288, 58, 528, 140, 41),
    "share": (541, 57, 625, 141, 42), "friends": (640, 57, 724, 141, 42), "settings": (739, 57, 823, 141, 42),
    "profile": (16, 160, 554, 310, 75), "quest": (560, 172, 826, 298, 40),
    "farm": (18, 1098, 824, 1242, 50), "daily": (18, 1247, 824, 1370, 45),
    "stage": (16, 1378, 422, 1560, 52), "endless": (424, 1378, 826, 1560, 52),
    "nav_home": (14, 1582, 226, 1824, 55), "nav_dex": (227, 1590, 425, 1818, 55),
    "nav_rank": (429, 1590, 627, 1818, 55), "nav_shop": (631, 1590, 826, 1818, 55),
}
# 글자 지우기: (x0, y0, x1, y1, 깨끗한 세로 줄 x) — 그 줄을 가로로 늘여 덮어요
WIPES = [
    (106, 68, 232, 130, 212), (370, 68, 478, 130, 456),
    (172, 178, 540, 288, 166),
    (618, 1138, 760, 1198, 613),
    (196, 1272, 528, 1348, 182), (586, 1272, 758, 1348, 572),
    (168, 1424, 400, 1514, 162),
]
DOT_SRC = (784, 168, 828, 212)      # 시안의 빨간 점
DOT = (20, 340)                     # 아틀라스에서 점을 둘 자리 (빈 가운데)


def recolor(tile: Image.Image, to_mint: bool) -> Image.Image:
    """보라 탭 ↔ 민트 탭: 바탕 색조만 돌리고(보라 250° ↔ 민트 164°) 아이콘(금색·분홍·흰색)은 그대로"""
    hsv = cv2.cvtColor(np.asarray(tile.convert("RGB")), cv2.COLOR_RGB2HSV_FULL).astype(np.float32)
    h = hsv[..., 0] * 360.0 / 255.0
    base, dh, ks, kv = (252.0, -88.0, 1.3, 1.22) if to_mint else (165.0, 88.0, 0.76, 0.84)
    dist = np.abs(((h - base + 180.0) % 360.0) - 180.0)
    w = np.clip((48.0 - dist) / 22.0, 0.0, 1.0)          # 바탕 색조에 가까울수록 1
    w = cv2.GaussianBlur(w, (0, 0), 1.0)
    out = hsv.copy()
    out[..., 0] = ((h + dh * w) % 360.0) * 255.0 / 360.0
    out[..., 1] = np.clip(hsv[..., 1] * (1 + (ks - 1) * w), 0, 255)
    out[..., 2] = np.clip(hsv[..., 2] * (1 + (kv - 1) * w), 0, 255)
    return Image.fromarray(cv2.cvtColor(out.astype(np.uint8), cv2.COLOR_HSV2RGB_FULL))


def make_bg(src: Image.Image) -> None:
    """버튼·섬을 지운 하늘만: 지운 곳은 둘레 하늘을 넓게 번지게 채우고 별을 조금 뿌려요"""
    a = np.asarray(src).astype(np.float32)
    m = Image.new("L", src.size, 255)
    d = ImageDraw.Draw(m)
    for (x0, y0, x1, y1, r) in SHAPES.values():
        d.rounded_rectangle((x0 - 14, y0 - 14, x1 + 14, y1 + 16), radius=r + 14, fill=0)
    d.rounded_rectangle(ISLAND, radius=110, fill=0)
    d.rectangle((760, 150, 841, 230), fill=0)
    keep = np.asarray(m).astype(np.float32) / 255.0
    # 지운 곳은 「줄마다 하늘 가운데값」으로 만든 세로 그러데이션으로 채워요 (하늘이 위아래로만 변해서 자연스러움)
    h = a.shape[0]
    rows = np.zeros((h, 3), np.float32)
    have = np.zeros(h, bool)
    for y in range(h):
        k = keep[y] > 0.5
        if k.sum() > 60:
            rows[y] = np.median(a[y][k], axis=0)
            have[y] = True
    ys = np.arange(h)
    for c in range(3):
        rows[:, c] = np.interp(ys, ys[have], rows[have, c])
    rows = cv2.GaussianBlur(rows.reshape(h, 1, 3), (0, 0), 30).reshape(h, 3)
    fill = np.repeat(rows[:, None, :], a.shape[1], axis=1)
    soft = cv2.GaussianBlur(keep, (0, 0), 16)[..., None]
    soft = np.clip((soft - 0.5) * 2.0, 0, 1) * keep[..., None]      # 지운 곳 안쪽으로는 번지지 않게, 바깥쪽에서 서서히
    out = a * soft + fill * (1 - soft)
    rnd = random.Random(26)
    img = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8))
    dr = ImageDraw.Draw(img, "RGBA")
    n = 0
    while n < 70:
        x, y = rnd.randrange(8, src.size[0] - 8), rnd.randrange(8, src.size[1] - 8)
        if keep[y, x] > 0.5:
            continue
        n += 1
        r = rnd.choice([1, 1, 1, 2])
        al = rnd.randrange(120, 230)
        dr.ellipse((x - r, y - r, x + r, y + r), fill=(215, 225, 255, al))
        if r == 2 and rnd.random() < 0.5:
            dr.line((x - 5, y, x + 5, y), fill=(215, 225, 255, al // 2)); dr.line((x, y - 5, x, y + 5), fill=(215, 225, 255, al // 2))
    img.save(OUT_BG, quality=90)
    print("saved", OUT_BG)


def main():
    im = Image.open(SRC).convert("RGB")
    make_bg(im)
    dot = im.crop(DOT_SRC)
    # 퀘스트 버튼 오른쪽 위 모서리의 빨간 점을 왼쪽 위 모서리를 뒤집어 덮기
    x0, y0, x1, y1, _ = SHAPES["quest"]
    w, h = 44, 44
    corner = im.crop((x0, y0 - 6, x0 + w, y0 - 6 + h)).transpose(Image.FLIP_LEFT_RIGHT)
    im.paste(corner, (x1 - w, y0 - 6))
    for (a, b, c, d, sx) in WIPES:
        col = im.crop((sx, b, sx + 2, d)).resize((c - a, d - b), Image.BILINEAR)
        # 오른쪽 끝 26px 은 서서히 섞어 이음매가 안 보이게
        fm = Image.new("L", col.size, 255)
        fd = ImageDraw.Draw(fm)
        for i in range(26):
            fd.line((col.size[0] - 1 - i, 0, col.size[0] - 1 - i, col.size[1]), fill=int(255 * i / 26))
        im.paste(col, (a, b), fm)
    mask = Image.new("L", im.size, 0)
    dr = ImageDraw.Draw(mask)
    for (a, b, c, d, r) in SHAPES.values():
        dr.rounded_rectangle((a, b, c, d), radius=r, fill=255)
    # 아래 탭의 다른 상태를 빈 가운데에 (홈 → 보라, 나머지 → 민트)
    for k, ax in ALT.items():
        a, b, c, d, r = SHAPES[k]
        ay = ALT_Y + (b - 1582)
        im.paste(recolor(im.crop((a, b, c, d)), k != "nav_home"), (ax, ay))
        dr.rounded_rectangle((ax, ay, ax + c - a, ay + d - b), radius=r, fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(2.2))
    out = im.convert("RGBA")
    out.putalpha(mask)
    # 빨간 점 (둥글게 오려서)
    dm = Image.new("L", dot.size, 0)
    ImageDraw.Draw(dm).ellipse((3, 3, dot.size[0] - 4, dot.size[1] - 4), fill=255)
    dm = dm.filter(ImageFilter.GaussianBlur(1.2))
    d2 = dot.convert("RGBA")
    d2.putalpha(dm)
    out.paste(d2, DOT)
    out.save(OUT, optimize=True)
    print("saved", OUT, out.size)


if __name__ == "__main__":
    main()
