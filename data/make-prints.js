#!/usr/bin/env node
'use strict';
// Makes data/prints-jp.bin: a fingerprint of every Japanese card picture. Run it again to add what is new.
//   node data/make-prints.js        needs .catalog.json (node phone/build.js downloads it)
// It also blanks TCGplayer's stand-in pictures in both files: the same picture on three or more cards with different names.
const fs = require('fs'), path = require('path');
const { ROW } = require('../lib/pictures');
const JP = path.join(__dirname, 'prints-jp.bin'), EN = path.join(__dirname, 'prints.bin');
const cards = require('../lib/catalog')({ fetch: null, file: path.join(__dirname, '..', '.catalog.json') }).all();
const names = new Map(cards.map((c) => [Number(c.id), c.name]));

function blankStandIns(file) {
  const b = fs.readFileSync(file), same = new Map(), zero = Buffer.alloc(ROW - 4), found = [];
  for (let o = 0; o + ROW <= b.length; o += ROW) { const k = b.toString('latin1', o + 4, o + ROW); if (!same.has(k)) same.set(k, []); same.get(k).push(o); }
  for (const at of same.values()) {
    const who = new Set(at.map((o) => names.get(b.readUInt32LE(o))));
    if (who.size < 3 || !b.compare(zero, 0, ROW - 4, at[0] + 4, at[0] + ROW)) continue;
    found.push(`${at.length} cards such as ${[...who].slice(0, 3).join(', ')}`);
    for (const o of at) zero.copy(b, o + 4);
  }
  if (found.length) fs.writeFileSync(file, b);
  console.log(path.basename(file), b.length / ROW, 'cards, stand-in pictures:', found.length ? found.join('; ') : 'none new');
}
require('../lib/pictures')({ fetch, extra: JP, wait: 40, log: console.log }).learn(cards.filter((c) => c.lang === 'jp')).then(() => [JP, EN].forEach(blankStandIns));
