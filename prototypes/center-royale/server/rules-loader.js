// index.html 안의 <script id="rules"> 블록(규칙 코드)을 잘라서 Node 에서 실행
// → 브라우저와 서버가 "같은 파일의 같은 규칙"을 씀 (index.html 은 서버 없이 혼자 열어도 그대로 돌아감)
'use strict';
const fs = require('fs');
const path = require('path');
const vm = require('vm');

function loadRules(file = path.join(__dirname, '..', 'index.html')) {
  const html = fs.readFileSync(file, 'utf8');
  const m = html.match(/<script id="rules">([\s\S]*?)<\/script>/);
  if (!m) throw new Error('index.html 에 <script id="rules"> 블록이 없어요');
  const ctx = { console, Math, Set, Map, JSON };
  ctx.globalThis = ctx;
  vm.createContext(ctx);
  vm.runInContext(m[1], ctx, { filename: 'index.html#rules' });
  if (!ctx.CenterRoyaleRules) throw new Error('규칙 블록이 CenterRoyaleRules 를 만들지 않았어요');
  return ctx.CenterRoyaleRules;
}
module.exports = { loadRules };
