// Dump truck (body / wheel / load). Side view, cab on the right.
'use strict';
const L = require('./lib');
const { rng, mix, lighten, darken, f, svg, lg, rg, grain, blob, lumpy, roundPoly } = L;

const Y = { hi: '#fff1a8', light: '#ffd84a', base: '#ffbf1f', dark: '#e88f0c', deep: '#c46a06', line: '#8a4a05' };
const WHEELS = [30, 62, 122], WY = 68;

function truckBody() {
  let defs = '', b = '';
  defs += lg('bed', 0, 0, 0, 1, [[0, Y.light], [0.55, Y.base], [1, Y.dark]]);
  defs += lg('rim', 0, 0, 0, 1, [[0, Y.hi], [1, Y.light]]);
  defs += lg('cab', 0, 0, 0, 1, [[0, Y.light], [0.6, Y.base], [1, Y.dark]]);
  defs += lg('glass', 0, 0, 1, 1, [[0, '#e6f7ff'], [0.35, '#9fd8f5'], [1, '#3f86b8']]);
  defs += lg('chrome', 0, 0, 0, 1, [[0, '#f4f7fa'], [0.5, '#a9b3bf'], [1, '#6b7480']]);
  defs += lg('chromeV', 0, 0, 1, 0, [[0, '#6b7480'], [0.4, '#f4f7fa'], [1, '#8a94a0']]);
  defs += lg('steel', 0, 0, 0, 1, [[0, '#5a606c'], [1, '#2c3038']]);
  defs += rg('beacon', 0.4, 0.35, 0.7, [[0, '#fff0b0'], [0.4, '#ffa020'], [1, '#d25a00']]);
  defs += L.dropShadow('ds', 0, 0.6, 0.5, 0.35, '#2a1405');
  defs += `<mask id="wells" maskUnits="userSpaceOnUse" x="0" y="0" width="150" height="80"><rect width="150" height="80" fill="#fff"/>` +
    WHEELS.map(x => `<circle cx="${x}" cy="${WY}" r="13.6" fill="#000"/>`).join('') + `</mask>`;

  // exhaust stack (behind everything)
  b += `<rect x="104.6" y="5" width="3.4" height="46" rx="1.2" fill="url(#chromeV)" stroke="#4a525e" stroke-width="0.6"/>`;
  b += `<rect x="104.2" y="3.5" width="4.2" height="3" rx="1" fill="#2e3138"/>`;
  b += `<rect x="103.8" y="18" width="5" height="10" rx="1.2" fill="#3b404c" stroke="#23262e" stroke-width="0.5"/>`;
  for (let y = 19.5; y < 27; y += 2) b += `<path d="M104.5 ${y}H108" stroke="#6b7480" stroke-width="0.7"/>`;

  // chassis rail
  b += `<rect x="8" y="51" width="134" height="8" rx="2" fill="url(#steel)" stroke="#1d2026" stroke-width="0.8"/>`;
  b += `<path d="M10 52.6H140" stroke="#7a818d" stroke-width="0.6" opacity="0.7"/>`;
  // hydraulic ram
  b += `<path d="M96 55L90 42" stroke="#3b404c" stroke-width="5" stroke-linecap="round"/><path d="M96 55L92.5 47" stroke="url(#chromeV)" stroke-width="3" stroke-linecap="round"/>`;
  // mud flap
  b += `<path d="M10 54H15V73Q12.5 74.5 10 73Z" fill="#26292f" stroke="#15171b" stroke-width="0.6"/>`;

  // ---- dump bed ----
  const bed = roundPoly([[3, 18], [104, 18], [104, 49], [14, 50], [3, 41]], 3);
  b += `<path d="${bed}" fill="url(#bed)" stroke="${Y.line}" stroke-width="1.3" stroke-linejoin="round"/>`;
  // ribs
  for (const x of [24, 44, 64, 84]) {
    b += `<rect x="${x - 2}" y="20" width="4.5" height="29" rx="1.2" fill="${Y.dark}" opacity="0.55"/>`;
    b += `<rect x="${x - 2.4}" y="19.5" width="4" height="29" rx="1.2" fill="url(#bed)" stroke="${Y.deep}" stroke-width="0.6"/>`;
    b += `<path d="M${x - 1.4} 21V46" stroke="${Y.hi}" stroke-width="0.8" stroke-linecap="round" opacity="0.8"/>`;
  }
  // bottom beam & shadow line
  b += `<path d="M14.5 45.5H103.4" stroke="${Y.deep}" stroke-width="1" opacity="0.7"/>`;
  b += `<path d="M6 41.5L15 46" stroke="${Y.deep}" stroke-width="0.8" opacity="0.6"/>`;
  // hazard chevrons on the tailgate corner
  b += `<clipPath id="hz"><path d="M4.5 30H12V47L4.6 40Z"/></clipPath>`;
  b += `<g clip-path="url(#hz)"><rect x="4" y="29" width="9" height="19" fill="#ffe14d"/>` +
    [0, 1, 2, 3].map(i => `<path d="M2 ${32 + i * 5}l12 -6v2.6l-12 6Z" fill="#2c2c30"/>`).join('') + `</g>`;
  b += `<path d="M4.5 30H12V47L4.6 40Z" fill="none" stroke="${Y.line}" stroke-width="0.6"/>`;
  // top rim (thick lip) with cab protector extending forward
  const rimP = roundPoly([[1.5, 14.5], [124, 14.5], [121, 20.5], [1.5, 20.5]], 1.8);
  b += `<path d="${rimP}" fill="url(#rim)" stroke="${Y.line}" stroke-width="1.1" stroke-linejoin="round"/>`;
  b += `<path d="M3.5 16.2H121" stroke="#ffffff" stroke-width="0.9" stroke-linecap="round" opacity="0.75"/>`;
  b += `<path d="M2.5 20.3H120" stroke="${Y.deep}" stroke-width="0.7" opacity="0.6"/>`;
  // big highlight on the bed panel
  b += `<path d="M8 23.5H100" stroke="#fff6c8" stroke-width="1.6" stroke-linecap="round" opacity="0.5"/>`;
  // rivets
  for (let x = 10; x < 102; x += 10) b += `<circle cx="${x}" cy="17.6" r="0.55" fill="${Y.deep}"/>`;

  // ---- cab ----
  const cab = roundPoly([[108, 21], [135, 21], [145, 33], [148.5, 35], [148.5, 57], [108, 57]], 2.6);
  b += `<path d="${cab}" fill="url(#cab)" stroke="${Y.line}" stroke-width="1.3" stroke-linejoin="round"/>`;
  // orange accent stripe
  b += `<path d="M108.6 44H148" stroke="#ff7a1a" stroke-width="2.6"/><path d="M108.6 45.8H148" stroke="#c94f00" stroke-width="0.6"/>`;
  // door seam & handle
  b += `<path d="M112 24.5V54.5H138.5" fill="none" stroke="${Y.deep}" stroke-width="0.8" stroke-linejoin="round"/>`;
  b += `<rect x="129" y="40" width="5" height="1.6" rx="0.8" fill="#3b404c"/>`;
  // window
  const win = roundPoly([[114, 25], [133.5, 25], [141, 37.5], [114, 37.5]], 1.8);
  b += `<path d="${win}" fill="url(#glass)" stroke="${darken(Y.dark, 0.35)}" stroke-width="1"/>`;
  b += `<clipPath id="wc"><path d="${win}"/></clipPath><g clip-path="url(#wc)"><path d="M118 38L126 24H131L123 38Z" fill="#fff" opacity="0.55"/><path d="M126 38L133 24H134.5L127.5 38Z" fill="#fff" opacity="0.45"/></g>`;
  // highlight on cab roof edge
  b += `<path d="M110 22.6H134" stroke="#fff6c8" stroke-width="1.1" stroke-linecap="round" opacity="0.8"/>`;
  // grille, headlight, bumper
  b += `<rect x="144" y="37.5" width="5" height="13" rx="1" fill="#3b404c" stroke="#1d2026" stroke-width="0.5"/>`;
  for (let y = 40; y < 50; y += 2.4) b += `<path d="M144.6 ${y}H148.4" stroke="#8a919c" stroke-width="0.7"/>`;
  b += `<circle cx="146.8" cy="34.6" r="2" fill="#fffbe0" stroke="#8a4a05" stroke-width="0.6"/><circle cx="146.3" cy="34" r="0.7" fill="#fff"/>`;
  b += `<rect x="136" y="52" width="14" height="6" rx="1.6" fill="url(#chrome)" stroke="#4a525e" stroke-width="0.7"/>`;
  b += `<rect x="146.5" y="47.5" width="3" height="2.2" rx="0.6" fill="#ff8a1f"/>`;
  // mirror
  b += `<path d="M140 27.5L145.5 24.5" stroke="#3b404c" stroke-width="1"/><rect x="144.5" y="20.5" width="3.2" height="8" rx="1" fill="#3b404c" stroke="#1d2026" stroke-width="0.4"/>`;
  // step
  b += `<rect x="113" y="55" width="8" height="2.6" rx="0.6" fill="#3b404c"/>`;
  // beacon on cab roof
  b += `<rect x="128" y="19.2" width="6" height="2" rx="0.6" fill="#3b404c"/>`;
  b += `<path d="M128.6 19.6V17A2.4 2.4 0 0 1 133.4 17V19.6Z" fill="url(#beacon)" stroke="#a34700" stroke-width="0.5"/>`;
  b += `<circle cx="130.3" cy="16.7" r="0.6" fill="#fff"/>`;

  // ---- fenders / wheel wells ----
  for (const x of WHEELS) {
    b += `<path d="M${x - 16.5} ${WY}A16.5 16.5 0 0 1 ${x + 16.5} ${WY}Z" fill="#23262d"/>`;
    b += `<path d="M${x - 16.5} ${WY - 0.6}A16.5 16.5 0 0 1 ${x + 16.5} ${WY - 0.6}" fill="none" stroke="${x > 100 ? Y.line : '#15171b'}" stroke-width="1.6"/>`;
    if (x > 100) b += `<path d="M${x - 17.5} ${WY - 2}A17.5 17.5 0 0 1 ${x + 17.5} ${WY - 2}" fill="none" stroke="url(#steel)" stroke-width="2.4" stroke-linecap="round"/>`;
  }
  // rear tandem mudguard
  b += `<path d="M14 54Q30 47 46 50Q62 47 78 54" fill="none" stroke="#2c3038" stroke-width="3" stroke-linecap="round"/><path d="M15 53Q30 46.4 46 49.2" fill="none" stroke="#5a606c" stroke-width="0.8" stroke-linecap="round"/>`;

  return svg(150, 80, defs, `<g mask="url(#wells)" filter="url(#ds)">${b}</g>`);
}

function truckWheel() {
  let defs = '', b = '';
  defs += rg('tire', 0.4, 0.35, 0.7, [[0, '#4a4c56'], [0.7, '#2c2d34'], [1, '#1a1b20']]);
  defs += rg('hub', 0.35, 0.3, 0.8, [[0, Y.hi], [0.5, Y.base], [1, Y.deep]]);
  defs += rg('cap', 0.35, 0.3, 0.8, [[0, '#ffffff'], [0.5, '#b8c0ca'], [1, '#6b7480']]);
  const c = 13;
  // tread blocks
  for (let i = 0; i < 16; i++) {
    const a = i / 16 * 360;
    b += `<rect x="11.4" y="0.2" width="3.2" height="2.4" rx="0.7" fill="#24252b" transform="rotate(${a} ${c} ${c})"/>`;
  }
  b += `<circle cx="${c}" cy="${c}" r="11.6" fill="url(#tire)" stroke="#141519" stroke-width="0.6"/>`;
  b += `<circle cx="${c}" cy="${c}" r="9.6" fill="none" stroke="#3c3e47" stroke-width="0.6"/>`;
  b += `<path d="M5 8.5A10.4 10.4 0 0 1 12 2.7" fill="none" stroke="#8a8d99" stroke-width="1.1" stroke-linecap="round" opacity="0.8"/>`;
  // rim
  b += `<circle cx="${c}" cy="${c}" r="7.4" fill="url(#hub)" stroke="${Y.line}" stroke-width="0.7"/>`;
  b += `<circle cx="${c}" cy="${c}" r="5.6" fill="none" stroke="${Y.deep}" stroke-width="0.6"/>`;
  // spokes / holes so rotation reads
  for (let i = 0; i < 5; i++) {
    const a = i / 5 * Math.PI * 2 - Math.PI / 2, x = c + Math.cos(a) * 4.5, y = c + Math.sin(a) * 4.5;
    b += `<ellipse cx="${f(x)}" cy="${f(y)}" rx="1.25" ry="1.05" fill="#5e3504" transform="rotate(${f(a * 180 / Math.PI + 90)} ${f(x)} ${f(y)})"/>`;
  }
  b += `<circle cx="${c}" cy="${c}" r="2.6" fill="url(#cap)" stroke="#4a525e" stroke-width="0.5"/>`;
  for (let i = 0; i < 5; i++) { const a = i / 5 * Math.PI * 2 + 0.3; b += `<circle cx="${f(c + Math.cos(a) * 1.5)}" cy="${f(c + Math.sin(a) * 1.5)}" r="0.35" fill="#4a525e"/>`; }
  b += `<path d="M8.6 10.6A5 5 0 0 1 11.2 8.2" fill="none" stroke="#fff" stroke-width="0.9" stroke-linecap="round" opacity="0.8"/>`;
  return svg(26, 26, defs, b);
}

function truckLoad() {
  const R = rng(42), W = 120, H = 36;
  let defs = '', b = '';
  defs += lg('soil', 0, 0, 0, 1, [[0, '#b47a42'], [0.35, '#94592a'], [1, '#62391a']]);
  defs += grain('lg1', { w: W, h: H, freq: 1.0, oct: 2, seed: 3, color: '#3d2210', k: 5, c: -2.8 });
  defs += grain('lg2', { w: W, h: H, freq: 1.2, oct: 2, seed: 4, color: '#e0aa70', k: 5, c: -3.0, ch: 1 });
  // mound silhouette
  const pts = [[0, H]];
  for (let x = 0; x <= W; x += 6) {
    const t = x / W, base = 30 - Math.sin(t * Math.PI) * 25 - Math.sin(t * Math.PI * 2.3) * 2;
    pts.push([x, Math.min(H - 1, base + (R() - 0.5) * 2.4)]);
  }
  pts.push([W, H]);
  let d = `M0 ${H}L0 ${f(pts[1][1])}`;
  for (let i = 1; i < pts.length - 1; i++) {
    const p = pts[i], q = pts[i + 1];
    if (q[0] === W && q[1] === H) { d += `L${f(p[0])} ${f(p[1])}`; break; }
    const mx = (p[0] + q[0]) / 2, my = Math.min(p[1], q[1]) - 2.2 - R() * 1.5; // lumpy bumps
    d += `Q${f(mx)} ${f(my)} ${f(q[0])} ${f(q[1])}`;
  }
  d += `L${W} ${H}Z`;
  defs += `<clipPath id="mc"><path d="${d}"/></clipPath>`;
  b += `<path d="${d}" fill="url(#soil)" stroke="#4a2a12" stroke-width="1" stroke-linejoin="round"/>`;
  b += `<g clip-path="url(#mc)"><rect width="${W}" height="${H}" filter="url(#lg1)" opacity="0.7"/><rect width="${W}" height="${H}" filter="url(#lg2)" opacity="0.5"/>`;
  // clods
  for (let i = 0; i < 26; i++) {
    const x = 6 + R() * (W - 12), t = x / W, top = 30 - Math.sin(t * Math.PI) * 25;
    const y = top + 3 + R() * (H - top - 4), r = 2 + R() * 3.2;
    const cd = lumpy(x, y, r, r * 0.75, 7, 0.25, R);
    b += `<path d="${cd}" transform="translate(0.6 0.9)" fill="#3d2210" opacity="0.45"/><path d="${cd}" fill="${mix('#9a5f2e', '#c08550', R() * 0.6)}" stroke="#5a3418" stroke-width="0.4"/>` +
      `<path d="M${f(x - r * 0.6)} ${f(y - r * 0.2)}Q${f(x - r * 0.3)} ${f(y - r * 0.75)} ${f(x + r * 0.3)} ${f(y - r * 0.65)}" fill="none" stroke="#f0c48a" stroke-width="0.6" stroke-linecap="round" opacity="0.8"/>`;
  }
  // pebbles
  for (let i = 0; i < 8; i++) {
    const x = 10 + R() * (W - 20), t = x / W, top = 30 - Math.sin(t * Math.PI) * 25, y = top + 4 + R() * (H - top - 6), r = 0.9 + R() * 1.1;
    b += `<ellipse cx="${f(x)}" cy="${f(y)}" rx="${f(r)}" ry="${f(r * 0.75)}" fill="#bfae94" stroke="#4a3a28" stroke-width="0.35"/><circle cx="${f(x - r * 0.3)}" cy="${f(y - r * 0.35)}" r="${f(r * 0.3)}" fill="#fff" opacity="0.6"/>`;
  }
  b += `</g>`;
  // rim light on the top of the mound
  let hl = '';
  for (let i = 2; i < pts.length - 3; i++) { const p = pts[i]; hl += (hl ? 'L' : 'M') + `${f(p[0])} ${f(p[1] + 1.2)}`; }
  b += `<path d="${hl}" fill="none" stroke="#e6b27a" stroke-width="1" stroke-linecap="round" stroke-linejoin="round" opacity="0.65"/>`;
  return svg(W, H, defs, b);
}

module.exports = function () {
  return { truck_body: truckBody(), truck_wheel: truckWheel(), truck_load: truckLoad() };
};
module.exports.Y = Y;
