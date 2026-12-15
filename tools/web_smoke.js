// 웹 빌드가 실제 크롬에서 켜지는지 확인 (판 물리 C++ 확장을 켠 빌드는 .wasm 이 잘못되면 엔진이 아예 안 떠요)
// 쓰는 법: node tools/web_smoke.js <내보낸 폴더> [native] [bench]
//   native 를 붙이면 「판 물리: molphys」 줄(C++ 확장 불러옴)까지 있어야 통과. 통과 0 · 실패 1
//   bench 를 붙이면 통과 뒤 #bench(C++) · #benchgd(GDScript) 로 판 물리 1200프레임을 웹에서 돌려 시간을 찍어요 (멈추면 실패)
// playwright 필요 (CI: npm i playwright && npx playwright install --with-deps chromium)
const http = require('http');
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

const dir = path.resolve(process.argv[2] || 'build/web');
const wantNative = process.argv.includes('native');
const wantBench = process.argv.includes('bench');
const MIME = { '.html': 'text/html', '.js': 'application/javascript', '.wasm': 'application/wasm', '.pck': 'application/octet-stream', '.png': 'image/png', '.json': 'application/json' };

const server = http.createServer((req, res) => {
  const f = path.join(dir, decodeURIComponent(req.url.split('?')[0]).replace(/^\/+/, '') || 'index.html');
  if (!f.startsWith(dir) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { res.writeHead(404); res.end(); return; }
  res.writeHead(200, { 'Content-Type': MIME[path.extname(f)] || 'application/octet-stream' });
  fs.createReadStream(f).pipe(res);
});

server.listen(0, async () => {
  const url = `http://127.0.0.1:${server.address().port}/index.html`;
  const b = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const p = await b.newPage({ viewport: { width: 412, height: 915 } });
  const logs = [];
  p.on('console', m => logs.push(m.text()));
  p.on('pageerror', e => logs.push('PAGEERROR: ' + e.message));
  await p.goto(url);
  const t0 = Date.now();
  let ok = false;
  while (Date.now() - t0 < 120000) {
    await p.waitForTimeout(2000);
    const started = logs.some(l => l.startsWith('Godot Engine'));
    const phys = logs.find(l => l.startsWith('판 물리:'));
    if (logs.some(l => l.startsWith('PAGEERROR'))) break;
    if (started && phys && (!wantNative || phys.includes('molphys'))) { ok = true; break; }
    if (started && phys && wantNative) break;
  }
  console.log(logs.slice(0, 30).join('\n'));
  // main 배포(native): 켜지는 것만으론 판 물리 C++ 이 진짜로 도는지 몰라요 → #bench 로 무한 판 1200프레임을 돌려 봐요.
  // 오류·멈춤이면 실패 → build.yml 이 확장 없이(GDScript) 다시 내보내요. #benchgd 는 비교용 숫자만(실패해도 통과) [2026-12-16]
  if (ok && wantNative && !wantBench && path.basename(dir) === 'web') {
    for (const h of ['#bench', '#benchgd']) {
      const q = await b.newPage({ viewport: { width: 412, height: 915 } });
      const errs = [];
      q.on('pageerror', e => errs.push(e.message));
      await q.goto(url + h);
      let r = null;
      const t1 = Date.now();
      while (Date.now() - t1 < 150000 && !r && !errs.length) {
        await q.waitForTimeout(2000);
        r = await q.evaluate(() => window.__bench || null);
      }
      console.log(`WEB_BENCH ${h}: ${r || 'no result'}${errs.length ? ' ERROR ' + errs[0] : ''}`);
      if (h === '#bench' && (!r || errs.length)) ok = false;
      await q.close();
      if (!ok) break;
    }
  }
  console.log(ok ? 'WEB_SMOKE OK' : 'WEB_SMOKE FAIL');
  // Optional visual QA for the main web export only. Never use a player's profile.
  if (ok && !wantBench && path.basename(dir) === 'web') {
    try {
      const event = process.env.GITHUB_EVENT_PATH;
      const requested = process.argv.includes('ui') || (event && process.env.GITHUB_REF === 'refs/heads/main'
        && JSON.parse(fs.readFileSync(event,'utf8')).head_commit?.message?.includes('[ui-qa]'));
      if (requested) {
        await p.close();
        let timer;
        try {
          await Promise.race([
            require('./ui_walkthrough')(b, url),
            new Promise((_,reject)=>{timer=setTimeout(()=>reject(Error('UI review time limit')),270000);})
          ]);
        } finally { clearTimeout(timer); }
      }
    } catch (err) {
      console.warn('UI review incomplete:', err.message);
    }
  }
  if (ok && wantBench) {
    for (const h of ['#bench', '#benchgd']) {
      const q = await b.newPage({ viewport: { width: 412, height: 915 } });
      const errs = [];
      q.on('pageerror', e => errs.push(e.message));
      await q.goto(url + h);
      let r = null;
      const t1 = Date.now();
      while (Date.now() - t1 < 240000 && !r && !errs.length) {
        await q.waitForTimeout(3000);
        r = await q.evaluate(() => window.__bench || null);
      }
      console.log(`WEB_BENCH ${h}: ${r || 'no result'}${errs.length ? ' ERROR ' + errs[0] : ''}`);
      if (!r || errs.length) ok = false;
      await q.close();
    }
  }
  await b.close();
  server.close();
  process.exit(ok ? 0 : 1);
});
