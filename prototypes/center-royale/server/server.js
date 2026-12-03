// 센터 로얄 — 온라인 멀티 서버 (1단계: 방 · 대기실 · 시작 신호 · 위치 중계)
// 실행: node server/server.js   (PORT=8787 기본, 의존성 없음)
// 브라우저: http://<이 PC 주소>:8787/?online   (같은 와이파이의 폰도 이 주소로)
//
// 지금 서버가 하는 일
//  - 방(기본 'main', ?room=이름)마다 사람 최대 16명. 빈자리는 각 클라이언트에서 봇이 채움
//  - 방장(먼저 들어온 사람)이 시작 → 서버가 시드와 자리(slot 0~15)를 나눠 줌 → 모두 같은 섬
//  - 각자 보낸 내 위치를 10Hz 스냅샷으로 방 전체에 중계, 핑 응답
// 아직 안 하는 일 (README 로드맵 하위 항목): 서버 권한 판정(마감·정원·탈락·도전 배틀), 봇 공유, 지연 보정
'use strict';
const http = require('http');
const fs = require('fs');
const path = require('path');
const { accept } = require('./ws');

const PORT = +process.env.PORT || 8787;
const MAX = 16;
const SNAP_HZ = 10;
const ROOT = path.join(__dirname, '..');

const rooms = new Map(); // name → room
let nextCid = 1;

function room(name) {
  let r = rooms.get(name);
  if (!r) { r = { name, clients: [], host: null, state: 'lobby', seed: 0, round: 0 }; rooms.set(name, r); }
  return r;
}
const send = (c, m) => c.conn.send(JSON.stringify(m));
const bcast = (r, m) => { const s = JSON.stringify(m); for (const c of r.clients) c.conn.send(s); };
function lobbyMsg(r) {
  return { t: 'lobby', room: r.name, state: r.state, host: r.host && r.host.id, max: MAX, round: r.round,
    players: r.clients.map(c => ({ id: c.id, name: c.name, slot: c.slot })) };
}
function cleanName(s) { s = String(s || '').replace(/[\u0000-\u001f<>]/g, '').trim().slice(0, 8); return s || '손님'; }

function startRound(r) {
  r.state = 'play'; r.round++;
  r.seed = (Math.random() * 0x7fffffff) >>> 0 || 1;
  // 사람 자리: 0~15 중 무작위로 (봇 자리와 섞이게)
  const slots = [...Array(MAX).keys()];
  for (let i = slots.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [slots[i], slots[j]] = [slots[j], slots[i]]; }
  r.clients.forEach((c, i) => { c.slot = slots[i]; c.st = null; c.inRound = true; });
  bcast(r, { t: 'start', seed: r.seed, round: r.round, humans: r.clients.map(c => ({ id: c.id, name: c.name, slot: c.slot })) });
}

function onMessage(c, raw) {
  let m; try { m = JSON.parse(raw); } catch (e) { return; }
  if (!m || typeof m.t !== 'string') return;
  const r = c.room;
  if (m.t === 'hello') {
    if (r) return;
    const rm = room(String(m.room || 'main').slice(0, 20));
    if (rm.clients.length >= MAX) { send(c, { t: 'full' }); c.conn.close(); return; }
    c.name = cleanName(m.name); c.room = rm; c.slot = -1; c.inRound = false;
    rm.clients.push(c); if (!rm.host) rm.host = c;
    send(c, { t: 'welcome', id: c.id, room: rm.name });
    bcast(rm, lobbyMsg(rm));
    return;
  }
  if (!r) return;
  if (m.t === 'start') { if (r.host === c) startRound(r); return; }
  if (m.t === 'lobby') { if (r.host === c) { r.state = 'lobby'; for (const k of r.clients) { k.inRound = false; k.slot = -1; } bcast(r, lobbyMsg(r)); } return; }
  if (m.t === 'st') {
    if (!c.inRound) return;
    const n = v => (typeof v === 'number' && isFinite(v) ? Math.round(v * 100) / 100 : 0);
    c.st = [c.slot, n(m.x), n(m.z), n(m.yaw), m.alive ? 1 : 0, typeof m.cause === 'string' ? m.cause.slice(0, 12) : '', m.center == null ? -1 : (m.center | 0), m.battle ? 1 : 0];
    return;
  }
  if (m.t === 'ping') { send(c, { t: 'pong', c: m.c }); return; }
}

function onClose(c) {
  const r = c.room; if (!r) return;
  r.clients = r.clients.filter(k => k !== c);
  if (r.host === c) r.host = r.clients[0] || null;
  if (!r.clients.length) { rooms.delete(r.name); return; }
  if (c.inRound) bcast(r, { t: 'left', slot: c.slot, id: c.id });
  bcast(r, lobbyMsg(r));
}

// 10Hz 스냅샷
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
  if (p === '/health') { res.writeHead(200, { 'content-type': 'application/json' }); res.end(JSON.stringify({ ok: true, rooms: [...rooms.values()].map(r => ({ name: r.name, n: r.clients.length, state: r.state })) })); return; }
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
