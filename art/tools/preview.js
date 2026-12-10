// Builds art/preview.png (contact sheet) and art/mockup.png (in-game scene, 390x844pt @2x).
'use strict';
const fs = require('fs'), path = require('path');
const { chromium } = require('playwright');
const ROOT = path.join(__dirname, '..', '..');
const XC = path.join(ROOT, 'ObraEnMarcha', 'Assets.xcassets');

const names = fs.readdirSync(XC).filter(d => d.endsWith('.imageset')).map(d => d.replace('.imageset', ''));
const uri = {}, size = {};
for (const n of names) {
  const buf = fs.readFileSync(path.join(XC, n + '.imageset', n + '@3x.png'));
  uri[n] = 'data:image/png;base64,' + buf.toString('base64');
  size[n] = [buf.readUInt32BE(16) / 3, buf.readUInt32BE(20) / 3];
}
const appIcon = 'data:image/png;base64,' + fs.readFileSync(path.join(XC, 'AppIcon.appiconset', 'AppIcon.png')).toString('base64');

const ORDER = ['block_tierra_1', 'block_tierra_2', 'block_tierra_3', 'block_tierra_4', 'block_tosca_1', 'block_tosca_2', 'block_tosca_3', 'block_piedra_1', 'block_piedra_2', 'block_piedra_3', 'block_tesoro_1', 'crack_1', 'crack_2', 'crack_3',
  'hole_bg', 'soil_side', 'grass_top', 'cloud_1', 'cloud_2', 'cloud_3', 'skyline_far', 'skyline_near', 'truck_body', 'truck_wheel', 'truck_load', 'worker_idle', 'worker_dig1', 'worker_dig2',
  'tool_pala', 'tool_pala_ancha', 'tool_pico', 'tool_minicargadora', 'tool_retro', 'tool_excavadora',
  'icon_coin', 'icon_carretilla', 'icon_speed', 'icon_value', 'icon_worker', 'icon_turbo', 'icon_mate', 'icon_shop', 'icon_truck', 'icon_crane', 'icon_star'];

function sheetHTML() {
  const cell = (n, src, w, h, zoom) => `<div class="c"><div class="im"><img src="${src}" style="width:${w * zoom}px;height:${h * zoom}px"></div><div class="l">${n}</div><div class="s">${w}×${h} pt</div></div>`;
  let html = '';
  for (const n of ORDER) {
    const [w, h] = size[n];
    const zoom = w >= 300 ? 0.9 : w >= 120 ? 1.4 : w <= 40 ? 2.5 : 1.6;
    html += cell(n, uri[n], w, h, zoom);
  }
  html += cell('AppIcon', appIcon, 180, 180, 1).replace('180×180 pt', '1024×1024 px');
  return `<!doctype html><html><head><style>
  body{margin:0;background:#808080;font-family:Inter,sans-serif;width:1600px}
  h1{color:#fff;margin:24px 32px 4px;font-size:34px;font-weight:800;letter-spacing:-0.5px}
  p{color:#e8e8e8;margin:0 32px 16px;font-size:15px}
  .g{display:flex;flex-wrap:wrap;gap:14px;padding:16px 32px 32px}
  .c{background:rgba(0,0,0,0.08);border-radius:14px;padding:12px;display:flex;flex-direction:column;align-items:center;justify-content:flex-end}
  .im{flex:1;display:flex;align-items:center;justify-content:center}
  img{display:block}
  .l{color:#fff;font-weight:700;font-size:14px;margin-top:8px}.s{color:#ddd;font-size:11px}
  </style></head><body><h1>Obra en Marcha — assets</h1><p>${ORDER.length + 1} assets · @3x PNG en ObraEnMarcha/Assets.xcassets · fondo gris medio</p><div class="g">${html}</div></body></html>`;
}

function mockupHTML() {
  const img = (n, x, y, extra = '') => `<img src="${uri[n]}" style="position:absolute;left:${x}px;top:${y}px;width:${size[n][0]}px;height:${size[n][1]}px;${extra}">`;
  const tileBg = (n, x, y, w, h) => `<div style="position:absolute;left:${x}px;top:${y}px;width:${w}px;height:${h}px;background:url(${uri[n]}) 0 0/${size[n][0]}px ${size[n][1]}px repeat"></div>`;
  let s = '';
  s += `<div style="position:absolute;inset:0;background:linear-gradient(#4fb2f5 0%,#8fd3ff 22%,#d4f1ff 34%)"></div>`;
  s += img('cloud_1', 18, 92) + img('cloud_3', 236, 66, 'opacity:.95') + img('cloud_2', 150, 150, 'transform:scale(.7);opacity:.9');
  s += tileBg('skyline_far', -60, 178, 520, 120);
  s += tileBg('skyline_near', -120, 214, 640, 90);
  const G = 300; // ground line
  // lot
  const cols = 11, x0 = 19, rows = 15;
  s += tileBg('soil_side', 0, G, 390, 844 - G);
  s += tileBg('hole_bg', x0, G, cols * 32, rows * 32);
  let seed = 7; const R = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
  const dug = new Set(['0,3', '0,4', '0,5', '0,6', '1,4', '1,5', '2,5', '0,9', '0,10', '1,10']);
  for (let r = 0; r < rows; r++) for (let c = 0; c < cols; c++) {
    if (dug.has(`${r},${c}`)) continue;
    let n;
    if (r < 5) n = 'block_tierra_' + (1 + Math.floor(R() * 4));
    else if (r < 10) n = R() < 0.75 ? 'block_tosca_' + (1 + Math.floor(R() * 3)) : 'block_tierra_' + (1 + Math.floor(R() * 4));
    else n = R() < 0.8 ? 'block_piedra_' + (1 + Math.floor(R() * 3)) : 'block_tosca_' + (1 + Math.floor(R() * 3));
    if (r === 6 && c === 8) n = 'block_tesoro_1';
    if (r === 3 && c === 2) n = 'block_tesoro_1';
    s += img(n, x0 + c * 32, G + r * 32);
  }
  s += img('crack_1', x0 + 6 * 32, G + 32) + img('crack_2', x0 + 3 * 32, G + 32) + img('crack_3', x0 + 5 * 32, G + 3 * 32);
  // grass strip on top of the lot edge
  s += tileBg('grass_top', 0, G - 14, 390, 20);
  // truck on the road
  s += `<div style="position:absolute;left:216px;top:${G - 92}px;width:150px;height:84px">` +
    img('truck_load', -6, -8, 'clip-path:inset(0 0 0 0)') + img('truck_wheel', 17, 55) + img('truck_wheel', 49, 55) + img('truck_wheel', 109, 55) + img('truck_body', 0, 0) + `</div>`;
  // workers
  s += img('worker_dig2', 112, G - 65) + img('worker_dig1', 160, G - 65) + img('worker_idle', 30, G - 64);
  // tool cursor while digging
  s += img('tool_pala', 120, G + 8, 'transform:scale(0.6);transform-origin:0 0');
  // flying coins
  s += img('icon_coin', 300, 150, 'transform:scale(.45);transform-origin:0 0') + img('icon_coin', 330, 124, 'transform:scale(.35);transform-origin:0 0') + img('icon_coin', 270, 132, 'transform:scale(.3);transform-origin:0 0');
  // HUD
  const pill = (x, y, w, icon, text, col = '#fff') => `<div style="position:absolute;left:${x}px;top:${y}px;width:${w}px;height:40px;border-radius:20px;background:rgba(30,20,10,.55);border:2px solid rgba(255,255,255,.25);box-shadow:0 3px 0 rgba(0,0,0,.2)"></div>` +
    img(icon, x - 6, y - 6, 'width:52px;height:52px') + `<div style="position:absolute;left:${x + 50}px;top:${y + 7}px;font:900 21px Inter;color:${col};text-shadow:0 2px 0 rgba(0,0,0,.35)">${text}</div>`;
  s += pill(16, 56, 160, 'icon_coin', '$ 12.450', '#ffe27a') + pill(220, 56, 150, 'icon_star', 'Obra 3');
  // load bar
  s += `<div style="position:absolute;left:16px;top:108px;width:250px;height:30px;border-radius:15px;background:rgba(30,20,10,.55);border:2px solid rgba(255,255,255,.25)"><div style="margin:4px;width:150px;height:22px;border-radius:11px;background:linear-gradient(#ffc56a,#ff7a1a);box-shadow:inset 0 2px 0 rgba(255,255,255,.5)"></div></div>` +
    img('icon_carretilla', 8, 98, 'width:48px;height:48px') + `<div style="position:absolute;left:168px;top:113px;font:800 15px Inter;color:#fff;text-shadow:0 1px 0 rgba(0,0,0,.4)">18 / 30</div>`;
  // bottom bar
  s += `<div style="position:absolute;left:0;right:0;bottom:0;height:96px;background:linear-gradient(rgba(40,24,12,0),rgba(40,24,12,.75) 35%)"></div>`;
  const btn = (x, icon, label, bg) => `<div style="position:absolute;left:${x}px;bottom:24px;width:110px;height:58px;border-radius:18px;background:${bg};box-shadow:0 5px 0 rgba(0,0,0,.3), inset 0 2px 0 rgba(255,255,255,.45);border:2px solid rgba(0,0,0,.25)"></div>` +
    img(icon, x + 4, 844 - 24 - 58 + 5, 'width:48px;height:48px') + `<div style="position:absolute;left:${x + 52}px;bottom:44px;font:900 15px Inter;color:#fff;text-shadow:0 2px 0 rgba(0,0,0,.35)">${label}</div>`;
  s += btn(14, 'icon_shop', 'Tienda', 'linear-gradient(#ffb056,#ff7a1a)') + btn(140, 'icon_truck', 'Vender', 'linear-gradient(#7fe07a,#2fae4a)') + btn(266, 'icon_worker', 'Cuadrilla', 'linear-gradient(#6fc0ff,#2b7fe0)');
  return `<!doctype html><html><head><style>body{margin:0;width:390px;height:844px;overflow:hidden;position:relative;font-family:Inter}</style></head><body>${s}</body></html>`;
}

(async () => {
  const browser = await chromium.launch();
  const ctx = await browser.newContext({ deviceScaleFactor: 2 });
  const page = await ctx.newPage();
  await page.setViewportSize({ width: 1600, height: 800 });
  await page.setContent(sheetHTML());
  await page.evaluate(() => document.fonts.ready);
  await page.screenshot({ path: path.join(ROOT, 'art', 'preview.png'), fullPage: true });
  await page.setViewportSize({ width: 390, height: 844 });
  await page.setContent(mockupHTML());
  await page.evaluate(() => document.fonts.ready);
  await page.screenshot({ path: path.join(ROOT, 'art', 'mockup.png') });
  await browser.close();
  console.log('preview + mockup written');
})();
