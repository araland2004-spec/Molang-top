// UI 조각을 배경이 투명한 PNG로 만들어요 (시안 5장의 색을 따라 코드로 그림 → assets/ui/kit/).
// 실행: node tools/ui_kit/make.js   (Playwright + Chromium 필요)
const { chromium } = require('playwright');
const path = require('path');
const OUT = path.join(__dirname, '..', '..', 'assets', 'ui', 'kit');

// 젤리 알약/판: 위→아래 그라데이션 + 테두리 + 아래 턱 + 위쪽 광택
function jelly(o) {
  const { w, h, r, top, bot, border = 'rgba(255,255,255,.9)', bw = 3, lip = 'rgba(0,0,0,.18)', lipH = 8, gloss = .55, glow = '', inner = '' } = o;
  return `<div style="width:${w}px;height:${h + lipH}px;position:relative">
    <div style="position:absolute;left:0;top:${lipH}px;width:${w}px;height:${h}px;border-radius:${r}px;background:${lip}"></div>
    <div style="position:absolute;left:0;top:0;width:${w}px;height:${h}px;border-radius:${r}px;box-sizing:border-box;border:${bw}px solid ${border};background:linear-gradient(180deg,${top},${bot});box-shadow:${glow ? glow + ',' : ''}inset 0 -${Math.round(h * .12)}px ${Math.round(h * .18)}px rgba(0,0,0,.07)${inner ? ',' + inner : ''};overflow:hidden">
      <div style="position:absolute;left:${Math.round(r * .35)}px;right:${Math.round(r * .35)}px;top:${Math.round(h * .07)}px;height:${Math.round(h * .34)}px;border-radius:${r}px;background:linear-gradient(180deg,rgba(255,255,255,${gloss}),rgba(255,255,255,0))"></div>
    </div></div>`;
}
// 유리 판 (남색 홈): 반투명 + 빛나는 테두리
function glass(o) {
  const { w, h, r, bg, border, glow = 'rgba(120,230,255,.35)', pad = 14 } = o;
  return `<div style="padding:${pad}px"><div style="width:${w}px;height:${h}px;border-radius:${r}px;box-sizing:border-box;border:2.5px solid ${border};background:${bg};box-shadow:0 0 ${pad}px ${glow},inset 0 2px 10px rgba(255,255,255,.22),inset 0 -10px 22px rgba(10,20,70,.35);position:relative;overflow:hidden">
    <div style="position:absolute;left:8%;right:8%;top:5px;height:30%;border-radius:${r}px;background:linear-gradient(180deg,rgba(255,255,255,.22),rgba(255,255,255,0))"></div></div></div>`;
}
function stars(n, w, h, seed) { let s = seed, out = ''; const rnd = () => (s = (s * 16807) % 2147483647) / 2147483647;
  for (let i = 0; i < n; i++) { const x = rnd() * w, y = rnd() * h * .7, d = 1.5 + rnd() * 3.5, a = .35 + rnd() * .65;
    out += `<div style="position:absolute;left:${x}px;top:${y}px;width:${d}px;height:${d}px;border-radius:50%;background:rgba(255,255,255,${a});box-shadow:0 0 ${d * 2}px rgba(190,230,255,${a})"></div>`; } return out; }
function blob(x, y, w, h, c, blur) { return `<div style="position:absolute;left:${x}px;top:${y}px;width:${w}px;height:${h}px;border-radius:50%;background:${c};filter:blur(${blur}px)"></div>`; }
function cloud(x, y, s, c) { return [[0, 30, 150, 70], [40, 0, 110, 90], [110, 20, 130, 80], [190, 40, 100, 60]].map(([a, b, w, h]) => `<div style="position:absolute;left:${x + a * s}px;top:${y + b * s}px;width:${w * s}px;height:${h * s}px;border-radius:50%;background:${c};filter:blur(${3 * s}px)"></div>`).join(''); }

const W = 720, H = 1560;
const items = {
  // ───── Twilight Opal (홈) ─────
  'tw_bg.jpg': `<div style="width:${W}px;height:${H}px;position:relative;overflow:hidden;background:linear-gradient(180deg,#10163f 0%,#1a2466 28%,#26378c 52%,#3a4aa8 74%,#5a58bf 100%)">
    ${blob(-160, 180, 620, 260, 'rgba(60,220,200,.20)', 70)}${blob(300, 60, 560, 220, 'rgba(150,110,255,.22)', 80)}${blob(120, 420, 520, 180, 'rgba(90,160,255,.18)', 70)}
    ${stars(110, W, H, 7)}
    ${cloud(-70, 300, 1.3, 'rgba(120,120,220,.35)')}${cloud(470, 420, 1.2, 'rgba(110,130,230,.33)')}${cloud(-90, 1180, 1.8, 'rgba(120,110,210,.45)')}${cloud(380, 1260, 1.9, 'rgba(130,120,225,.45)')}${cloud(120, 1400, 2.2, 'rgba(150,140,235,.5)')}
  </div>`,
  'tw_glass.png': glass({ w: 150, h: 150, r: 34, bg: 'linear-gradient(180deg,rgba(52,74,160,.78),rgba(28,40,112,.82))', border: 'rgba(140,225,255,.75)' }),
  'tw_pill.png': glass({ w: 220, h: 76, r: 38, bg: 'linear-gradient(180deg,rgba(52,74,160,.80),rgba(28,40,112,.84))', border: 'rgba(140,225,255,.75)' }),
  'tw_nav_on.png': glass({ w: 150, h: 150, r: 34, bg: 'linear-gradient(180deg,rgba(90,235,205,.92),rgba(40,150,170,.92))', border: 'rgba(210,255,245,.95)', glow: 'rgba(90,255,220,.65)' }),
  'tw_card_stage.png': glass({ w: 220, h: 170, r: 30, bg: 'linear-gradient(135deg,#ffe9c9 0%,#f7c9e6 30%,#c9c4ff 58%,#a9ecf2 82%,#d9fbe9 100%)', border: 'rgba(255,255,255,.95)', glow: 'rgba(200,170,255,.45)' }),
  'tw_card_endless.png': glass({ w: 220, h: 170, r: 30, bg: 'linear-gradient(135deg,#6ff0d8 0%,#3fc7c9 45%,#2f8fc0 100%)', border: 'rgba(215,255,250,.95)', glow: 'rgba(90,255,230,.5)' }),
  'tw_daily.png': glass({ w: 320, h: 120, r: 44, bg: 'linear-gradient(100deg,rgba(120,100,235,.92) 0%,rgba(80,110,225,.9) 45%,rgba(60,190,200,.9) 100%)', border: 'rgba(205,225,255,.9)', glow: 'rgba(150,140,255,.5)' }),
  'tw_btn_mint.png': jelly({ w: 300, h: 92, r: 46, top: '#8ff7df', bot: '#3fcfb4', border: 'rgba(225,255,248,.95)', lip: '#1f8f86', glow: '0 0 14px rgba(90,255,220,.55)' }),
  'tw_btn_ghost.png': glass({ w: 260, h: 80, r: 40, bg: 'linear-gradient(180deg,rgba(44,62,140,.7),rgba(26,36,100,.75))', border: 'rgba(160,200,255,.7)', glow: 'rgba(120,170,255,.3)' }),
  // ───── Spring Cream Garden (도감) ─────
  'cg_bg.jpg': `<div style="width:${W}px;height:${H}px;position:relative;overflow:hidden;background:linear-gradient(180deg,#8fcaf2 0%,#bfe3fb 32%,#e3f4ff 58%,#eef8dd 80%,#cfeeb4 100%)">
    ${blob(-140, -90, 420, 300, 'rgba(255,190,215,.75)', 50)}${blob(470, -110, 420, 300, 'rgba(255,200,222,.7)', 55)}${blob(-200, 120, 300, 220, 'rgba(170,225,140,.45)', 50)}
    ${cloud(80, 250, 1.1, 'rgba(255,255,255,.85)')}${cloud(430, 380, 1.3, 'rgba(255,255,255,.8)')}${cloud(-60, 620, 1.5, 'rgba(255,255,255,.7)')}
    ${blob(-150, 1330, 1020, 420, 'rgba(150,215,120,.9)', 30)}${blob(100, 1420, 620, 300, 'rgba(190,235,150,.9)', 30)}
  </div>`,
  'cg_panel.png': jelly({ w: 180, h: 180, r: 44, top: '#fffaf0', bot: '#fdeed8', border: '#f4dfbd', bw: 4, lip: 'rgba(196,160,110,.45)', lipH: 10, gloss: .0 }),
  'cg_tile.png': jelly({ w: 150, h: 170, r: 30, top: '#ffffff', bot: '#fff4e2', border: '#f1dcbc', bw: 3, lip: 'rgba(205,170,120,.5)', lipH: 7, gloss: .0 }),
  'cg_tile_on.png': jelly({ w: 150, h: 170, r: 30, top: '#fffbe6', bot: '#ffeeb8', border: '#ffc533', bw: 5, lip: 'rgba(225,160,40,.6)', lipH: 7, gloss: .0, glow: '0 0 12px rgba(255,200,60,.6)' }),
  'cg_tile_off.png': jelly({ w: 150, h: 170, r: 30, top: '#ece6dc', bot: '#ddd5c8', border: '#d2c8b8', bw: 3, lip: 'rgba(150,135,115,.45)', lipH: 7, gloss: .0 }),
  'cg_tab_on.png': jelly({ w: 200, h: 76, r: 30, top: '#79c690', bot: '#3f9566', border: '#e6fbe9', lip: '#2c7550', lipH: 7, gloss: .4 }),
  'cg_tab.png': jelly({ w: 200, h: 76, r: 30, top: '#fffdf6', bot: '#fdf0da', border: '#f0dcbc', lip: 'rgba(196,160,110,.5)', lipH: 7, gloss: .0 }),
  'cg_btn_gold.png': jelly({ w: 300, h: 96, r: 48, top: '#ffe37a', bot: '#ffbf2f', border: '#fff4c4', lip: '#d9912a', lipH: 9 }),
  'cg_btn_green.png': jelly({ w: 300, h: 96, r: 48, top: '#a9f0c0', bot: '#5ecf93', border: '#e9fff0', lip: '#3a9c6b', lipH: 9 }),
  'cg_btn_cream.png': jelly({ w: 300, h: 96, r: 48, top: '#fffdf6', bot: '#fbead0', border: '#f0dcbc', lip: 'rgba(196,160,110,.6)', lipH: 9, gloss: .0 }),
  'cg_bar_track.png': `<div style="width:300px;height:40px;border-radius:20px;background:#d8cbb8;box-shadow:inset 0 3px 6px rgba(120,95,60,.35)"></div>`,
  'cg_bar_fill.png': `<div style="width:300px;height:40px;border-radius:20px;background:linear-gradient(180deg,#ffe680,#ffb92e);box-shadow:inset 0 4px 4px rgba(255,255,255,.6),inset 0 -4px 6px rgba(200,120,0,.25)"></div>`,
  'cg_nav_on.png': jelly({ w: 150, h: 130, r: 30, top: '#9be7b0', bot: '#5dc98a', border: '#e9fff0', lip: '#3a9c6b', lipH: 8 }),
  // ───── Candy Pop (상점) ─────
  'cp_bg.jpg': `<div style="width:${W}px;height:${H}px;position:relative;overflow:hidden;background:linear-gradient(180deg,#9fe3f0 0%,#bfeff2 28%,#ddf8ee 58%,#e9fbe0 80%,#bfe9a8 100%)">
    ${cloud(-90, 170, 1.25, 'rgba(255,255,255,.9)')}${cloud(430, 250, 1.3, 'rgba(255,255,255,.85)')}${cloud(180, 40, 1.0, 'rgba(255,255,255,.6)')}${cloud(-60, 760, 1.5, 'rgba(255,255,255,.55)')}${cloud(400, 980, 1.6, 'rgba(255,255,255,.5)')}
    ${blob(-120, 80, 360, 220, 'rgba(255,205,225,.35)', 60)}${blob(500, 60, 340, 220, 'rgba(215,200,255,.35)', 60)}
    <div style="position:absolute;left:-80px;bottom:-140px;width:560px;height:360px;border-radius:50%;background:#a9e08f"></div>
    <div style="position:absolute;right:-110px;bottom:-160px;width:600px;height:380px;border-radius:50%;background:#97d67e"></div>
    <div style="position:absolute;left:180px;bottom:-200px;width:420px;height:330px;border-radius:50%;background:#b7e89c"></div>
  </div>`,
  'cp_panel.png': jelly({ w: 180, h: 180, r: 44, top: '#fffdf8', bot: '#fff3ea', border: '#ffe1d6', bw: 4, lip: 'rgba(225,160,150,.45)', lipH: 10, gloss: .0 }),
  'cp_tab_on.png': jelly({ w: 200, h: 76, r: 34, top: '#ff8f9c', bot: '#ff5f7c', border: '#ffe3e6', lip: '#d8405f', lipH: 7, gloss: .45 }),
  'cp_tab.png': jelly({ w: 200, h: 76, r: 34, top: '#ffffff', bot: '#fff5ee', border: '#f3e2d4', lip: 'rgba(205,170,150,.5)', lipH: 7, gloss: .0 }),
  'cp_card_lav.png': jelly({ w: 220, h: 200, r: 36, top: '#efe2ff', bot: '#f9ecff', border: '#ffffff', bw: 4, lip: 'rgba(170,140,220,.45)', lipH: 8, gloss: .0 }),
  'cp_card_pink.png': jelly({ w: 220, h: 200, r: 36, top: '#ffe1ea', bot: '#ffd0de', border: '#ffffff', bw: 4, lip: 'rgba(225,130,160,.45)', lipH: 8, gloss: .0 }),
  'cp_item.png': jelly({ w: 200, h: 84, r: 26, top: '#ffffff', bot: '#fff6e8', border: '#f6e3c8', bw: 3, lip: 'rgba(205,170,120,.5)', lipH: 7, gloss: .0 }),
  'cp_price.png': jelly({ w: 200, h: 68, r: 34, top: '#ffe37a', bot: '#ffc233', border: '#fff4c4', lip: '#d9912a', lipH: 6 }),
  'cp_label.png': jelly({ w: 200, h: 56, r: 28, top: '#b79bff', bot: '#9273f2', border: '#efe6ff', lip: '#6f52cf', lipH: 5, gloss: .35 }),
  // ───── Sunset Peach & Gold (상자) ─────
  'ss_bg.jpg': `<div style="width:${W}px;height:${H}px;position:relative;overflow:hidden;background:linear-gradient(180deg,#3d2f63 0%,#6a4477 22%,#b0687f 46%,#f09f8a 68%,#ffd3a6 86%,#ffe9c9 100%)">
    <div style="position:absolute;left:${W / 2 - 700}px;top:${640 - 700}px;width:1400px;height:1400px;border-radius:50%;background:repeating-conic-gradient(rgba(255,225,150,.20) 0deg 7deg,rgba(255,225,150,0) 7deg 15deg);-webkit-mask-image:radial-gradient(circle,#000 0%,rgba(0,0,0,.6) 30%,transparent 62%);filter:blur(4px)"></div>
    ${blob(W / 2 - 300, 380, 600, 520, 'rgba(255,220,140,.55)', 80)}
    ${stars(46, W, 900, 11)}
    ${cloud(-80, 1240, 1.9, 'rgba(255,225,215,.7)')}${cloud(380, 1300, 2.0, 'rgba(255,230,220,.75)')}
  </div>`,
  'ss_tile.png': jelly({ w: 150, h: 170, r: 28, top: '#fff8ec', bot: '#ffe9d2', border: '#f6cfa6', bw: 3, lip: 'rgba(215,150,100,.5)', lipH: 7, gloss: .0 }),
  'ss_btn_gold.png': jelly({ w: 300, h: 100, r: 50, top: '#ffe98a', bot: '#ffc130', border: '#fff6cf', lip: '#d48a22', lipH: 9, glow: '0 0 16px rgba(255,215,110,.6)' }),
  'ss_btn_cream.png': jelly({ w: 300, h: 92, r: 46, top: '#fff9ef', bot: '#ffe6cf', border: '#f6d3b0', lip: 'rgba(215,150,100,.6)', lipH: 8, gloss: .0 }),
  'ss_ribbon.png': `<div style="width:420px;height:104px;position:relative">
    <div style="position:absolute;left:0;top:26px;width:70px;height:70px;background:#d99a2b;clip-path:polygon(0 0,100% 0,100% 100%,0 100%,28% 50%)"></div>
    <div style="position:absolute;right:0;top:26px;width:70px;height:70px;background:#d99a2b;clip-path:polygon(0 0,100% 0,72% 50%,100% 100%,0 100%)"></div>
    <div style="position:absolute;left:40px;right:40px;top:6px;height:78px;border-radius:14px;background:linear-gradient(180deg,#ffe58a,#ffc43a);border:3px solid #fff3c4;box-sizing:border-box;box-shadow:0 6px 0 #d48a22,inset 0 6px 6px rgba(255,255,255,.55)"></div></div>`,
  // ───── Sky Mint Jelly (랭킹) ─────
  'sm_bg.jpg': `<div style="width:${W}px;height:${H}px;position:relative;overflow:hidden;background:linear-gradient(180deg,#63bff0 0%,#8fd6f6 34%,#c1ecfb 66%,#e3f8fb 100%)">
    ${cloud(30, 210, 1.2, 'rgba(255,255,255,.85)')}${cloud(440, 330, 1.4, 'rgba(255,255,255,.8)')}${cloud(-80, 1220, 1.9, 'rgba(255,255,255,.85)')}${cloud(380, 1300, 2.0, 'rgba(255,255,255,.9)')}
  </div>`,
  'sm_panel.png': jelly({ w: 180, h: 180, r: 44, top: '#d6f7f2', bot: '#a6e6e2', border: '#f2fffd', bw: 4, lip: '#4fa7ad', lipH: 10, gloss: .25 }),
  'sm_tab_on.png': jelly({ w: 200, h: 76, r: 34, top: '#b9f7e6', bot: '#74dfc9', border: '#ffffff', lip: '#3fa99a', lipH: 7 }),
  'sm_tab.png': jelly({ w: 200, h: 76, r: 34, top: '#3f9aa2', bot: '#2c7780', border: '#a9e3e3', lip: '#1f5a63', lipH: 7, gloss: .25 }),
  'sm_row.png': jelly({ w: 200, h: 64, r: 22, top: '#f6fffb', bot: '#e3f8f1', border: '#ffffff', bw: 2, lip: 'rgba(90,170,170,.35)', lipH: 4, gloss: .0 }),
  'sm_row_dark.png': jelly({ w: 200, h: 64, r: 22, top: '#3c949c', bot: '#2e7a84', border: '#8fd6d6', bw: 2, lip: '#1f5a63', lipH: 4, gloss: .2 }),
  'sm_btn_lemon.png': jelly({ w: 300, h: 100, r: 50, top: '#fff08a', bot: '#ffcf3a', border: '#fffbd0', lip: '#d9a02a', lipH: 9 }),
  'sm_btn_mint.png': jelly({ w: 300, h: 88, r: 44, top: '#e3fbf6', bot: '#bdefe6', border: '#ffffff', lip: '#6fbfb8', lipH: 7, gloss: .3 }),
  // ───── Candy Pop Accent Mix (상점 새 시안: 차양 · 간판 · 빈 칸 틀 · 아래 탭 · 재화 아이콘) ─────
  'pop_awning.png': `<div style="width:660px;height:104px;position:relative">
    <div style="position:absolute;left:0;right:0;top:0;height:78px;border-radius:30px 30px 0 0;box-sizing:border-box;border:3px solid #fff;border-bottom:0;background:repeating-linear-gradient(90deg,#ff9fb0 0 55px,#fff6f0 55px 110px);box-shadow:inset 0 10px 10px rgba(255,255,255,.45)"></div>
    <div style="position:absolute;left:0;right:0;top:78px;height:28px;background-image:radial-gradient(circle at 27.5px 0,#ff9fb0 26.5px,transparent 27.5px),radial-gradient(circle at 27.5px 0,#fff6f0 26.5px,transparent 27.5px);background-size:110px 28px,110px 28px;background-position:0 0,55px 0;background-repeat:repeat-x"></div></div>`,
  'pop_sign.png': `<div style="width:320px;height:104px;position:relative"><div style="position:absolute;left:0;top:8px;width:320px;height:96px;border-radius:48px;background:#e9c58e"></div><div style="position:absolute;left:0;top:0;width:320px;height:96px;border-radius:48px;box-sizing:border-box;border:4px dashed #f2c48a;background:linear-gradient(180deg,#fffdf2,#ffefc9)"></div></div>`,
  'pop_sec.png': `<div style="width:160px;height:160px;border-radius:40px;box-sizing:border-box;border:3px solid #fff;background:rgba(255,255,255,.72)"></div>`,
  'pop_card.png': jelly({ w: 150, h: 150, r: 28, top: '#fffdf4', bot: '#fff6e2', border: '#f4e3c4', bw: 3, lip: 'rgba(205,170,120,.4)', lipH: 5, gloss: .0 }),
  'pop_card_green.png': jelly({ w: 220, h: 200, r: 36, top: '#ddf6e2', bot: '#eefbea', border: '#ffffff', bw: 4, lip: 'rgba(120,190,140,.5)', lipH: 8, gloss: .0 }),
  'pop_nav.png': jelly({ w: 150, h: 130, r: 32, top: '#ffffff', bot: '#f1fbf4', border: '#ffffff', bw: 3, lip: 'rgba(110,175,135,.6)', lipH: 7, gloss: .0 }),
  'pop_nav_on.png': jelly({ w: 150, h: 130, r: 32, top: '#ffe98a', bot: '#ffc233', border: '#ffffff', bw: 4, lip: '#d9912a', lipH: 9, gloss: .5, glow: '0 0 12px rgba(255,255,255,.8)' }),
  'pop_ic_star.png': `<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 24 24" fill="#FFBF2F"><path d="M12 2.5l2.9 6 6.600.9-4.800 4.600 1.200 6.500L12 17.4l-5.900 3.100 1.200-6.500L2.500 9.400l6.600-.9z"/></svg>`,
  'pop_ic_star_on.png': `<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 24 24" fill="#FFE37A"><path d="M12 2.5l2.9 6 6.600.9-4.800 4.600 1.200 6.500L12 17.4l-5.900 3.100 1.200-6.500L2.500 9.400l6.600-.9z"/></svg>`,
  'pop_ic_gift.png': `<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 24 24" fill="none" stroke="#3F9566" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="M4 10h16v10H4zM3 6.5h18V10H3zM12 6.5V20M12 6.5c-2-4-6-3-5-1 .6 1.200 3 1 5 1zm0 0c2-4 6-3 5-1-.6 1.200-3 1-5 1z"/></svg>`,
  'pop_ic_gift_on.png': `<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="M4 10h16v10H4zM3 6.5h18V10H3zM12 6.5V20M12 6.5c-2-4-6-3-5-1 .6 1.200 3 1 5 1zm0 0c2-4 6-3 5-1-.6 1.200-3 1-5 1z"/></svg>`,
  'pop_ic_bag.png': `<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 24 24" fill="none" stroke="#3F9566" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="M5 8h14l-1 12H6zM9 8V6.5a3 3 0 016 0V8"/></svg>`,
  'pop_ic_bag_on.png': `<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="M5 8h14l-1 12H6zM9 8V6.5a3 3 0 016 0V8"/></svg>`,
  'pop_ic_gem.png': `<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 24 24" fill="none" stroke="#3F9566" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="M7 4h10l4 5-9 11L3 9zM3 9h18"/></svg>`,
  'pop_ic_gem_on.png': `<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="M7 4h10l4 5-9 11L3 9zM3 9h18"/></svg>`,
  'pop_ic_shop.png': `<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 24 24" fill="none" stroke="#3F9566" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="M3.5 9.5L5 4.5h14l1.500 5a2.800 2.800 0 01-5.600 0 2.800 2.800 0 01-5.800 0 2.800 2.800 0 01-5.600 0zM5 12v7.500h14V12M10 19.500v-4h4v4"/></svg>`,
  'pop_ic_shop_on.png': `<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 24 24" fill="none" stroke="#FF6F8C" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="M3.5 9.5L5 4.5h14l1.500 5a2.800 2.800 0 01-5.600 0 2.800 2.800 0 01-5.800 0 2.800 2.800 0 01-5.600 0zM5 12v7.500h14V12M10 19.500v-4h4v4"/></svg>`,
  '../art/cur_jelly.png': `<svg xmlns="http://www.w3.org/2000/svg" width="160" height="160" viewBox="0 0 24 24" ><path d="M2.5 15.5C2.5 8.5 6.5 3.5 12 3.5s9.5 5 9.5 12c0 3.4-3.2 5-9.5 5s-9.500-1.600-9.500-5z" fill="#FF7FB0"/><path d="M2.6 16.2c2.4 2.3 16.4 2.3 18.8 0-.4 3-3.5 4.300-9.400 4.300s-9-1.300-9.400-4.300z" fill="#EE4F8D"/><path d="M6 13.5c0-4.2 2.4-7.4 6-7.4s6 3.200 6 7.400c0 1.900-2 2.900-6 2.900s-6-1-6-2.900z" fill="#FF9CC4"/><ellipse cx="8.3" cy="8.6" rx="2.7" ry="1.5" transform="rotate(-38 8.3 8.6)" fill="#fff" opacity=".92"/><circle cx="12.6" cy="6.3" r=".9" fill="#fff" opacity=".9"/><path d="M2.5 15.5C2.5 8.5 6.5 3.5 12 3.5s9.5 5 9.5 12c0 3.4-3.2 5-9.5 5s-9.500-1.600-9.500-5z" fill="none" stroke="#D43D7C" stroke-width="1.1" stroke-linejoin="round"/></svg>`,
  '../art/cur_gem.png': `<svg xmlns="http://www.w3.org/2000/svg" width="160" height="160" viewBox="0 0 24 24" ><path d="M7 3h10l5 6-10 13L2 9z" fill="#2E8FE6"/><path d="M7 3L2 9h6z" fill="#7CCBFF"/><path d="M7 3h5L8 9z" fill="#A9DEFF"/><path d="M8 9l4-6 4 6z" fill="#E6F6FF"/><path d="M17 3h-5l4 6z" fill="#7CCBFF"/><path d="M17 3l5 6h-6z" fill="#3F9FEF"/><path d="M2 9h6l4 13z" fill="#4DB5FF"/><path d="M8 9h8l-4 13z" fill="#8AD2FF"/><path d="M16 9h6L12 22z" fill="#2A82DB"/><path d="M5.2 7.6l2.300-2.800" stroke="#fff" stroke-width="1.2" stroke-linecap="round" fill="none"/><path d="M7 3h10l5 6-10 13L2 9z" fill="none" stroke="#1C68BE" stroke-width="1.1" stroke-linejoin="round"/></svg>`,
};
(async () => {
  const b = await chromium.launch(); const pg = await b.newPage({ viewport: { width: 1000, height: 1700 }, deviceScaleFactor: 1 });
  for (const [name, html] of Object.entries(items)) {
    await pg.setContent(`<html><body style="margin:0;background:transparent"><div id="x" style="display:inline-block">${html}</div></body></html>`);
    const el = await pg.$('#x');
    if (name.endsWith('.jpg')) await el.screenshot({ path: path.join(OUT, name), type: 'jpeg', quality: 88 });
    else await el.screenshot({ path: path.join(OUT, name), omitBackground: true });
  }
  await b.close(); console.log('made', Object.keys(items).length);
})();
