#!/usr/bin/env python3
"""몰랑이 스킨 무늬(몸 위에 입히는 투명 그림) → assets/ui/skins/*.png. 코드로만 그려요(바깥 그림 없음). 숫자가 놓이는 가운데는 비워 둬요."""
import math, os, random
from PIL import Image, ImageDraw, ImageFilter
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "ui", "skins"); os.makedirs(OUT, exist_ok=True)
N = 1024; F = 256
new = lambda: Image.new("RGBA", (N, N), (0, 0, 0, 0))
P = lambda x, y: (x * N, y * N)
def dot(d, x, y, r, c, ry=None):
    ry = ry or r; d.ellipse([(x - r) * N, (y - ry) * N, (x + r) * N, (y + ry) * N], fill=c)
def save(im, n): im.resize((F, F), Image.LANCZOS).save(os.path.join(OUT, n + ".png"))

# 꿀: 위에서 흘러내리는 꿀 + 아래쪽 옅은 벌집
im = new(); d = ImageDraw.Draw(im); s = .105
for r in range(5, 9):
    for c in range(-1, 8):
        x = c * s * 1.732 + (r % 2) * s * .866; y = r * s * 1.5 - .12
        d.line([P(x + s * .93 * math.sin(a * math.pi / 3), y + s * .93 * math.cos(a * math.pi / 3)) for a in range(7)], fill=(255, 214, 110, 120), width=11)
def edge(x):
    return .215 + .055 * math.cos(x * 2 * math.pi * 1.0) + sum(h * math.exp(-((x - m) / w) ** 4) for m, h, w in [(.17, .25, .07), (.36, .07, .07), (.60, .06, .06), (.80, .30, .075)])
mask = Image.new("L", (N, N), 0); ImageDraw.Draw(mask).polygon([P(0, 0)] + [P(i / 200, edge(i / 200)) for i in range(201)] + [P(1, 0)], fill=255)
dark = Image.new("RGBA", (N, N), (214, 122, 12, 255)); im.paste(dark, (0, 0), mask)
inner = Image.new("RGBA", (N, N), (255, 182, 38, 255)); m2 = mask.transform((N, N), Image.AFFINE, (1, 0, 0, 0, 1, 26)).filter(ImageFilter.GaussianBlur(9)); im.paste(inner, (0, 0), m2)
d = ImageDraw.Draw(im)
for x, y, r, ry in [(.15, .36, .018, .06), (.78, .39, .02, .075), (.40, .16, .075, .02)]: dot(d, x, y, r, (255, 244, 196, 235), ry)
save(im, "honey")

# 야옹: 이마 줄무늬 · 볼 · 수염 · 코입 (귀는 게임 코드가 몸 밖에 그려요)
im = new(); d = ImageDraw.Draw(im); br = (96, 52, 60, 190)
for x, l, w in [(.5, .25, .035), (.38, .20, .028), (.62, .20, .028)]:
    d.polygon([P(x - w, 0), P(x + w, 0), P(x + w * .7, l * .7), P(x, l), P(x - w * .7, l * .7)], fill=br)
for sx in (0, 1):
    q = lambda x: x if sx == 0 else 1 - x
    for y, l in [(.40, .15), (.50, .13)]: d.polygon([P(q(0), y - .025), P(q(l), y), P(q(0), y + .025)], fill=br)
    dot(d, q(.19), .70, .075, (255, 120, 150, 150), .05)
    for y0, y1 in [(.63, .60), (.71, .73)]: d.line([P(q(.02), y0), P(q(.15), (y0 + y1) / 2 + .0)], fill=(255, 255, 255, 235), width=15)
d.polygon([P(.455, .765), P(.545, .765), P(.5, .81)], fill=(255, 110, 140, 255))
for x in (.46, .54): d.arc([(x - .04) * N, .775 * N, (x + .04) * N, .855 * N], 10, 170, fill=(70, 34, 50, 255), width=13)
save(im, "cat")

# 은하수: 가장자리 짙은 밤 + 분홍 구름 띠 + 별
random.seed(7); im = new(); px = im.load()
small = Image.new("RGBA", (F, F)); sp = small.load()
for y in range(F):
    for x in range(F):
        u, v = (x + .5) / F - .5, (y + .5) / F - .5; r = math.hypot(u, v); a = math.atan2(v, u)
        arm = .5 + .5 * math.cos(2 * a + 13 * r)
        k = min(1, max(0, (r - .20) / .26)); k = k * k * (3 - 2 * k)
        base = (38, 18, 98); neb = (236, 104, 220)
        t = arm ** 3 * .75
        sp[x, y] = tuple(int(base[i] * (1 - t) + neb[i] * t) for i in range(3)) + (int(225 * k * (.72 + .28 * arm)),)
im = small.resize((N, N), Image.BICUBIC); d = ImageDraw.Draw(im)
for i in range(30):
    a = random.random() * math.tau; r = .30 + random.random() * .18; dot(d, .5 + r * math.cos(a), .5 + r * math.sin(a), random.choice([.007, .010, .013]), (255, 255, 255, 240))
for x, y, r in [(.23, .24, .07), (.80, .36, .05), (.28, .80, .05), (.70, .83, .065)]:
    d.polygon([P(x + (r if i % 2 == 0 else r * .28) * math.cos(i * math.pi / 4 - math.pi / 2), y + (r if i % 2 == 0 else r * .28) * math.sin(i * math.pi / 4 - math.pi / 2)) for i in range(8)], fill=(255, 246, 190, 255))
save(im, "galaxy")
