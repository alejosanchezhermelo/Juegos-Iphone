// Game UI icons (64x64 pt): glossy, chunky, outlined.
'use strict';
const L = require('./lib');
const { f, svg, lg, rg, mix, lighten, darken, roundPoly, lumpy, rng } = L;
const T = require('./tools').parts;

const base = () => L.dropShadow('ds', 0, 1.6, 1.2, 0.4, '#24120a');
const gloss = (id, d, cx, cy, rx, ry, op = 0.5) =>
  `<clipPath id="${id}"><path d="${d}"/></clipPath><g clip-path="url(#${id})"><ellipse cx="${cx}" cy="${cy}" rx="${rx}" ry="${ry}" fill="#fff" opacity="${op}"/></g>`;
const sparkle = (x, y, r, op = 1) => `<path d="M${x} ${y - r}Q${x + r * 0.16} ${y - r * 0.16} ${x + r} ${y}Q${x + r * 0.16} ${y + r * 0.16} ${x} ${y + r}Q${x - r * 0.16} ${y + r * 0.16} ${x - r} ${y}Q${x - r * 0.16} ${y - r * 0.16} ${x} ${y - r}Z" fill="#fff" opacity="${op}"/>`;
const wrapIcon = (defs, body) => svg(64, 64, base() + defs, `<g filter="url(#ds)">${body}</g>`);

// ---------- coin ----------
function coin() {
  let d = rg('cf', 0.38, 0.3, 0.75, [[0, '#fff7b8'], [0.45, '#ffd23a'], [0.85, '#f5a90f'], [1, '#e08a00']]);
  d += lg('ce', 0, 0, 0, 1, [[0, '#e59400'], [1, '#a85a00']]);
  d += lg('ci', 0, 0, 1, 1, [[0, '#f0a000'], [1, '#ffe27a']]);
  let s = '';
  s += `<ellipse cx="32" cy="34.5" rx="27" ry="26.5" fill="url(#ce)" stroke="#7a3f00" stroke-width="2.2"/>`;
  const face = 'M32 4.6A26.4 26.4 0 1 1 31.99 4.6Z';
  s += `<path d="${face}" fill="url(#cf)" stroke="#7a3f00" stroke-width="2.2"/>`;
  s += `<circle cx="32" cy="31" r="19.5" fill="none" stroke="url(#ci)" stroke-width="2.4"/>`;
  s += `<circle cx="32" cy="31" r="17.6" fill="#ffc72c" opacity="0.35"/>`;
  // embossed peso sign
  const txt = (dx, dy, fill) => `<text x="${32 + dx}" y="${42.5 + dy}" font-family="Inter, 'Inter Display'" font-weight="900" font-size="31" text-anchor="middle" fill="${fill}">$</text>`;
  s += txt(0.9, 1.2, '#fff4b0') + txt(0, 0, '#d88400');
  s += `<clipPath id="cfc"><path d="${face}"/></clipPath><g clip-path="url(#cfc)"><path d="M6 30L30 4H40L6 40Z" fill="#fff" opacity="0.45"/><path d="M8 46L44 6H48L10 50Z" fill="#fff" opacity="0.3"/></g>`;
  s += sparkle(48, 14, 6);
  return wrapIcon(d, s);
}

// ---------- star ----------
function star() {
  const pts = [];
  for (let i = 0; i < 10; i++) { const a = -Math.PI / 2 + i * Math.PI / 5, r = i % 2 ? 13 : 29; pts.push([32 + Math.cos(a) * r, 34 + Math.sin(a) * r]); }
  const d0 = roundPoly(pts, 3.2);
  const inner = roundPoly(pts.map(p => [32 + (p[0] - 32) * 0.62, 33 + (p[1] - 34) * 0.62]), 2);
  let d = lg('sg', 0.2, 0, 0.8, 1, [[0, '#fff7b0'], [0.4, '#ffd23a'], [1, '#f08c00']]);
  d += lg('sg2', 0, 0, 0, 1, [[0, '#ffe680'], [1, '#ffb400']]);
  let s = `<path d="${d0}" transform="translate(0 2.4)" fill="#b86400" stroke="#7a3f00" stroke-width="2.2" stroke-linejoin="round"/>`;
  s += `<path d="${d0}" fill="url(#sg)" stroke="#7a3f00" stroke-width="2.2" stroke-linejoin="round"/>`;
  s += `<path d="${inner}" fill="url(#sg2)" opacity="0.8"/>`;
  s += gloss('stc', d0, 26, 18, 16, 11, 0.45);
  s += `<ellipse cx="27" cy="31" rx="2" ry="3" fill="#7a3f00"/><ellipse cx="37" cy="31" rx="2" ry="3" fill="#7a3f00"/><circle cx="27.6" cy="30" r="0.8" fill="#fff"/><circle cx="37.6" cy="30" r="0.8" fill="#fff"/>`;
  s += `<path d="M28.5 37Q32 40 35.5 37" stroke="#7a3f00" stroke-width="1.8" fill="none" stroke-linecap="round"/>`;
  s += sparkle(50, 13, 5);
  return wrapIcon(d, s);
}

// ---------- bolt (turbo) ----------
function bolt(colors, id) {
  const pts = [[38, 3], [13, 36], [29, 36], [22, 61], [51, 24], [34, 24], [44, 3]];
  const d0 = roundPoly(pts, 2.2);
  let d = lg(`${id}g`, 0, 0, 1, 1, colors.grad);
  d += rg(`${id}glow`, 0.5, 0.5, 0.5, [[0, colors.glow, 0.7], [1, colors.glow, 0]]);
  let s = `<circle cx="32" cy="32" r="30" fill="url(#${id}glow)"/>`;
  s += `<path d="${d0}" transform="translate(0.6 2.4)" fill="${colors.deep}" stroke="${colors.line}" stroke-width="2.4" stroke-linejoin="round"/>`;
  s += `<path d="${d0}" fill="url(#${id}g)" stroke="${colors.line}" stroke-width="2.4" stroke-linejoin="round"/>`;
  s += `<path d="M38 7L18.5 33.5" stroke="#fff" stroke-width="2.2" stroke-linecap="round" opacity="0.75"/>`;
  s += `<path d="M34 25.5H45" stroke="#fff" stroke-width="1.4" stroke-linecap="round" opacity="0.55"/>`;
  s += sparkle(52, 44, 5) + sparkle(13, 13, 3.5, 0.9);
  return wrapIcon(d, s);
}

// ---------- speed (wind swooshes) ----------
function speed() {
  let d = lg('wg', 0, 0, 1, 0, [[0, '#b8f3ff'], [0.5, '#4fd2ff'], [1, '#1ea0e8']]);
  const lines = [
    'M5 21H35Q45 21 45 13Q45 5.5 38 5.5Q31.5 5.5 31.5 12',
    'M9 33H51Q59.5 33 59.5 41.5Q59.5 50 51 50Q44 50 44 43.5',
    'M5 45H31',
  ];
  let s = '';
  for (const l of lines) s += `<path d="${l}" fill="none" stroke="#0b4a75" stroke-width="9" stroke-linecap="round" stroke-linejoin="round"/>`;
  for (const l of lines) s += `<path d="${l}" fill="none" stroke="url(#wg)" stroke-width="5.4" stroke-linecap="round" stroke-linejoin="round"/>`;
  s += `<path d="M7 19.6H33" stroke="#fff" stroke-width="1.4" stroke-linecap="round" opacity="0.85"/><path d="M11 31.6H49" stroke="#fff" stroke-width="1.4" stroke-linecap="round" opacity="0.85"/><path d="M7 43.6H29" stroke="#fff" stroke-width="1.4" stroke-linecap="round" opacity="0.85"/>`;
  s += `<path d="M40.5 7.6Q43.5 9 43 12.5" stroke="#fff" stroke-width="1.3" fill="none" stroke-linecap="round" opacity="0.8"/>`;
  // small motion dots
  s += `<circle cx="20" cy="56" r="2.6" fill="#4fd2ff" stroke="#0b4a75" stroke-width="1.6"/><circle cx="54" cy="18" r="2.2" fill="#4fd2ff" stroke="#0b4a75" stroke-width="1.5"/>`;
  return wrapIcon(d, s);
}

// ---------- value (diamond) ----------
function value() {
  const O = [[17, 11], [47, 11], [60, 25], [32, 58], [4, 25]];
  const d0 = roundPoly(O, 2);
  let d = lg('dg', 0, 0, 1, 1, [[0, '#e9fdff'], [0.5, '#5fd8f5'], [1, '#1b86c4']]);
  let s = `<path d="${d0}" transform="translate(0 2.4)" fill="#0f5e94" stroke="#083a5e" stroke-width="2.4" stroke-linejoin="round"/>`;
  s += `<path d="${d0}" fill="url(#dg)" stroke="#083a5e" stroke-width="2.4" stroke-linejoin="round"/>`;
  const fc = (pts, c, o = 1) => `<path d="M${pts.map(p => p.join(' ')).join('L')}Z" fill="${c}" opacity="${o}"/>`;
  // crown facets
  s += fc([[17, 11], [24, 25], [4, 25]], '#b6f2ff', 0.9);
  s += fc([[17, 11], [32, 11], [24, 25]], '#ffffff', 0.75);
  s += fc([[32, 11], [40, 25], [24, 25]], '#9ce9fb', 0.85);
  s += fc([[32, 11], [47, 11], [40, 25]], '#d4f8ff', 0.8);
  s += fc([[47, 11], [60, 25], [40, 25]], '#4cc3ea', 0.9);
  // pavilion facets
  s += fc([[4, 25], [24, 25], [32, 58]], '#6fdaf6', 0.9);
  s += fc([[24, 25], [40, 25], [32, 58]], '#2fb2e3', 0.85);
  s += fc([[40, 25], [60, 25], [32, 58]], '#1784c2', 0.9);
  s += `<path d="M4 25H60M24 25L32 58M40 25L32 58M17 11L24 25L32 11L40 25L47 11" fill="none" stroke="#0b5f93" stroke-width="0.9" stroke-linejoin="round" opacity="0.7"/>`;
  s += `<path d="M9 24L18 13" stroke="#fff" stroke-width="1.8" stroke-linecap="round"/>`;
  s += sparkle(44, 17, 6) + sparkle(15, 36, 3.5, 0.9);
  return wrapIcon(d, s);
}

// ---------- worker head ----------
function workerHead() {
  let d = rg('sk', 0.4, 0.35, 0.75, [[0, '#ffd8b4'], [0.6, '#f2b083'], [1, '#d48a5c']]);
  d += lg('hm', 0, 0, 0.5, 1, [[0, '#fff3b0'], [0.3, '#ffd84a'], [0.75, '#ffbf1f'], [1, '#e08a00']]);
  let s = '';
  // ears
  s += `<ellipse cx="13.5" cy="38" rx="4" ry="5" fill="#f2b083" stroke="#8a4a2a" stroke-width="2"/><ellipse cx="50.5" cy="38" rx="4" ry="5" fill="#f2b083" stroke="#8a4a2a" stroke-width="2"/>`;
  // face
  s += `<path d="M14 30Q14 58 32 59Q50 58 50 30Z" fill="url(#sk)" stroke="#8a4a2a" stroke-width="2.2" stroke-linejoin="round"/>`;
  // eyes
  s += `<ellipse cx="25" cy="37.5" rx="2.6" ry="3.4" fill="#2a1a10"/><ellipse cx="39" cy="37.5" rx="2.6" ry="3.4" fill="#2a1a10"/><circle cx="25.9" cy="36.3" r="1" fill="#fff"/><circle cx="39.9" cy="36.3" r="1" fill="#fff"/>`;
  s += `<path d="M20.5 31.8Q25 29.6 28.8 31.4M35.2 31.4Q39 29.6 43.5 31.8" stroke="#4a2c18" stroke-width="1.8" fill="none" stroke-linecap="round"/>`;
  // cheeks
  s += `<ellipse cx="20" cy="45" rx="3.6" ry="2.2" fill="#ff7a6a" opacity="0.35"/><ellipse cx="44" cy="45" rx="3.6" ry="2.2" fill="#ff7a6a" opacity="0.35"/>`;
  // nose
  s += `<ellipse cx="32" cy="43" rx="3.4" ry="2.8" fill="#eaa070" stroke="#8a4a2a" stroke-width="1.2"/><circle cx="31" cy="42" r="1" fill="#fff" opacity="0.6"/>`;
  // moustache + smile
  s += `<path d="M32 46.6Q26 44 21.5 47.6Q24 51.5 29 50Q31 49.4 32 48.2Q33 49.4 35 50Q40 51.5 42.5 47.6Q38 44 32 46.6Z" fill="#5a3418" stroke="#3a1e0c" stroke-width="0.8" stroke-linejoin="round"/>`;
  s += `<path d="M27.5 53Q32 55.6 36.5 53" stroke="#8a3a2a" stroke-width="1.6" fill="none" stroke-linecap="round"/>`;
  // helmet
  const dome = 'M9.5 29Q9.5 5 32 5Q54.5 5 54.5 29Z';
  s += `<path d="${dome}" fill="url(#hm)" stroke="#7e4304" stroke-width="2.2" stroke-linejoin="round"/>`;
  s += `<path d="M27.5 5.6Q26.5 16 27 28.6H37Q37.5 16 36.5 5.6Z" fill="#ffcf3a" stroke="#c46a06" stroke-width="1.2"/>`;
  s += `<path d="M29.2 7Q28.6 16 29 27" stroke="#fff6c8" stroke-width="1.2" fill="none" stroke-linecap="round"/>`;
  s += `<rect x="4.5" y="26.5" width="55" height="6.5" rx="3.2" fill="#ffbf1f" stroke="#7e4304" stroke-width="2.2"/>`;
  s += `<path d="M8 28.6H56" stroke="#fff3b0" stroke-width="1.3" stroke-linecap="round"/>`;
  s += gloss('hgc', dome, 20, 12, 9, 5.5, 0.7);
  return wrapIcon(d, s);
}

// ---------- mate ----------
function mate() {
  let d = lg('gourd', 0, 0, 1, 0, [[0, '#5a2f14'], [0.3, '#a8622c'], [0.55, '#c27a3c'], [1, '#5a2f14']]);
  d += lg('silver', 0, 0, 1, 0, [[0, '#7c8794'], [0.35, '#f5f8fb'], [0.6, '#c3ccd6'], [1, '#6b7480']]);
  d += lg('silverV', 0, 0, 0, 1, [[0, '#f5f8fb'], [1, '#8a94a0']]);
  d += rg('yerba', 0.4, 0.3, 0.8, [[0, '#b8e070'], [0.6, '#7cad3a'], [1, '#4e7a22']]);
  let s = '';
  // bombilla (behind gourd front)
  s += `<path d="M30 30L48 4" stroke="#4a525e" stroke-width="5" stroke-linecap="round"/><path d="M30 30L48 4" stroke="url(#silver)" stroke-width="3" stroke-linecap="round"/>`;
  s += `<path d="M45.5 4.5L50.5 7" stroke="#b07a10" stroke-width="4.2" stroke-linecap="round"/><path d="M45.5 4.5L50.5 7" stroke="#ffd34a" stroke-width="2.4" stroke-linecap="round"/>`;
  s += `<rect x="39.6" y="12" width="5" height="3.2" rx="1.2" transform="rotate(-55 42 13.6)" fill="#ffd34a" stroke="#8a5a08" stroke-width="1"/>`;
  // gourd body
  const g = 'M17 27Q10 36 11.5 46Q13.5 60 32 60Q50.5 60 52.5 46Q54 36 47 27Z';
  s += `<path d="${g}" fill="url(#gourd)" stroke="#3a1c08" stroke-width="2.2" stroke-linejoin="round"/>`;
  // leather band with stitching
  s += `<clipPath id="gc"><path d="${g}"/></clipPath><g clip-path="url(#gc)"><rect x="8" y="44" width="50" height="6" fill="#7a3f18"/><path d="M8 45.5H58M8 48.5H58" stroke="#f0d2a0" stroke-width="0.9" stroke-dasharray="2 1.6"/>` +
    `<ellipse cx="22" cy="36" rx="5" ry="10" fill="#fff" opacity="0.22"/><path d="M48 30Q53 42 48 56" stroke="#2a1405" stroke-width="5" fill="none" opacity="0.3"/></g>`;
  // yerba heap
  s += `<path d="M17.5 27Q20 18 32 18.5Q44 18 46.5 27Z" fill="url(#yerba)" stroke="#2f4a12" stroke-width="1.6" stroke-linejoin="round"/>`;
  for (const [x, y] of [[24, 23], [29, 21], [35, 22.5], [40, 24.5], [27, 25.5]]) s += `<circle cx="${x}" cy="${y}" r="0.9" fill="#d8f29a"/>`;
  // silver rim (virola)
  s += `<rect x="13.5" y="25" width="37" height="6" rx="3" fill="url(#silverV)" stroke="#3a4250" stroke-width="1.8"/>`;
  s += `<path d="M17 27H47" stroke="#fff" stroke-width="1.2" stroke-linecap="round" opacity="0.9"/>`;
  s += `<path d="M20 28.8l2 -1.6l2 1.6l2 -1.6l2 1.6l2 -1.6l2 1.6l2 -1.6l2 1.6l2 -1.6l2 1.6l2 -1.6l2 1.6" stroke="#8a94a0" stroke-width="0.7" fill="none"/>`;
  // bombilla front part over yerba
  s += `<path d="M30 30L36.6 20.4" stroke="#4a525e" stroke-width="5" stroke-linecap="round"/><path d="M30 30L36.6 20.4" stroke="url(#silver)" stroke-width="3" stroke-linecap="round"/>`;
  // base
  s += `<ellipse cx="32" cy="59.5" rx="13" ry="2.6" fill="url(#silverV)" stroke="#3a4250" stroke-width="1.4"/>`;
  // steam
  s += `<path d="M20 16Q17 12 20 9Q23 6 20 2" stroke="#fff" stroke-width="2" fill="none" stroke-linecap="round" opacity="0.7"/>`;
  return wrapIcon(d, s);
}

// ---------- shop ----------
function shop() {
  let d = lg('wall', 0, 0, 0, 1, [[0, '#fff4dc'], [1, '#e8cfa0']]);
  d += lg('aw1', 0, 0, 0, 1, [[0, '#ff9a3c'], [1, '#e85a0c']]);
  d += lg('door', 0, 0, 0, 1, [[0, '#5aa0e0'], [1, '#2c62a8']]);
  let s = '';
  // building
  s += `<rect x="9" y="24" width="46" height="34" rx="3" fill="url(#wall)" stroke="#7a4a1c" stroke-width="2.2"/>`;
  // window
  s += `<rect x="14" y="34" width="18" height="14" rx="2" fill="url(#door)" stroke="#1d3e6e" stroke-width="1.8"/><path d="M16 46L26 35H30L19 46Z" fill="#fff" opacity="0.5"/>`;
  // crates in window
  s += `<rect x="17" y="42" width="6" height="5" fill="#ffbf1f" stroke="#7e4304" stroke-width="1"/>`;
  // door
  s += `<rect x="37" y="33" width="13" height="25" rx="2" fill="url(#door)" stroke="#1d3e6e" stroke-width="1.8"/><rect x="39.5" y="36" width="8" height="9" rx="1" fill="#bfe4ff" opacity="0.85"/><circle cx="47" cy="48" r="1.2" fill="#ffd34a" stroke="#8a5a08" stroke-width="0.6"/>`;
  s += `<rect x="6" y="56" width="52" height="4" rx="2" fill="#a0a8b4" stroke="#4a525e" stroke-width="1.6"/>`;
  // awning: alternating stripes with scalloped edge
  const top = 10, bot = 24, n = 6, x0 = 5, w = 54, sw = w / n;
  for (let i = 0; i < n; i++) {
    const x = x0 + i * sw;
    s += `<path d="M${f(x + 2 - (i === 0 ? 0 : 0))} ${top}H${f(x + sw)}V${bot}A${f(sw / 2)} ${f(sw / 2)} 0 0 1 ${f(x)} ${bot}V${top}Z" fill="${i % 2 ? '#fff8ea' : 'url(#aw1)'}"/>`;
  }
  let edge = `M${x0} ${top}H${x0 + w}V${bot}`;
  for (let i = n - 1; i >= 0; i--) edge += `A${f(sw / 2)} ${f(sw / 2)} 0 0 1 ${f(x0 + i * sw)} ${bot}`;
  edge += 'Z';
  s += `<path d="${edge}" fill="none" stroke="#8f3300" stroke-width="2.2" stroke-linejoin="round"/>`;
  s += `<rect x="3" y="5" width="58" height="7" rx="3.5" fill="url(#aw1)" stroke="#8f3300" stroke-width="2.2"/>`;
  s += `<path d="M7 7.4H57" stroke="#ffd2a0" stroke-width="1.3" stroke-linecap="round"/>`;
  // price tag
  s += `<g transform="rotate(-12 50 50)"><rect x="40" y="40" width="20" height="12" rx="3" fill="#ffd23a" stroke="#7a3f00" stroke-width="1.8"/><text x="50" y="49.6" font-family="Inter" font-weight="900" font-size="10" text-anchor="middle" fill="#7a3f00">$</text></g>`;
  return wrapIcon(d, s);
}

// ---------- carretilla (wheelbarrow) ----------
function carretilla() {
  let d = lg('tray', 0, 0, 0, 1, [[0, '#ffa04a'], [0.5, '#ff7a1a'], [1, '#c94f00']]);
  d += T.commonDefs().replace(L.dropShadow('ds', 0, 2, 1.6, 0.35, '#2a1405'), '');
  let s = '';
  // handles + legs
  const fr = 'M4 23L24 40L50 50';
  s += `<path d="${fr}" stroke="#16181d" stroke-width="5.4" stroke-linecap="round" stroke-linejoin="round" fill="none"/><path d="${fr}" stroke="#6b7480" stroke-width="3" stroke-linecap="round" stroke-linejoin="round" fill="none"/>`;
  s += `<path d="M3 22.2L9 27.4" stroke="#5a3214" stroke-width="5.4" stroke-linecap="round"/><path d="M3 22.2L9 27.4" stroke="#d0904c" stroke-width="3" stroke-linecap="round"/>`;
  s += `<path d="M22 44L18 56M40 46L44 52" stroke="#2e3138" stroke-width="4" stroke-linecap="round"/><path d="M22 44L18 56" stroke="#6b7480" stroke-width="1.8" stroke-linecap="round"/>`;
  // dirt
  s += `<g>${T.dirtPile(36, 30, 36, 14, 5)}</g>`;
  // tray
  const tray = 'M14 27H58Q60 27 59 29.5L52 44Q51 46 48.5 46H26Q23.5 46 22.5 44L13 29.5Q12 27 14 27Z';
  s += `<path d="${tray}" fill="url(#tray)" stroke="#7a2e00" stroke-width="2.2" stroke-linejoin="round"/>`;
  s += `<path d="M15 29.6H57" stroke="#ffd2a0" stroke-width="1.6" stroke-linecap="round"/>`;
  s += `<path d="M19 33L25 42" stroke="#fff" stroke-width="1.6" stroke-linecap="round" opacity="0.5"/>`;
  // wheel
  s += `<path d="M48 44L52 52" stroke="#2e3138" stroke-width="3.4" stroke-linecap="round"/>`;
  s += T.wheel(52, 52, 9, 4.6);
  return wrapIcon(d, s);
}

// ---------- truck ----------
function truckIcon() {
  let d = T.commonDefs().replace(L.dropShadow('ds', 0, 2, 1.6, 0.35, '#2a1405'), '');
  let s = '';
  s += `<rect x="4" y="40" width="56" height="7" rx="2" fill="url(#darkG)" stroke="#16181d" stroke-width="1.6"/>`;
  s += `<g transform="translate(22 26)">${T.dirtPile(0, 2, 34, 14, 8)}</g>`;
  s += `<path d="${roundPoly([[3, 22], [41, 22], [41, 42], [9, 42], [3, 36]], 2.4)}" fill="url(#yelG)" stroke="#7e4304" stroke-width="2.2" stroke-linejoin="round"/>`;
  s += `<path d="M2.5 19.5H43V23.5H2.5Z" fill="#ffe680" stroke="#7e4304" stroke-width="1.8" stroke-linejoin="round"/>`;
  for (const x of [15, 28]) s += `<path d="M${x} 24V40" stroke="#c46a06" stroke-width="2"/><path d="M${x - 1.2} 24V40" stroke="#fff3b0" stroke-width="0.9"/>`;
  s += `<path d="${roundPoly([[43, 24], [53, 24], [60, 33], [60, 44], [43, 44]], 2.4)}" fill="url(#yelG)" stroke="#7e4304" stroke-width="2.2" stroke-linejoin="round"/>`;
  s += `<path d="M46 27H52L56.5 33.5H46Z" fill="url(#glassG)" stroke="#16181d" stroke-width="1.4" stroke-linejoin="round"/>`;
  s += `<rect x="55" y="40" width="7" height="5" rx="1.5" fill="#c3ccd6" stroke="#4a525e" stroke-width="1.2"/>`;
  s += `<path d="M44 38H60" stroke="#ff7a1a" stroke-width="2"/>`;
  s += T.wheel(15, 49, 8, 4.2) + T.wheel(50, 49, 8, 4.2);
  return wrapIcon(d, s);
}

// ---------- crane ----------
function crane() {
  let d = lg('cy', 0, 0, 1, 0, [[0, '#ffd84a'], [1, '#e88f0c']]);
  d += lg('cyv', 0, 0, 0, 1, [[0, '#fff3b0'], [1, '#ffbf1f']]);
  d += lg('load', 0, 0, 0, 1, [[0, '#ffa04a'], [1, '#d9560a']]);
  let s = '';
  // mast lattice
  s += `<rect x="16" y="14" width="10" height="44" fill="none" stroke="#7e4304" stroke-width="5"/>`;
  s += `<rect x="16" y="14" width="10" height="44" fill="none" stroke="url(#cy)" stroke-width="2.6"/>`;
  let lat = ''; for (let y = 14; y < 51; y += 7.3) lat += `M16 ${f(y)}L26 ${f(y + 7.3)}`;
  s += `<path d="${lat}" stroke="#7e4304" stroke-width="3"/><path d="${lat}" stroke="#ffcf3a" stroke-width="1.4"/>`;
  // base
  s += `<rect x="9" y="56" width="24" height="6" rx="1.5" fill="#8a94a0" stroke="#3a4250" stroke-width="1.8"/>`;
  // apex + ties
  s += `<path d="M21 2L13 14M21 2L29 14M21 2L58 13M21 2L4 12" stroke="#3a4250" stroke-width="1.2" fill="none"/>`;
  s += `<path d="M17.5 14L21 2L24.5 14Z" fill="url(#cyv)" stroke="#7e4304" stroke-width="1.8" stroke-linejoin="round"/>`;
  // jib (horizontal)
  s += `<rect x="2" y="12" width="59" height="6" rx="1.5" fill="url(#cyv)" stroke="#7e4304" stroke-width="2"/>`;
  let jl = ''; for (let x = 28; x < 60; x += 5) jl += `M${x} 13L${x + 5} 17`;
  s += `<path d="${jl}" stroke="#c46a06" stroke-width="1"/>`;
  s += `<path d="M4 13.6H59" stroke="#fff" stroke-width="0.9" stroke-linecap="round" opacity="0.8"/>`;
  // counterweight
  s += `<rect x="3" y="17" width="9" height="9" rx="1.5" fill="#8a94a0" stroke="#3a4250" stroke-width="1.8"/><path d="M5 19.5H10" stroke="#d6dde4" stroke-width="1"/>`;
  // cab
  s += `<rect x="25" y="18" width="8" height="7" rx="1.5" fill="url(#cyv)" stroke="#7e4304" stroke-width="1.6"/><rect x="27.5" y="19.6" width="4" height="3.4" rx="0.6" fill="#7fc6f0"/>`;
  // trolley, cable, hook, load
  s += `<rect x="45" y="17" width="7" height="3.4" rx="1" fill="#4a525e"/>`;
  s += `<path d="M47 20V34M50 20V34" stroke="#3a4250" stroke-width="1"/>`;
  s += `<path d="M48.5 34V37Q48.5 39 46.6 39" stroke="#3a4250" stroke-width="1.6" fill="none" stroke-linecap="round"/>`;
  s += `<path d="M48.5 37L40 43M48.5 37L57 43" stroke="#3a4250" stroke-width="1"/>`;
  s += `<rect x="37" y="43" width="23" height="11" rx="2" fill="url(#load)" stroke="#8f3300" stroke-width="2"/>`;
  s += `<path d="M39.5 45.5H57.5" stroke="#ffd2a0" stroke-width="1.2" stroke-linecap="round"/><path d="M44.5 43V54M52.5 43V54" stroke="#b84400" stroke-width="1"/>`;
  return wrapIcon(d, s);
}

module.exports = function () {
  return {
    icon_coin: coin(),
    icon_carretilla: carretilla(),
    icon_speed: speed(),
    icon_value: value(),
    icon_worker: workerHead(),
    icon_turbo: bolt({ grad: [[0, '#e7c2ff'], [0.4, '#b35cff'], [1, '#6a1fd0']], glow: '#c58cff', deep: '#4d14a8', line: '#2a0a62' }, 'tb'),
    icon_mate: mate(),
    icon_shop: shop(),
    icon_truck: truckIcon(),
    icon_crane: crane(),
    icon_star: star(),
  };
};
