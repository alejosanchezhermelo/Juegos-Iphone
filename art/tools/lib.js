// Shared helpers for the hand-authored SVG art of "Obra en Marcha".
'use strict';

// ---------- deterministic random ----------
function rng(seed) {
  let a = (seed * 2654435761) >>> 0 || 1;
  return function () {
    a = (a + 0x6D2B79F5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

// ---------- colour ----------
function hex2rgb(h) { h = h.replace('#', ''); return [0, 2, 4].map(i => parseInt(h.substr(i, 2), 16)); }
function rgb2hex(r) { return '#' + r.map(v => Math.max(0, Math.min(255, Math.round(v))).toString(16).padStart(2, '0')).join(''); }
function mix(a, b, t) { const A = hex2rgb(a), B = hex2rgb(b); return rgb2hex(A.map((v, i) => v + (B[i] - v) * t)); }
const lighten = (c, t) => mix(c, '#ffffff', t);
// darken towards a warm near-black so outlines never look like pure black
const darken = (c, t) => mix(c, '#1c0e06', t);
const coolDarken = (c, t) => mix(c, '#0d1424', t);

const f = n => (Math.round(n * 100) / 100).toString();

// ---------- svg building blocks ----------
function svg(w, h, defs, body, extra = '') {
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}"${extra}>\n<defs>\n${defs}\n</defs>\n${body}\n</svg>\n`;
}
function stops(list) {
  return list.map(s => {
    const [o, c, a] = s;
    return `<stop offset="${o}" stop-color="${c}"${a !== undefined ? ` stop-opacity="${a}"` : ''}/>`;
  }).join('');
}
function lg(id, x1, y1, x2, y2, st, user = false) {
  return `<linearGradient id="${id}" x1="${x1}" y1="${y1}" x2="${x2}" y2="${y2}"${user ? ' gradientUnits="userSpaceOnUse"' : ''}>${stops(st)}</linearGradient>`;
}
function rg(id, cx, cy, r, st, fx, fy, user = false) {
  return `<radialGradient id="${id}" cx="${cx}" cy="${cy}" r="${r}"${fx !== undefined ? ` fx="${fx}" fy="${fy}"` : ''}${user ? ' gradientUnits="userSpaceOnUse"' : ''}>${stops(st)}</radialGradient>`;
}
// fractal-noise speckle filter: alpha = k*channel + c  (positive only where noise is high)
function grain(id, { x = 0, y = 0, w, h, freq = 0.8, oct = 2, seed = 1, color = '#000000', k = 4, c = -2.2, ch = 0, stitch = false, type = 'fractalNoise' }) {
  const [r, g, b] = hex2rgb(color).map(v => (v / 255).toFixed(3));
  const row = [0, 0, 0, 0]; row[ch] = k;
  return `<filter id="${id}" filterUnits="userSpaceOnUse" x="${x}" y="${y}" width="${w}" height="${h}" color-interpolation-filters="sRGB">` +
    `<feTurbulence type="${type}" baseFrequency="${freq}" numOctaves="${oct}" seed="${seed}"${stitch ? ' stitchTiles="stitch"' : ''}/>` +
    `<feColorMatrix type="matrix" values="0 0 0 0 ${r} 0 0 0 0 ${g} 0 0 0 0 ${b} ${row.join(' ')} ${c}"/></filter>`;
}
function dropShadow(id, dx = 0, dy = 1.5, sd = 1.2, op = 0.35, color = '#2a1405') {
  return `<filter id="${id}" x="-20%" y="-20%" width="140%" height="150%" color-interpolation-filters="sRGB"><feDropShadow dx="${dx}" dy="${dy}" stdDeviation="${sd}" flood-color="${color}" flood-opacity="${op}"/></filter>`;
}
function blur(id, sd) {
  return `<filter id="${id}" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="${sd}"/></filter>`;
}
// rounded polygon path through points (quadratic smoothing on corners)
function roundPoly(pts, r = 2) {
  const n = pts.length; let d = '';
  for (let i = 0; i < n; i++) {
    const p0 = pts[(i - 1 + n) % n], p1 = pts[i], p2 = pts[(i + 1) % n];
    const v1 = [p0[0] - p1[0], p0[1] - p1[1]], v2 = [p2[0] - p1[0], p2[1] - p1[1]];
    const l1 = Math.hypot(...v1), l2 = Math.hypot(...v2);
    const rr = Math.min(r, l1 / 2, l2 / 2);
    const a = [p1[0] + v1[0] / l1 * rr, p1[1] + v1[1] / l1 * rr];
    const b = [p1[0] + v2[0] / l2 * rr, p1[1] + v2[1] / l2 * rr];
    d += (i === 0 ? `M${f(a[0])} ${f(a[1])}` : `L${f(a[0])} ${f(a[1])}`) + `Q${f(p1[0])} ${f(p1[1])} ${f(b[0])} ${f(b[1])}`;
  }
  return d + 'Z';
}
// smooth closed blob through points (Catmull-Rom -> cubic bezier)
function blob(pts, tension = 1) {
  const n = pts.length; let d = `M${f(pts[0][0])} ${f(pts[0][1])}`;
  for (let i = 0; i < n; i++) {
    const p0 = pts[(i - 1 + n) % n], p1 = pts[i], p2 = pts[(i + 1) % n], p3 = pts[(i + 2) % n];
    const c1 = [p1[0] + (p2[0] - p0[0]) / 6 * tension, p1[1] + (p2[1] - p0[1]) / 6 * tension];
    const c2 = [p2[0] - (p3[0] - p1[0]) / 6 * tension, p2[1] - (p3[1] - p1[1]) / 6 * tension];
    d += `C${f(c1[0])} ${f(c1[1])} ${f(c2[0])} ${f(c2[1])} ${f(p2[0])} ${f(p2[1])}`;
  }
  return d + 'Z';
}
// open smooth curve
function curve(pts, tension = 1) {
  const n = pts.length; let d = `M${f(pts[0][0])} ${f(pts[0][1])}`;
  for (let i = 0; i < n - 1; i++) {
    const p0 = pts[Math.max(0, i - 1)], p1 = pts[i], p2 = pts[i + 1], p3 = pts[Math.min(n - 1, i + 2)];
    const c1 = [p1[0] + (p2[0] - p0[0]) / 6 * tension, p1[1] + (p2[1] - p0[1]) / 6 * tension];
    const c2 = [p2[0] - (p3[0] - p1[0]) / 6 * tension, p2[1] - (p3[1] - p1[1]) / 6 * tension];
    d += `C${f(c1[0])} ${f(c1[1])} ${f(c2[0])} ${f(c2[1])} ${f(p2[0])} ${f(p2[1])}`;
  }
  return d;
}
// random irregular blob around a centre
function lumpy(cx, cy, rx, ry, n, jit, R, rot = 0) {
  const pts = [];
  for (let i = 0; i < n; i++) {
    const a = rot + i / n * Math.PI * 2;
    const k = 1 + (R() - 0.5) * 2 * jit;
    pts.push([cx + Math.cos(a) * rx * k, cy + Math.sin(a) * ry * k]);
  }
  return blob(pts);
}
// draw element(s) wrapped horizontally/vertically for tileable textures
function wrap(fn, x, y, W, H, margin) {
  let out = '';
  const xs = [0], ys = [0];
  if (W) { if (x < margin) xs.push(W); if (x > W - margin) xs.push(-W); }
  if (H) { if (y < margin) ys.push(H); if (y > H - margin) ys.push(-H); }
  for (const dx of xs) for (const dy of ys) out += fn(x + dx, y + dy);
  return out;
}

// Glossy "game UI" shape: dark outline, gradient body, top gloss.
// shape: path d string. opts: base colour; outline width.
let gid = 0;
function uid(p = 'g') { return `${p}${++gid}`; }

module.exports = { rng, hex2rgb, rgb2hex, mix, lighten, darken, coolDarken, f, svg, stops, lg, rg, grain, dropShadow, blur, roundPoly, blob, curve, lumpy, wrap, uid };
