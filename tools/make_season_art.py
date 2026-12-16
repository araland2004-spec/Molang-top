#!/usr/bin/env python3
"""시즌 상자 몰랑이 도감 그림 (젤리 화풍) → assets/ui/dex/<id>.png. SVG 로만 그려요(바깥 그림 없음, rsvg-convert).
python3 tools/make_season_art.py   — 새 시즌은 MOLS 에 한 줄씩 더해요. 목록·날짜는 data/seasons.json"""
import os, subprocess
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "ui", "dex")
BODY = "M40 214 C34 120 92 74 160 74 C228 74 286 120 280 214 C278 250 246 262 160 262 C74 262 42 250 40 214 Z"
def grad(i, a, b, c): return f'<radialGradient id="{i}" cx=".42" cy=".3" r=".85"><stop offset="0" stop-color="{a}"/><stop offset=".58" stop-color="{b}"/><stop offset="1" stop-color="{c}"/></radialGradient>'
def face(eye="#1c1420", mouth="#3a2230", y=176, blush="#ff8fa6", my=10):
    s = ""
    for x in (118, 202):
        s += f'<ellipse cx="{x}" cy="{y}" rx="11.5" ry="14" fill="{eye}"/><circle cx="{x-4}" cy="{y-6}" r="4.6" fill="#fff"/><circle cx="{x+4}" cy="{y+5}" r="2" fill="#fff" opacity=".8"/>'
    for x in (88, 232): s += f'<ellipse cx="{x}" cy="{y+19}" rx="19" ry="14" fill="{blush}" opacity=".62" filter="url(#b4)"/>'
    return s + f'<path d="M147 {y+my} q6.5 9 13 0 q6.5 9 13 0" fill="none" stroke="{mouth}" stroke-width="5" stroke-linecap="round"/>'
GLOSS = '<ellipse cx="104" cy="112" rx="33" ry="13" transform="rotate(-32 104 112)" fill="#fff" opacity=".9" filter="url(#b1)"/><circle cx="70" cy="146" r="6" fill="#fff" opacity=".75"/><path d="M62 232 C100 254 220 254 258 232" stroke="#fff" stroke-width="6" fill="none" opacity=".35" filter="url(#b4)" stroke-linecap="round"/>'
def ear(d, fill, inner, ln):      # 왼쪽 하나 그려 거울로
    e = f'<path d="{d}" fill="{fill}" stroke="{ln}" stroke-width="3"/><g transform="translate(0 0)">{inner}</g>'
    return e + f'<g transform="translate(320 0) scale(-1 1)">{e}</g>'
def svg(cols, ln, back="", front="", belly=None, fc=None):
    b = f'<ellipse cx="160" cy="246" rx="82" ry="46" fill="{belly}" opacity=".85" filter="url(#b4)" clip-path="url(#c)"/>' if belly else ""
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 320 280" width="640" height="560"><defs>{grad("g",*cols)}<clipPath id="c"><path d="{BODY}"/></clipPath>
<filter id="b1" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="2"/></filter><filter id="b4" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="5"/></filter></defs>
{back}<path d="{BODY}" fill="url(#g)" stroke="{ln}" stroke-width="3.5"/>{b}<path d="{BODY}" fill="none" stroke="#fff" stroke-width="9" opacity=".30" clip-path="url(#c)" transform="translate(160 168) scale(.95) translate(-160 -168)" filter="url(#b1)"/>{face(**(fc or {}))}{GLOSS}{front}</svg>'''
def flake(x, y, r, c="#fff", o=1, w=3.4):
    s = f'<g transform="translate({x} {y})" stroke="{c}" stroke-width="{w}" stroke-linecap="round" opacity="{o}">'
    for a in range(0, 360, 60): s += f'<g transform="rotate({a})"><path d="M0 0 V{-r} M0 {-r*.62} l{-r*.26} {-r*.24} M0 {-r*.62} l{r*.26} {-r*.24}"/></g>'
    return s + "</g>"
def scarf(c, d, knot=212):
    return f'<path d="M50 214 C96 246 224 246 270 214 L275 238 C226 272 94 272 45 238 Z" fill="{c}" stroke="{d}" stroke-width="3"/>' + "".join(f'<path d="M{x} {y} l5 24" stroke="#fff" stroke-width="6" opacity=".75"/>' for x, y in ((92, 233), (130, 240), (172, 241), (236, 229))) + f'<path d="M{knot-14} 236 l34 -4 l10 42 q-18 10 -34 3 Z" fill="{c}" stroke="{d}" stroke-width="3"/><path d="M{knot-8} 262 l32 -3" stroke="#fff" stroke-width="6" opacity=".75"/>'
MOLS = {
 "snowbunny": svg(("#ffffff", "#eef4ff", "#b9cdf2"), "#93a9d8",
   back=ear("M96 100 C66 60 66 6 92 4 C120 2 130 52 128 92 Z", "#f3f7ff", '<path d="M100 84 C82 56 82 22 94 20 C108 20 114 52 113 82 Z" fill="#ffb9cf"/>', "#93a9d8"),
   front=scarf("#ff7f9c", "#d95577") + flake(226, 106, 15, "#8fb4f5", .9)),
 "reindeer": svg(("#e9b98a", "#c98a58", "#935a34"), "#7a4626", belly="#fbe6cc",
   back=ear("M70 128 C34 112 22 88 34 80 C56 72 88 92 98 112 Z", "#c98a58", '<path d="M72 116 C50 106 42 94 46 90 C58 88 76 100 84 110 Z" fill="#ffc3a8"/>', "#7a4626")
     + "".join(f'<g transform="{t}"><path d="M122 92 C112 64 100 48 80 34 M112 66 C100 66 88 62 78 54 M104 50 C106 38 104 26 98 14" fill="none" stroke="#7a4a28" stroke-width="13" stroke-linecap="round"/><path d="M122 92 C112 64 100 48 80 34 M112 66 C100 66 88 62 78 54 M104 50 C106 38 104 26 98 14" fill="none" stroke="#b98350" stroke-width="7.5" stroke-linecap="round"/></g>' for t in ("", "translate(320 0) scale(-1 1)")),
   front='<path d="M132 84 q28 -20 56 0 q-28 16 -56 0" fill="#4fae6a" stroke="#2e7c48" stroke-width="3"/><circle cx="152" cy="82" r="8" fill="#ff5d6c"/><circle cx="168" cy="80" r="8" fill="#ff5d6c"/><circle cx="150" cy="79" r="2.5" fill="#fff"/><circle cx="166" cy="77" r="2.5" fill="#fff"/>'),
 "snowfox": svg(("#fbfdff", "#d9e8fb", "#9dbbe6"), "#7f9fd0", belly="#ffffff",
   back=ear("M62 138 C46 82 50 30 66 22 C92 30 124 66 134 92 Z", "#dceafc", '<path d="M76 108 C68 76 68 50 74 46 C90 54 108 76 114 92 Z" fill="#a9c2f2"/><path d="M50 60 C52 36 58 24 66 22 C78 26 92 38 102 50 C84 46 66 50 50 60 Z" fill="#8aa8df"/>', "#7f9fd0")
     + '<path d="M262 236 C318 236 322 168 290 148 C300 176 284 196 254 202 Z" fill="#d9e8fb" stroke="#7f9fd0" stroke-width="3"/><path d="M290 148 C312 162 314 188 306 204 C302 186 298 170 290 148 Z" fill="#fff"/>',
   front=flake(160, 112, 17, "#7fa6ee", .95)),
 "snowman": svg(("#ffffff", "#f4f8ff", "#c4d4ee"), "#9db0d6",
   back='<path d="M36 206 C14 196 8 176 4 160 M18 188 L4 190" stroke="#8a5a3a" stroke-width="7" fill="none" stroke-linecap="round"/><path d="M284 206 C306 196 312 176 316 160 M302 188 L316 190" stroke="#8a5a3a" stroke-width="7" fill="none" stroke-linecap="round"/>',
   front='<path d="M152 160 q32 2 46 12 q-24 8 -46 4 Z" fill="#ff9a3d" stroke="#d8701c" stroke-width="2.5"/>' + scarf("#5aa7f0", "#3878bd", 98)
     + '<g transform="rotate(-7 160 70)"><path d="M112 72 L118 16 Q160 4 202 16 L208 72 Z" fill="#4a3f74" stroke="#2c2450" stroke-width="3.5"/><path d="M113 60 L207 60 L208 74 L112 74 Z" fill="#ff7f9c"/><ellipse cx="160" cy="78" rx="78" ry="13" fill="#57498a" stroke="#2c2450" stroke-width="3.5"/><path d="M132 22 q-5 18 -6 34" stroke="#fff" stroke-width="6" opacity=".35" fill="none" stroke-linecap="round"/></g>', fc=dict(y=168, my=20)),
}
if __name__ == "__main__":
    from PIL import Image
    import io
    for k, s in MOLS.items():
        png = subprocess.run(["rsvg-convert", "-w", "960"], input=s.encode(), stdout=subprocess.PIPE, check=True).stdout
        im = Image.open(io.BytesIO(png)).convert("RGBA"); im = im.crop(im.getbbox()); im.thumbnail((330, 310), Image.LANCZOS); im.save(os.path.join(OUT, k + ".png")); print(k, im.size)
