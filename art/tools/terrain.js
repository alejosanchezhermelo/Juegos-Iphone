// Terrain tiles: blocks, cracks, hole background, soil side, grass top.
'use strict';
const L = require('./lib');
const { rng, mix, lighten, darken, coolDarken, f, svg, lg, rg, grain, blob, curve, lumpy, wrap } = L;

const MAT = {
  tierra: { gap: '#2e1a0c', edge: '#4a2a12', dark: '#6a3d1c', base: '#93592a', light: '#b57a40', hi: '#e0a96a', speckD: '#3d2210', speckL: '#d9a066' },
  tosca: { gap: '#5e4423', edge: '#8a6534', dark: '#b08a50', base: '#d4b072', light: '#e8cf98', hi: '#fff1cc', speckD: '#8c6a3a', speckL: '#fff6dc' },
  piedra: { gap: '#262d3a', edge: '#3c4659', dark: '#56637a', base: '#7b889e', light: '#a2b0c4', hi: '#dfe8f3', speckD: '#3a4456', speckL: '#e4ecf6' },
};

// --- common block frame -------------------------------------------------
function facePts(kind, R) {
  if (kind === 'piedra') {
    // chamfered octagon -> chunky cut stone
    const c = () => 3 + R() * 2.2, x0 = 1.2, y0 = 1.2, x1 = 29.6, y1 = 29.6;
    const a = c(), b = c(), d = c(), e = c();
    return { pts: [[x0 + a, y0], [x1 - b, y0], [x1, y0 + b], [x1, y1 - d], [x1 - d, y1], [x0 + e, y1], [x0, y1 - e], [x0, y0 + a]], poly: true };
  }
  // organic rounded square sampled along its perimeter, slightly wobbly
  const x0 = 1.3, y0 = 1.3, x1 = 29.5, y1 = 29.5, r = 4.6, jit = kind === 'tierra' ? 0.45 : 0.25;
  const pts = [];
  const side = (ax, ay, bx, by, nx, ny, n) => { for (let i = 0; i < n; i++) { const t = i / n, j = (R() - 0.5) * 2 * jit; pts.push([ax + (bx - ax) * t + nx * j, ay + (by - ay) * t + ny * j]); } };
  const corner = (cx, cy, a0) => { for (let i = 0; i < 2; i++) { const a = a0 + (i + 0.5) / 2 * Math.PI / 2; pts.push([cx + Math.cos(a) * r, cy + Math.sin(a) * r]); } };
  side(x0 + r, y0, x1 - r, y0, 0, -1, 4); corner(x1 - r, y0 + r, -Math.PI / 2);
  side(x1, y0 + r, x1, y1 - r, 1, 0, 4); corner(x1 - r, y1 - r, 0);
  side(x1 - r, y1, x0 + r, y1, 0, 1, 4); corner(x0 + r, y1 - r, Math.PI / 2);
  side(x0, y1 - r, x0, y0 + r, -1, 0, 4); corner(x0 + r, y0 + r, Math.PI);
  return { pts, poly: false };
}
function pathOf(pts, poly, dx = 0, dy = 0) {
  const p = pts.map(q => [q[0] + dx, q[1] + dy]);
  return poly ? L.roundPoly(p, 1.4) : blob(p);
}
function frame(m, id, kind, R) {
  const { pts, poly } = facePts(kind, R);
  const face = pathOf(pts, poly), back = pathOf(pts, poly, 1.1, 1.2);
  const defs = [
    lg(`${id}face`, 0, 0, 1, 1, [[0, m.light], [0.45, m.base], [1, mix(m.base, m.dark, 0.35)]]),
    `<clipPath id="${id}clip"><path d="${face}"/></clipPath>`,
    L.blur(`${id}bl`, 0.45),
  ].join('');
  const under = `<rect width="32" height="32" fill="${m.gap}"/>` +
    `<g stroke="${m.edge}" stroke-width="1.5" stroke-linejoin="round"><path d="${back}"/><path d="${face}"/></g>` +
    `<path d="${back}" fill="${m.dark}"/>` +
    `<path d="${face}" fill="url(#${id}face)"/>`;
  // bevel: crescent bands made from the face minus a shifted copy of itself
  const over = `<g clip-path="url(#${id}clip)">` +
    `<path d="${face} ${pathOf(pts, poly, 1.4, 1.4)}" fill-rule="evenodd" fill="${m.hi}" opacity="0.55" filter="url(#${id}bl)"/>` +
    `<path d="${face} ${pathOf(pts, poly, -1.6, -1.6)}" fill-rule="evenodd" fill="${darken(m.dark, 0.2)}" opacity="0.45" filter="url(#${id}bl)"/>` +
    `</g>` +
    `<path d="${face}" fill="none" stroke="${m.edge}" stroke-width="0.45" opacity="0.8"/>`;
  return { defs, under, over };
}

function grainLayer(id, m, seed, dens = 1) {
  const defs = grain(`${id}gd`, { w: 32, h: 32, freq: 1.1, oct: 2, seed, color: m.speckD, k: 5 * dens, c: -2.9, ch: 0 }) +
    grain(`${id}gl`, { w: 32, h: 32, freq: 1.3, oct: 2, seed: seed + 7, color: m.speckL, k: 5 * dens, c: -3.0, ch: 1 }) +
    grain(`${id}mo`, { w: 32, h: 32, freq: 0.11, oct: 3, seed: seed + 3, color: m.dark, k: 3, c: -1.35, ch: 2 });
  const body = `<g clip-path="url(#${id}clip)">` +
    `<rect width="32" height="32" filter="url(#${id}mo)" opacity="0.55"/>` +
    `<rect width="32" height="32" filter="url(#${id}gd)" opacity="0.75"/>` +
    `<rect width="32" height="32" filter="url(#${id}gl)" opacity="0.55"/></g>`;
  return { defs, body };
}

function pebble(x, y, rx, ry, col, R, rot = 0) {
  const d = lumpy(x, y, rx, ry, 7, 0.16, R, rot);
  const id = 'pb' + Math.floor(R() * 1e9);
  return {
    defs: rg(id, 0.35, 0.3, 0.75, [[0, lighten(col, 0.45)], [0.5, col], [1, darken(col, 0.35)]]),
    body: `<path d="${d}" transform="translate(0.5 0.7)" fill="#000" opacity="0.28"/>` +
      `<path d="${d}" fill="url(#${id})" stroke="${darken(col, 0.45)}" stroke-width="0.4"/>` +
      `<ellipse cx="${f(x - rx * 0.35)}" cy="${f(y - ry * 0.4)}" rx="${f(rx * 0.32)}" ry="${f(ry * 0.22)}" fill="#fff" opacity="0.55" transform="rotate(-25 ${f(x - rx * 0.35)} ${f(y - ry * 0.4)})"/>`,
  };
}

function clump(x, y, r, m, R) {
  // a soft terrón: same material, lit on its top-left rim and shaded underneath
  const pts = []; const n = 8;
  for (let i = 0; i < n; i++) { const a = i / n * Math.PI * 2, k = 1 + (R() - 0.5) * 0.4; pts.push([x + Math.cos(a) * r * k, y + Math.sin(a) * r * 0.8 * k]); }
  const d = blob(pts), sh = (dx, dy) => blob(pts.map(p => [p[0] + dx, p[1] + dy]));
  return `<path d="${sh(0.5, 0.8)}" fill="${m.dark}" opacity="0.5"/>` +
    `<path d="${d}" fill="${mix(m.base, m.light, 0.18)}"/>` +
    `<path d="${d} ${sh(0.8, 0.8)}" fill-rule="evenodd" fill="${m.hi}" opacity="0.35"/>` +
    `<path d="${d} ${sh(-0.7, -0.7)}" fill-rule="evenodd" fill="${m.dark}" opacity="0.35"/>`;
}

function root(pts, m, w = 0.9) {
  // chunky tuber-like root: dark outline, warm tan body, bright top highlight
  const d = curve(pts);
  return `<path d="${d}" fill="none" stroke="${m.gap}" stroke-width="${w + 1.2}" stroke-linecap="round" opacity="0.5" transform="translate(0.4 0.6)"/>` +
    `<path d="${d}" fill="none" stroke="#5e3416" stroke-width="${w + 0.8}" stroke-linecap="round"/>` +
    `<path d="${d}" fill="none" stroke="#d7a067" stroke-width="${w}" stroke-linecap="round"/>` +
    `<path d="${d}" fill="none" stroke="#ffe0b0" stroke-width="${w * 0.3}" stroke-linecap="round" transform="translate(-0.2 -${f(w * 0.28)})" opacity="0.9"/>`;
}

function blockSVG(kind, variant, extra) {
  const m = MAT[kind];
  const id = `${kind[0]}${variant}`;
  const R = rng(kind.length * 100 + variant * 7 + 3);
  const fr = frame(m, id, kind, R);
  const gr = grainLayer(id, m, variant * 13 + kind.length * 5, kind === 'tosca' ? 0.8 : 1);
  let defs = fr.defs + gr.defs, mid = '';
  const res = extra(m, R, id);
  defs += res.defs || '';
  mid = `<g clip-path="url(#${id}clip)">${res.body}</g>`;
  return svg(32, 32, defs, fr.under + (res.pre || '') + gr.body + mid + fr.over + (res.top || ''));
}

// ---------------- TIERRA ----------------
function tierra(v) {
  return blockSVG('tierra', v, (m, R) => {
    let defs = '', body = '';
    const peb = (x, y, rx, ry, c) => { const p = pebble(x, y, rx, ry, c || '#b8a183', R, R() * 6); defs += p.defs; body += p.body; };
    if (v === 1) {
      body += clump(10, 11, 4.5, m, R) + clump(21, 20, 3.6, m, R);
      peb(22, 9, 1.4, 1.1); peb(9, 23, 1.1, 0.9, '#a89273'); peb(25, 25, 0.8, 0.7);
    } else if (v === 2) {
      body += clump(19, 10, 4.2, m, R);
      peb(10, 20, 3.0, 2.3, '#bba586'); peb(22, 23, 1.9, 1.5, '#9f8a6f'); peb(7, 8, 1.2, 1); peb(26, 14, 0.9, 0.8, '#c8b496'); peb(15, 27, 0.8, 0.6);
    } else if (v === 3) {
      body += clump(22, 22, 4.4, m, R);
      body += root([[-1, 8], [8, 10.5], [17, 10], [25, 13.5], [33, 13]], m, 2.0);
      body += root([[16, 10.4], [17.5, 15], [16.5, 19]], m, 0.9);
      peb(7, 22, 1.4, 1.1); peb(27, 27, 0.9, 0.7, '#a48e70');
    } else {
      body += clump(9, 9, 4, m, R) + clump(23, 12, 3.2, m, R) + clump(13, 23, 4.2, m, R);
      // a buried twig + tiny pebbles
      { const p = pebble(19, 26, 1.8, 1.3, '#a89273', R, 0.4); defs += p.defs; body += p.body; }
      peb(25, 21, 1.0, 0.8); peb(5, 16, 0.8, 0.7, '#a89273'); peb(19, 6, 0.8, 0.6, '#c8b496');
    }
    return { defs, body };
  });
}

// ---------------- TOSCA ----------------
function tosca(v) {
  return blockSVG('tosca', v, (m, R) => {
    let defs = '', body = '';
    // compact horizontal strata
    const ys = v === 1 ? [10, 19.5] : v === 2 ? [8, 15, 24] : [13, 22];
    for (const y0 of ys) {
      const pts = []; for (let x = -2; x <= 34; x += 6) pts.push([x, y0 + (R() - 0.5) * 1.8]);
      const d = curve(pts);
      body += `<path d="${d}" fill="none" stroke="${m.dark}" stroke-width="0.6" opacity="0.4"/>` +
        `<path d="${d}" transform="translate(0 0.7)" fill="none" stroke="${m.hi}" stroke-width="0.4" opacity="0.3"/>`;
    }
    // pores
    for (let i = 0; i < 10 + v * 2; i++) {
      const x = 3 + R() * 26, y = 3 + R() * 26, r = 0.3 + R() * 0.45;
      body += `<circle cx="${f(x)}" cy="${f(y)}" r="${f(r)}" fill="${darken(m.dark, 0.25)}" opacity="0.75"/>` +
        `<circle cx="${f(x + 0.2)}" cy="${f(y + 0.3)}" r="${f(r * 0.6)}" fill="${m.hi}" opacity="0.5"/>`;
    }
    // calcareous nodules (white lumps)
    const nod = v === 1 ? [[21, 13, 2.2]] : v === 2 ? [[9, 20, 2.6], [23, 11, 1.4]] : [[10, 8, 1.6], [20, 18, 2.8], [8, 25, 1.2]];
    for (const [x, y, r] of nod) {
      const d = lumpy(x, y, r, r * 0.75, 7, 0.22, R);
      body += `<path d="${d}" transform="translate(0.4 0.6)" fill="${m.dark}" opacity="0.6"/>` +
        `<path d="${d}" fill="#f7ebcf" stroke="${mix(m.dark, '#f7ebcf', 0.3)}" stroke-width="0.35"/>` +
        `<ellipse cx="${f(x - r * 0.3)}" cy="${f(y - r * 0.3)}" rx="${f(r * 0.35)}" ry="${f(r * 0.22)}" fill="#fff" opacity="0.9"/>`;
    }
    if (v === 3) body += `<path d="M24 26 l2.5 -1.5 l1.8 0.8" fill="none" stroke="${m.edge}" stroke-width="0.6" stroke-linecap="round" opacity="0.7"/>`;
    return { defs, body };
  });
}

// ---------------- PIEDRA (faceted) ----------------
function piedra(v) {
  return blockSVG('piedra', v, (m, R) => {
    let body = '';
    const c = [15 + (R() - 0.5) * 4, 15 + (R() - 0.5) * 4];
    const n = 5 + (v % 2);
    const ring = [];
    const rot = R() * Math.PI;
    for (let i = 0; i < n; i++) {
      const a = rot + i / n * Math.PI * 2 + (R() - 0.5) * 0.4;
      const r = 6.5 + R() * 3.5;
      ring.push({ a, p: [c[0] + Math.cos(a) * r, c[1] + Math.sin(a) * r] });
    }
    ring.sort((p, q) => p.a - q.a);
    const box = 34, lo = -2; // boundary square slightly outside face
    const hit = (a) => { // ray from c to square boundary
      const dx = Math.cos(a), dy = Math.sin(a); let t = 1e9;
      if (dx > 0) t = Math.min(t, (box - c[0]) / dx); if (dx < 0) t = Math.min(t, (lo - c[0]) / dx);
      if (dy > 0) t = Math.min(t, (box - c[1]) / dy); if (dy < 0) t = Math.min(t, (lo - c[1]) / dy);
      return [c[0] + dx * t, c[1] + dy * t];
    };
    const corners = [[box, box], [lo, box], [lo, lo], [box, lo]].map(p => ({ p, a: Math.atan2(p[1] - c[1], p[0] - c[0]) }));
    const shade = (pts, inner) => {
      const cx = pts.reduce((s, p) => s + p[0], 0) / pts.length, cy = pts.reduce((s, p) => s + p[1], 0) / pts.length;
      const d = [(cx - 16) / 16, (cy - 16) / 16];
      let b = 0.5 - (d[0] + d[1]) * 0.42 * (inner ? 0.6 : 1) + (R() - 0.5) * 0.22;
      b = Math.max(0, Math.min(1, b));
      return b < 0.5 ? mix(m.dark, m.base, b * 2) : mix(m.base, m.light, (b - 0.5) * 2);
    };
    const facets = [];
    for (let i = 0; i < n; i++) {
      const A = ring[i], B = ring[(i + 1) % n];
      facets.push({ pts: [c, A.p, B.p], inner: true });
      const a0 = A.a, a1 = B.a + (i === n - 1 ? Math.PI * 2 : 0);
      const mid = corners.map(k => ({ ...k, a: k.a < a0 ? k.a + Math.PI * 2 : k.a })).filter(k => k.a > a0 && k.a < a1).sort((p, q) => p.a - q.a).map(k => k.p);
      facets.push({ pts: [A.p, hit(a0), ...mid, hit(a1), B.p], inner: false });
    }
    for (const fc of facets) {
      const d = 'M' + fc.pts.map(p => `${f(p[0])} ${f(p[1])}`).join('L') + 'Z';
      body += `<path d="${d}" fill="${shade(fc.pts, fc.inner)}" stroke="${m.edge}" stroke-width="0.35" stroke-opacity="0.45" stroke-linejoin="round"/>`;
    }
    // ridge highlights on ring edges facing top-left
    for (let i = 0; i < n; i++) {
      const p = ring[i].p;
      if (p[0] + p[1] < c[0] + c[1] + 2) body += `<path d="M${f(c[0])} ${f(c[1])}L${f(p[0])} ${f(p[1])}" stroke="${m.hi}" stroke-width="0.45" opacity="0.6" stroke-linecap="round"/>`;
    }
    const rp = 'M' + ring.map(r => `${f(r.p[0])} ${f(r.p[1])}`).join('L') + 'Z';
    body += `<path d="${rp}" fill="none" stroke="${m.hi}" stroke-width="0.4" opacity="0.35" stroke-linejoin="round"/>`;
    // a few mica sparkles
    for (let i = 0; i < 3; i++) {
      const x = 5 + R() * 22, y = 5 + R() * 22;
      body += `<path d="M${f(x)} ${f(y - 0.9)}L${f(x + 0.25)} ${f(y)}L${f(x)} ${f(y + 0.9)}L${f(x - 0.25)} ${f(y)}Z M${f(x - 0.9)} ${f(y)}L${f(x)} ${f(y + 0.25)}L${f(x + 0.9)} ${f(y)}L${f(x)} ${f(y - 0.25)}Z" fill="#fff" opacity="0.7"/>`;
    }
    return { body };
  });
}

// ---------------- TESORO ----------------
function tesoro() {
  return blockSVG('tierra', 9, (m, R) => {
    let defs = '', body = '';
    defs += rg('glow', 0.5, 0.5, 0.5, [[0, '#ffe680', 0.75], [0.55, '#ffcc33', 0.25], [1, '#ffcc33', 0]]);
    defs += lg('gold', 0, 0, 1, 1, [[0, '#fff6b0'], [0.35, '#ffd23a'], [0.75, '#f0a10a'], [1, '#b86a00']]);
    defs += lg('gold2', 0, 0, 1, 1, [[0, '#ffe98a'], [1, '#d98200']]);
    body += clump(7, 8, 3.2, m, R) + clump(26, 26, 3, m, R);
    body += `<circle cx="16" cy="16.5" r="12" fill="url(#glow)"/>`;
    // main nugget
    const pts = [[9.5, 14], [13, 9.5], [18.5, 9], [23, 12.5], [23.5, 18], [20, 22.5], [14, 23], [10, 19.5]];
    const d = L.roundPoly(pts, 1.6);
    body += `<path d="${d}" transform="translate(0.8 1.1)" fill="#2a1505" opacity="0.5"/>`;
    body += `<path d="${d}" fill="url(#gold)" stroke="#8a4a00" stroke-width="0.7" stroke-linejoin="round"/>`;
    // facets on the nugget
    body += `<path d="M13 9.6L15.5 14.5L18.5 9.1Z" fill="#fffbe0" opacity="0.65"/>`;
    body += `<path d="M9.6 14L15.5 14.5L13 9.6Z" fill="#fff3a6" opacity="0.55"/>`;
    body += `<path d="M15.5 14.5L23.4 18L20 22.4L14 22.9Z" fill="#c97800" opacity="0.35"/>`;
    body += `<path d="M15.5 14.5L18.5 9.1L23 12.6L23.4 18Z" fill="#ffd84a" opacity="0.4"/>`;
    body += `<path d="M10.2 19.4L15.5 14.5L14 22.9Z" fill="#e89a10" opacity="0.35"/>`;
    // small nuggets
    for (const [x, y, r] of [[26, 7.5, 1.7], [6.5, 25, 1.4], [25.5, 24, 1.0]]) {
      const dd = lumpy(x, y, r, r * 0.8, 6, 0.2, R);
      body += `<path d="${dd}" transform="translate(0.4 0.6)" fill="#2a1505" opacity="0.45"/><path d="${dd}" fill="url(#gold2)" stroke="#8a4a00" stroke-width="0.4"/>` +
        `<circle cx="${f(x - r * 0.3)}" cy="${f(y - r * 0.35)}" r="${f(r * 0.3)}" fill="#fff" opacity="0.85"/>`;
    }
    const top = // sparkles on top of everything
      `<path d="M13.2 8.2L14 11.2L17 12L14 12.8L13.2 15.8L12.4 12.8L9.4 12L12.4 11.2Z" fill="#fff"/>` +
      `<circle cx="13.2" cy="12" r="1.1" fill="#fff"/>` +
      `<path d="M22.5 17.2L22.9 18.6L24.3 19L22.9 19.4L22.5 20.8L22.1 19.4L20.7 19L22.1 18.6Z" fill="#fff" opacity="0.9"/>`;
    return { defs, body, top };
  });
}

// ---------------- CRACKS ----------------
function crackPaths() {
  // hand-placed crack polylines [points], width; each level adds to the previous one
  const lv1 = [
    { p: [[31, 6], [26.5, 8.5], [24, 7.5], [20.5, 11], [18.5, 10.5], [16, 14]], w: 1.5 },
    { p: [[24, 7.5], [22.5, 4], [20, 2.5]], w: 0.8 },
  ];
  const lv2 = [
    { p: [[16, 14], [14.5, 17.5], [11, 18.5], [9, 22], [5.5, 23]], w: 1.3 },
    { p: [[18.5, 10.5], [21, 15.5], [24.5, 17], [26, 21.5]], w: 0.9 },
    { p: [[1, 12], [4.5, 13.5], [7, 12], [9.5, 15]], w: 0.9 },
  ];
  const lv3 = [
    { p: [[5.5, 23], [3.5, 27], [1, 29]], w: 1.1 },
    { p: [[26, 21.5], [25, 25.5], [28.5, 28], [29.5, 31]], w: 1.1 },
    { p: [[11, 18.5], [13, 23], [12, 27], [15, 31]], w: 1.0 },
    { p: [[14.5, 17.5], [19, 20], [20.5, 25]], w: 0.8 },
    { p: [[9.5, 15], [12, 11], [11, 6.5], [13.5, 3], [13, 1]], w: 0.9 },
    { p: [[21, 15.5], [26, 13], [30, 14.5]], w: 0.7 },
    { p: [[3, 4], [6, 6.5], [7.5, 9.5]], w: 0.7 },
  ];
  return [lv1, lv1.concat(lv2), lv1.concat(lv2, lv3)];
}
function taper(points, w) {
  // build a filled tapered polygon along a polyline (width w at start -> 0.15 at end)
  const n = points.length, left = [], right = [];
  for (let i = 0; i < n; i++) {
    const p = points[i], a = points[Math.max(0, i - 1)], b = points[Math.min(n - 1, i + 1)];
    let dx = b[0] - a[0], dy = b[1] - a[1]; const l = Math.hypot(dx, dy) || 1; dx /= l; dy /= l;
    const ww = (w * (1 - i / (n - 1)) + 0.18) / 2;
    left.push([p[0] - dy * ww, p[1] + dx * ww]); right.push([p[0] + dy * ww, p[1] - dx * ww]);
  }
  const pts = left.concat(right.reverse());
  return 'M' + pts.map(p => `${f(p[0])} ${f(p[1])}`).join('L') + 'Z';
}
function crack(level) {
  const list = crackPaths()[level - 1];
  let body = '';
  // lower-right lip catches light, upper-left lip is in shadow
  for (const c of list) body += `<path d="${taper(c.p, c.w + 0.5)}" transform="translate(0.45 0.55)" fill="#fff4e0" opacity="0.35"/>`;
  for (const c of list) body += `<path d="${taper(c.p, c.w + 0.9)}" fill="#1a0e06" opacity="0.28"/>`;
  for (const c of list) body += `<path d="${taper(c.p, c.w)}" fill="#160b04" opacity="0.92"/>`;
  if (level === 3) {
    // chipped-off corners
    body += `<path d="M0 0H5L3.5 2.2L0 3.4Z" fill="#160b04" opacity="0.85"/><path d="M32 32H26.5L28.5 30L32 28.8Z" fill="#160b04" opacity="0.85"/>`;
    body += `<path d="M32 0V4.5L29.8 2.6L28 0Z" fill="#160b04" opacity="0.8"/>`;
    body += `<path d="M0 32V27.5L2.6 29.4L3.6 32Z" fill="#160b04" opacity="0.8"/>`;
    // small loose chips
    for (const [x, y] of [[20, 6], [8, 27], [27, 9]]) body += `<path d="M${x} ${y}l1.2 -0.8l0.9 1l-0.8 1.1z" fill="#160b04" opacity="0.7"/>`;
  }
  if (level >= 2) body += `<circle cx="16" cy="14" r="1.1" fill="#160b04" opacity="0.9"/>`;
  return svg(32, 32, '', body);
}

// ---------------- HOLE BACKGROUND (128 tileable) ----------------
function holeBg() {
  const R = rng(77), W = 128;
  let defs = '', body = '';
  defs += grain('hm', { w: W, h: W, freq: 0.03125, oct: 3, seed: 4, color: '#1d1009', k: 3.2, c: -1.5, ch: 0, stitch: true });
  defs += grain('hl', { w: W, h: W, freq: 0.046875, oct: 2, seed: 9, color: '#5a3a22', k: 3.0, c: -1.55, ch: 1, stitch: true });
  defs += grain('hg', { w: W, h: W, freq: 0.75, oct: 2, seed: 2, color: '#1a0e07', k: 5, c: -2.8, ch: 0, stitch: true });
  defs += grain('hg2', { w: W, h: W, freq: 0.875, oct: 1, seed: 5, color: '#7a5434', k: 5, c: -3.0, ch: 1, stitch: true });
  body += `<rect width="${W}" height="${W}" fill="#3e2716"/>`;
  body += `<rect width="${W}" height="${W}" filter="url(#hm)" opacity="0.45"/>`;
  body += `<rect width="${W}" height="${W}" filter="url(#hl)" opacity="0.55"/>`;
  // faint shovel scoop marks (curved arcs) - wrapped
  for (let i = 0; i < 7; i++) {
    const x = R() * W, y = R() * W, s = 9 + R() * 6;
    body += wrap((X, Y) => `<path d="M${f(X - s)} ${f(Y)}Q${f(X)} ${f(Y + s * 0.55)} ${f(X + s)} ${f(Y)}" fill="none" stroke="#25150b" stroke-width="1.4" opacity="0.45" stroke-linecap="round"/>` +
      `<path d="M${f(X - s * 0.9)} ${f(Y + 1.2)}Q${f(X)} ${f(Y + s * 0.55 + 1.2)} ${f(X + s * 0.9)} ${f(Y + 1.2)}" fill="none" stroke="#6b4a2e" stroke-width="0.8" opacity="0.35" stroke-linecap="round"/>`, x, y, W, W, s + 2);
  }
  // embedded faint pebbles
  for (let i = 0; i < 14; i++) {
    const x = R() * W, y = R() * W, r = 0.8 + R() * 1.8, rot = R() * 6;
    const d0 = (X, Y) => lumpy(X, Y, r, r * 0.75, 6, 0.2, rng(i + 1), rot);
    body += wrap((X, Y) => `<path d="${d0(X, Y)}" fill="#5c4632" opacity="0.6"/><path d="${d0(X, Y)}" transform="translate(0.5 0.6)" fill="none" stroke="#1d1009" stroke-width="0.5" opacity="0.5"/>` +
      `<circle cx="${f(X - r * 0.3)}" cy="${f(Y - r * 0.3)}" r="${f(r * 0.3)}" fill="#8a7058" opacity="0.5"/>`, x, y, W, W, 4);
  }
  // little wet glints
  for (let i = 0; i < 10; i++) {
    const x = R() * W, y = R() * W;
    body += wrap((X, Y) => `<ellipse cx="${f(X)}" cy="${f(Y)}" rx="0.9" ry="0.45" fill="#c9a27a" opacity="0.35"/>`, x, y, W, W, 2);
  }
  body += `<rect width="${W}" height="${W}" filter="url(#hg)" opacity="0.7"/>`;
  body += `<rect width="${W}" height="${W}" filter="url(#hg2)" opacity="0.35"/>`;
  return svg(W, W, defs, body);
}

// ---------------- SOIL SIDE (128 tileable, strata) ----------------
function soilSide() {
  const R = rng(31), W = 128;
  let defs = '', body = '';
  defs += grain('sm', { w: W, h: W, freq: 0.03125, oct: 3, seed: 11, color: '#3a2212', k: 3.0, c: -1.45, ch: 0, stitch: true });
  defs += grain('sg', { w: W, h: W, freq: 0.75, oct: 2, seed: 12, color: '#2e1a0c', k: 5, c: -2.8, ch: 0, stitch: true });
  defs += grain('sl', { w: W, h: W, freq: 0.875, oct: 1, seed: 13, color: '#c99a68', k: 5, c: -3.0, ch: 1, stitch: true });
  body += `<rect width="${W}" height="${W}" fill="#6b4527"/>`;
  // strata bands: periodic in x (integer cycles) and fully inside 0..128 (with wrap copies)
  const bands = [
    { y: 6, h: 10, c: '#7a5130' }, { y: 30, h: 7, c: '#5c3a20' }, { y: 50, h: 14, c: '#7d5634' },
    { y: 76, h: 6, c: '#5a381e' }, { y: 92, h: 12, c: '#76502f' }, { y: 116, h: 7, c: '#5e3c22' },
  ];
  for (const b of bands) {
    const k1 = 1 + Math.floor(R() * 2), k2 = 2 + Math.floor(R() * 2), ph = R() * 6, ph2 = R() * 6;
    const yAt = (x, off) => b.y + off + Math.sin(x / W * Math.PI * 2 * k1 + ph) * 1.8 + Math.sin(x / W * Math.PI * 2 * k2 + ph2) * 0.9;
    const top = [], bot = [];
    for (let x = 0; x <= W; x += 4) { top.push([x, yAt(x, 0)]); bot.push([x, yAt(x, b.h + Math.sin(x / W * Math.PI * 4 + ph) * 1.2)]); }
    const d = (dy) => 'M' + top.map(p => `${f(p[0])} ${f(p[1] + dy)}`).join('L') + 'L' + bot.slice().reverse().map(p => `${f(p[0])} ${f(p[1] + dy)}`).join('L') + 'Z';
    const line = (dy) => 'M' + top.map(p => `${f(p[0])} ${f(p[1] + dy)}`).join('L');
    for (const dy of [0, -W, W]) {
      body += `<path d="${d(dy)}" fill="${b.c}" opacity="0.75"/>` +
        `<path d="${line(dy)}" fill="none" stroke="#3f2614" stroke-width="0.8" opacity="0.35"/>` +
        `<path d="${line(dy + 0.9)}" fill="none" stroke="#a87a4e" stroke-width="0.6" opacity="0.35"/>`;
    }
  }
  body += `<rect width="${W}" height="${W}" filter="url(#sm)" opacity="0.5"/>`;
  // pebbles (wrapped)
  for (let i = 0; i < 18; i++) {
    const x = R() * W, y = R() * W, r = 0.8 + R() * 2.0, rot = R() * 6, col = ['#a8927a', '#8d7a66', '#b9a68c'][i % 3];
    const RR = rng(200 + i);
    const d0 = (X, Y) => lumpy(X, Y, r, r * 0.75, 6, 0.2, rng(300 + i), rot);
    body += wrap((X, Y) => `<path d="${d0(X, Y)}" transform="translate(0.5 0.7)" fill="#24140a" opacity="0.5"/><path d="${d0(X, Y)}" fill="${col}" stroke="#3e2a1a" stroke-width="0.35"/>` +
      `<ellipse cx="${f(X - r * 0.3)}" cy="${f(Y - r * 0.35)}" rx="${f(r * 0.35)}" ry="${f(r * 0.22)}" fill="#fff" opacity="0.45"/>`, x, y, W, W, 4);
    void RR;
  }
  // a few thin roots
  for (let i = 0; i < 3; i++) {
    const x = R() * W, y = R() * W;
    const pts = (X, Y) => [[X, Y], [X + 4, Y + 3], [X + 7, Y + 2.5], [X + 11, Y + 6], [X + 13, Y + 10]];
    body += wrap((X, Y) => `<path d="${curve(pts(X, Y))}" fill="none" stroke="#c69660" stroke-width="0.7" stroke-linecap="round" opacity="0.7"/>`, x, y, W, W, 15);
  }
  body += `<rect width="${W}" height="${W}" filter="url(#sg)" opacity="0.65"/>`;
  body += `<rect width="${W}" height="${W}" filter="url(#sl)" opacity="0.4"/>`;
  return svg(W, W, defs, body);
}

// ---------------- GRASS TOP (128x20, tileable horizontally) ----------------
function grassTop() {
  const R = rng(5), W = 128, H = 20;
  let defs = '', body = '';
  defs += lg('dirt', 0, 0, 0, 1, [[0, '#8a5a32'], [0.5, '#6b4527'], [1, '#5a391f']]);
  defs += lg('turf', 0, 0, 0, 1, [[0, '#9be05a'], [0.55, '#62b53b'], [1, '#3f8a2a']]);
  defs += lg('blade', 0, 0, 0, 1, [[0, '#c4f57e'], [0.45, '#78c845'], [1, '#3f8a2a']]);
  defs += lg('bladeD', 0, 0, 0, 1, [[0, '#86cf4f'], [1, '#2f6e20']]);
  defs += grain('gg', { y: 11, w: W, h: 9, freq: 0.9, oct: 2, seed: 8, color: '#2e1a0c', k: 5, c: -2.8, ch: 0, stitch: true });
  defs += grain('gt', { y: 6, w: W, h: 9, freq: 1.0, oct: 1, seed: 3, color: '#2f6e20', k: 5, c: -2.9, ch: 1, stitch: true });
  const wave = (x, a, b, base, amp = 1) => base + (Math.sin(x / W * Math.PI * 2 * a) * 0.7 + Math.sin(x / W * Math.PI * 2 * b + 1) * 0.5) * amp;
  const line = (fn) => { let d = ''; for (let x = 0; x <= W; x += 2) d += (x ? 'L' : 'M') + `${x} ${f(fn(x))}`; return d; };
  // dirt lip
  const dirtTop = x => wave(x, 3, 7, 12.6);
  body += `<path d="${line(dirtTop)}L${W} 20L0 20Z" fill="url(#dirt)"/>`;
  body += `<g clip-path="url(#dclip)"><rect y="11" width="${W}" height="9" filter="url(#gg)" opacity="0.6"/></g>`;
  defs += `<clipPath id="dclip"><path d="${line(dirtTop)}L${W} 20L0 20Z"/></clipPath>`;
  for (let i = 0; i < 9; i++) {
    const x = R() * W, y = 15.8 + R() * 2.6, r = 0.6 + R() * 0.8;
    body += wrap(X => `<ellipse cx="${f(X)}" cy="${f(y)}" rx="${f(r)}" ry="${f(r * 0.75)}" fill="#b09878" stroke="#3e2a1a" stroke-width="0.3"/><circle cx="${f(X - r * 0.3)}" cy="${f(y - r * 0.3)}" r="${f(r * 0.3)}" fill="#fff" opacity="0.5"/>`, x, 0, W, 0, 2);
  }
  // blades
  const blades = (X, y0, h, n, grad, stroke) => {
    let s = '';
    for (let j = 0; j < n; j++) {
      const bx = X + (j - (n - 1) / 2) * 1.5, lean = (j - (n - 1) / 2) * 1.4 + (R() - 0.5) * 0.9, hh = h * (0.7 + R() * 0.45);
      const L1 = `M${f(bx - 0.9)} ${f(y0)}Q${f(bx - 0.4 + lean * 0.3)} ${f(y0 - hh * 0.6)} ${f(bx + lean)} ${f(y0 - hh)}`;
      const R1 = `Q${f(bx + 0.6 + lean * 0.3)} ${f(y0 - hh * 0.5)} ${f(bx + 1)} ${f(y0)}`;
      s += `<path d="${L1}${R1}Z" fill="url(#${grad})"/>` +
        `<path d="${L1}${R1}" fill="none" stroke="${stroke}" stroke-width="0.35" stroke-linejoin="round"/>` +
        `<path d="M${f(bx - 0.5)} ${f(y0 - 0.5)}Q${f(bx - 0.2 + lean * 0.3)} ${f(y0 - hh * 0.6)} ${f(bx + lean * 0.95)} ${f(y0 - hh * 0.93)}" fill="none" stroke="#e3ffb0" stroke-width="0.3" opacity="0.6"/>`;
    }
    return s;
  };
  // back row behind the turf (bases hidden)
  for (let i = 0; i < 18; i++) { const x = i * 7.1 + R() * 4; body += wrap(X => blades(X, 11, 3.5 + R() * 2.5, 3, 'bladeD', '#2f6e20'), x, 0, W, 0, 6); }
  for (let i = 0; i < 12; i++) { const x = i * 10.7 + R() * 5; body += wrap(X => blades(X, 11, 5 + R() * 3.5, 3 + Math.floor(R() * 2), 'blade', '#3a7d26'), x, 0, W, 0, 7); }
  // turf band
  const tTop = x => wave(x, 5, 11, 8.2, 0.8);
  const tBot = x => 13 + Math.pow(Math.abs(Math.sin(x / W * Math.PI * 12)), 0.6) * 1.4;
  let tb = line(tTop); for (let x = W; x >= 0; x -= 1) tb += `L${x} ${f(tBot(x))}`; tb += 'Z';
  body += `<path d="${line(x => tBot(x) + 1)}L${W} ${f(tBot(W) - 2)}L0 ${f(tBot(0) - 2)}Z" fill="#2e1a0c" opacity="0.4"/>`;
  body += `<path d="${tb}" fill="url(#turf)"/>`;
  defs += `<clipPath id="tclip"><path d="${tb}"/></clipPath>`;
  body += `<g clip-path="url(#tclip)"><rect y="6" width="${W}" height="9" filter="url(#gt)" opacity="0.5"/></g>`;
  let bl = ''; for (let x = 0; x <= W; x += 1) bl += (x ? 'L' : 'M') + `${x} ${f(tBot(x))}`;
  body += `<path d="${bl}" fill="none" stroke="#2f6e20" stroke-width="0.5"/>`;
  body += `<path d="${line(tTop)}" fill="none" stroke="#3a7d26" stroke-width="0.4"/>`;
  body += `<path d="${line(x => tTop(x) + 0.6)}" fill="none" stroke="#d2ff96" stroke-width="0.5" opacity="0.75"/>`;
  // small front tufts growing out of the turf
  for (let i = 0; i < 6; i++) { const x = i * 21 + R() * 10; body += wrap(X => blades(X, 9.6, 3 + R() * 2, 3, 'blade', '#3a7d26'), x, 0, W, 0, 5); }
  // a couple of tiny yellow flowers (campo)
  for (const x of [23, 71, 104]) body += `<path d="M${x} 9V5.6" stroke="#3a7d26" stroke-width="0.4"/><circle cx="${x}" cy="5.2" r="1" fill="#ffe14d" stroke="#c99a00" stroke-width="0.3"/><circle cx="${x - 0.25}" cy="4.9" r="0.35" fill="#fff"/>`;
  return svg(W, H, defs, body);
}

module.exports = function () {
  const out = {};
  for (let v = 1; v <= 4; v++) out[`block_tierra_${v}`] = tierra(v);
  for (let v = 1; v <= 3; v++) out[`block_tosca_${v}`] = tosca(v);
  for (let v = 1; v <= 3; v++) out[`block_piedra_${v}`] = piedra(v);
  out.block_tesoro_1 = tesoro();
  for (let v = 1; v <= 3; v++) out[`crack_${v}`] = crack(v);
  out.hole_bg = holeBg();
  out.soil_side = soilSide();
  out.grass_top = grassTop();
  return out;
};
module.exports.MAT = MAT;
