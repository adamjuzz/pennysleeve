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
  const base = ['data/prints.bin', 'data/prints-jp.bin'].map((f) => path.join(ROOT, f));
  const catalog = require('../lib/catalog')({ fetch, file: CATALOG, log: console.log });
  if (!process.argv.includes('--no-sync')) {
    await catalog.sync();
    const pictures = require('../lib/pictures')({ fetch, base, extra: EXTRA, log: console.log });
    await pictures.learn(catalog.all());
  }
  const store = JSON.parse(fs.readFileSync(CATALOG, 'utf8')), total = (sets) => sets.reduce((t, s) => t + s.cards.length, 0), count = total(store.sets.filter((s) => s.lang !== 'jp'));
  if (count < 25000) throw new Error(`Only ${count} cards: not publishing half a list.`);

  fs.rmSync(OUT, { recursive: true, force: true });
  for (const s of store.sets) write(`details/${s.id}.json`, lines(s.cards.filter((c) => c.x && Object.keys(c.x).length).map((c) => [c.i, c.x])));
  // Japanese cards go in files of their own, so the app opens on the English ones and fetches the rest after.
  const listOf = (jp) => store.sets.filter((s) => (s.lang === 'jp') === jp);
  const japanese = new Set(listOf(true).flatMap((s) => s.cards.map((c) => c.i))), { ROW } = require('../lib/pictures');
  const rows = { en: [], jp: [] }, seen = new Set(), zero = Buffer.alloc(ROW - 4);
  for (const f of [...base, EXTRA]) {
    const b = fs.existsSync(f) ? fs.readFileSync(f) : zero;
    for (let o = 0; o + ROW <= b.length; o += ROW) {
      const id = b.readUInt32LE(o), row = b.subarray(o, o + ROW);
      if (seen.has(id) || zero.equals(row.subarray(4))) continue; // zeros: TCGplayer has no picture yet
      seen.add(id); rows[japanese.has(id) ? 'jp' : 'en'].push(row);
    }
  }
  const publish = (jp, a, b) => {
    const cards = lines(listOf(jp).map((s) => ({ ...s, cards: s.cards.map(({ x, ...c }) => c) }))), prints = Buffer.concat(rows[jp ? 'jp' : 'en']);
    write(a, cards); write(b, prints);
    return [cards, prints];
  };
  const [cards, prints] = publish(false, 'cards.json', 'prints.bin'), [cardsJp, printsJp] = publish(true, 'cards-jp.json', 'prints-jp.bin');
  const mark = (data) => require('crypto').createHash('sha256').update(data).digest('hex').slice(0, 12);
  write('info.json', JSON.stringify([{ updated: String(store.stamp || store.syncedAt).replace(/\+0000$/, 'Z'), bytes: Buffer.byteLength(cards), cards: mark(cards), prints: mark(prints), ...(japanese.size && { cardsJp: mark(cardsJp), printsJp: mark(printsJp), bytesJp: Buffer.byteLength(cardsJp) + printsJp.length }) }]));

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
  write('style.css', read('public/style.css').replace(/url\(\/fonts\//g, 'url(fonts/'));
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
  console.log(`Built ${count.toLocaleString('en-US')} English and ${japanese.size.toLocaleString('en-US')} Japanese cards into phone/site.`);
}
main().catch((e) => { console.error(e.message); process.exit(1); });
