// 그림 없이 규칙만으로 봇 16명 판을 끝까지 돌려 보기 (서버 권한 방식의 첫 조각 + 밸런스 확인용)
//   node server/headless.js              → 시드 1~10, 빠른 모드(?fast 와 같은 마감 시간)
//   node server/headless.js 1-50 normal  → 시드 1~50, 보통 마감 시간
//   node server/headless.js 7 --json     → 판 결과를 JSON 으로
'use strict';
const { loadRules } = require('./rules-loader');
const RULES = loadRules();

function runMatch(seed, { fast = true, dt = 1 / 30, maxT = 1200 } = {}) {
  const sim = RULES.create();
  const G = sim.newGame({ seed, fast, people: [0], auto: true }); // 사람 자리도 봇이 조종
  const phases = [];
  let challenges = 0, wins = 0, lastAlive = 16, lastPhase = 0;
  const seenBattles = new Set();
  while (G.state === 'play' && G.t < maxT) {
    sim.update(dt);
    for (const b of G.battles) if (!seenBattles.has(b.id)) { seenBattles.add(b.id); challenges++; }
    if (G.phase !== lastPhase) { const a = G.players.filter(p => p.alive).length; phases.push(lastAlive - a); lastAlive = a; lastPhase = G.phase; }
  }
  const alive = G.players.filter(p => p.alive).length;
  if (G.state === 'end') phases.push(lastAlive - alive);
  const causes = {};
  for (const p of G.players) if (!p.alive) causes[p.cause] = (causes[p.cause] || 0) + 1;
  wins = G.players.reduce((a, p) => a + p.wins, 0);
  return { seed, state: G.state, t: Math.round(G.t), winners: alive, outPerDeadline: phases, causes, challenges, winsTotal: wins,
    winnerNames: G.state === 'end' ? G.result.winners.map(p => p.name) : [] };
}

if (require.main === module) {
  const args = process.argv.slice(2);
  const json = args.includes('--json');
  const fast = !args.includes('normal');
  const range = args.find(a => /^\d+(-\d+)?$/.test(a)) || '1-10';
  const [a, b] = range.split('-').map(Number);
  const res = [];
  for (let s = a; s <= (b || a); s++) res.push(runMatch(s, { fast }));
  if (json) { console.log(JSON.stringify(res, null, 1)); return; }
  for (const r of res) console.log(`시드 ${r.seed}: ${r.state === 'end' ? '끝' : '멈춤!'} ${r.t}초 · 우승 ${r.winners}명 · 마감별 탈락 ${r.outPerDeadline.join('/')} · 원인 ${JSON.stringify(r.causes)} · 도전 ${r.challenges}번`);
  const bad = res.filter(r => r.state !== 'end' || r.winners !== 4);
  console.log(`\n${res.length}판 · 우승 4명이 아닌 판 ${bad.length}개`);
}
module.exports = { runMatch, RULES };
