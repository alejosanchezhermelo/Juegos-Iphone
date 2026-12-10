// Tool / machine icons (96x96 pt): shop items and dig cursor.
'use strict';
const L = require('./lib');
const { f, svg, lg, rg, mix, lighten, darken, roundPoly, lumpy, rng } = L;

const Y = { hi: '#fff3b0', light: '#ffd84a', base: '#ffbf1f', dark: '#e88f0c', deep: '#c46a06', line: '#7e4304' };
const ST = { hi: '#f7fbff', light: '#d3dde8', base: '#9fb0c2', dark: '#62738a', line: '#323c4c' };
const WD = { light: '#f3c283', base: '#d0904c', dark: '#965c28', line: '#5a3214' };
const DK = { light: '#6a717e', base: '#454b57', dark: '#2a2e36', line: '#16181d' };

function commonDefs() {
  return [
    lg('steelG', 0, 0, 1, 1, [[0, ST.hi], [0.25, ST.light], [0.6, ST.base], [1, ST.dark]]),
    lg('woodG', 0, 0, 1, 0, [[0, WD.dark], [0.3, WD.light], [0.7, WD.base], [1, WD.dark]]),
    lg('yelG', 0, 0, 0, 1, [[0, Y.hi], [0.25, Y.light], [0.65, Y.base], [1, Y.dark]]),
    lg('yelD', 0, 0, 0, 1, [[0, Y.base], [1, Y.deep]]),
    lg('darkG', 0, 0, 0, 1, [[0, DK.light], [1, DK.dark]]),
    lg('glassG', 0, 0, 1, 1, [[0, '#eaf8ff'], [0.4, '#9ed6f3'], [1, '#3a7fb2']]),
    rg('tireG', 0.4, 0.35, 0.7, [[0, '#55575f'], [0.7, '#2e2f36'], [1, '#1b1c21']]),
    rg('hubG', 0.35, 0.3, 0.8, [[0, Y.hi], [0.5, Y.base], [1, Y.deep]]),
    lg('dirtG', 0, 0, 0, 1, [[0, '#c08550'], [0.45, '#94592a'], [1, '#62391a']]),
    L.dropShadow('ds', 0, 2, 1.6, 0.35, '#2a1405'),
  ].join('');
}

const P = pts => 'M' + pts.map(p => `${f(p[0])} ${f(p[1])}`).join('L') + 'Z';

function dirtPile(cx, cy, w, h, seed) {
  const R = rng(seed);
  const pts = [];
  for (let i = 0; i <= 10; i++) { const t = i / 10; pts.push([cx - w / 2 + w * t, cy - Math.sin(t * Math.PI) * h - (i > 0 && i < 10 ? (R() - 0.5) * h * 0.25 : 0)]); }
  let d = `M${f(cx - w / 2)} ${f(cy)}`;
  for (let i = 1; i < pts.length; i++) { const p = pts[i - 1], q = pts[i]; d += `Q${f((p[0] + q[0]) / 2)} ${f(Math.min(p[1], q[1]) - h * 0.12)} ${f(q[0])} ${f(q[1])}`; }
  d += 'Z';
  let s = `<path d="${d}" fill="url(#dirtG)" stroke="#4a2a12" stroke-width="1.2" stroke-linejoin="round"/>`;
  for (let i = 0; i < 7; i++) {
    const x = cx - w * 0.35 + R() * w * 0.7, t = (x - cx + w / 2) / w, y = cy - Math.sin(t * Math.PI) * h * (0.25 + R() * 0.5), r = 1.6 + R() * 2;
    s += `<path d="${lumpy(x, y, r, r * 0.75, 7, 0.25, R)}" fill="#a86d3a" stroke="#5a3418" stroke-width="0.5"/><path d="M${f(x - r * 0.5)} ${f(y - r * 0.3)}Q${f(x)} ${f(y - r * 0.9)} ${f(x + r * 0.4)} ${f(y - r * 0.6)}" stroke="#f0c48a" stroke-width="0.7" fill="none" stroke-linecap="round"/>`;
  }
  s += `<path d="M${f(cx - w * 0.3)} ${f(cy - h * 0.62)}Q${f(cx - w * 0.1)} ${f(cy - h * 1.02)} ${f(cx + w * 0.12)} ${f(cy - h * 0.95)}" stroke="#e8b27a" stroke-width="1.4" fill="none" stroke-linecap="round" opacity="0.8"/>`;
  return s;
}

// ------------- hand tools (built vertical, then rotated) -------------
function shovelVertical({ wide = false, dirt = false, paint = null } = {}) {
  let s = '';
  // D grip
  s += `<path d="M38 15V8Q38 3 43 3H53Q58 3 58 8V15Z" fill="none" stroke="${WD.line}" stroke-width="7" stroke-linejoin="round"/>`;
  s += `<path d="M38 15V8Q38 3 43 3H53Q58 3 58 8V15Z" fill="none" stroke="url(#woodG)" stroke-width="4.4" stroke-linejoin="round"/>`;
  s += `<path d="M41 4.8H54" stroke="${WD.light}" stroke-width="1.2" stroke-linecap="round"/>`;
  s += `<rect x="36" y="13" width="24" height="5" rx="2.5" fill="${paint || '#ff7a1a'}" stroke="${darken(paint || '#ff7a1a', 0.45)}" stroke-width="1.4"/>`;
  // handle
  s += `<rect x="44" y="16" width="8" height="40" rx="3" fill="url(#woodG)" stroke="${WD.line}" stroke-width="1.6"/>`;
  s += `<path d="M46.4 19V53" stroke="${WD.light}" stroke-width="1.3" stroke-linecap="round" opacity="0.9"/>`;
  s += `<path d="M49.5 24q1 6 0 12M49.6 40q-0.8 5 0 9" stroke="${WD.dark}" stroke-width="0.7" fill="none" opacity="0.7"/>`;
  if (!wide) {
    s += `<path d="M42 52L54 52L56.5 63L39.5 63Z" fill="url(#steelG)" stroke="${ST.line}" stroke-width="1.6" stroke-linejoin="round"/>`;
    s += `<circle cx="48" cy="57" r="1.3" fill="${ST.dark}"/>`;
    const blade = 'M48 93Q33 86 31.5 72L31.5 64.5Q31.5 61 35 61H61Q64.5 61 64.5 64.5L64.5 72Q63 86 48 93Z';
    s += `<path d="${blade}" fill="url(#steelG)" stroke="${ST.line}" stroke-width="1.8" stroke-linejoin="round"/>`;
    s += `<path d="M48 64V88" stroke="${ST.dark}" stroke-width="1.6" stroke-linecap="round" opacity="0.55"/><path d="M47 64V87" stroke="${ST.hi}" stroke-width="0.8" stroke-linecap="round" opacity="0.8"/>`;
    s += `<path d="M35 65Q35 78 44 86" stroke="#ffffff" stroke-width="2" fill="none" stroke-linecap="round" opacity="0.75"/>`;
    s += `<path d="M33.5 63.5H62.5" stroke="${ST.dark}" stroke-width="1" opacity="0.6"/>`;
    // dirt on the tip
    s += `<path d="M41 88Q44 84 48 85Q52 84 55 88Q52 91.5 48 92.6Q44 91.5 41 88Z" fill="#8a5428" stroke="#4a2a12" stroke-width="0.8"/><circle cx="46" cy="87.2" r="1" fill="#c08550"/>`;
  } else {
    s += `<path d="M42 50L54 50L57 61L39 61Z" fill="url(#steelG)" stroke="${ST.line}" stroke-width="1.6" stroke-linejoin="round"/>`;
    const blade = 'M24 60Q24 57 27 57H69Q72 57 72 60L71 86Q70.5 92 65 92H31Q25.5 92 25 86Z';
    s += `<path d="${blade}" fill="${paint ? `url(#paintG)` : 'url(#steelG)'}" stroke="${darken(paint || ST.base, 0.55)}" stroke-width="1.8" stroke-linejoin="round"/>`;
    // steel cutting edge
    s += `<path d="M25.3 84H70.7L70.5 86Q70 91 65 91H31Q26 91 25.5 86Z" fill="url(#steelG)" stroke="${ST.line}" stroke-width="1" stroke-linejoin="round"/>`;
    // raised side lips
    s += `<path d="M27 60L28 85M69 60L68 85" stroke="${lighten(paint || ST.base, 0.4)}" stroke-width="1.6" stroke-linecap="round" opacity="0.9"/>`;
    s += `<path d="M30 62Q31 74 34 80" stroke="#fff" stroke-width="2" fill="none" stroke-linecap="round" opacity="0.6"/>`;
    for (const x of [40, 56]) s += `<circle cx="${x}" cy="61.5" r="1.3" fill="${darken(paint || ST.base, 0.4)}"/>`;
    if (dirt) s += dirtPile(48, 74, 36, 15, 3);
  }
  return s;
}
function toolPala() {
  return svg(96, 96, commonDefs(), `<g filter="url(#ds)"><g transform="translate(0 -1) rotate(38 48 48) scale(0.98) translate(1 0)">${shovelVertical()}</g></g>`);
}
function toolPalaAncha() {
  const defs = commonDefs() + lg('paintG', 0, 0, 1, 1, [[0, '#ffb066'], [0.45, '#ff7a1a'], [1, '#c94f00']]);
  return svg(96, 96, defs, `<g filter="url(#ds)"><g transform="rotate(36 48 48) translate(0 -1)">${shovelVertical({ wide: true, dirt: true, paint: '#ff7a1a' })}</g></g>`);
}
function pickaxe() {
  let s = '';
  // handle
  s += `<rect x="44" y="18" width="8" height="72" rx="3.5" fill="url(#woodG)" stroke="${WD.line}" stroke-width="1.6"/>`;
  s += `<path d="M46.4 30V86" stroke="${WD.light}" stroke-width="1.3" stroke-linecap="round"/>`;
  s += `<rect x="43" y="72" width="10" height="14" rx="3" fill="#ff7a1a" stroke="#8f3300" stroke-width="1.4"/>`;
  s += `<path d="M44.5 75H51.5M44.5 78.5H51.5M44.5 82H51.5" stroke="#c94f00" stroke-width="1"/>`;
  // head: curved double pick
  const head = 'M6 30Q26 12 48 13Q70 12 90 30Q72 22 56 23.5L55 28H41L40 23.5Q24 22 6 30Z';
  s += `<path d="${head}" fill="url(#steelG)" stroke="${ST.line}" stroke-width="1.8" stroke-linejoin="round"/>`;
  s += `<path d="M12 26Q28 16 46 15.6" stroke="#fff" stroke-width="1.8" fill="none" stroke-linecap="round" opacity="0.8"/>`;
  s += `<rect x="40" y="10" width="16" height="20" rx="3" fill="url(#steelG)" stroke="${ST.line}" stroke-width="1.6"/>`;
  s += `<path d="M43 13V26" stroke="#fff" stroke-width="1.2" stroke-linecap="round" opacity="0.8"/><circle cx="48" cy="20" r="1.8" fill="${ST.dark}"/>`;
  return s;
}
function toolPico() {
  return svg(96, 96, commonDefs(), `<g filter="url(#ds)">` +
    `<g transform="translate(4 4) rotate(-38 48 48) scale(0.86)">${shovelVertical()}</g>` +
    `<g transform="translate(-2 4) rotate(36 48 48) scale(0.9)">${pickaxe()}</g></g>`);
}

// ------------- machines -------------
function wheel(cx, cy, r, hubR) {
  let s = '';
  const n = Math.round(r * 1.4);
  for (let i = 0; i < n; i++) s += `<rect x="${f(cx - 1.8)}" y="${f(cy - r - 1.2)}" width="3.6" height="3.4" rx="1" fill="#22232a" transform="rotate(${f(i / n * 360)} ${cx} ${cy})"/>`;
  s += `<circle cx="${cx}" cy="${cy}" r="${r}" fill="url(#tireG)" stroke="${DK.line}" stroke-width="1.4"/>`;
  s += `<path d="M${f(cx - r * 0.72)} ${f(cy - r * 0.45)}A${r * 0.85} ${r * 0.85} 0 0 1 ${f(cx - r * 0.1)} ${f(cy - r * 0.84)}" stroke="#8a8d99" stroke-width="1.4" fill="none" stroke-linecap="round" opacity="0.8"/>`;
  const h = hubR || r * 0.55;
  s += `<circle cx="${cx}" cy="${cy}" r="${f(h)}" fill="url(#hubG)" stroke="${Y.line}" stroke-width="1.2"/>`;
  s += `<circle cx="${cx}" cy="${cy}" r="${f(h * 0.38)}" fill="${Y.deep}" stroke="${Y.line}" stroke-width="0.8"/>`;
  for (let i = 0; i < 5; i++) { const a = i / 5 * Math.PI * 2; s += `<circle cx="${f(cx + Math.cos(a) * h * 0.68)}" cy="${f(cy + Math.sin(a) * h * 0.68)}" r="${f(h * 0.1 + 0.3)}" fill="${Y.line}"/>`; }
  s += `<path d="M${f(cx - h * 0.6)} ${f(cy - h * 0.2)}A${h * 0.65} ${h * 0.65} 0 0 1 ${f(cx - h * 0.1)} ${f(cy - h * 0.62)}" stroke="#fff" stroke-width="1.1" fill="none" stroke-linecap="round" opacity="0.85"/>`;
  return s;
}
const yPath = (d, w = 1.8) => `<path d="${d}" fill="url(#yelG)" stroke="${Y.line}" stroke-width="${w}" stroke-linejoin="round"/>`;
const shadowE = (cx, cy, rx) => `<ellipse cx="${cx}" cy="${cy}" rx="${rx}" ry="3.2" fill="#2a1405" opacity="0.28"/>`;
function glass(d, id) {
  return `<path d="${d}" fill="url(#glassG)" stroke="${DK.line}" stroke-width="1.6" stroke-linejoin="round"/>` +
    `<clipPath id="${id}"><path d="${d}"/></clipPath><g clip-path="url(#${id})"><path d="M0 70L40 0H50L10 70Z" fill="#fff" opacity="0.45"/><path d="M14 70L54 0H58L18 70Z" fill="#fff" opacity="0.35"/></g>`;
}
function bucket(x, y, s, flip, dirt) {
  // bucket opening up-left; x,y = hinge; s = scale
  let o = `<g transform="translate(${x} ${y}) scale(${flip ? -s : s} ${s})">`;
  if (dirt) o += `<g transform="translate(-2 1)">${dirtPile(0, 2, 22, 9, 11)}</g>`;
  o += `<path d="M-12 2L12 2Q14 16 4 20L-10 20Q-14 12 -12 2Z" fill="url(#darkG)" stroke="${DK.line}" stroke-width="1.6" stroke-linejoin="round"/>`;
  o += `<path d="M-10 4Q-12 12 -9 18" stroke="${DK.light}" stroke-width="1.2" fill="none" stroke-linecap="round"/>`;
  for (let i = 0; i < 4; i++) o += `<path d="M${-9 + i * 4.4} 20l1.4 4l1.6 -4z" fill="${ST.light}" stroke="${ST.line}" stroke-width="0.9" stroke-linejoin="round"/>`;
  o += `</g>`;
  return o;
}

function toolMinicargadora() {
  let s = shadowE(48, 89, 38);
  // loader arms (behind body side)
  s += `<path d="M22 34L44 22Q60 18 72 44L76 58" fill="none" stroke="${Y.line}" stroke-width="9" stroke-linecap="round" stroke-linejoin="round"/>`;
  s += `<path d="M22 34L44 22Q60 18 72 44L76 58" fill="none" stroke="url(#yelD)" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"/>`;
  // body
  s += yPath(roundPoly([[10, 38], [30, 30], [64, 30], [70, 50], [74, 74], [10, 74]], 5));
  s += `<path d="M14 40L30 33.5H62" stroke="#fff6c8" stroke-width="1.8" fill="none" stroke-linecap="round" opacity="0.9"/>`;
  // cab cage
  s += `<path d="M30 30L34 10H60L66 30" fill="${DK.base}" stroke="${DK.line}" stroke-width="1.8" stroke-linejoin="round"/>`;
  s += glass('M35.5 13H58.5L62.5 30H33.5Z', 'g1');
  s += `<path d="M34 10H60" stroke="${Y.line}" stroke-width="5" stroke-linecap="round"/><path d="M34 10H60" stroke="url(#yelG)" stroke-width="3" stroke-linecap="round"/>`;
  s += `<path d="M47 12V30" stroke="${DK.base}" stroke-width="2.4"/>`;
  // engine grille + exhaust
  s += `<rect x="13" y="44" width="12" height="16" rx="2" fill="${DK.base}" stroke="${DK.line}" stroke-width="1.2"/>`;
  for (let y = 47; y < 58; y += 3) s += `<path d="M15 ${y}H23" stroke="${DK.light}" stroke-width="1.2"/>`;
  s += `<rect x="20" y="20" width="4" height="12" rx="1.4" fill="url(#steelG)" stroke="${ST.line}" stroke-width="1"/>`;
  // hazard stripe
  s += `<clipPath id="hz"><rect x="30" y="64" width="40" height="6"/></clipPath><g clip-path="url(#hz)"><rect x="30" y="64" width="40" height="6" fill="#2c2c30"/>${[0, 1, 2, 3, 4, 5].map(i => `<path d="M${30 + i * 8} 70l4 -6h4l-4 6z" fill="#ffe14d"/>`).join('')}</g>`;
  s += `<rect x="30" y="64" width="40" height="6" fill="none" stroke="${Y.line}" stroke-width="1"/>`;
  // arm front plate (over body)
  s += `<path d="M58 30Q66 34 72 46" fill="none" stroke="${Y.line}" stroke-width="9" stroke-linecap="round"/><path d="M58 30Q66 34 72 46" fill="none" stroke="url(#yelG)" stroke-width="6" stroke-linecap="round"/>`;
  s += `<circle cx="72" cy="46" r="3.2" fill="url(#steelG)" stroke="${ST.line}" stroke-width="1.2"/>`;
  // bucket at front
  s += bucket(80, 60, 1.05, false, true);
  // wheels
  s += wheel(26, 76, 12) + wheel(58, 76, 12);
  return svg(96, 96, commonDefs(), `<g filter="url(#ds)">${s}</g>`);
}

function toolRetro() {
  let s = shadowE(50, 90, 42);
  // backhoe arm at the rear (left)
  s += `<path d="M24 52L14 22L6 54" fill="none" stroke="${Y.line}" stroke-width="8.5" stroke-linecap="round" stroke-linejoin="round"/>`;
  s += `<path d="M24 52L14 22L6 54" fill="none" stroke="url(#yelD)" stroke-width="5.4" stroke-linecap="round" stroke-linejoin="round"/>`;
  s += `<path d="M22 47L14.6 25" stroke="#fff6c8" stroke-width="1.2" stroke-linecap="round" opacity="0.8"/>`;
  s += `<path d="M20 40L12 30" stroke="url(#steelG)" stroke-width="2.4" stroke-linecap="round"/>`;
  s += `<circle cx="14" cy="22" r="2.8" fill="url(#steelG)" stroke="${ST.line}" stroke-width="1.1"/>`;
  s += `<g transform="translate(6 56) rotate(160) scale(0.55)">${bucketRaw()}</g>`;
  // stabiliser leg
  s += `<path d="M20 62L14 80" stroke="${DK.line}" stroke-width="5" stroke-linecap="round"/><path d="M20 62L14 80" stroke="${DK.light}" stroke-width="2.6" stroke-linecap="round"/><rect x="8" y="79" width="12" height="4" rx="1.5" fill="${DK.base}" stroke="${DK.line}" stroke-width="1"/>`;
  // body + hood
  s += yPath(roundPoly([[18, 50], [58, 50], [62, 44], [84, 46], [88, 52], [88, 70], [18, 70]], 4));
  s += `<path d="M62 47.5L83 49" stroke="#fff6c8" stroke-width="1.6" stroke-linecap="round" opacity="0.9"/>`;
  s += `<rect x="80" y="54" width="7" height="10" rx="1.5" fill="${DK.base}" stroke="${DK.line}" stroke-width="1"/>`;
  s += `<circle cx="84.5" cy="50.6" r="2" fill="#fffbe0" stroke="${Y.line}" stroke-width="0.8"/>`;
  s += `<rect x="66" y="36" width="3.4" height="12" rx="1.2" fill="url(#steelG)" stroke="${ST.line}" stroke-width="1"/>`;
  // cab
  s += `<path d="M26 50L28 16H56L60 50Z" fill="${DK.base}" stroke="${DK.line}" stroke-width="1.8" stroke-linejoin="round"/>`;
  s += glass('M30.5 19.5H53.5L56.5 48H29.5Z', 'g2');
  s += `<path d="M42 19V49" stroke="${DK.base}" stroke-width="2.4"/>`;
  s += yPath('M25 18Q25 12.5 31 12.5H54Q60 12.5 60 18Z', 1.6);
  s += `<path d="M30 14.6H54" stroke="#fff" stroke-width="1.2" stroke-linecap="round" opacity="0.8"/>`;
  s += `<path d="M40 12.5V9.5A3 3 0 0 1 46 9.5V12.5Z" fill="#ff9a1f" stroke="#a34700" stroke-width="1"/>`;
  // front loader arm + bucket
  s += `<path d="M58 56L80 62" stroke="${Y.line}" stroke-width="8" stroke-linecap="round"/><path d="M58 56L80 62" stroke="url(#yelG)" stroke-width="5" stroke-linecap="round"/>`;
  s += bucket(86, 64, 0.82, false, false);
  // wheels
  s += wheel(34, 74, 15, 8.5) + wheel(74, 78, 10.5);
  return svg(96, 96, commonDefs(), `<g filter="url(#ds)"><g transform="translate(49 50) scale(0.9) translate(-46 -50)">${s}</g></g>`);
}
function bucketRaw() {
  let o = `<path d="M-12 2L12 2Q14 16 4 20L-10 20Q-14 12 -12 2Z" fill="url(#darkG)" stroke="${DK.line}" stroke-width="2.4" stroke-linejoin="round"/>`;
  for (let i = 0; i < 4; i++) o += `<path d="M${-9 + i * 4.4} 20l1.4 4l1.6 -4z" fill="${ST.light}" stroke="${ST.line}" stroke-width="1.2" stroke-linejoin="round"/>`;
  return o;
}

function toolExcavadora() {
  let s = shadowE(42, 91, 40);
  // tracks
  s += `<rect x="4" y="70" width="70" height="20" rx="10" fill="${DK.dark}" stroke="${DK.line}" stroke-width="1.8"/>`;
  for (let x = 8; x < 72; x += 5) s += `<rect x="${x}" y="70" width="3" height="3" rx="0.6" fill="${DK.light}"/><rect x="${x}" y="87" width="3" height="3" rx="0.6" fill="${DK.light}"/>`;
  s += `<rect x="9" y="74" width="60" height="12" rx="6" fill="url(#darkG)" stroke="${DK.line}" stroke-width="1"/>`;
  for (const x of [15, 27, 39, 51, 63]) s += `<circle cx="${x}" cy="80" r="4.4" fill="url(#steelG)" stroke="${ST.line}" stroke-width="1"/><circle cx="${x}" cy="80" r="1.4" fill="${ST.dark}"/>`;
  // turntable
  s += `<rect x="20" y="64" width="40" height="8" rx="2" fill="${DK.base}" stroke="${DK.line}" stroke-width="1.4"/>`;
  // upper house + counterweight
  s += yPath(roundPoly([[4, 50], [10, 42], [62, 42], [66, 50], [66, 66], [4, 66]], 5));
  s += `<path d="M5 56H65" stroke="${Y.deep}" stroke-width="1.2" opacity="0.7"/>`;
  s += `<path d="M10 45H60" stroke="#fff6c8" stroke-width="1.8" stroke-linecap="round" opacity="0.9"/>`;
  s += `<rect x="10" y="48" width="14" height="6" rx="1.5" fill="${DK.base}" stroke="${DK.line}" stroke-width="1"/>`;
  for (let x = 12; x < 23; x += 3) s += `<path d="M${x} 49V53" stroke="${DK.light}" stroke-width="1.1"/>`;
  s += `<rect x="16" y="32" width="4" height="12" rx="1.4" fill="url(#steelG)" stroke="${ST.line}" stroke-width="1"/>`;
  // hazard stripes on counterweight
  s += `<clipPath id="hz2"><rect x="5" y="58" width="16" height="6"/></clipPath><g clip-path="url(#hz2)"><rect x="5" y="58" width="16" height="6" fill="#2c2c30"/>${[0, 1, 2].map(i => `<path d="M${4 + i * 7} 64l4 -6h3.5l-4 6z" fill="#ffe14d"/>`).join('')}</g>`;
  // cab
  s += `<path d="M30 42L32 18Q32 14 36 14H50Q54 14 55 18L58 42Z" fill="${DK.base}" stroke="${DK.line}" stroke-width="1.8" stroke-linejoin="round"/>`;
  s += glass('M35 18H50.5Q52 18 52.5 20L55 40H33.5Z', 'g3');
  s += `<path d="M31.5 16Q32 12 37 12H50Q55 12 55.6 16" stroke="${Y.line}" stroke-width="4" fill="none" stroke-linecap="round"/><path d="M31.5 16Q32 12 37 12H50Q55 12 55.6 16" stroke="url(#yelG)" stroke-width="2.2" fill="none" stroke-linecap="round"/>`;
  s += `<path d="M38 12V9A3 3 0 0 1 44 9V12Z" fill="#ff9a1f" stroke="#a34700" stroke-width="1"/>`;
  // boom (big curved arm) + stick
  const boom = 'M56 58Q60 30 74 12Q78 7 83 10Q87 14 84 19L66 56Z';
  s += `<path d="${boom}" fill="url(#yelG)" stroke="${Y.line}" stroke-width="1.8" stroke-linejoin="round"/>`;
  s += `<path d="M60 52Q63 32 75 14" stroke="#fff6c8" stroke-width="1.6" fill="none" stroke-linecap="round" opacity="0.9"/>`;
  // hydraulic cylinder
  s += `<path d="M58 62L72 30" stroke="${DK.line}" stroke-width="4.4" stroke-linecap="round"/><path d="M58 62L66 44" stroke="url(#steelG)" stroke-width="2.6" stroke-linecap="round"/><path d="M66 44L72 30" stroke="${DK.light}" stroke-width="2.6" stroke-linecap="round"/>`;
  // stick going down to the bucket
  s += `<path d="M80 12L90 48" stroke="${Y.line}" stroke-width="8.5" stroke-linecap="round"/><path d="M80 12L90 48" stroke="url(#yelD)" stroke-width="5.4" stroke-linecap="round"/>`;
  s += `<circle cx="80" cy="13" r="3" fill="url(#steelG)" stroke="${ST.line}" stroke-width="1.1"/>`;
  s += `<circle cx="61" cy="57" r="3" fill="url(#steelG)" stroke="${ST.line}" stroke-width="1.1"/>`;
  // bucket full of dirt
  s += `<g transform="translate(84 54) rotate(-10)">${dirtPile(0, 2, 22, 10, 21)}${bucketRaw()}</g>`;
  s += `<circle cx="90" cy="49" r="2.6" fill="url(#steelG)" stroke="${ST.line}" stroke-width="1"/>`;
  return svg(96, 96, commonDefs(), `<g filter="url(#ds)"><g transform="translate(47 49) scale(0.9) translate(-51 -50)">${s}</g></g>`);
}

module.exports = function () {
  return {
    tool_pala: toolPala(),
    tool_pala_ancha: toolPalaAncha(),
    tool_pico: toolPico(),
    tool_minicargadora: toolMinicargadora(),
    tool_retro: toolRetro(),
    tool_excavadora: toolExcavadora(),
  };
};
module.exports.parts = { commonDefs, toolExcavadora, wheel, dirtPile, Y };
