// Rasterises art/src/*.svg into the Xcode asset catalog at @3x (AppIcon at 1x/1024px).
// Usage: node render.js [filter...]
'use strict';
const fs = require('fs'), path = require('path');
const { chromium } = require('playwright');
const ROOT = path.join(__dirname, '..', '..');
const SRC = path.join(ROOT, 'art', 'src');
const XC = path.join(ROOT, 'ObraEnMarcha', 'Assets.xcassets');
const filt = process.argv.slice(2);

function writeJSON(p, o) { fs.writeFileSync(p, JSON.stringify(o, null, 2) + '\n'); }

(async () => {
  fs.mkdirSync(XC, { recursive: true });
  writeJSON(path.join(XC, 'Contents.json'), { info: { author: 'xcode', version: 1 } });
  const browser = await chromium.launch();
  const ctx3 = await browser.newContext({ deviceScaleFactor: 3 });
  const ctx1 = await browser.newContext({ deviceScaleFactor: 1 });
  const p3 = await ctx3.newPage(), p1 = await ctx1.newPage();
  const files = fs.readdirSync(SRC).filter(f => f.endsWith('.svg')).sort();
  let n = 0;
  for (const file of files) {
    const name = file.replace(/\.svg$/, '');
    if (filt.length && !filt.some(x => name.includes(x))) continue;
    const svg = fs.readFileSync(path.join(SRC, file), 'utf8');
    const m = svg.match(/width="([\d.]+)" height="([\d.]+)"/);
    const w = +m[1], h = +m[2];
    const icon = name === 'AppIcon';
    const page = icon ? p1 : p3;
    await page.setViewportSize({ width: Math.ceil(w), height: Math.ceil(h) });
    await page.setContent(`<!doctype html><html><head><style>html,body{margin:0;padding:0;background:transparent;overflow:hidden}svg{display:block}</style></head><body>${svg}</body></html>`);
    await page.evaluate(() => document.fonts.ready);
    const buf = await page.screenshot({ clip: { x: 0, y: 0, width: w, height: h }, omitBackground: !icon, type: 'png' });
    if (icon) {
      const dir = path.join(XC, 'AppIcon.appiconset'); fs.mkdirSync(dir, { recursive: true });
      fs.writeFileSync(path.join(dir, 'AppIcon.png'), buf);
      writeJSON(path.join(dir, 'Contents.json'), { images: [{ filename: 'AppIcon.png', idiom: 'universal', platform: 'ios', size: '1024x1024' }], info: { author: 'xcode', version: 1 } });
    } else {
      const dir = path.join(XC, name + '.imageset'); fs.mkdirSync(dir, { recursive: true });
      fs.writeFileSync(path.join(dir, name + '@3x.png'), buf);
      writeJSON(path.join(dir, 'Contents.json'), { images: [{ idiom: 'universal', scale: '1x' }, { idiom: 'universal', scale: '2x' }, { idiom: 'universal', filename: name + '@3x.png', scale: '3x' }], info: { author: 'xcode', version: 1 } });
    }
    n++;
  }
  await browser.close();
  console.log(`rendered ${n} assets`);
})();
