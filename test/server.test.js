'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs'), os = require('os'), path = require('path');
const { Cache } = require('../lib/util');
const catalog = require('../lib/catalog');
const service = require('../lib/service');
const { createServer } = require('../server');

// Shapes copied from tcgcsv.com on 25 Dec 2026.
const P = (id, name, number, rarity, extra = {}) => ({ productId: id, name, cleanName: name, imageUrl: `https://tcgplayer-cdn.tcgplayer.com/product/${id}_200w.jpg`, categoryId: 3, imageCount: 1, url: `https://www.tcgplayer.com/product/${id}/x`,
  extendedData: [number && { name: 'Number', value: number }, rarity && { name: 'Rarity', value: rarity }].filter(Boolean), ...extra });
const GROUPS = [
  { groupId: 604, name: 'Base Set', abbreviation: 'BS', publishedOn: '1999-01-09T00:00:00' },
  { groupId: 2848, name: 'SWSH07: Evolving Skies', abbreviation: 'EVS', publishedOn: '2021-08-27T00:00:00' },
  { groupId: 23237, name: 'SV: Scarlet & Violet 151', abbreviation: 'MEW', publishedOn: '2023-09-22T00:00:00' },
  { groupId: 2282, name: 'World Championship Decks', abbreviation: 'WCD', publishedOn: '2018-07-01T00:00:00' },
  { groupId: 1422, name: 'POP Series 1', abbreviation: 'POP', publishedOn: '2026-12-24T00:00:00' },
];
const PRODUCTS = {
  604: [P(42382, 'Charizard', '004/102', 'Holo Rare'), P(657516, 'Charizard (Black Dot Error)', '004/102', 'Holo Rare'), P(42350, 'Pikachu', '058/102', 'Common'), P(9001, 'Base Set Booster Box', null, null)],
  2848: [P(246723, 'Umbreon VMAX (Alternate Art Secret)', '215/203', 'Secret Rare'), P(246700, 'Umbreon VMAX', '095/203', 'Ultra Rare', { imageCount: 0 })],
  23237: [P(517045, 'Charizard ex - 199/165', '199/165', 'Special Illustration Rare'), P(517267, 'Code Card - 151 Booster Pack', null, 'Code Card'), P(5, 'Fire Energy', null, null, { extendedData: [{ name: 'Card Type', value: 'Energy' }] })],
  2282: [P(700, 'Charizard - 2003 (Some Player)', '4/102', 'Rare')],
  1422: [P(800, 'Bulbasaur', '10/17', 'Common')],
};
const price = (productId, subTypeName, marketPrice) => ({ productId, subTypeName, lowPrice: 1, midPrice: 2, highPrice: 3, marketPrice, directLowPrice: null });
const PRICES = { 604: [price(42382, 'Holofoil', 400), price(42350, 'Normal', 5)], 2848: [price(246723, 'Holofoil', 1000)], 23237: [price(517045, 'Holofoil', 250)], 2282: [], 1422: [price(800, 'Normal', 2), price(800, 'Reverse Holofoil', 9)] };
function web(over = {}) {
  const calls = [];
  const fetch = async (u, o) => {
    calls.push({ u, o });
    for (const [k, v] of Object.entries(over)) if (u.includes(k)) return typeof v === 'number' ? new Response('{}', { status: v }) : new Response(JSON.stringify(v));
    if (u.endsWith('/last-updated.txt')) return new Response('2026-12-24T20:05:10+0000');
    if (u.endsWith('/3/groups')) return new Response(JSON.stringify({ success: true, errors: [], results: GROUPS }));
    if (u.endsWith('/85/groups')) return new Response(JSON.stringify({ results: [] }));
    const m = /\/3\/(\d+)\/(products|prices)$/.exec(u);
    if (m) return new Response(JSON.stringify({ results: (m[2] === 'products' ? PRODUCTS : PRICES)[m[1]] }));
    return new Response('{}', { status: 500 });
  };
  return { fetch, calls };
}
async function make(env = {}, over) {
  const w = web(over), cat = catalog({ fetch: w.fetch, wait: 0 });
  await cat.sync();
  return { ...w, cat, api: service({ env, fetch: w.fetch, cache: new Cache(null), catalog: cat }) };
}
const ids = (r) => r.cards.map((c) => c.id);

test('loads every card, skips sealed products and code cards', async () => {
  const { api, calls } = await make();
  const s = (await api.status()).catalog;
  assert.equal(s.state, 'ready'); assert.equal(s.cards, 9); assert.equal(s.setsDone, 5); assert.equal(s.setsTotal, 5);
  assert.match(calls[0].o.headers['User-Agent'], /^\w+\/\d+\.\d+\.\d+$/);
});
test('card fields, pictures, prices', async () => {
  const { api } = await make();
  const r = await api.card('517045');
  assert.equal(r.card.name, 'Charizard ex'); assert.equal(r.card.number, '199'); assert.equal(r.card.setTotal, '165'); assert.equal(r.card.setName, 'Scarlet & Violet 151'); assert.equal(r.card.year, 2023);
  assert.equal(r.card.image, 'https://tcgplayer-cdn.tcgplayer.com/product/517045_200w.jpg'); assert.equal(r.card.imageLarge, 'https://tcgplayer-cdn.tcgplayer.com/product/517045_in_1000x1000.jpg');
  assert.deepEqual(r.marketByPrinting, { Holofoil: 250 }); assert.deepEqual(r.ranges.Holofoil, { low: 1, mid: 2, high: 3 });
  assert.equal(r.conditionPrices, false); assert.ok(r.note); assert.equal(r.updatedAt, '2026-12-24T20:05:10.000Z');
  assert.equal((await api.card('246700')).card.image, null);
  assert.equal((await api.search('bulbasaur')).cards[0].market, 2); assert.equal((await api.search('bulbasaur')).cards[0].year, null);
  await assert.rejects(api.card('1'), { code: 'NOT_FOUND' }); await assert.rejects(api.card('../x'), { code: 'BAD_REQUEST' });
});
test('search by name, number, set, shorthand, typo', async () => {
  const { api } = await make();
  assert.deepEqual(ids(await api.search('charizard')), ['42382', '657516', '517045', '700']);
  assert.deepEqual(ids(await api.search('charizard 4/102')).slice(0, 2), ['42382', '657516']);
  assert.deepEqual(ids(await api.search('umbreon vmax 215/203')), ['246723']);
  assert.deepEqual(ids(await api.search('umbreon 95')), ['246700']);
  assert.equal((await api.search('evolving skies')).total, 2); assert.equal((await api.search('evs')).total, 2);
  assert.equal(ids(await api.search('charzard'))[0], '42382');
  assert.equal((await api.search('zzzzqq')).total, 0); assert.deepEqual((await api.search('charizard', '3')).cards.length, 1);
  await assert.rejects(api.search(''), { code: 'BAD_REQUEST' });
});
test('match forgives misread names', async () => {
  const { api } = await make();
  assert.equal(ids(await api.match({ name: 'Charlzord', number: '4', total: '102' }))[0], '42382');
  assert.equal(ids(await api.match({ number: '215', total: '203' }))[0], '246723');
  assert.equal(ids(await api.match({ name: 'Umbreon VMAX', number: '095', total: '203' }))[0], '246700');
});
test('match: the picture leads, the number tells same-art reprints apart', async () => {
  const { api } = await make();
  assert.equal(ids(await api.match({ name: 'Pikachu', near: '517045:0.91,42350:0.4' }))[0], '517045');
  assert.equal(ids(await api.match({ near: '700:0.9,42382:0.89,42350:0.5', number: '4', total: '102' }))[0], '42382');
  assert.equal(ids(await api.match({ near: '246723:0.9,246700:0.89', number: '95', total: '203' }))[0], '246700');
  assert.equal(ids(await api.match({ near: '246700:1.0021,517045:0.75' }))[0], '246700'); // rounding can push a perfect match past 1
  await assert.rejects(api.match({ near: 'x:1' }), { code: 'BAD_REQUEST' });
});
test('prices for many cards at once, ignoring unknown ids', async () => {
  const { api } = await make();
  assert.deepEqual((await api.prices('42382,800,1,abc')).prices, { 42382: { Holofoil: 400 }, 800: { Normal: 2, 'Reverse Holofoil': 9 } });
  assert.deepEqual((await api.prices('')).prices, {});
});
test('sets, newest first, undated old promos last', async () => {
  const { api } = await make();
  assert.deepEqual((await api.sets()).sets.map((s) => s.id), ['23237', '2848', '2282', '604', '1422']);
  const r = await api.set('604', 'number'); assert.deepEqual(r.cards.map((c) => c.number), ['4', '4', '58']);
  assert.equal((await api.set('604', 'price')).cards[0].id, '42382'); await assert.rejects(api.set('9'), { code: 'NOT_FOUND' });
});
test('saves to disk, does not download twice in a day, resumes a broken first download', async () => {
  const file = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'cat-')), 'c.json');
  const a = web(); await catalog({ fetch: a.fetch, file, wait: 0 }).sync();
  const b = web(), again = catalog({ fetch: b.fetch, file, wait: 0 }); assert.equal(again.status().state, 'ready'); await again.sync();
  assert.equal(b.calls.length, 0); assert.equal(again.search('pikachu').total, 1);
  fs.unlinkSync(file);
  const c = web({ '/3/604/products': 429 }), broken = catalog({ fetch: c.fetch, file, wait: 0 }); await broken.sync();
  assert.equal(broken.status().state, 'error'); assert.match(broken.status().message, /slow down/); assert.equal(broken.search('umbreon').total, 2);
  const d = web(), fixed = catalog({ fetch: d.fetch, file, wait: 0 }); await fixed.sync();
  assert.equal(fixed.status().state, 'ready'); assert.equal(fixed.search('pikachu').total, 1); assert.ok(d.calls.length < a.calls.length);
});
test('offline first run says so', async () => {
  const c = catalog({ fetch: async () => { throw new Error('x'); }, wait: 0 }); await c.sync();
  assert.equal(c.status().state, 'error'); assert.throws(() => c.search('pikachu'), { code: 'UPSTREAM' });
});
test('http routes, errors, no path escape', async (t) => {
  const { api } = await make();
  const s = createServer({ api });
  await new Promise((r) => s.listen(0, '127.0.0.1', r)); t.after(() => s.close());
  const port = s.address().port, get = (p) => fetch(`http://127.0.0.1:${port}${p}`);
  for (const p of ['status', 'search?q=char&offset=0', 'match?name=pikachu', 'sets', 'set?id=604&sort=price', 'card?id=42382']) assert.equal((await get('/api/' + p)).status, 200, p);
  assert.equal((await get('/api/card?id=1')).status, 404); assert.equal((await get('/api/constructor')).status, 404); assert.equal((await get('/api/live?id=42382&grader=PSA&grade=10')).status, 503);
  const raw = (p) => new Promise((ok) => require('http').get({ host: '127.0.0.1', port, path: p }, (r) => { r.resume(); ok(r.statusCode); }));
  for (const p of ['/../server.js', '/..%2fserver.js', '/%2e%2e/.env.example', '/..%5cserver.js', '/.env', '/.catalog.json']) assert.equal(await raw(p), 404, p);
});
test('fast enough with a full-size catalog', async () => {
  const groups = Array.from({ length: 200 }, (_, i) => ({ groupId: 10000 + i, name: `Set ${i}`, publishedOn: '2020-01-01T00:00:00' }));
  const syl = ['char', 'pika', 'bul', 'mew', 'zard', 'chu', 'saur', 'two', 'gar', 'lax'];
  const fetch = async (u) => {
    if (u.endsWith('.txt')) return new Response('2026-12-24T20:05:10+0000');
    if (u.endsWith('/85/groups')) return new Response(JSON.stringify({ results: [] }));
    if (u.endsWith('groups')) return new Response(JSON.stringify({ results: groups }));
    const g = Number(/\/3\/(\d+)\//.exec(u)[1]);
    return new Response(JSON.stringify({ results: u.endsWith('prices') ? [] : Array.from({ length: 175 }, (_, i) => P(g * 1000 + i, syl[i % 10] + syl[(i * 7 + g) % 10] + syl[(g + i) % 9] + (i % 3 ? ' ex' : ''), `${i + 1}/175`, 'Rare')) }));
  };
  const c = catalog({ fetch, wait: 0 }); await c.sync(); assert.equal(c.status().cards, 35000);
  let t = performance.now(); c.search('charzard ex'); const a = performance.now() - t; t = performance.now(); c.match({ name: 'chorpikachu', number: '12', total: '175' }); const b = performance.now() - t;
  console.log('search ms', a | 0, 'match ms', b | 0); assert.ok(a < 1000 && b < 1500);
});
test('an interrupted daily refresh is tried again and keeps its old date', async () => {
  const file = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'cat-')), 'c.json');
  await catalog({ fetch: web().fetch, file, wait: 0 }).sync();
  const s = JSON.parse(fs.readFileSync(file)); s.syncedAt = new Date(Date.now() - 48 * 3600e3).toISOString(); s.stamp = '2026-12-22T20:05:10+0000'; fs.writeFileSync(file, JSON.stringify(s));
  const bad = web({ '/3/604/products': 429 }), c = catalog({ fetch: bad.fetch, file, wait: 0 }); await c.sync();
  assert.equal(c.status().state, 'ready'); assert.equal(c.updatedAt(), '2026-12-22T20:05:10.000Z');
  const ok = web(), d = catalog({ fetch: ok.fetch, file, wait: 0 }); await d.sync();
  assert.ok(ok.calls.length > 5); assert.equal(d.updatedAt(), '2026-12-24T20:05:10.000Z');
});
test('card page opens on the printing whose price search shows', async () => {
  const { api } = await make({}, { '/3/1422/prices': { results: [price(800, '1st Edition', 90), price(800, 'Unlimited', 4)] } });
  assert.equal((await api.search('bulbasaur')).cards[0].market, 4); assert.equal((await api.card('800')).printings[0], 'Unlimited');
});
test('a bare number needs the set name too', () => {
  const T = require('../lib/text'), c = { id: '42382', name: 'Charizard', base: 'Charizard', number: '4', setTotal: '102', setName: 'Base Set', setFull: 'Base Set', year: 1999 };
  assert.ok(T.listingMatches('Pokemon Charizard #4 Base Set Holo', c, null)); assert.ok(T.listingMatches('Charizard 4/102 Holo', c, null));
  for (const t of ['Dark Charizard #4 Team Rocket Holo', 'Charizard 4/102 keychain', 'Charizard 4/102 signed']) assert.ok(!T.listingMatches(t, c, null), t);
});
test('graded eBay results follow the printing; raw never uses eBay', async () => {
  const T = require('../lib/text'), c = { id: '1', name: 'Charizard', base: 'Charizard', number: '4', setTotal: '102', setName: 'Base Set (Shadowless)', setFull: 'Base Set (Shadowless)', year: 1999 };
  const g = (ver) => ({ grader: 'PSA', grade: '9', ver }), ok = (t, v, card = c) => T.listingMatches(t, card, g(v));
  assert.ok(ok('1999 Pokemon Base Set 1st Edition Charizard 4/102 PSA 9', 'first')); assert.ok(ok('1999 1st Edition Shadowless Charizard 4/102 PSA 9', 'first'));
  assert.ok(!ok('1999 Shadowless Charizard 4/102 PSA 9', 'first')); assert.ok(ok('1999 Shadowless Charizard 4/102 PSA 9', 'regular')); assert.ok(!ok('1st Edition Shadowless Charizard 4/102 PSA 9', 'regular'));
  const e = { id: '2', name: 'Eevee', base: 'Eevee', number: '125', setTotal: '203', setName: 'Evolving Skies', setFull: 'SWSH07: Evolving Skies', year: 2021 };
  assert.ok(ok('Eevee 125/203 Reverse Holo PSA 9', 'reverse', e)); assert.ok(!ok('Eevee 125/203 PSA 9', 'reverse', e)); assert.ok(!ok('Eevee 125/203 Reverse Holo PSA 9', 'regular', e)); assert.ok(ok('Eevee 125/203 PSA 9', 'any', e));
  assert.match(T.searchText(c, g('first')), /1st Edition PSA 9/); assert.doesNotMatch(T.searchText(c, g('first')), /shadowless/i);
  const S = (title, price_usd) => ({ date: '2026-12-10', price_usd, grader: 'PSA', grade: '9', platform: 'eBay', sale_type: 'auction', title, url: 'https://www.ebay.com/itm/1' });
  const { api, calls } = await make({ COMPSAPI_KEY: 'k' }, { 'pokeinvest.io': { name: 'Bulbasaur', tcgplayer_id: '800', sales: [S('Bulbasaur 10/17 POP Series 1 PSA 9', 20), S('Bulbasaur 10/17 POP Series 1 Reverse Holo PSA 9', 70)] }, 'compsapi.com': { items: [] } });
  assert.equal((await api.graded('800', 'PSA', '9')).average, 20); assert.equal((await api.graded('800', 'PSA', '9', 'Reverse Holofoil')).average, 70); assert.equal((await api.graded('800', 'PSA', '9', 'Normal')).average, 20);
  const n = calls.length; await assert.rejects(api.live('800'), { code: 'BAD_REQUEST' }); await api.card('800'); assert.equal(calls.length, n);
});
test('cards say when a 1st Edition version exists', async () => {
  const { api } = await make({}, { '/3/604/prices': { results: [price(42382, '1st Edition Holofoil', 9000), price(42382, 'Unlimited Holofoil', 700), price(42350, 'Normal', 5)] } });
  const [a] = (await api.match({ name: 'Charizard', number: '4', total: '102' })).cards;
  assert.deepEqual(a.first, { printing: '1st Edition Holofoil', market: 9000 }); assert.equal(a.market, 700); assert.equal((await api.search('pikachu')).cards[0].first, null);
});
