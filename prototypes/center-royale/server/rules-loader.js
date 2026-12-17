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
  // 별도 vm 컨텍스트(createContext)로 돌리면 Math 같은 전역을 쓸 때마다 컨텍스트를 거쳐서 몇 배 느려요
  // → 함수로 감싸서 이 프로세스의 전역으로 실행하고, 규칙이 붙이는 이름(CenterRoyaleRules)만 scope 로 받음
  const scope = {};
  vm.runInThisContext('(function (globalThis) {' + m[1] + '\n})', { filename: 'index.html#rules' })(scope);
  if (!scope.CenterRoyaleRules) throw new Error('규칙 블록이 CenterRoyaleRules 를 만들지 않았어요');
  return scope.CenterRoyaleRules;
}
module.exports = { loadRules };
