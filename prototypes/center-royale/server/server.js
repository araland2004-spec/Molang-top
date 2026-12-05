// 센터 로얄 — 온라인 멀티 서버 (1단계: 방 · 대기실 · 시작 신호 · 위치 중계 / 2-2: 방마다 규칙 sim 30Hz + 입력 받기)
// 실행: node server/server.js   (PORT=8787 기본, 의존성 없음)
// 브라우저: http://<이 PC 주소>:8787/?online   (같은 와이파이의 폰도 이 주소로)
//
// 지금 서버가 하는 일
//  - 방(기본 'main', ?room=이름)마다 사람 최대 16명. 빈자리는 각 클라이언트에서 봇이 채움
//  - 방장(먼저 들어온 사람)이 시작 → 서버가 시드와 자리(slot 0~15)를 나눠 줌 → 모두 같은 섬
//  - 각자 보낸 내 위치를 10Hz 스냅샷으로 방 전체에 중계, 핑 응답
//  - (2-2) 판이 시작되면 방마다 index.html 의 규칙 코드(rules-loader)로 판 전체를 30Hz 로 돌림
//    사람 자리는 클라이언트가 보낸 입력('in': 이동 벡터 + acts)으로, 나머지는 봇. 나간 사람 자리는 봇이 이어받음
//    지금은 서버 판의 요약('sv', 2Hz)만 보냄 — 클라 화면은 아직 자기 규칙으로 그림 (2-3 에서 스냅샷으로 바꿈)
// 아직 안 하는 일 (README 로드맵 하위 항목): 서버 판 스냅샷으로 그리기(2-3), 서버 이벤트 전달(2-4), 지연 보정
'use strict';
const http = require('http');
const fs = require('fs');
const path = require('path');
const { accept } = require('./ws');
const { loadRules } = require('./rules-loader');

const PORT = +process.env.PORT || 8787;
const MAX = 16;
const SNAP_HZ = 10;
const SIM_HZ = 30, SIM_DT = 1 / SIM_HZ, SV_HZ = 2;
const RULES = loadRules(); // index.html 을 고치면 서버를 다시 켜야 반영돼요
const ACTS = new Set(['chal', 'heal', 'bite', 'dash', 'special', 'cmd_attack', 'cmd_dodge', 'cmd_special', 'item_heal', 'item_snack', 'item_shell', 'item_orb', 'skip']);
const ROOT = path.join(__dirname, '..');

const rooms = new Map(); // name → room
let nextCid = 1;

function room(name) {
  let r = rooms.get(name);
  if (!r) { r = { name, clients: [], host: null, state: 'lobby', seed: 0, round: 0, fast: false, sim: null, result: null }; rooms.set(name, r); }
  return r;
}
const send = (c, m) => c.conn.send(JSON.stringify(m));
const bcast = (r, m) => { const s = JSON.stringify(m); for (const c of r.clients) c.conn.send(s); };
function lobbyMsg(r) {
  return { t: 'lobby', room: r.name, state: r.state, host: r.host && r.host.id, max: MAX, round: r.round,
    players: r.clients.map(c => ({ id: c.id, name: c.name, slot: c.slot })) };
}
function cleanName(s) { s = String(s || '').replace(/[\u0000-\u001f<>]/g, '').trim().slice(0, 8); return s || '손님'; }

function startRound(r, o = {}) {
  r.state = 'play'; r.round++;
  r.seed = (Math.random() * 0x7fffffff) >>> 0 || 1;
  r.fast = !!o.fast; r.result = null; // 방장의 ?fast 를 모두에게 (전엔 각자 자기 주소 옵션을 써서 마감 시간이 사람마다 달랐음)
  // 사람 자리: 0~15 중 무작위로 (봇 자리와 섞이게)
  const slots = [...Array(MAX).keys()];
  for (let i = slots.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [slots[i], slots[j]] = [slots[j], slots[i]]; }
  r.clients.forEach((c, i) => { c.slot = slots[i]; c.st = null; c.inRound = true; });
  startSim(r);
  bcast(r, { t: 'start', seed: r.seed, round: r.round, fast: r.fast, humans: r.clients.map(c => ({ id: c.id, name: c.name, slot: c.slot })) });
}

// ---- 2-2: 방마다 규칙 sim (클라와 같은 시드·같은 규칙 코드)
function startSim(r) {
  const sim = RULES.create();
  const G = sim.newGame({ seed: r.seed, fast: r.fast, people: r.clients.map(c => c.slot) });
  for (const c of r.clients) { const p = G.players[c.slot]; p.name = c.name; if (c.auto) p.ai = true; }
  r.sim = sim; r.simLast = Date.now(); r.simAcc = 0; r.svT = 0; r.endAt = 0;
  r.evN = {}; sim.on(type => { r.evN[type] = (r.evN[type] || 0) + 1; }); // 2-4 에서 자리별로 보낼 이벤트 (지금은 개수만)
}
function botTakeover(r, c) {
  const p = r.sim && c.slot >= 0 && r.sim.G.players[c.slot]; if (!p) return;
  p.human = false; p.ai = true; p.goal = null; p.think = 0; p.input.x = p.input.z = 0; p.input.acts.length = 0;
}
function simTick(r) {
  const now = Date.now();
  r.simAcc = Math.min(0.25, r.simAcc + (now - r.simLast) / 1000); r.simLast = now; // 서버가 잠깐 멈춰도 한꺼번에 몰아 돌리지 않게
  const G = r.sim.G;
  while (r.simAcc >= SIM_DT) { r.simAcc -= SIM_DT; r.sim.update(SIM_DT); }
  if (G.state === 'end' && !r.endAt) { r.endAt = now; r.result = { winners: G.result.winners.map(p => p.id), t: Math.round(G.t) }; }
  r.svT -= 1 / SIM_HZ;
  if (r.svT <= 0) { r.svT = 1 / SV_HZ; bcast(r, svMsg(r)); }
}
// 서버 판 요약 (2-3 에서 전체 스냅샷으로 바뀜). h: 사람 자리 [자리, x, z, 살아있음, 센터]
function svMsg(r) {
  const G = r.sim.G, rd = v => Math.round(v * 100) / 100;
  return { t: 'sv', st: G.state, tl: rd(Math.max(0, G.timeLeft)), ph: G.phase, alive: G.players.filter(p => p.alive).length, gt: rd(G.t),
    h: r.clients.filter(c => c.inRound).map(c => { const p = G.players[c.slot]; return [c.slot, rd(p.x), rd(p.z), p.alive ? 1 : 0, p.center ? p.center.id : -1]; }),
    win: r.result ? r.result.winners : null };
}

function onMessage(c, raw) {
  let m; try { m = JSON.parse(raw); } catch (e) { return; }
  if (!m || typeof m.t !== 'string') return;
  const r = c.room;
  if (m.t === 'hello') {
    if (r) return;
    const rm = room(String(m.room || 'main').slice(0, 20));
    if (rm.clients.length >= MAX) { send(c, { t: 'full' }); c.conn.close(); return; }
    c.name = cleanName(m.name); c.room = rm; c.slot = -1; c.inRound = false; c.auto = !!m.auto;
    rm.clients.push(c); if (!rm.host) rm.host = c;
    send(c, { t: 'welcome', id: c.id, room: rm.name });
    bcast(rm, lobbyMsg(rm));
    return;
  }
  if (!r) return;
  if (m.t === 'start') { if (r.host === c) startRound(r, { fast: !!m.fast }); return; }
  if (m.t === 'lobby') { if (r.host === c) { r.state = 'lobby'; r.sim = null; for (const k of r.clients) { k.inRound = false; k.slot = -1; } bcast(r, lobbyMsg(r)); } return; }
  if (m.t === 'st') {
    if (!c.inRound) return;
    const n = v => (typeof v === 'number' && isFinite(v) ? Math.round(v * 100) / 100 : 0);
    c.st = [c.slot, n(m.x), n(m.z), n(m.yaw), m.alive ? 1 : 0, typeof m.cause === 'string' ? m.cause.slice(0, 12) : '', m.center == null ? -1 : (m.center | 0), m.battle ? 1 : 0];
    return;
  }
  if (m.t === 'in') {
    // 사람 입력: 이동 벡터(월드 방향, 길이 1 이하) + 이번에 누른 것들. 판정은 서버 sim 이 함
    if (!c.inRound || !r.sim) return;
    let x = typeof m.x === 'number' && isFinite(m.x) ? m.x : 0, z = typeof m.z === 'number' && isFinite(m.z) ? m.z : 0;
    const l = Math.hypot(x, z); if (l > 1) { x /= l; z /= l; }
    r.sim.setMove(c.slot, x, z);
    if (Array.isArray(m.a)) for (const a of m.a.slice(0, 8)) if (ACTS.has(a)) r.sim.act(c.slot, a);
    return;
  }
  if (m.t === 'ping') { send(c, { t: 'pong', c: m.c }); return; }
}

function onClose(c) {
  const r = c.room; if (!r) return;
  r.clients = r.clients.filter(k => k !== c);
  if (r.host === c) r.host = r.clients[0] || null;
  if (!r.clients.length) { rooms.delete(r.name); return; }
  if (c.inRound) { botTakeover(r, c); bcast(r, { t: 'left', slot: c.slot, id: c.id }); }
  bcast(r, lobbyMsg(r));
}

// 30Hz 규칙 sim
setInterval(() => { for (const r of rooms.values()) if (r.sim) { try { simTick(r); } catch (e) { console.error('sim 오류', r.name, e); r.sim = null; } } }, 1000 / SIM_HZ);

// 10Hz 스냅샷 (1단계 위치 중계 — 2-3 에서 서버 판 스냅샷으로 대체)
setInterval(() => {
  for (const r of rooms.values()) {
    if (r.state !== 'play') continue;
    const p = r.clients.filter(c => c.inRound && c.st).map(c => c.st);
    if (p.length) bcast(r, { t: 'snap', p });
  }
}, 1000 / SNAP_HZ);

// 같은 폴더의 index.html 도 같이 내려줌 (폰에서 바로 열 수 있게)
const MIME = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.md': 'text/plain; charset=utf-8' };
const server = http.createServer((req, res) => {
  let p = decodeURIComponent((req.url || '/').split('?')[0]);
  if (p === '/') p = '/index.html';
  if (p === '/health') { res.writeHead(200, { 'content-type': 'application/json' }); res.end(JSON.stringify({ ok: true, rooms: [...rooms.values()].map(r => ({ name: r.name, n: r.clients.length, state: r.state, sim: r.sim ? { st: r.sim.G.state, t: Math.round(r.sim.G.t), phase: r.sim.G.phase, alive: r.sim.G.players.filter(p => p.alive).length, battles: r.sim.G.battles.length, ev: r.evN, result: r.result || null } : null })) })); return; }
  const f = path.join(ROOT, path.normalize(p));
  if (!f.startsWith(ROOT) || f.includes(path.sep + 'server' + path.sep) || !fs.existsSync(f) || !fs.statSync(f).isFile()) { res.writeHead(404); res.end('not found'); return; }
  res.writeHead(200, { 'content-type': MIME[path.extname(f)] || 'application/octet-stream', 'cache-control': 'no-cache' });
  fs.createReadStream(f).pipe(res);
});
server.on('upgrade', (req, socket) => {
  const conn = accept(req, socket); if (!conn) return;
  const c = { id: nextCid++, conn, room: null, name: '', slot: -1, st: null, inRound: false };
  conn.onmessage = raw => onMessage(c, raw);
  conn.onclose = () => onClose(c);
});
server.listen(PORT, () => console.log(`센터 로얄 서버: http://localhost:${PORT}/?online  (ws 같은 주소)`));
