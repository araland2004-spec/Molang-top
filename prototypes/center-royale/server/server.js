// 센터 로얄 — 온라인 멀티 서버 (1단계: 방 · 대기실 · 시작 신호 / 2-2: 방마다 규칙 sim 30Hz + 입력 받기 / 2-3: 판 스냅샷 15Hz / 2-4: 이벤트·판 끝)
// 실행: node server/server.js   (PORT=8787 기본, 의존성 없음)
// 브라우저: http://<이 PC 주소>:8787/?online   (같은 와이파이의 폰도 이 주소로)
//
// 지금 서버가 하는 일
//  - 방(기본 'main', ?room=이름)마다 사람 최대 16명. 빈자리는 서버 판의 봇
//  - 방장(먼저 들어온 사람)이 시작 → 서버가 시드와 자리(slot 0~15)를 나눠 줌 → 모두 같은 섬, 핑 응답
//  - (2-2) 판이 시작되면 방마다 index.html 의 규칙 코드(rules-loader)로 판 전체를 30Hz 로 돌림
//    사람 자리는 클라이언트가 보낸 입력('in': 이동 벡터 + acts)으로, 나머지는 봇. 나간 사람 자리는 봇이 이어받음
//  - (2-3) 서버 판 전체 스냅샷('ss', 15Hz · 판이 끝나면 1Hz)을 방 전체에 보냄 → 클라는 자기 규칙을 멈추고 이걸로 그림
//    (정원·마감 탈락·붕괴·자기장·봇·도전 배틀 모두 서버 판 하나. 사람끼리 도전 배틀에 같이 끌려감)
//  - (2-4 첫 조각) 규칙 이벤트(토스트·소리·피드·배틀 글자)를 받을 자리에만 'ev' 로 보냄
//  - (2-4 판 끝 흐름) 서버 판이 끝나면 방 상태 'end' + 확정 결과 'result' 를 한 번. 방장은 「한 판 더」(바로 시작) 또는 「대기실로」('lobby')
//    판 도중에 들어온 사람은 관전자(c.spec): 같은 시드의 'start'(spec) 를 받고 스냅샷·피드로 보기만, 다음 판부터 자리를 받음
// (2-4 정리) 1단계의 클라 위치 보고('st')·위치 중계('snap')는 없앰 — 판은 서버 sim 하나, 클라는 'in' 입력만
//  - (4단계) 입력 번호: 'in' 의 s 를 자리별로 기억하고 스냅샷에 [자리, 번호, 그 뒤 돈 틱 수] 를 실음 → 클라가 정확히 보정
//  - (4단계 재접속) 'welcome' 에 비밀 열쇠 key. 판 도중 끊기면 그 자리는 바로 봇이 이어받고 열쇠를 GHOST_SEC 초 동안 기억(ghost)
//    → 같은 열쇠로 'hello'(resume) 하면 같은 자리로 돌아옴('start' resume + 스냅샷), 다른 사람에겐 'back'. 사람이 다 끊겨도 기다리는 동안은 방·판 유지
//    끊긴 걸 서버가 아직 모를 때(폰 와이파이 전환 등) 같은 열쇠가 오면 옛 연결을 닫고 새 연결로 바꿈
//  - (4단계 보간) 클라가 스냅샷의 판 시각 s.t 로 다른 사람 위치를 보간하고 지연을 스스로 맞춤 (서버가 따로 하는 일 없음)
//  - (5단계 첫 조각) 방 목록·빠른 매칭: 방 이름 없이 온 사람은 'list' → 둘러보기(c.browse), 공개 방 목록 'rooms' 를 바뀔 때마다(1초 간격) 받음
//    'hello' 에 quick(빠른 시작: 기다리는 공개 방 중 사람 많은 곳, 없으면 새 방) / create(새 공개 방) / pick(목록에서 고른 방, 없어졌으면 'gone')
//    ?room=이름 으로 만든 방은 초대 방이라 목록에 안 나옴. 'leave' 로 방을 나오면 다시 둘러보기
//  - 응답 없는 연결 정리: 10초마다 WebSocket ping, 30초 동안 아무것도 안 오면 닫음 (목록에 유령 방이 안 남게)
//  - (5단계 배포 준비) 환경 변수 PORT·HOST·MAX_ROOMS·MAX_CONNS·DEBUG, 종료 신호(SIGTERM)에 깔끔히 끝내기, 잘못된 요청에 안 죽기,
//    느린 연결은 스냅샷을 건너뛰고 너무 밀리면 끊기, index.html 만 내려주고 gzip 으로
//  - (5단계 전송량) 스냅샷은 처음만 전체, 그다음은 달라진 것만 (sendSnaps · 규칙 코드의 makeSnapDelta). 클라가 'full' 을 보내면 전체를 다시
// 아직 안 하는 일 (README 로드맵 하위 항목): 실제 서버에 올리기(5단계)
'use strict';
const http = require('http');
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const zlib = require('zlib');
const { accept, textFrame } = require('./ws');
const { loadRules } = require('./rules-loader');

const PORT = +process.env.PORT || 8787;
const HOST = process.env.HOST || undefined; // 안 정하면 모든 주소에서 받음
const MAX = 16;
const SIM_HZ = 30, SIM_DT = 1 / SIM_HZ, SS_HZ = 15;
const MAX_ROOMS = +process.env.MAX_ROOMS || 40; // 방마다 규칙 판을 돌리니 한없이 만들지 않게 (방 하나에 얼마나 드는지는 README 「배포」)
const MAX_CONNS = +process.env.MAX_CONNS || 400; // 붙을 수 있는 연결 수 (넘으면 503)
const DEBUG = !!process.env.DEBUG; // /health 에 초대 방 이름까지 보이기 (인터넷에 올릴 땐 켜지 않기)
const MSG_PER_SEC = 400; // 한 연결이 1초에 이보다 많이 보내면 끊음 (보통은 30개쯤)
const SS_SKIP = 64 * 1024; // 이만큼 밀린 연결에는 스냅샷을 건너뜀 (다음 것이 최신이라 괜찮음)
const DEAD_SEC = 30; // 이만큼 아무 응답이 없으면 끊긴 연결로 봄
const GHOST_SEC = 60; // 4단계 재접속: 끊긴 사람 자리를 이만큼 기억 (그동안은 봇이 조종)
const RULES = loadRules(); // index.html 을 고치면 서버를 다시 켜야 반영돼요
const ACTS = new Set(['chal', 'heal', 'bite', 'dash', 'special', 'cmd_attack', 'cmd_dodge', 'cmd_special', 'item_heal', 'item_snack', 'item_shell', 'item_orb', 'skip']);
const ROOT = path.join(__dirname, '..');

const rooms = new Map(); // name → room
const conns = new Set(); // 붙어 있는 모든 연결 (방에 없는 둘러보기 포함)
let nextCid = 1;

function room(name, pub = false) {
  let r = rooms.get(name);
  if (!r) { r = { name, pub, clients: [], host: null, state: 'lobby', seed: 0, round: 0, fast: false, sim: null, result: null, ghosts: new Map() }; rooms.set(name, r); }
  return r;
}
const send = (c, m) => c.conn.send(JSON.stringify(m));
const bcast = (r, m) => { const f = textFrame(JSON.stringify(m)); for (const c of r.clients) c.conn.sendFrame(f); };
function lobbyMsg(r) {
  return { t: 'lobby', room: r.name, state: r.state, host: r.host && r.host.id, max: MAX, round: r.round,
    players: r.clients.map(c => ({ id: c.id, name: c.name, slot: c.slot })) };
}
// 이름 다듬기는 규칙 코드의 cleanName (이름 화면과 같은 규칙). 같은 방에 같은 이름이 있으면 「모찌2」처럼 숫자를 붙임 (끊겨서 돌아올 사람 이름도 피함)
function roomName(r, s, self) {
  const base = RULES.cleanName(s) || '손님', used = new Set([...r.clients.filter(c => c !== self), ...r.ghosts.values()].map(c => c.name));
  for (let n = 1; ; n++) { const tail = n > 1 ? String(n) : '', t = [...base].slice(0, RULES.NAME_MAX - tail.length).join('') + tail; if (!used.has(t)) return t; }
}
const SPARE_NAMES = ['하루', '구름', '단추', '호두', '별이', '자몽', '누룽지', '방울', '코코', '메밀', '두리', '초코', '참깨', '토토', '몽실', '살구', '뭉치', '나루', '보늬', '새벽'];

const cleanRoom = s => String(s || 'main').replace(/[\u0000-\u001f<>]/g, '').trim().slice(0, 20) || 'main';

// ---- 5단계: 공개 방 목록 · 빠른 매칭
const ROOM_WORDS = ['딸기', '포도', '자두', '귤', '복숭아', '참외', '수박', '앵두', '살구', '감자', '고구마', '호박', '완두', '버섯', '도토리', '밤톨'];
function newRoomName() {
  const free = ROOM_WORDS.filter(w => !rooms.has(w + '방'));
  if (free.length) return free[Math.floor(Math.random() * free.length)] + '방';
  for (let n = 2; ; n++) for (const w of ROOM_WORDS) if (!rooms.has(`${w}방 ${n}`)) return `${w}방 ${n}`;
}
const ROOM_ORDER = { lobby: 0, end: 1, play: 2 };
// 들어가기 좋은 순서: 기다리는 방 → 판 끝난 방 → 진행 중(관전), 같은 상태면 사람 많은 방부터
function openRooms() { return [...rooms.values()].filter(r => r.pub && r.clients.length).sort((a, b) => ROOM_ORDER[a.state] - ROOM_ORDER[b.state] || b.clients.length - a.clients.length); }
function quickRoom() { return openRooms().find(r => r.state !== 'play' && r.clients.length < MAX) || null; } // 진행 중인 방은 안 고름 (관전으로 기다리느니 새 방에서 바로 시작)
function roomsMsg() {
  const l = openRooms();
  return JSON.stringify({ t: 'rooms', online: [...conns].filter(c => c.browse || c.room).length, total: l.length, max: MAX,
    rooms: l.slice(0, 20).map(r => ({ name: r.name, n: r.clients.length, state: r.state, host: r.host ? r.host.name : '', alive: r.state === 'play' && r.sim ? r.sim.G.players.filter(p => p.alive).length : undefined })) });
}
function browse(c) { c.browse = true; c.listSent = roomsMsg(); c.conn.send(c.listSent); }
setInterval(() => {
  let s = null;
  for (const c of conns) if (c.browse) { s = s || roomsMsg(); if (c.listSent !== s) { c.listSent = s; c.conn.send(s); } }
}, 1000);
setInterval(() => { const now = Date.now(); for (const c of conns) { if (now - c.conn.seen > DEAD_SEC * 1000) c.conn.close(); else c.conn.ping(); } }, 10000);
// 판이 도는 중에 방장이 판을 새로 시작하거나 접어도 되는지 — 아직 뛰는 다른 사람이 있으면 안 됨
// (전엔 먼저 탈락한 방장이 「다시 하기」를 누르면 모두의 판이 끊기고 새 판이 됐음)
function othersPlaying(r, c) { return r.state === 'play' && !!r.sim && r.clients.some(k => k !== c && k.inRound && r.sim.G.players[k.slot].alive); }

function startRound(r, o = {}) {
  r.state = 'play'; r.round++;
  r.seed = (o.seed >>> 0) || (Math.random() * 0x7fffffff) >>> 0 || 1; // 방장 주소에 ?seed 가 있으면 그 시드 (테스트·재현용)
  r.fast = !!o.fast; r.result = null; r.ghosts.clear(); // 방장의 ?fast 를 모두에게 (전엔 각자 자기 주소 옵션을 써서 마감 시간이 사람마다 달랐음)
  // 사람 자리: 0~15 중 무작위로 (봇 자리와 섞이게)
  const slots = [...Array(MAX).keys()];
  for (let i = slots.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [slots[i], slots[j]] = [slots[j], slots[i]]; }
  r.clients.forEach((c, i) => { c.slot = slots[i]; c.inRound = true; c.spec = false; c.seq = 0; c.tickSeq = 0; c.seqTicks = 0; });
  startSim(r);
  bcast(r, lobbyMsg(r)); // 방 상태 'play' (대기실 글자용)
  bcast(r, { t: 'start', seed: r.seed, round: r.round, fast: r.fast, names: r.sim.G.players.map(p => p.name), humans: r.clients.map(c => ({ id: c.id, name: c.name, slot: c.slot })) });
}

// ---- 2-2: 방마다 규칙 sim (클라와 같은 시드·같은 규칙 코드)
function startSim(r) {
  const sim = RULES.create();
  const G = sim.newGame({ seed: r.seed, fast: r.fast, people: r.clients.map(c => c.slot) });
  for (const c of r.clients) { const p = G.players[c.slot]; p.name = c.name; if (c.auto) p.ai = true; }
  // 봇 이름: 0번 자리 기본 이름은 「나」라 바꾸고(안 그러면 「나 탈락」이 모두에게 뜸), 사람과 이름이 같은 봇도 다른 이름으로. 클라는 'start' 의 names 로 같게
  const ppl = new Set(r.clients.map(c => c.slot)), used = new Set(r.clients.map(c => c.name)), spare = SPARE_NAMES.filter(n => !used.has(n));
  for (const p of G.players) if (!ppl.has(p.id) && (p.id === 0 || used.has(p.name))) p.name = spare.shift() || '봇' + p.id;
  r.sim = sim; r.simLast = Date.now(); r.simAcc = 0; r.tickN = 0; r.ssT = 0; r.endAt = 0;
  r.evN = {}; r.evq = []; r.base = null; r.baseT = 0; r.snapN = 0;
  sim.on((type, d) => { r.evN[type] = (r.evN[type] || 0) + 1; r.evq.push([type, d]); }); // 2-4: 틱마다 자리별로 나눠 보냄
}
function botTakeover(r, c) {
  const p = r.sim && c.slot >= 0 && r.sim.G.players[c.slot]; if (!p) return;
  p.human = false; p.ai = true; p.goal = null; p.think = 0; p.input.x = p.input.z = 0; p.input.acts.length = 0;
}
function simTick(r) {
  const now = Date.now();
  r.simAcc = Math.min(0.25, r.simAcc + (now - r.simLast) / 1000); r.simLast = now; // 서버가 잠깐 멈춰도 한꺼번에 몰아 돌리지 않게
  const G = r.sim.G;
  while (r.simAcc >= SIM_DT) { r.simAcc -= SIM_DT; r.sim.update(SIM_DT); r.tickN++; for (const c of r.clients) if (c.inRound) { if (c.seq !== c.tickSeq) { c.tickSeq = c.seq; c.seqTicks = 0; } c.seqTicks++; } } // 4단계: 틱이 실제로 돌린 마지막 입력 번호와 그 입력으로 돈 틱 수 (틱 사이에 받은 입력은 아직 안 돌린 것 → 클라가 다시 돌림)
  if (r.evq.length) flushEvents(r);
  if (G.state === 'end' && !r.endAt) endRound(r, now);
  r.ssT -= 1 / SIM_HZ;
  if (r.ssT <= 0) { r.ssT = G.state === 'end' ? 1 : 1 / SS_HZ; if (r.clients.length) sendSnaps(r); }
}
// 2-4: 서버 판 끝 → 방 상태 'end', 확정 결과를 모두에게 한 번 (클라 화면의 결과보다 이게 기준)
function endRound(r, now) {
  const G = r.sim.G, who = p => ({ slot: p.id, name: p.name, place: p.place });
  r.endAt = now; r.state = 'end'; r.ghosts.clear(); // 판이 끝나면 돌아올 자리 없음 (다시 들어오면 확정 결과를 받음)
  r.result = { round: r.round, sec: Math.round(G.t), winners: G.result.winners.map(who), ranking: G.result.ranking.map(who),
    humans: r.clients.filter(c => c.inRound).map(c => ({ id: c.id, slot: c.slot, place: G.players[c.slot].place })) };
  bcast(r, { t: 'result', ...r.result });
  bcast(r, lobbyMsg(r));
}
// 판 도중에 들어온 사람: 같은 시드로 섬을 만들게 시작 정보를 주고 관전 (스냅샷 'ss' 는 bcast 로 같이 받음)
function joinAsSpectator(r, c) {
  c.spec = true;
  send(c, { t: 'start', spec: true, seed: r.seed, round: r.round, fast: r.fast, names: r.sim.G.players.map(p => p.name), humans: r.clients.filter(k => k.inRound).map(k => ({ id: k.id, name: k.name, slot: k.slot })) });
  sendFull(r, c);
}
// 2-4 (첫 조각): 규칙 이벤트를 받을 사람에게만 — 토스트는 그 자리, 소리는 들을 자리들, 피드는 모두, 배틀 글자·이펙트는 그 배틀에 있는 사람
// 배틀·펫 참조는 id(배틀 id · 편)로 바꿔 보냄. 'end' 는 클라가 스냅샷으로 앎
function flushEvents(r) {
  const out = new Map(r.clients.filter(c => c.inRound).map(c => [c.slot, []]));
  const to = (slots, e) => { for (const s of slots) { const l = out.get(s); if (l && l.length < 60) l.push(e); } };
  const all = [...out.keys()], inB = b => b.parts.map(p => p.id);
  for (const [type, d] of r.evq) {
    if (type === 'toast') to([d.pid], ['toast', d.t, d.col, d.life]);
    else if (type === 'sfx') to(d.pids, ['sfx', d.name]);
    else if (type === 'feed') to(all, ['feed', d.t, d.col]);
    else if (type === 'btext') to(inB(d.b), ['btext', d.b.id, Math.round(d.x), Math.round(d.y), d.t, d.col, d.size, d.life, d.jitter]);
    else if (type === 'bfx') to(inB(d.b), ['bfx', d.b.id, Math.round(d.x), Math.round(d.y), d.n, d.col, d.spd, d.life, d.r]);
    else if (type === 'silly') to(inB(d.b), ['silly', d.b.id, d.f.side, d.kind]);
  }
  r.evq = [];
  for (const c of r.clients) { const l = c.inRound && out.get(c.slot); if (l && l.length) send(c, { t: 'ev', round: r.round, e: l }); }
  // 관전자는 피드만 (토스트·소리·배틀 글자는 그 자리 사람 것)
  const fe = all.length ? out.get(all[0]).filter(e => e[0] === 'feed') : [];
  if (fe.length) for (const c of r.clients) if (c.spec) send(c, { t: 'ev', round: r.round, e: fe });
}
// 2-3: 판 전체 스냅샷 (형식은 index.html 규칙 코드의 snapshot() — 클라가 applySnapshot() 으로 그대로 채움)
// 4단계: a = 자리별 [자리, 틱이 마지막으로 돌린 입력 번호, 그 입력으로 돈 틱 수(1 이상)] → 클라가 남은 입력만 다시 돌려 예측을 맞춤
// 5단계 전송량 줄이기: 첫 번은 전체(s), 그다음은 바로 앞 스냅샷과 달라진 것(d)만. 번호 n 이 이어지는 사람에게만 d, 나머지(방금 들어옴·느려서 건너뜀)는 전체
// r.base = 클라가 들고 있을 바탕(허용 오차까지 똑같음), k = 바탕에서 지난 틱 수. a 는 이제 그 사람 것만. dl 을 안 보낸 옛 클라는 예전처럼 늘 전체
const ackOf = c => c.inRound && c.tickSeq > 0 ? `,"a":[[${c.slot},${c.tickSeq},${c.seqTicks}]]}` : ',"a":[]}';
const fullHead = r => `{"t":"ss","round":${r.round},"n":${r.snapN},"s":${JSON.stringify(r.base)}`;
function stepBase(r) { // 바탕을 지금 판으로 → 보낼 차이(글자), 처음이면 null
  const s = r.sim.snapshot(), k = r.tickN - r.baseT; r.snapN++; r.baseT = r.tickN;
  if (!r.base) { r.base = s; return null; }
  return `{"t":"ss","round":${r.round},"n":${r.snapN},"k":${k},"d":${RULES.makeSnapDelta(r.base, s, k)}`;
}
function sendSnaps(r) {
  const d = stepBase(r); let full = null;
  for (const c of r.clients) {
    if (c.conn.queued >= SS_SKIP) continue; // 밀린 연결: 이번 것은 건너뜀 → 번호가 끊겨 다음엔 전체
    const same = d && c.dl && c.snapR === r.round && c.snapN === r.snapN - 1;
    c.conn.sendFrame(textFrame((same ? d : full || (full = fullHead(r))) + ackOf(c))); c.snapR = r.round; c.snapN = r.snapN;
  }
}
// 한 사람에게 지금 바탕 전체 (들어옴·돌아옴·다시 달라고 함)
function sendFull(r, c) {
  if (!r.base) return; // 판이 막 시작해 아직 첫 스냅샷 전 → 곧 전체가 감
  c.conn.sendFrame(textFrame(fullHead(r) + ackOf(c))); c.snapR = r.round; c.snapN = r.snapN;
}

function onMessage(c, raw) {
  let m; try { m = JSON.parse(raw); } catch (e) { return; }
  if (!m || typeof m.t !== 'string') return;
  const r = c.room;
  if (m.t === 'hello') {
    if (r) return;
    c.dl = !!m.dl;
    // 5단계: 방 이름 없이(둘러보기) 새로고침한 사람 → 열쇠가 맞으면 그 자리로, 아니면 방을 만들지 않고 방 목록으로
    if (m.fallback === 'browse') {
      const old = rooms.get(cleanRoom(m.room));
      if (old && typeof m.resume === 'string' && resume(old, c, m.resume, !!m.auto)) return;
      send(c, { t: 'resume', ok: false }); browse(c); return;
    }
    let name = cleanRoom(m.room), pub = false;
    if (m.quick) { const q = quickRoom(); pub = true; name = q ? q.name : newRoomName(); }
    else if (m.create) { pub = true; name = newRoomName(); }
    else if (m.pick) { const q = rooms.get(name); if (!q || !q.pub || !q.clients.length) { send(c, { t: 'gone' }); browse(c); return; } }
    if (!rooms.has(name) && rooms.size >= MAX_ROOMS) { send(c, { t: 'busy' }); if (c.browse) browse(c); else c.conn.close(); return; }
    const rm = room(name, pub);
    // 4단계 재접속: 열쇠가 맞으면 같은 자리로. 못 돌아오면 fallback(새로 연 페이지)은 보통 입장, 아니면(혼자 이어 하던 판) 실패만 알리고 닫음
    if (typeof m.resume === 'string' && m.resume) {
      if (resume(rm, c, m.resume, !!m.auto)) return;
      if (!m.fallback) { send(c, { t: 'resume', ok: false }); c.conn.close(); if (!rm.clients.length && !rm.ghosts.size) rooms.delete(rm.name); return; }
    }
    if (rm.clients.length >= MAX) { send(c, { t: 'full' }); if (c.browse) browse(c); else c.conn.close(); return; }
    c.browse = false; c.name = roomName(rm, m.name, c); c.room = rm; c.slot = -1; c.inRound = false; c.auto = !!m.auto; c.key = newKey();
    rm.clients.push(c); if (!rm.host) rm.host = c;
    send(c, { t: 'welcome', id: c.id, room: rm.name, key: c.key });
    bcast(rm, lobbyMsg(rm));
    if (rm.state === 'play' && rm.sim) joinAsSpectator(rm, c); // 2-4: 판 도중이면 관전
    else if (rm.state === 'end' && rm.result) send(c, { t: 'result', ...rm.result });
    return;
  }
  if (m.t === 'ping') { send(c, { t: 'pong', c: m.c }); return; }
  if (!r) { if (m.t === 'list') browse(c); return; }
  if (m.t === 'full') { const now = Date.now(); if (r.sim && now - (c.fullT || 0) > 500) { c.fullT = now; sendFull(r, c); } return; }
  if (m.t === 'name') { // 이름 바꾸기: 뛰는 중에는 안 됨 (판의 피드·결과와 달라짐). 대기실·관전·판 끝에서
    const now = Date.now(); if ((c.inRound && r.state === 'play') || now - (c.nameT || 0) < 200) return;
    c.nameT = now; const n = roomName(r, m.name, c); if (n !== c.name) { c.name = n; bcast(r, lobbyMsg(r)); } return;
  }
  if (m.t === 'leave') { leaveRoom(c, false); browse(c); return; }
  if (m.t === 'start') { if (r.host === c && !othersPlaying(r, c)) startRound(r, { fast: !!m.fast, seed: typeof m.seed === 'number' ? m.seed : 0 }); return; }
  if (m.t === 'lobby') { if (r.host === c && !othersPlaying(r, c)) { r.state = 'lobby'; r.sim = null; r.ghosts.clear(); for (const k of r.clients) { k.inRound = false; k.slot = -1; k.spec = false; } bcast(r, lobbyMsg(r)); } return; }
  if (m.t === 'in') {
    // 사람 입력: 이동 벡터(월드 방향, 길이 1 이하) + 이번에 누른 것들. 판정은 서버 sim 이 함
    if (!c.inRound || !r.sim) return;
    if (typeof m.r === 'number' && m.r !== r.round) return; // 지난 판에서 늦게 온 입력 (입력 번호가 판마다 1부터라 섞이면 안 됨)
    let x = typeof m.x === 'number' && isFinite(m.x) ? m.x : 0, z = typeof m.z === 'number' && isFinite(m.z) ? m.z : 0;
    const l = Math.hypot(x, z); if (l > 1) { x /= l; z /= l; }
    r.sim.setMove(c.slot, x, z);
    if (Number.isInteger(m.s) && m.s > (c.seq || 0)) c.seq = m.s; // 4단계: 입력 번호 (순서가 바뀌어 온 옛 번호는 무시). 다음 틱에서 tickSeq 로
    if (Array.isArray(m.a)) for (const a of m.a.slice(0, 8)) if (ACTS.has(a)) r.sim.act(c.slot, a);
    return;
  }
}

function onClose(c) { conns.delete(c); c.browse = false; leaveRoom(c, true); }
// 방에서 빠짐. ghost: 연결이 끊긴 것(돌아올 수 있음) / 스스로 나간 것('leave')은 자리를 기억하지 않음
function leaveRoom(c, ghost) {
  const r = c.room; if (!r || c.replaced) return; // replaced: 같은 열쇠로 새 연결이 이미 자리를 가져감
  r.clients = r.clients.filter(k => k !== c);
  if (r.host === c) r.host = r.clients[0] || null;
  if (c.inRound) {
    botTakeover(r, c);
    // 4단계 재접속: 판 도중이면 자리를 잠깐 기억 → 같은 열쇠로 돌아오면 그 자리로
    if (ghost && r.state === 'play' && r.sim && c.key) r.ghosts.set(c.key, { id: c.id, name: c.name, slot: c.slot, round: r.round, until: Date.now() + GHOST_SEC * 1000 });
    if (r.clients.length) bcast(r, { t: 'left', slot: c.slot, id: c.id });
  }
  if (!ghost) Object.assign(c, { room: null, slot: -1, inRound: false, spec: false, key: null, seq: 0, tickSeq: 0, seqTicks: 0 });
  if (!r.clients.length) { if (!r.ghosts.size) rooms.delete(r.name); return; } // 끊긴 사람이 돌아오길 기다리는 동안은 판(봇)이 계속 돌아감
  bcast(r, lobbyMsg(r));
}
function newKey() { return crypto.randomBytes(12).toString('base64url'); }
// 4단계 재접속: 열쇠로 자리 찾기 — 끊긴 자리(ghost) 또는 서버가 아직 끊긴 줄 모르는 옛 연결(같은 열쇠)
function resume(r, c, key, auto) {
  if (r.state !== 'play' || !r.sim) return false;
  let g = r.ghosts.get(key);
  const old = r.clients.find(k => k.key === key && k.inRound);
  if (old) { // 반쯤 끊긴 옛 연결 → 닫고 그 자리를 새 연결로 (봇 전환·'left' 없이)
    g = { id: old.id, name: old.name, slot: old.slot, round: r.round };
    old.replaced = true; r.clients = r.clients.filter(k => k !== old); try { old.conn.close(); } catch (e) {}
    if (r.host === old) r.host = null;
  }
  if (!g || g.round !== r.round) return false;
  r.ghosts.delete(key);
  Object.assign(c, { browse: false, id: g.id, name: g.name, room: r, slot: g.slot, inRound: true, spec: false, auto, key, seq: 0, tickSeq: 0, seqTicks: 0 });
  r.clients.push(c); if (!r.host) r.host = c;
  const p = r.sim.G.players[g.slot];
  p.human = true; p.ai = auto; p.goal = null; p.input.x = p.input.z = 0; p.input.acts.length = 0; // 봇이 조종하던 자리를 다시 사람 입력으로
  send(c, { t: 'welcome', id: c.id, room: r.name, key, resumed: true });
  bcast(r, lobbyMsg(r));
  send(c, { t: 'start', resume: true, seed: r.seed, round: r.round, fast: r.fast, names: r.sim.G.players.map(p => p.name), humans: r.clients.filter(k => k.inRound).map(k => ({ id: k.id, name: k.name, slot: k.slot })) });
  sendFull(r, c);
  for (const k of r.clients) if (k !== c) send(k, { t: 'back', slot: g.slot, id: g.id, name: g.name });
  return true;
}
// 기다리는 시간이 지난 자리는 잊음 (사람이 아무도 없으면 방도 정리)
function sweepGhosts(now) {
  for (const r of rooms.values()) {
    for (const [k, g] of r.ghosts) if (now > g.until) r.ghosts.delete(k);
    if (!r.clients.length && !r.ghosts.size) rooms.delete(r.name);
  }
}
setInterval(() => sweepGhosts(Date.now()), 1000);

// 30Hz 규칙 sim
setInterval(() => { for (const r of rooms.values()) if (r.sim) { try { simTick(r); } catch (e) { console.error('sim 오류', r.name, e); r.sim = null; } } }, 1000 / SIM_HZ);

// index.html 도 같이 내려줌 (폰에서 바로 열 수 있게). 그 파일 하나만 — 나머지(서버 코드·문서)는 안 보여 줌
const PAGE = path.join(ROOT, 'index.html');
let page = null; // { mtime, raw, gz, etag }
function loadPage() {
  const mtime = fs.statSync(PAGE).mtimeMs;
  if (!page || page.mtime !== mtime) { const raw = fs.readFileSync(PAGE); page = { mtime, raw, gz: zlib.gzipSync(raw), etag: '"' + crypto.createHash('sha1').update(raw).digest('hex').slice(0, 16) + '"' }; }
  return page;
}
function health() {
  const m = process.memoryUsage(), u = process.cpuUsage();
  return { ok: true, up: Math.round(process.uptime()), cpuSec: Math.round((u.user + u.system) / 1e6), rssMB: Math.round(m.rss / 1048576), conns: conns.size, maxRooms: MAX_ROOMS,
    rooms: [...rooms.values()].map(r => ({ name: r.pub || DEBUG ? r.name : '(초대 방)', n: r.clients.length, pub: !!r.pub, ghosts: r.ghosts.size, state: r.state, sim: r.sim ? { st: r.sim.G.state, t: Math.round(r.sim.G.t), phase: r.sim.G.phase, alive: r.sim.G.players.filter(p => p.alive).length, battles: r.sim.G.battles.length, ev: r.evN, result: r.pub || DEBUG ? r.result || null : null } : null })) };
}
const server = http.createServer((req, res) => {
  try {
    const p = (req.url || '/').split('?')[0]; // 주소를 풀지(decode) 않음 — 예전엔 「/%zz」 같은 잘못된 주소 하나에 서버가 통째로 꺼졌음
    if (p === '/health') { res.writeHead(200, { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' }); res.end(JSON.stringify(health())); return; }
    if (p !== '/' && p !== '/index.html') { res.writeHead(404, { 'content-type': 'text/plain' }); res.end('not found'); return; }
    const f = loadPage(), h = { 'content-type': 'text/html; charset=utf-8', 'cache-control': 'no-cache', etag: f.etag, vary: 'accept-encoding' };
    if (req.headers['if-none-match'] === f.etag) { res.writeHead(304, h); res.end(); return; }
    const gz = /\bgzip\b/.test(req.headers['accept-encoding'] || ''), body = gz ? f.gz : f.raw;
    if (gz) h['content-encoding'] = 'gzip';
    h['content-length'] = body.length; res.writeHead(200, h); res.end(req.method === 'HEAD' ? undefined : body);
  } catch (e) { console.error('요청 오류', e); if (!res.headersSent) res.writeHead(500); res.end(); }
});
server.on('upgrade', (req, socket) => {
  if (closing || conns.size >= MAX_CONNS) { socket.on('error', () => {}); socket.end('HTTP/1.1 503 Service Unavailable\r\nConnection: close\r\n\r\n'); return; }
  const conn = accept(req, socket); if (!conn) return;
  const c = { id: nextCid++, conn, room: null, name: '', slot: -1, inRound: false, spec: false, browse: false, msgT: 0, msgN: 0 };
  conns.add(c);
  conn.onmessage = raw => {
    const now = Date.now(); if (now - c.msgT >= 1000) { c.msgT = now; c.msgN = 0; }
    if (++c.msgN > MSG_PER_SEC) { conn.close(); return; }
    try { onMessage(c, raw); } catch (e) { console.error('메시지 오류', e); } // 이상한 메시지 하나에 모두의 판이 꺼지지 않게
  };
  conn.onclose = () => onClose(c);
});
// 호스팅이 새 버전을 올리거나 멈출 때: 새 연결을 안 받고, 붙어 있는 사람은 끊어 줌 (클라는 봇과 혼자 이어 감)
let closing = false;
function shutdown(sig) {
  if (closing) return; closing = true;
  console.log(`${sig} 받음 → 서버를 끝내요 (연결 ${conns.size}개)`);
  server.close();
  for (const c of [...conns]) c.conn.close();
  setTimeout(() => process.exit(0), 500);
}
process.on('SIGTERM', () => shutdown('SIGTERM')); process.on('SIGINT', () => shutdown('SIGINT'));
server.listen(PORT, HOST, () => console.log(`센터 로얄 서버: http://localhost:${PORT}/?online  (ws 같은 주소 · 방 ${MAX_ROOMS}개 · 연결 ${MAX_CONNS}개까지)`));
