#!/usr/bin/env python3
"""Godot 웹 빌드를 claude.ai 아티팩트(파일당 20MB 제한)에 올릴 수 있게 바꿔요.

사용법: python3 tools/make_web_bundle.py <godot 웹 빌드 폴더> <출력 폴더>
- index.wasm 을 19MB 조각(engine_part0.wasm ...)으로 나누고
- index.pck 를 game_data.wasm 으로 이름을 바꾸고
- index.html 에 fetch 를 가로채서 다시 이어 붙이는 스크립트를 넣어요.
출력 폴더의 파일을 publish_files 로 그대로 올리면 돼요.
"""
import os, shutil, sys

CHUNK = 19_000_000
src, dst = sys.argv[1], sys.argv[2]
if os.path.exists(dst):
    shutil.rmtree(dst)
os.makedirs(dst)
for f in ["index.js", "index.audio.worklet.js", "index.audio.position.worklet.js", "index.png", "index.icon.png"]:
    if os.path.exists(os.path.join(src, f)):
        shutil.copy(os.path.join(src, f), dst)
shutil.copy(os.path.join(src, "index.pck"), os.path.join(dst, "game_data.wasm"))
parts = []
with open(os.path.join(src, "index.wasm"), "rb") as fh:
    i = 0
    while True:
        data = fh.read(CHUNK)
        if not data:
            break
        name = f"engine_part{i}.wasm"
        with open(os.path.join(dst, name), "wb") as out:
            out.write(data)
        parts.append(name)
        i += 1

shim = """\t\t<script>
\t\t// 호스팅 파일 크기 제한(20MB) 때문에 엔진을 나눠 올렸어요: index.wasm / index.pck 요청을 나눈 파일로 바꿔 이어 붙여요.
\t\t(function () {
\t\t\tconst realFetch = window.fetch.bind(window);
\t\t\tconst parts = %s;
\t\t\twindow.fetch = async function (input, init) {
\t\t\t\tconst url = typeof input === 'string' ? input : (input && input.url) || '';
\t\t\t\tconst name = url.split('?')[0].split('/').pop();
\t\t\t\tif (name === 'index.wasm') {
\t\t\t\t\tconst bufs = [];
\t\t\t\t\tfor (const p of parts) {
\t\t\t\t\t\tconst r = await realFetch(p, init);
\t\t\t\t\t\tif (!r.ok) return r;
\t\t\t\t\t\tbufs.push(await r.arrayBuffer());
\t\t\t\t\t}
\t\t\t\t\tconst blob = new Blob(bufs, { type: 'application/wasm' });
\t\t\t\t\treturn new Response(blob, { status: 200, headers: { 'Content-Type': 'application/wasm', 'Content-Length': String(blob.size) } });
\t\t\t\t}
\t\t\t\tif (name === 'index.pck') {
\t\t\t\t\tconst r = await realFetch('game_data.wasm', init);
\t\t\t\t\tif (!r.ok) return r;
\t\t\t\t\tconst blob = await r.blob();
\t\t\t\t\treturn new Response(blob, { status: 200, headers: { 'Content-Type': 'application/octet-stream', 'Content-Length': String(blob.size) } });
\t\t\t\t}
\t\t\t\treturn realFetch(input, init);
\t\t\t};
\t\t})();
\t\t</script>
""" % ("[" + ", ".join("'%s'" % p for p in parts) + "]")
html = open(os.path.join(src, "index.html"), encoding="utf-8").read()
tag = '<script src="index.js"></script>'
assert html.count(tag) == 1, "index.html 에서 index.js 태그를 못 찾았어요"
html = html.replace("\t\t" + tag, shim + "\t\t" + tag) if ("\t\t" + tag) in html else html.replace(tag, shim + tag)
open(os.path.join(dst, "index.html"), "w", encoding="utf-8").write(html)
print("ok:", sorted(os.listdir(dst)))
