#!/usr/bin/env node
'use strict';
// Builds the phone version into phone/site: plain files that any web host can serve, with no computer running.
//   node phone/build.js            gets today's cards and prices first
//   node phone/build.js --no-sync  uses the card list already downloaded
const fs = require('fs'), path = require('path'), zlib = require('zlib');
const ROOT = path.join(__dirname, '..'), OUT = path.join(__dirname, 'site'), CATALOG = path.join(ROOT, '.catalog.json'), EXTRA = path.join(ROOT, '.prints-new.bin');
const read = (p) => fs.readFileSync(path.join(ROOT, p), 'utf8').replace(/\r\n/g, '\n');
const write = (p, data) => { const f = path.join(OUT, p); fs.mkdirSync(path.dirname(f), { recursive: true }); fs.writeFileSync(f, data); };
const swap = (text, from, to) => { if (text.split(from).length !== 2) throw new Error('Expected once: ' + from); return text.replace(from, () => to); };
const lines = (rows) => '[\n' + rows.map((r) => JSON.stringify(r)).join(',\n') + '\n]';

async function main() {
  const catalog = require('../lib/catalog')({ fetch, file: CATALOG, log: console.log });
  if (!process.argv.includes('--no-sync')) {
    await catalog.sync();
    const pictures = require('../lib/pictures')({ fetch, base: path.join(ROOT, 'data/prints.bin'), extra: EXTRA, log: console.log });
    await pictures.learn(catalog.all());
  }
  const store = JSON.parse(fs.readFileSync(CATALOG, 'utf8')), count = store.sets.reduce((t, s) => t + s.cards.length, 0);
  if (count < 25000) throw new Error(`Only ${count} cards: not publishing half a list.`);

  fs.rmSync(OUT, { recursive: true, force: true });
  for (const s of store.sets) write(`details/${s.id}.json`, lines(s.cards.filter((c) => c.x && Object.keys(c.x).length).map((c) => [c.i, c.x])));
  const cards = lines(store.sets.map((s) => ({ ...s, cards: s.cards.map(({ x, ...c }) => c) })));
  write('cards.json', cards);
  const prints = Buffer.concat([fs.readFileSync(path.join(ROOT, 'data/prints.bin')), fs.existsSync(EXTRA) ? fs.readFileSync(EXTRA) : Buffer.alloc(0)]);
  const mark = (data) => require('crypto').createHash('sha256').update(data).digest('hex').slice(0, 12);
  write('prints.bin', prints);
  write('info.json', JSON.stringify([{ updated: String(store.stamp || store.syncedAt).replace(/\+0000$/, 'Z'), bytes: Buffer.byteLength(cards), cards: mark(cards), prints: mark(prints) }]));

  // The same code the computer version runs, wrapped so a browser can load it.
  const parts = ['util', 'text', 'details', 'catalog', 'estimate', 'worn', 'versions', 'justtcg', 'sold', 'live', 'service'];
  write('core.js', `/* Made by phone/build.js from lib/. Do not edit. */
window.CardParts = (function () {
var parts = {}, done = {};
function need(n) {
  if (n === 'fs') return { readFileSync: function (f) { return need.fs.readFileSync(f); }, writeFile: function (f, t) { need.fs.writeFile(f, t); } };
  if (!done[n]) { done[n] = { exports: {} }; parts[n](done[n], done[n].exports, need); }
  return done[n].exports;
}
${parts.map((n) => `parts['./${n}'] = function (module, exports, require) {\n${read(`lib/${n}.js`)}\n};`).join('\n')}
return need;
})();
`);
  write('data.js', read('phone/data.js'));
  write('sw.js', read('phone/sw.js'));
  for (const f of ['app.js', 'scanner.js', 'print.js']) write(f, read('public/' + f));
  write('style.css', swap(read('public/style.css'), 'url(/fonts/', 'url(fonts/'));
  let page = read('public/index.html').replace(/="\/(?=[a-z])/g, '="');
  page = swap(page, '<meta name="referrer"', '<meta name="robots" content="noindex">\n<meta name="referrer"');
  page = swap(page, '<script defer src="scanner.js">', '<script defer src="core.js"></script>\n<script defer src="data.js"></script>\n<script defer src="scanner.js">');
  write('index.html', page);
  const manifest = JSON.parse(read('public/manifest.json'));
  write('manifest.json', JSON.stringify({ ...manifest, start_url: './', scope: './', icons: manifest.icons.map((i) => ({ ...i, src: i.src.replace(/^\//, '') })) }));
  for (const f of fs.readdirSync(path.join(ROOT, 'public')).filter((x) => /\.(png|svg)$/.test(x))) write(f, fs.readFileSync(path.join(ROOT, 'public', f)));
  for (const dir of ['fonts', 'vendor']) for (const f of fs.readdirSync(path.join(ROOT, 'public', dir))) {
    const data = fs.readFileSync(path.join(ROOT, 'public', dir, f));
    if (f === 'eng.traineddata.gz') write('vendor/eng.bin', zlib.gunzipSync(data)); else write(`${dir}/${f}`, data);
  }
  write('.nojekyll', '');
  console.log(`Built ${count.toLocaleString('en-US')} cards into phone/site.`);
}
main().catch((e) => { console.error(e.message); process.exit(1); });
