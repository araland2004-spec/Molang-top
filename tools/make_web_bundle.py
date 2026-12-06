#!/usr/bin/env python3
"""Godot 웹 빌드를 claude.ai 아티팩트(파일당 16MB 제한)에 올릴 수 있게 바꿔요.

사용법: python3 tools/make_web_bundle.py <godot 웹 빌드 폴더> <출력 폴더>
- index.wasm 을 15MB 조각(engine_part0.wasm ...)으로,
- index.pck 도 15MB 조각(game_data_part0.wasm ...)으로 나누고
- index.html 에 fetch 를 가로채서 다시 이어 붙이는 스크립트를 넣어요.
출력 폴더의 파일을 publish_files 로 그대로 올리면 돼요.
"""
import os, shutil, sys

CHUNK = 15_000_000   # 아티팩트 파일당 제한(16MB)보다 작게
src, dst = sys.argv[1], sys.argv[2]
if os.path.exists(dst):
    shutil.rmtree(dst)
os.makedirs(dst)
# 출력 폴더가 저장소 안에 있어도 Godot 가 PNG 등을 가져오거나(.import) 게임 데이터에 넣지 않게
open(os.path.join(dst, ".gdignore"), "w").close()
for f in ["index.js", "index.audio.worklet.js", "index.audio.position.worklet.js", "index.png", "index.icon.png", "index.apple-touch-icon.png"]:
    if os.path.exists(os.path.join(src, f)):
        shutil.copy(os.path.join(src, f), dst)


def split(src_name, prefix):
    names = []
    with open(os.path.join(src, src_name), "rb") as fh:
        i = 0
        while True:
            data = fh.read(CHUNK)
            if not data:
                break
            name = f"{prefix}{i}.wasm"
            with open(os.path.join(dst, name), "wb") as out:
                out.write(data)
            names.append(name)
            i += 1
    return names


parts = split("index.wasm", "engine_part")
data_parts = split("index.pck", "game_data_part")


def js_list(names):
    return "[" + ", ".join("'%s'" % n for n in names) + "]"


shim = """\t\t<script>
\t\t// 호스팅 파일 크기 제한(16MB) 때문에 엔진·게임 데이터를 나눠 올렸어요: index.wasm / index.pck 요청을 나눈 파일로 바꿔 이어 붙여요.
\t\t(function () {
\t\t\tconst realFetch = window.fetch.bind(window);
\t\t\tconst groups = { 'index.wasm': [%s, 'application/wasm'], 'index.pck': [%s, 'application/octet-stream'] };
\t\t\twindow.fetch = async function (input, init) {
\t\t\t\tconst url = typeof input === 'string' ? input : (input && input.url) || '';
\t\t\t\tconst name = url.split('?')[0].split('/').pop();
\t\t\t\tconst g = groups[name];
\t\t\t\tif (g) {
\t\t\t\t\tconst bufs = [];
\t\t\t\t\tfor (const p of g[0]) {
\t\t\t\t\t\tconst r = await realFetch(p, init);
\t\t\t\t\t\tif (!r.ok) return r;
\t\t\t\t\t\tbufs.push(await r.arrayBuffer());
\t\t\t\t\t}
\t\t\t\t\tconst blob = new Blob(bufs, { type: g[1] });
\t\t\t\t\treturn new Response(blob, { status: 200, headers: { 'Content-Type': g[1], 'Content-Length': String(blob.size) } });
\t\t\t\t}
\t\t\t\treturn realFetch(input, init);
\t\t\t};
\t\t})();
\t\t</script>
""" % (js_list(parts), js_list(data_parts))
html = open(os.path.join(src, "index.html"), encoding="utf-8").read()
tag = '<script src="index.js"></script>'
assert html.count(tag) == 1, "index.html 에서 index.js 태그를 못 찾았어요"
html = html.replace("\t\t" + tag, shim + "\t\t" + tag) if ("\t\t" + tag) in html else html.replace(tag, shim + tag)
open(os.path.join(dst, "index.html"), "w", encoding="utf-8").write(html)
print("ok:", sorted(os.listdir(dst)))
