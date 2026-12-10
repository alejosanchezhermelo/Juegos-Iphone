// Sky / background layers: clouds and Funes skylines.
'use strict';
const L = require('./lib');
const { rng, mix, lighten, darken, f, svg, lg, rg, blob, curve, lumpy, wrap } = L;

// ---------------- CLOUDS ----------------
function cloud(puffs, seed) {
  const W = 120, H = 60;
  let defs = '', body = '';
  defs += rg('pf', 0.38, 0.3, 0.75, [[0, '#ffffff'], [0.55, '#fbfdff'], [0.85, '#e3f1fc'], [1, '#cfe5f7']]);
  defs += lg('base', 0, 0, 0, 1, [[0, '#e8f4fd'], [1, '#bcdbf3']]);
  const minY = Math.min(...puffs.map(p => p[1] - p[2])), baseY = Math.max(...puffs.map(p => p[1] + p[2] * 0.6));
  const minX = Math.min(...puffs.map(p => p[0] - p[2])), maxX = Math.max(...puffs.map(p => p[0] + p[2]));
  const baseRect = `<rect x="${f(minX + 6)}" y="${f(baseY - 10)}" width="${f(maxX - minX - 12)}" height="10" rx="5"/>`;
  const union = puffs.map(([x, y, r]) => `<circle cx="${x}" cy="${y}" r="${r}"/>`).join('') + baseRect;
  defs += `<clipPath id="cu">${union}</clipPath>`;
  // soft drop shade + outline
  body += `<g fill="#9fc8e8" opacity="0.35" transform="translate(1.5 2.5)">${union}</g>`;
  body += `<g fill="#a9cdea" stroke="#a9cdea" stroke-width="2.6">${union}</g>`;
  body += `<g fill="url(#base)">${baseRect}</g>`;
  // puffs back-to-front (sorted by y top first, then size)
  const order = puffs.slice().sort((a, b) => (a[1] - a[2] * 0.3) - (b[1] - b[2] * 0.3));
  for (const [x, y, r] of order) body += `<circle cx="${x}" cy="${y}" r="${r}" fill="url(#pf)"/>`;
  // flat blue underside
  defs += lg('under', 0, 0, 0, 1, [[0, '#c3e0f6', 0], [0.45, '#c3e0f6', 0.9], [1, '#a9d0ef', 1]]);
  body += `<g clip-path="url(#cu)"><rect x="0" y="${f(baseY - 11)}" width="${W}" height="16" fill="url(#under)"/></g>`;
  // sun-kissed rim on top-left puffs
  for (const [x, y, r] of puffs.filter(p => p[1] - p[2] < minY + 8)) {
    body += `<path d="M${f(x - r * 0.75)} ${f(y - r * 0.2)}A${r * 0.82} ${r * 0.82} 0 0 1 ${f(x + r * 0.1)} ${f(y - r * 0.8)}" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" opacity="0.95"/>`;
  }
  void seed; void H;
  return svg(W, H, defs, body);
}

// ---------------- SKYLINE helpers ----------------
function houseFar(x, g, w, h, c, roof) {
  const y = g - h, ov = 1.5;
  let s = `<rect x="${f(x)}" y="${f(y)}" width="${f(w)}" height="${f(h + 2)}" fill="${c.body}"/>`;
  if (roof === 'gable') s += `<path d="M${f(x - ov)} ${f(y + 0.5)}L${f(x + w / 2)} ${f(y - h * 0.55)}L${f(x + w + ov)} ${f(y + 0.5)}Z" fill="${c.roof}"/>`;
  else if (roof === 'hip') s += `<path d="M${f(x - ov)} ${f(y + 0.5)}L${f(x + w * 0.25)} ${f(y - h * 0.4)}L${f(x + w * 0.75)} ${f(y - h * 0.4)}L${f(x + w + ov)} ${f(y + 0.5)}Z" fill="${c.roof}"/>`;
  else s += `<rect x="${f(x - 0.5)}" y="${f(y - 1.5)}" width="${f(w + 1)}" height="2" fill="${c.roof}"/>`;
  // windows
  const nw = Math.max(1, Math.floor(w / 9));
  for (let i = 0; i < nw; i++) s += `<rect x="${f(x + (i + 0.5) * w / nw - 1.5)}" y="${f(y + h * 0.35)}" width="3" height="3.5" fill="${c.win}"/>`;
  return s;
}
function eucalyptus(x, g, h, c, R) {
  let s = `<path d="M${f(x - 1.2)} ${g + 2}L${f(x - 0.6)} ${f(g - h * 0.55)}L${f(x + 0.6)} ${f(g - h * 0.55)}L${f(x + 1.4)} ${g + 2}Z" fill="${c.trunk}"/>`;
  s += `<path d="M${f(x)} ${f(g - h * 0.45)}L${f(x - 5)} ${f(g - h * 0.7)}M${f(x)} ${f(g - h * 0.5)}L${f(x + 6)} ${f(g - h * 0.72)}" stroke="${c.trunk}" stroke-width="0.9"/>`;
  // wide, ragged crown (eucalyptus) made of lumps scattered in an oval
  const cy = g - h * 0.74, rx = 9 + h * 0.05, ry = h * 0.22;
  for (let i = 0; i < 11; i++) {
    const a = R() * Math.PI * 2, rr = Math.sqrt(R());
    const x0 = x + Math.cos(a) * rx * rr * 0.8, y0 = cy + Math.sin(a) * ry * rr * 0.8;
    s += `<path d="${lumpy(x0, y0, 4.5 + R() * 3.5, 3.5 + R() * 2.5, 9, 0.3, R)}" fill="${c.tree}"/>`;
  }
  return s;
}
function palm(x, g, h, c, R) {
  const lean = (R() - 0.5) * 6;
  const top = [x + lean, g - h];
  let s = `<path d="M${f(x - 1.1)} ${g + 2}Q${f(x + lean * 0.2)} ${f(g - h * 0.5)} ${f(top[0] - 0.6)} ${f(top[1])}L${f(top[0] + 0.6)} ${f(top[1])}Q${f(x + lean * 0.2 + 1.2)} ${f(g - h * 0.5)} ${f(x + 1.1)} ${g + 2}Z" fill="${c.trunk}"/>`;
  for (let i = 0; i < 7; i++) {
    const a = -Math.PI / 2 + (i - 3) * 0.5 + (R() - 0.5) * 0.2, len = 8 + R() * 3;
    const ex = top[0] + Math.cos(a) * len, ey = top[1] + Math.sin(a) * len * 0.75 + len * 0.35 * Math.abs(i - 3) / 3;
    const mx = top[0] + Math.cos(a) * len * 0.5, my = top[1] + Math.sin(a) * len * 0.5 - 2;
    s += `<path d="M${f(top[0])} ${f(top[1])}Q${f(mx)} ${f(my - 1.6)} ${f(ex)} ${f(ey)}Q${f(mx)} ${f(my + 1.2)} ${f(top[0])} ${f(top[1] + 1)}Z" fill="${c.tree}"/>`;
  }
  return s;
}
function waterTank(x, g, c) {
  const top = g - 62;
  let s = '';
  // legs + bracing
  for (const dx of [-7, 7]) s += `<path d="M${f(x + dx * 1.3)} ${g + 2}L${f(x + dx)} ${f(top + 14)}" stroke="${c.body}" stroke-width="1.8"/>`;
  s += `<path d="M${f(x)} ${g + 2}V${f(top + 14)}" stroke="${c.body}" stroke-width="1.2"/>`;
  for (let i = 0; i < 4; i++) { const y0 = top + 18 + i * 11; s += `<path d="M${f(x - 8.5)} ${f(y0 + 9)}L${f(x + 8)} ${f(y0)}M${f(x - 8)} ${f(y0)}L${f(x + 8.5)} ${f(y0 + 9)}" stroke="${c.body}" stroke-width="0.7"/>`; s += `<path d="M${f(x - 8.3)} ${f(y0)}H${f(x + 8.3)}" stroke="${c.body}" stroke-width="0.9"/>`; }
  // tank
  s += `<path d="M${f(x - 12)} ${f(top + 4)}H${f(x + 12)}V${f(top + 14)}Q${f(x)} ${f(top + 19)} ${f(x - 12)} ${f(top + 14)}Z" fill="${c.body}"/>`;
  s += `<path d="M${f(x - 13)} ${f(top + 4.5)}L${f(x)} ${f(top - 4)}L${f(x + 13)} ${f(top + 4.5)}Z" fill="${c.roof}"/>`;
  s += `<rect x="${f(x - 12)}" y="${f(top + 8)}" width="24" height="1.2" fill="${c.win}"/>`;
  s += `<path d="M${f(x)} ${f(top - 4)}V${f(top - 8)}" stroke="${c.body}" stroke-width="0.8"/>`;
  return s;
}
function church(x, g, c) {
  let s = '';
  // nave
  s += `<rect x="${f(x - 2)}" y="${f(g - 30)}" width="30" height="32" fill="${c.body}"/>`;
  s += `<path d="M${f(x - 4)} ${f(g - 29.5)}L${f(x + 13)} ${f(g - 42)}L${f(x + 30)} ${f(g - 29.5)}Z" fill="${c.roof}"/>`;
  // tower
  s += `<rect x="${f(x - 12)}" y="${f(g - 72)}" width="14" height="74" fill="${c.body}"/>`;
  s += `<rect x="${f(x - 13.5)}" y="${f(g - 74)}" width="17" height="3" fill="${c.body}"/>`;
  s += `<rect x="${f(x - 10.5)}" y="${f(g - 86)}" width="11" height="13" fill="${c.body}"/>`;
  s += `<path d="M${f(x - 8)} ${f(g - 76)}V${f(g - 82)}A2.5 2.5 0 0 1 ${f(x - 3)} ${f(g - 82)}V${f(g - 76)}Z" fill="${c.win}"/>`;
  s += `<path d="M${f(x - 11.5)} ${f(g - 86)}L${f(x - 5)} ${f(g - 100)}L${f(x + 1.5)} ${f(g - 86)}Z" fill="${c.roof}"/>`;
  s += `<path d="M${f(x - 5)} ${f(g - 100)}V${f(g - 107)}M${f(x - 7.2)} ${f(g - 104.5)}H${f(x - 2.8)}" stroke="${c.body}" stroke-width="1.1"/>`;
  s += `<circle cx="${f(x - 5)}" cy="${f(g - 62)}" r="3" fill="${c.win}"/>`;
  for (let i = 0; i < 3; i++) s += `<path d="M${f(x + 3 + i * 8)} ${f(g - 8)}V${f(g - 19)}A2 2 0 0 1 ${f(x + 7 + i * 8)} ${f(g - 19)}V${f(g - 8)}Z" fill="${c.win}"/>`;
  return s;
}

function skylineFar() {
  const W = 600, H = 120, G = 112;
  const R = rng(21);
  let defs = '', body = '';
  defs += lg('haze', 0, 0, 0, 1, [[0, '#ffffff', 0], [0.7, '#ffffff', 0], [1, '#eaf6ff', 0.45]], false);
  const back = { body: '#bfd3e3', roof: '#b4c8da', win: '#adc2d4', tree: '#bad0e1', trunk: '#adc3d6' };
  const front = { body: '#a3bdd2', roof: '#9fb2c9', win: '#8aa5bd', tree: '#99b5cb', trunk: '#8fa9c0' };
  const roofWarm = mix(front.roof, '#c79a8c', 0.22);
  // back layer: soft treeline + far houses
  let bk = '';
  let tl = `M0 ${H}`; for (let x = 0; x <= W; x += 5) tl += `L${x} ${f(G - 24 - Math.sin(x / W * Math.PI * 10) * 3 - Math.sin(x / W * Math.PI * 26 + 1) * 2.4 - Math.abs(Math.sin(x / W * Math.PI * 46)) * 2.5)}`;
  bk += `<path d="${tl}L${W} ${H}Z" fill="${back.tree}"/>`;
  for (const [x, h] of [[60, 80], [120, 66], [215, 74], [340, 84], [400, 70], [480, 76], [580, 68]]) bk += wrap(X => eucalyptus(X, G - 10, h, back, rng(x)), x, 0, W, 0, 18);
  for (const [x, w, h] of [[70, 30, 20], [140, 34, 18], [262, 30, 22], [350, 36, 17], [452, 30, 20], [530, 34, 18]]) bk += houseFar(x, G - 6, w, h, back, 'gable');
  body += bk;
  // front layer
  let fr = '';
  const items = [
    ['euc', 30, 88], ['house', 2, 34, 20, 'gable'], ['house', 38, 40, 17, 'hip'], ['palm', 86, 50],
    ['house', 92, 30, 23, 'flat'], ['euc', 140, 76], ['church', 166], ['house', 198, 38, 18, 'gable'], ['euc', 250, 96],
    ['house', 238, 34, 16, 'hip'], ['palm', 284, 44], ['palm', 296, 54], ['house', 304, 42, 21, 'gable'],
    ['tank', 368], ['house', 386, 32, 17, 'flat'], ['euc', 430, 84], ['house', 420, 40, 22, 'gable'],
    ['euc', 506, 92], ['house', 466, 36, 15, 'hip'], ['house', 508, 30, 19, 'flat'], ['palm', 548, 48], ['house', 556, 38, 18, 'gable'],
  ];
  for (const it of items) {
    const [t, x] = it;
    const c = { ...front, roof: roofWarm };
    if (t === 'house') fr += wrap(X => houseFar(X, G, it[2], it[3], c, it[4]), x, 0, W, 0, 40);
    else if (t === 'euc') fr += wrap(X => eucalyptus(X, G, it[2], front, rng(x * 3)), x, 0, W, 0, 14);
    else if (t === 'palm') fr += wrap(X => palm(X, G, it[2], front, rng(x * 5)), x, 0, W, 0, 14);
    else if (t === 'tank') fr += waterTank(x, G, c);
    else if (t === 'church') fr += church(x, G, c);
  }
  // low bushes along the ground line
  let bu = `M0 ${H}L0 ${G}`; for (let x = 0; x <= W; x += 4) bu += `L${x} ${f(G - 2 - Math.abs(Math.sin(x / W * Math.PI * 30)) * 3.5 - Math.sin(x / W * Math.PI * 8) * 1.2)}`;
  fr += `<path d="${bu}L${W} ${H}Z" fill="${front.tree}"/>`;
  fr += `<rect y="${G}" width="${W}" height="${H - G}" fill="${front.body}"/>`;
  body += fr;
  // atmospheric haze toward the ground
  body += `<rect y="40" width="${W}" height="${H - 40}" fill="url(#haze)"/>`;
  void R;
  return svg(W, H, defs, body);
}

// ---------------- SKYLINE NEAR ----------------
function treeNear(x, g, r, R, dark) {
  const c = dark ? { s: '#2f6b2a', b: '#3f8a35', l: '#5aa646', h: '#86cc5e' } : { s: '#3a7d2c', b: '#4f9a38', l: '#6db84a', h: '#9ad86a' };
  let s = `<path d="M${f(x - 2)} ${g + 1}L${f(x - 1.2)} ${f(g - r * 1.2)}L${f(x + 1.2)} ${f(g - r * 1.2)}L${f(x + 2.2)} ${g + 1}Z" fill="#6b4a2e"/>`;
  s += `<path d="M${f(x - 1.2)} ${f(g - r * 0.9)}L${f(x - r * 0.4)} ${f(g - r * 1.3)}" stroke="#6b4a2e" stroke-width="1.2"/>`;
  const cy = g - r * 1.7;
  const lobes = [[-r * 0.55, r * 0.15, r * 0.62], [r * 0.55, r * 0.2, r * 0.6], [0, -r * 0.35, r * 0.7], [-r * 0.15, r * 0.35, r * 0.6], [r * 0.25, -r * 0.05, r * 0.55]];
  const shape = lobes.map(([dx, dy, rr]) => `<circle cx="${f(x + dx)}" cy="${f(cy + dy)}" r="${f(rr)}"/>`).join('');
  s += `<g fill="${c.s}" stroke="${darken(c.s, 0.2)}" stroke-width="1.2">${shape}</g><g fill="${c.s}">${shape}</g>`;
  for (const [dx, dy, rr] of lobes) {
    s += `<circle cx="${f(x + dx - rr * 0.12)}" cy="${f(cy + dy - rr * 0.15)}" r="${f(rr * 0.85)}" fill="${c.b}"/>`;
  }
  for (const [dx, dy, rr] of lobes) {
    s += `<circle cx="${f(x + dx - rr * 0.3)}" cy="${f(cy + dy - rr * 0.35)}" r="${f(rr * 0.5)}" fill="${c.l}"/>`;
  }
  s += `<circle cx="${f(x - r * 0.35)}" cy="${f(cy - r * 0.65)}" r="${f(r * 0.2)}" fill="${c.h}" opacity="0.9"/>`;
  void R;
  return s;
}
function poplar(x, g, h) {
  let s = `<rect x="${f(x - 1)}" y="${f(g - 8)}" width="2" height="9" fill="#6b4a2e"/>`;
  s += `<path d="M${f(x)} ${f(g - h)}C${f(x + 7)} ${f(g - h * 0.7)} ${f(x + 7)} ${f(g - 12)} ${f(x)} ${f(g - 6)}C${f(x - 7)} ${f(g - 12)} ${f(x - 7)} ${f(g - h * 0.7)} ${f(x)} ${f(g - h)}Z" fill="#2f6b2a" stroke="#24521f" stroke-width="0.8"/>`;
  s += `<path d="M${f(x - 0.5)} ${f(g - h + 3)}C${f(x - 5)} ${f(g - h * 0.7)} ${f(x - 5)} ${f(g - 14)} ${f(x - 1)} ${f(g - 9)}C${f(x - 2)} ${f(g - 16)} ${f(x - 2)} ${f(g - h * 0.7)} ${f(x - 0.5)} ${f(g - h + 3)}Z" fill="#4f9a38"/>`;
  return s;
}
function houseNear(x, g, w, h, wall, roofC, shutter) {
  const y = g - h;
  let s = '';
  s += `<rect x="${f(x)}" y="${f(y)}" width="${f(w)}" height="${f(h + 1)}" fill="${wall}" stroke="${darken(wall, 0.35)}" stroke-width="0.8"/>`;
  s += `<rect x="${f(x)}" y="${f(y)}" width="${f(w)}" height="3" fill="${darken(wall, 0.15)}"/>`;
  s += `<rect x="${f(x + w * 0.7)}" y="${f(y - h * 0.5)}" width="4" height="${f(h * 0.35)}" fill="${darken(wall, 0.2)}" stroke="${darken(wall, 0.45)}" stroke-width="0.6"/>`;
  // roof (tejas)
  const rp = `M${f(x - 3)} ${f(y + 1)}L${f(x + w / 2)} ${f(y - h * 0.6)}L${f(x + w + 3)} ${f(y + 1)}Z`;
  s += `<path d="${rp}" fill="${roofC}" stroke="${darken(roofC, 0.35)}" stroke-width="0.8" stroke-linejoin="round"/>`;
  for (let i = 1; i < 4; i++) { const t = i / 4, yy = y + 1 - (h * 0.6 + 1) * t, half = (w / 2 + 3) * (1 - t); s += `<path d="M${f(x + w / 2 - half)} ${f(yy)}H${f(x + w / 2 + half)}" stroke="${darken(roofC, 0.2)}" stroke-width="0.6" opacity="0.8"/>`; }
  s += `<path d="M${f(x - 3)} ${f(y + 1)}L${f(x + w / 2)} ${f(y - h * 0.6)}" stroke="${lighten(roofC, 0.3)}" stroke-width="0.8"/>`;
  // window with shutters
  const wx = x + w * 0.22, wy = y + h * 0.3;
  s += `<rect x="${f(wx)}" y="${f(wy)}" width="6" height="6.5" fill="#5e86a8" stroke="${darken(wall, 0.4)}" stroke-width="0.5"/><path d="M${f(wx + 0.6)} ${f(wy + 0.6)}l2.4 0l-2.4 3z" fill="#9cc6e6"/>`;
  s += `<rect x="${f(wx - 2.4)}" y="${f(wy)}" width="2.2" height="6.5" fill="${shutter}"/><rect x="${f(wx + 6.2)}" y="${f(wy)}" width="2.2" height="6.5" fill="${shutter}"/>`;
  // door
  const dx = x + w * 0.66;
  s += `<rect x="${f(dx)}" y="${f(g - h * 0.62)}" width="5.5" height="${f(h * 0.62)}" rx="0.5" fill="${darken(shutter, 0.2)}"/><circle cx="${f(dx + 4.3)}" cy="${f(g - h * 0.3)}" r="0.5" fill="#f2d16b"/>`;
  return s;
}
function skylineNear() {
  const W = 600, H = 90, G = 80;
  let defs = '', body = '';
  defs += lg('grd', 0, 0, 0, 1, [[0, '#6fbf45'], [1, '#4c9a34']]);
  // houses
  const houses = [[26, 50, 28, '#f4e7cf', '#cf6a3f', '#3f7f5a'], [226, 56, 32, '#f7f0e2', '#c25b37', '#2f6e9e'], [412, 46, 26, '#efd9b8', '#d07444', '#7a4a2a']];
  for (const [x, w, h, wall, roof, sh] of houses) body += houseNear(x, G, w, h, wall, roof, sh);
  // trees and poplars
  const R = rng(9);
  const trees = [[6, 17, 0], [100, 20, 1], [150, 15, 0], [196, 17, 1], [312, 22, 0], [356, 16, 1], [484, 19, 0], [528, 14, 1], [584, 17, 0]];
  const pops = [[118, 52], [127, 46], [386, 50], [396, 56], [552, 48]];
  for (const [x, h] of pops) body += wrap(X => poplar(X, G, h), x, 0, W, 0, 8);
  for (const [x, r, d] of trees) body += wrap(X => treeNear(X, G, r, R, d), x, 0, W, 0, r * 1.6);
  // bushes
  let bu = `M0 ${G + 2}`; for (let x = 0; x <= W; x += 3) bu += `L${x} ${f(G - 1.5 - Math.pow(Math.abs(Math.sin(x / W * Math.PI * 40)), 0.7) * 4 - Math.sin(x / W * Math.PI * 6) * 1.5)}`;
  body += `<path d="${bu}L${W} ${G + 2}Z" fill="#3f8a35" stroke="#2f6b2a" stroke-width="0.8"/>`;
  // ground
  body += `<rect y="${G}" width="${W}" height="${H - G}" fill="url(#grd)"/>`;
  body += `<path d="M0 ${G}H${W}" stroke="#8fd65e" stroke-width="1"/>`;
  // alambrado: wooden posts + wires
  for (let x = 4; x < W; x += 20) {
    body += `<rect x="${x - 1}" y="${G - 13}" width="2.2" height="15" rx="0.6" fill="#8a6440" stroke="#5a3d22" stroke-width="0.5"/><rect x="${x - 0.6}" y="${G - 12.5}" width="0.7" height="13" fill="#b08860"/>`;
  }
  for (const y of [G - 11, G - 7, G - 3]) body += `<path d="M0 ${y}H${W}" stroke="#5d6670" stroke-width="0.45" opacity="0.9"/><path d="M0 ${y - 0.35}H${W}" stroke="#d6dde3" stroke-width="0.2" opacity="0.8"/>`;
  // grass tufts in front
  for (let x = 2; x < W; x += 9) {
    const xx = x + (Math.sin(x * 1.7) * 3);
    body += `<path d="M${f(xx - 2)} ${G + 6}Q${f(xx - 1.5)} ${G + 2} ${f(xx - 2.8)} ${G - 0.5}Q${f(xx)} ${G + 2} ${f(xx)} ${G + 6}Q${f(xx + 0.5)} ${G + 1.5} ${f(xx + 2.5)} ${G}Q${f(xx + 1.6)} ${G + 3} ${f(xx + 2)} ${G + 6}Z" fill="#5aa63e"/>`;
  }
  return svg(W, H, defs, body);
}

module.exports = function () {
  return {
    cloud_1: cloud([[24, 40, 13], [44, 30, 18], [68, 24, 20], [90, 34, 15], [106, 42, 9], [36, 44, 11], [60, 42, 14], [82, 44, 12]], 1),
    cloud_2: cloud([[22, 42, 11], [40, 32, 15], [62, 30, 16], [84, 36, 14], [100, 44, 9], [50, 44, 11], [74, 44, 11]], 2),
    cloud_3: cloud([[18, 44, 9], [34, 36, 13], [56, 26, 18], [76, 32, 14], [94, 38, 12], [108, 45, 7], [46, 45, 10], [68, 44, 12], [88, 46, 9]], 3),
    skyline_far: skylineFar(),
    skyline_near: skylineNear(),
  };
};
