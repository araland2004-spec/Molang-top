// node tools/web_smoke.js build/web native ui
// A clean, offline Chromium profile. Review the actual pictures, not just the exit code.
const fs = require('fs');
const path = require('path');
const os = require('os');
module.exports = async function review(browser, url) {
  const origin = new URL(url).origin;
  if (new URL(url).hostname !== '127.0.0.1') throw Error('Local builds only');
  const out = fs.mkdtempSync(path.join(os.tmpdir(), 'molang-review-'));
  const p = await browser.newPage({viewport:{width:444,height:887}, serviceWorkers:'block'});
  p.setDefaultTimeout(90000);
  await p.route('**/*', r => new URL(r.request().url()).origin === origin ? r.continue() : r.abort());
  const errors = [];
  p.on('pageerror', e => errors.push(e.message));
  p.on('console', m => { if (/SCRIPT ERROR|Parse Error|Invalid call|Invalid access/.test(m.text())) errors.push(m.text()); });
  const capture = async name => {
    const bytes = await p.screenshot({path:path.join(out,name+'.jpg'),type:'jpeg',quality:90});
    if (process.env.GITHUB_ACTIONS) {
      // Fold test images in the job log, keeping the production Pages bundle clean.
      console.log('::group::UI preview '+name);
      const data = bytes.toString('base64');
      for(let i=0;i<data.length;i+=6000) console.log('UI_JPEG '+name+' '+data.slice(i,i+6000));
      console.log('::endgroup::');
    }
  };
  // Wait for the software renderer to present frames, including on slow CI runners.
  const settle = () => p.evaluate(() => new Promise(resolve => {
    let count=0;
    const tick=()=>{ if(++count>=5) resolve(); else requestAnimationFrame(tick); };
    requestAnimationFrame(tick);
  }));
  const tap = async (x,y,ms=800) => {
    await p.mouse.click(x,y,{delay:90});
    await p.waitForTimeout(ms);
    await settle();
  };
  try {
    await p.goto(url);
    await p.waitForFunction(() => {
      const bar = document.querySelector('#status');
      return document.querySelector('canvas') && (!bar || getComputedStyle(bar).display==='none' || getComputedStyle(bar).visibility==='hidden');
    },null,{timeout:90000}).catch(()=>{});
    await p.waitForTimeout(7000);
    await settle();
    await capture('intro');
    await tap(370,714);
    await capture('name');
    const resize = async (width,height) => {
      await p.setViewportSize({width,height});
      await p.waitForTimeout(700);
      await settle();
    };
    await tap(220,531);
    await resize(444,465);
    await capture('keyboardSpace');
    await resize(444,887);
    await tap(127,638);
    await tap(370,714);
    await tap(370,714,1350);
    await settle();
    await capture('choice');
    await tap(316,819,4300);
    await settle();
    await p.mouse.move(210,266);
    await p.mouse.down();
    await p.mouse.move(250,419,{steps:5});
    await p.mouse.up();
    await p.waitForTimeout(900);
    await capture('stage');
    await resize(810,920);
    await capture('wideStage');
    await resize(444,887);
    await tap(55,813);
    await capture('item');
    await tap(218,525);
    await tap(392,58);
    await capture('help');
    await tap(226,622);
    await tap(52,56);
    await capture('pause');
    await tap(225,515);
    await capture('sound');
    await tap(214,654);
    await tap(226,581);
    await tap(313,528,2400);
    await capture('returnHome');
    await tap(133,95);
    await capture('profile');
    await resize(810,920);
    await capture('wideProfile');
    await resize(444,887);
    await tap(398,194);
    await tap(395,819);
    await capture('shop');
    await resize(810,920);
    await capture('wideShop');
    await resize(444,887);
    await tap(380,182);
    await capture('currency');
    await tap(327,334);
    await capture('exchange');
    console.log('UI review:',out,'errors:',errors.length, errors.slice(0,5));
  } finally { await p.close(); }
};
