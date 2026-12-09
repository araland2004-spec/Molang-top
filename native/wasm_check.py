# 진단용: python3 native/wasm_check.py <libmolphys.wasm> <index.wasm> <index.side.wasm> [함수번호 ...]
# wasm 사이드 모듈이 가져오는(import) 함수 중 엔진(index.wasm · index.side.wasm)이 내보내지 않는 것 + 타입이 다른 것 찾기
import sys
def leb(b, i):
    r = s = 0
    while True:
        x = b[i]; i += 1; r |= (x & 0x7f) << s; s += 7
        if x < 0x80: return r, i
def name(b, i):
    n, i = leb(b, i); return b[i:i+n].decode('utf-8', 'replace'), i + n
VT = {0x7f: 'i32', 0x7e: 'i64', 0x7d: 'f32', 0x7c: 'f64', 0x7b: 'v128', 0x70: 'funcref', 0x6f: 'externref'}
def parse(path):
    b = open(path, 'rb').read(); i = 8
    types = []; imports = []; funcs = []; exports = {}; nimpf = 0; names = {}
    while i < len(b):
        sid = b[i]; i += 1; sz, i = leb(b, i); end = i + sz; j = i
        if sid == 1:
            n, j = leb(b, j)
            for _ in range(n):
                j += 1; pc, j = leb(b, j); ps = [VT.get(b[j+k], hex(b[j+k])) for k in range(pc)]; j += pc
                rc, j = leb(b, j); rs = [VT.get(b[j+k], hex(b[j+k])) for k in range(rc)]; j += rc
                types.append((tuple(ps), tuple(rs)))
        elif sid == 2:
            n, j = leb(b, j)
            for _ in range(n):
                m, j = name(b, j); f, j = name(b, j); k = b[j]; j += 1
                if k == 0: t, j = leb(b, j); imports.append((m, f, 'func', types[t])); nimpf += 1
                elif k == 1: j += 1; fl, j = leb(b, j); _, j = leb(b, j); (j := leb(b, j)[1]) if fl & 1 else None; imports.append((m, f, 'table', None))
                elif k == 2: fl, j = leb(b, j); _, j = leb(b, j); (j := leb(b, j)[1]) if fl & 1 else None; imports.append((m, f, 'mem', None))
                elif k == 3: j += 2; imports.append((m, f, 'global', None))
                elif k == 4: j += 1; _, j = leb(b, j); imports.append((m, f, 'tag', None))
        elif sid == 3:
            n, j = leb(b, j)
            for _ in range(n): t, j = leb(b, j); funcs.append(types[t])
        elif sid == 7:
            n, j = leb(b, j)
            for _ in range(n):
                f, j = name(b, j); k = b[j]; j += 1; idx, j = leb(b, j)
                if k == 0:
                    ty = imports[idx][3] if idx < nimpf else funcs[idx - nimpf]
                    exports[f] = ('func', ty)
                else: exports[f] = (k, None)
        elif sid == 0:
            nm, j = name(b, j)
            if nm == 'name':
                while j < end:
                    sub = b[j]; j += 1; ssz, j = leb(b, j); send = j + ssz
                    if sub == 1:
                        n, k = leb(b, j)
                        for _ in range(n): idx, k = leb(b, k); s2, k = name(b, k); names[idx] = s2
                    j = send
        i = end
    return imports, exports, names, nimpf
side = sys.argv[1]
sys.argv = [sys.argv[0], side] + [a for a in sys.argv[2:]]
imps, sexp, names, nimpf = parse(side)
eng = {}
for p in sys.argv[2:]:
    _, e, _, _ = parse(p); eng.update(e)
missing = []; mism = []
for m, f, k, ty in imps:
    if k != 'func' or m != 'env': continue
    if f in sexp: continue
    e = eng.get(f)
    if e is None: missing.append((f, ty))
    elif e[1] != ty: mism.append((f, ty, e[1]))
print('imports(func env)', sum(1 for x in imps if x[2] == 'func'), 'missing', len(missing), 'type mismatch', len(mism))
for x in missing[:60]: print('MISSING', x)
for x in mism[:60]: print('MISMATCH', x)
print('names in name section', len(names))
for a in sys.argv[2:]:
    pass
import re
for m2 in re.findall(r'wasm-function\[(\d+)\]', open('/tmp/smoke.log').read() if __import__('os').path.exists('/tmp/smoke.log') else ''):
    print('FUNC', m2, names.get(int(m2), '?'))
