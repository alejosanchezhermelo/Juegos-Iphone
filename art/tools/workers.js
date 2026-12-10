// Worker character (40x56 pt), three frames: idle, dig1 (shovel raised), dig2 (shovel down).
'use strict';
const L = require('./lib');
const { f, svg, lg, rg, darken, lighten } = L;

const C = {
  helmet: { hi: '#fff3b0', light: '#ffd84a', base: '#ffbf1f', dark: '#e08a00', line: '#8a4a05' },
  skin: { light: '#ffd2ac', base: '#f2b083', dark: '#d98d5f', line: '#9a5232' },
  vest: { light: '#ffa04a', base: '#ff7a1a', dark: '#e0560a', line: '#8f3300' },
  shirt: { base: '#4f86c6', dark: '#36639a', line: '#1f3f66' },
  pants: { base: '#40607e', dark: '#2e4760', line: '#1b2c3e' },
  boot: { base: '#8a5a2e', dark: '#5e3a1a', line: '#3a210c', sole: '#2e2a28' },
  wood: { light: '#f0bd7c', base: '#cf8f4c', dark: '#97602c', line: '#5e3616' },
  steel: { hi: '#f4f8fc', light: '#cfd9e3', base: '#9eadbd', dark: '#64748a', line: '#36404e' },
  hair: '#4a2c18', stache: '#5a3418',
};
const GROUND = 55.6;

const rot = (p, c, deg) => { const a = deg * Math.PI / 180, s = Math.sin(a), co = Math.cos(a); const x = p[0] - c[0], y = p[1] - c[1]; return [c[0] + x * co - y * s, c[1] + x * s + y * co]; };
function ik(S, H, L1, L2, bendSign) {
  let dx = H[0] - S[0], dy = H[1] - S[1]; let d = Math.hypot(dx, dy);
  const dm = Math.min(d, L1 + L2 - 0.05); const ux = dx / d, uy = dy / d;
  const a = (L1 * L1 - L2 * L2 + dm * dm) / (2 * dm), h = Math.sqrt(Math.max(0, L1 * L1 - a * a));
  const P = [S[0] + ux * a, S[1] + uy * a];
  return [P[0] - uy * h * bendSign, P[1] + ux * h * bendSign];
}
const limb = (pts, w, col, line) => {
  const d = 'M' + pts.map(p => `${f(p[0])} ${f(p[1])}`).join('L');
  return `<path d="${d}" fill="none" stroke="${line}" stroke-width="${w + 1.3}" stroke-linecap="round" stroke-linejoin="round"/>` +
    `<path d="${d}" fill="none" stroke="${col}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round"/>`;
};

function boot(fx, fy, c) {
  const top = fy - 3.4;
  const d = `M${f(fx - 3.4)} ${f(GROUND - 1)}V${f(top + 1.2)}Q${f(fx - 3.4)} ${f(top)} ${f(fx - 2)} ${f(top)}H${f(fx + 1.2)}Q${f(fx + 2)} ${f(top + 2)} ${f(fx + 3.6)} ${f(top + 2.4)}Q${f(fx + 6.2)} ${f(top + 3)} ${f(fx + 6.2)} ${f(GROUND - 1.4)}V${f(GROUND - 1)}Z`;
  return `<path d="${d}" fill="url(#${c})" stroke="${C.boot.line}" stroke-width="0.7" stroke-linejoin="round"/>` +
    `<rect x="${f(fx - 3.7)}" y="${f(GROUND - 1.6)}" width="10.2" height="1.6" rx="0.6" fill="${C.boot.sole}"/>` +
    `<path d="M${f(fx - 1.8)} ${f(top + 0.9)}H${f(fx + 0.8)}" stroke="#d9a46a" stroke-width="0.6" stroke-linecap="round" opacity="0.8"/>`;
}

// shovel defined by blade tip T and unit direction u (tip -> grip)
function shovel(T, ang, withDirt) {
  const u = [Math.cos(ang), Math.sin(ang)], v = [-u[1], u[0]];
  const P = (a, b) => [T[0] + u[0] * a + v[0] * b, T[1] + u[1] * a + v[1] * b];
  const pt = p => `${f(p[0])} ${f(p[1])}`;
  let s = '';
  // handle
  const h0 = P(9.5, 0), h1 = P(31, 0);
  s += `<path d="M${pt(h0)}L${pt(h1)}" stroke="${C.wood.line}" stroke-width="3.2" stroke-linecap="round"/>`;
  s += `<path d="M${pt(h0)}L${pt(h1)}" stroke="url(#wood)" stroke-width="2" stroke-linecap="round"/>`;
  s += `<path d="M${pt(P(11, -0.4))}L${pt(P(30, -0.4))}" stroke="${C.wood.light}" stroke-width="0.6" stroke-linecap="round" opacity="0.9"/>`;
  // D grip
  const g0 = P(31, -2.4), g1 = P(31, 2.4), g2 = P(35, 2.4), g3 = P(35, -2.4);
  s += `<path d="M${pt(g0)}L${pt(g3)}L${pt(g2)}L${pt(g1)}Z" fill="none" stroke="${C.wood.line}" stroke-width="2.3" stroke-linejoin="round"/>`;
  s += `<path d="M${pt(g0)}L${pt(g3)}L${pt(g2)}L${pt(g1)}Z" fill="none" stroke="${C.wood.base}" stroke-width="1.2" stroke-linejoin="round"/>`;
  // socket / neck
  s += `<path d="M${pt(P(7, -1.3))}L${pt(P(12, -1.1))}L${pt(P(12, 1.1))}L${pt(P(7, 1.3))}Z" fill="${C.steel.dark}" stroke="${C.steel.line}" stroke-width="0.5"/>`;
  // blade (pointed spade)
  const bl = `M${pt(P(0, 0))}Q${pt(P(1.2, -3.2))} ${pt(P(4, -3.6))}L${pt(P(8.4, -3.4))}Q${pt(P(9.2, 0))} ${pt(P(8.4, 3.4))}L${pt(P(4, 3.6))}Q${pt(P(1.2, 3.2))} ${pt(P(0, 0))}Z`;
  s += `<path d="${bl}" fill="url(#steel)" stroke="${C.steel.line}" stroke-width="0.7" stroke-linejoin="round"/>`;
  s += `<path d="M${pt(P(1.5, -1.2))}L${pt(P(7.5, -2.4))}" stroke="${C.steel.hi}" stroke-width="0.7" stroke-linecap="round" opacity="0.9"/>`;
  s += `<path d="M${pt(P(2.5, 0))}L${pt(P(8, 0))}" stroke="${C.steel.dark}" stroke-width="0.5" stroke-linecap="round" opacity="0.6"/>`;
  if (withDirt) {
    const c = P(5, -4.6);
    s += `<path d="M${pt(P(1.5, -3.4))}Q${pt(P(2.5, -6.5))} ${pt(P(5, -6.6))}Q${pt(P(8, -6.6))} ${pt(P(8.6, -3.4))}Z" fill="#8a5428" stroke="#4a2a12" stroke-width="0.5"/>`;
    s += `<circle cx="${f(c[0] - 0.6)}" cy="${f(c[1] - 0.8)}" r="0.8" fill="#c08550"/>`;
  }
  return { svg: s, P };
}

function worker(pose) {
  let defs = '';
  defs += lg('helm', 0, 0, 0.6, 1, [[0, C.helmet.hi], [0.3, C.helmet.light], [0.7, C.helmet.base], [1, C.helmet.dark]]);
  defs += rg('skin', 0.4, 0.35, 0.75, [[0, C.skin.light], [0.6, C.skin.base], [1, C.skin.dark]]);
  defs += lg('vest', 0, 0, 1, 1, [[0, C.vest.light], [0.5, C.vest.base], [1, C.vest.dark]]);
  defs += lg('pants', 0, 0, 1, 0, [[0, C.pants.dark], [0.6, C.pants.base], [1, C.pants.dark]]);
  defs += lg('bootF', 0, 0, 0, 1, [[0, lighten(C.boot.base, 0.15)], [1, C.boot.dark]]);
  defs += lg('bootB', 0, 0, 0, 1, [[0, C.boot.dark], [1, darken(C.boot.dark, 0.3)]]);
  defs += lg('wood', 0, 0, 1, 1, [[0, C.wood.light], [1, C.wood.dark]]);
  defs += lg('steel', 0, 0, 1, 1, [[0, C.steel.light], [0.5, C.steel.base], [1, C.steel.dark]]);
  defs += L.dropShadow('ds', 0, 0.5, 0.4, 0.3, '#2a1405');

  const { lean, tip, ang, hands, feet, dirt } = pose;
  const HIP = [18.5, 38];
  const R = p => rot(p, HIP, lean);
  const shB = R([16.2, 24.6]), shF = R([19.8, 25]);
  const sh = shovel(tip, ang * Math.PI / 180, dirt);
  const hB = hands.back.u !== undefined ? sh.P(hands.back.u, 0) : hands.back.p;
  const hF = sh.P(hands.front.u, 0);

  let b = '';
  // ground shadow
  b += `<ellipse cx="20" cy="${GROUND - 0.6}" rx="12" ry="1.4" fill="#2a1405" opacity="0.25"/>`;
  // back arm
  const eB = ik(shB, hB, 7.6, 7.6, hands.back.bend || 1);
  b += limb([shB, eB, hB], 4.2, C.shirt.dark, C.shirt.line);
  // legs
  const hipB = R([16.5, 39]), hipF = R([20.5, 39]);
  const kB = [(hipB[0] + feet.back[0]) / 2 + 1.2, (hipB[1] + feet.back[1] - 3) / 2];
  const kF = [(hipF[0] + feet.front[0]) / 2 + 1.4, (hipF[1] + feet.front[1] - 3) / 2];
  b += limb([hipB, kB, [feet.back[0], feet.back[1] - 3]], 5, C.pants.dark, C.pants.line);
  b += boot(feet.back[0], feet.back[1], 'bootB');
  b += limb([hipF, kF, [feet.front[0], feet.front[1] - 3]], 5.2, C.pants.base, C.pants.line);
  b += `<path d="M${f(kF[0] - 1)} ${f(kF[1] - 2.4)}L${f(feet.front[0] - 0.8)} ${f(feet.front[1] - 4)}" stroke="#6f8fae" stroke-width="0.7" stroke-linecap="round" opacity="0.7"/>`;
  b += boot(feet.front[0], feet.front[1], 'bootF');

  // upper body (rotated around hip)
  let u = '';
  // hips / belt
  u += `<path d="M12.5 35.5H25.5V40.5Q25.5 42 24 42H14Q12.5 42 12.5 40.5Z" fill="url(#pants)" stroke="${C.pants.line}" stroke-width="0.7"/>`;
  u += `<rect x="12.5" y="35.6" width="13" height="2" fill="#5a3418"/><rect x="21.5" y="35.3" width="2.6" height="2.6" rx="0.4" fill="none" stroke="#e8c15a" stroke-width="0.6"/>`;
  // torso / vest
  const torso = 'M12 25.5Q12 21.2 16.2 21.2H22.2Q26.6 21.2 26.8 25.8L27.2 33.4Q27.2 37.4 23.4 37.4H15.2Q11.6 37.4 11.6 33.6Z';
  u += `<path d="${torso}" fill="url(#vest)" stroke="${C.vest.line}" stroke-width="0.8" stroke-linejoin="round"/>`;
  u += `<clipPath id="tc"><path d="${torso}"/></clipPath><g clip-path="url(#tc)">` +
    `<rect x="10" y="28.2" width="20" height="2.2" fill="#e9f3f5"/><rect x="10" y="28.2" width="20" height="0.6" fill="#fff"/><rect x="10" y="30.1" width="20" height="0.4" fill="#9fb0b8"/>` +
    `<rect x="10" y="32.6" width="20" height="2.2" fill="#e9f3f5"/><rect x="10" y="32.6" width="20" height="0.6" fill="#fff"/><rect x="10" y="34.5" width="20" height="0.4" fill="#9fb0b8"/>` +
    `<path d="M24.2 21V38" stroke="${C.vest.dark}" stroke-width="0.6"/>` +
    `<path d="M12.6 24Q13 22 16 21.8" stroke="${C.vest.light}" stroke-width="1" fill="none" stroke-linecap="round" opacity="0.9"/>` +
    `<path d="M26.6 26V35" stroke="${C.vest.dark}" stroke-width="1.6" opacity="0.6"/></g>`;
  // shirt collar
  u += `<path d="M18.2 21.4L21.2 24.2L24 21.3Z" fill="${C.shirt.base}" stroke="${C.shirt.line}" stroke-width="0.5" stroke-linejoin="round"/>`;
  // head
  const hc = [20.3, 13.6];
  u += `<path d="M14.6 12.8Q14 19.4 20 20.4Q25.6 21 27.6 16.6L28.4 12.4Z" fill="url(#skin)" stroke="${C.skin.line}" stroke-width="0.8" stroke-linejoin="round"/>`;
  u += `<circle cx="${hc[0]}" cy="${hc[1]}" r="7.4" fill="url(#skin)" stroke="${C.skin.line}" stroke-width="0.8"/>`;
  // hair at the back + sideburn
  u += `<path d="M13.2 12.2Q12.6 17 15.2 18.6Q15.4 15.4 16.6 13.2Z" fill="${C.hair}"/>`;
  // ear
  u += `<ellipse cx="16.4" cy="14.6" rx="1.6" ry="2" fill="${C.skin.base}" stroke="${C.skin.line}" stroke-width="0.6"/><path d="M16.2 13.8Q17 14.6 16.4 15.6" stroke="${C.skin.dark}" stroke-width="0.5" fill="none"/>`;
  u += `<g transform="translate(0 0.9)">`;
  // nose
  u += `<ellipse cx="27.6" cy="15" rx="2" ry="1.7" fill="${C.skin.base}" stroke="${C.skin.line}" stroke-width="0.6"/><circle cx="27.2" cy="14.4" r="0.6" fill="#fff" opacity="0.6"/>`;
  // eye + brow
  u += `<ellipse cx="23.8" cy="12.8" rx="1" ry="1.35" fill="#2a1a10"/><circle cx="24.1" cy="12.3" r="0.4" fill="#fff"/>`;
  u += `<path d="M22.4 10.6Q24 9.8 25.6 10.6" stroke="${C.hair}" stroke-width="0.8" fill="none" stroke-linecap="round"/>`;
  // cheek
  u += `<ellipse cx="22.6" cy="16" rx="1.6" ry="1" fill="#ff7a6a" opacity="0.35"/>`;
  // moustache (bigote)
  u += `<path d="M23.2 17.4Q25 16 27.4 16.6Q29 17 28.6 18.2Q26.4 17.8 25 18.6Q23.6 19 23.2 17.4Z" fill="${C.stache}"/>`;
  u += `</g>`;
  // helmet
  u += `<g transform="translate(0 -1)">`;
  u += `<path d="M12.2 11.6Q12.2 3.2 20.4 3.2Q28.4 3.2 28.6 11.6Z" fill="url(#helm)" stroke="${C.helmet.line}" stroke-width="0.9" stroke-linejoin="round"/>`;
  u += `<path d="M19.6 3.4Q20.4 7 20.4 11.4" stroke="${C.helmet.dark}" stroke-width="1.6" fill="none"/><path d="M19 3.6Q19.6 7 19.6 11.4" stroke="${C.helmet.hi}" stroke-width="0.6" fill="none"/>`;
  u += `<path d="M10.8 11.2H31.2Q32.4 11.4 32 12.6Q31.6 13.4 30.6 13.4H11.6Q10.4 13.2 10.8 11.2Z" fill="${C.helmet.base}" stroke="${C.helmet.line}" stroke-width="0.8" stroke-linejoin="round"/>`;
  u += `<path d="M14.2 9Q14.6 5.6 17.6 4.6" stroke="#fff" stroke-width="1" fill="none" stroke-linecap="round" opacity="0.85"/>`;
  u += `<path d="M12 11.9H30.8" stroke="${C.helmet.hi}" stroke-width="0.5" opacity="0.9"/>`;
  u += `</g>`;
  b += `<g transform="rotate(${lean} ${HIP[0]} ${HIP[1]})">${u}</g>`;

  // shovel, then hands on it
  b += sh.svg;
  if (hands.back.u !== undefined) b += `<circle cx="${f(hB[0])}" cy="${f(hB[1])}" r="2.1" fill="url(#skin)" stroke="${C.skin.line}" stroke-width="0.6"/>`;
  // front arm
  const eF = ik(shF, hF, 7.6, 7.6, hands.front.bend || 1);
  b += limb([shF, eF, hF], 4.4, C.shirt.base, C.shirt.line);
  b += `<path d="M${f(shF[0] - 0.6)} ${f(shF[1] - 0.8)}L${f(eF[0] - 0.6)} ${f(eF[1] - 0.6)}" stroke="#7fb0e6" stroke-width="0.9" stroke-linecap="round" opacity="0.8"/>`;
  b += `<circle cx="${f(hF[0])}" cy="${f(hF[1])}" r="2.2" fill="url(#skin)" stroke="${C.skin.line}" stroke-width="0.6"/>`;
  if (pose.mound) b += `<path d="M27 ${GROUND}Q29 52.6 33 52.4Q37 52.4 39.6 ${GROUND}Z" fill="#8a5428" stroke="#4a2a12" stroke-width="0.6"/><circle cx="31" cy="53.6" r="0.7" fill="#c08550"/><circle cx="36" cy="54.2" r="0.6" fill="#c08550"/>`;
  return svg(40, 56, defs, `<g filter="url(#ds)">${b}</g>`);
}

module.exports = function () {
  return {
    worker_idle: worker({ lean: 0, tip: [33, GROUND - 0.3], ang: -94, hands: { back: { p: [17.5, 35.5], bend: -1 }, front: { u: 23, bend: 1 } }, feet: { back: [15, 55], front: [22.5, 55] } }),
    worker_dig1: worker({ lean: -5, tip: [37.5, 15.5], ang: 142, dirt: false, hands: { back: { u: 27, bend: 1 }, front: { u: 16, bend: 1 } }, feet: { back: [14, 55], front: [23, 55] } }),
    worker_dig2: worker({ lean: 11, tip: [34.5, GROUND + 1], ang: -117, mound: true, hands: { back: { u: 30, bend: 1 }, front: { u: 21, bend: 1 } }, feet: { back: [11.5, 55], front: [24, 55] } }),
  };
};
