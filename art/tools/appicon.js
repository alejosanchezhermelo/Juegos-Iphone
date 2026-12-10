// App icon (1024x1024 px, opaque): giant excavator over a lot of soil blocks, sky behind.
'use strict';
const L = require('./lib');
const { f, lg, rg, rng, lumpy } = L;
const terrain = require('./terrain')();
const tools = require('./tools')();
const icons = require('./icons')();

const nest = (svgStr, x, y, w, h) => svgStr.replace(/^<svg ([^>]*?)width="[\d.]+" height="[\d.]+"/, `<svg $1x="${x}" y="${y}" width="${w}" height="${h}"`);

module.exports = function () {
  let defs = '', b = '';
  defs += lg('sky', 0, 0, 0, 1, [[0, '#2f9cf0'], [0.45, '#7fcfff'], [0.7, '#c9efff'], [1, '#e8f8ff']]);
  defs += rg('sun', 0.5, 0.5, 0.5, [[0, '#fffbe0'], [0.25, '#fff1a0', 0.95], [0.55, '#ffe680', 0.35], [1, '#ffe680', 0]]);
  defs += lg('grassI', 0, 0, 0, 1, [[0, '#a6ec62'], [0.5, '#62b53b'], [1, '#3f8a2a']]);
  defs += rg('vig', 0.5, 0.45, 0.75, [[0.6, '#000', 0], [1, '#1a0d05', 0.28]]);
  b += `<rect width="256" height="256" fill="url(#sky)"/>`;
  b += `<circle cx="58" cy="52" r="58" fill="url(#sun)"/><circle cx="58" cy="52" r="17" fill="#fff6c0"/>`;
  // soft clouds
  const cloud = (x, y, s, o) => `<g transform="translate(${x} ${y}) scale(${s})" opacity="${o}"><g fill="#cfe8fa" transform="translate(1 2)"><circle cx="0" cy="0" r="12"/><circle cx="14" cy="-6" r="15"/><circle cx="30" cy="0" r="11"/><rect x="-8" y="0" width="46" height="10" rx="5"/></g><g fill="#fff"><circle cx="0" cy="0" r="12"/><circle cx="14" cy="-6" r="15"/><circle cx="30" cy="0" r="11"/><rect x="-8" y="0" width="46" height="9" rx="4.5"/></g></g>`;
  b += cloud(150, 40, 1.3, 0.95) + cloud(20, 110, 0.8, 0.85);
  // far skyline strip
  b += nest(require('./background')().skyline_far, -40, 92, 340, 68).replace('<svg ', '<svg opacity="0.9" preserveAspectRatio="none" ');
  // ground: blocks
  const S = 44, y0 = 168;
  const pick = [['tierra_1', 'tierra_3', 'tierra_2', 'tierra_4', 'tierra_1', 'tierra_2', 'tierra_3'],
    ['tosca_1', 'tierra_2', 'tesoro_1', 'tosca_2', 'tierra_4', 'tosca_3', 'tierra_1'],
    ['piedra_1', 'tosca_3', 'piedra_2', 'piedra_3', 'tosca_1', 'piedra_1', 'piedra_2']];
  b += `<rect y="${y0}" width="256" height="${256 - y0}" fill="#3e2716"/>`;
  for (let r = 0; r < 3; r++) for (let c = 0; c < 7; c++) {
    if (r === 0 && (c === 4 || c === 5)) continue; // freshly dug pit
    const name = 'block_' + pick[r][c];
    b += nest(terrain[name], -26 + c * S, y0 + r * S, S, S);
  }
  // pit shading
  b += `<rect x="150" y="${y0}" width="88" height="${S}" fill="url(#pitG)"/>`;
  defs += lg('pitG', 0, 0, 0, 1, [[0, '#1a0d05', 0.55], [1, '#1a0d05', 0]]);
  b += nest(terrain.crack_2, -26 + 3 * S, y0 + S, S, S);
  // grass lip over the top row
  let gp = `M0 ${y0 + 3}`;
  for (let x = 0; x <= 256; x += 4) gp += `L${x} ${f(y0 - 3 - Math.abs(Math.sin(x * 0.21)) * 3.2)}`;
  gp += `L256 ${y0 + 3}`;
  const grassOn = (x0, x1) => `<clipPath id="gc${x0}"><rect x="${x0}" y="0" width="${x1 - x0}" height="256"/></clipPath><g clip-path="url(#gc${x0})"><path d="${gp}Q128 ${y0 + 8} 0 ${y0 + 3}Z" fill="url(#grassI)" stroke="#2f6e20" stroke-width="1.2"/>` +
    `<path d="M0 ${y0 - 2.4}H256" stroke="#d2ff96" stroke-width="1" opacity="0.6"/></g>`;
  b += grassOn(0, 150) + grassOn(238, 256);
  // excavator
  b += nest(tools.tool_excavadora, 8, -4, 188, 188);
  // dirt falling from the bucket
  const R = rng(4);
  for (let i = 0; i < 6; i++) {
    const x = 170 + R() * 18, y = 120 + i * 7 + R() * 4, r = 1.8 + R() * 2.2;
    b += `<path d="${lumpy(x, y, r, r * 0.8, 6, 0.25, R)}" fill="#8a5428" stroke="#4a2a12" stroke-width="0.8"/>`;
  }
  // coins popping out
  b += nest(icons.icon_coin, 196, 66, 44, 44) + nest(icons.icon_coin, 212, 112, 30, 30);
  b += `<path d="M228 52l2.2 6l6 2.2l-6 2.2l-2.2 6l-2.2-6l-6-2.2l6-2.2Z" fill="#fff"/>`;
  b += `<rect width="256" height="256" fill="url(#vig)"/>`;
  const out = `<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 256 256">\n<defs>${defs}</defs>\n${b}\n</svg>\n`;
  return { AppIcon: out };
};
