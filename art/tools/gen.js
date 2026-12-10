// Writes every asset as an SVG file into art/src/.  Usage: node gen.js [filter...]
'use strict';
const fs = require('fs'), path = require('path');
const SRC = path.join(__dirname, '..', 'src');
fs.mkdirSync(SRC, { recursive: true });
const groups = ['terrain', 'background', 'truck', 'workers', 'tools', 'icons', 'appicon'];
const filt = process.argv.slice(2);
let n = 0;
for (const g of groups) {
  const file = path.join(__dirname, g + '.js');
  if (!fs.existsSync(file)) continue;
  const assets = require(file)();
  for (const [name, svg] of Object.entries(assets)) {
    if (filt.length && !filt.some(x => name.includes(x))) continue;
    fs.writeFileSync(path.join(SRC, name + '.svg'), svg); n++;
  }
}
console.log(`wrote ${n} svg files`);
