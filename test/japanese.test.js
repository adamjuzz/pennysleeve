'use strict';
const test = require('node:test'), assert = require('node:assert/strict');
const fs = require('fs'), os = require('os'), path = require('path');
const catalog = require('../lib/catalog'), pictures = require('../lib/pictures');
const { Cache } = require('../lib/util'), { listingMatches, searchText, printedNumber, titleOk } = require('../lib/text');
const P = (id, name, number, rarity, extra) => ({ productId: id, name, imageUrl: `https://tcgplayer-cdn.tcgplayer.com/product/${id}_200w.jpg`, imageCount: 1, url: `https://www.tcgplayer.com/product/${id}/x`,
  extendedData: [number && { name: 'Number', value: number }, rarity && { name: 'Rarity', value: rarity }].filter(Boolean), ...extra });
const G = { 3: [{ groupId: 23237, name: 'SV: Scarlet & Violet 151', abbreviation: 'MEW', publishedOn: '2023-09-22T00:00:00' }],
  85: [{ groupId: 23599, name: 'SV2a: Pokemon Card 151', abbreviation: 'SV2a', publishedOn: '2023-06-16T00:00:00' }, { groupId: 24423, name: 'M-P Promotional Cards', abbreviation: 'M-P', publishedOn: '2025-08-08T00:00:00' },
    { groupId: 23721, name: 'Expansion Pack', abbreviation: '', publishedOn: '1996-10-20T00:00:00' }, { groupId: 24200, name: 'World Hobby Fair', abbreviation: '', publishedOn: '2026-12-24T00:00:00' }] };
const CARDS = { 23237: [P(517045, 'Charizard ex - 199/165', '199/165', 'Special Illustration Rare')],
  23599: [P(566544, 'Charizard ex - 201/165', '201/165', 'Special Art Rare'), P(566200, 'Pikachu', '025/165', 'Common'), P(566201, 'Pikachu (Master Ball Pattern)', '025/165', 'Common'), P(565242, 'Pokemon Card 151 Booster Pack')],
  24423: [P(649575, 'Chikorita - 001/M-P (GYM)', '001/M-P', 'Promo'), P(737908, 'Victory Symbol', 'M-P', 'Promo')], 23721: [P(575604, 'Charizard', null, 'Holo Rare')], 24200: [P(617299, 'Kangaskhan (Jumbo)', null, 'Promo')] };
function web(broken = () => false) {
  const calls = []; let now = 0, most = 0;
  const fetch = async (u) => {
    calls.push(u); most = Math.max(most, ++now); await new Promise((r) => setTimeout(r, 1)); now--;
    if (broken(u)) return new Response('', { status: 429 });
    if (u.endsWith('.txt')) return new Response('2026-12-24T20:05:10+0000');
    const g = /\/(3|85)\/groups$/.exec(u), m = /\/(3|85)\/(\d+)\/(products|prices)$/.exec(u);
    if (m) assert.ok(G[m[1]].some((x) => x.groupId === Number(m[2])));
    return new Response(JSON.stringify({ results: g ? G[g[1]] : m[3] === 'prices' ? CARDS[m[2]].map((c) => ({ productId: c.productId, subTypeName: 'Holofoil', marketPrice: 5 })) : CARDS[m[2]] }));
  };
  return { fetch, calls, most: () => most };
}
async function make() { const c = catalog({ fetch: web().fetch, wait: 0 }); await c.sync(); return c; }
const ids = (r) => r.cards.map((c) => c.id);

test('Japanese cards: language, set name, code, number', async () => {
  const c = await make(), z = c.show(c.find('566544'));
  assert.deepEqual([z.name, z.number, z.setTotal, z.setName, z.lang, z.code, z.year], ['Charizard ex', '201', '165', 'Pokemon Card 151 (Japanese)', 'jp', 'SV2a', 2023]);
  const en = c.show(c.find('517045')); assert.deepEqual([en.lang, en.code, en.setName], ['en', 'MEW', 'Scarlet & Violet 151']);
  const p = c.show(c.find('649575')); assert.deepEqual([p.name, p.number, p.setTotal], ['Chikorita (GYM)', '1', 'M-P']);
  assert.equal(c.find('737908').number, null); assert.equal(c.has('565242'), false); assert.equal(c.scannable('617299'), false); assert.equal(c.find('617299').year, null);
  assert.deepEqual(c.sets().sets.map((s) => [s.id, s.lang]), [['23237', 'en'], ['24423', 'jp'], ['23599', 'jp'], ['23721', 'jp'], ['24200', 'jp']]);
});
test('search: English first, "japanese", "jp" and set codes find the Japanese ones', async () => {
  const c = await make();
  assert.deepEqual(ids(c.search('charizard ex')).slice(0, 2), ['517045', '566544']);
  assert.deepEqual(ids(c.search('japanese charizard ex')).slice(0, 1), ['566544']); assert.deepEqual(ids(c.search('charizard ex jp')).slice(0, 1), ['566544']);
  assert.equal(c.search('sv2a').total, 3); assert.deepEqual(ids(c.search('charizard ex 201/165')), ['566544']);
});
test('sync: a few requests at once; a list without Japanese cards only fetches those; an interrupted one goes on', async () => {
  const file = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'jp-')), 'c.json');
  const a = web(); await catalog({ fetch: a.fetch, file, wait: 0 }).sync(); assert.ok(a.most() > 1 && a.most() <= 3, String(a.most()));
  const s = JSON.parse(fs.readFileSync(file)); assert.equal(s.both, true); assert.deepEqual(s.sets.map((x) => x.id), [23237, 24423, 23599, 23721, 24200].sort((x, y) => s.sets.findIndex((q) => q.id === x) - s.sets.findIndex((q) => q.id === y)));
  delete s.both; s.sets = s.sets.filter((x) => x.lang !== 'jp'); fs.writeFileSync(file, JSON.stringify(s));
  const b = web((u) => u.includes('/85/23721/')), half = catalog({ fetch: b.fetch, file, wait: 0 }); await half.sync();
  assert.equal(half.status().state, 'ready'); assert.ok(!b.calls.some((u) => u.includes('/3/23237')));
  const d = web(), done = catalog({ fetch: d.fetch, file, wait: 0 }); await done.sync();
  assert.equal(done.status().cards, 8); assert.ok(d.calls.length < b.calls.length + 3); assert.equal(JSON.parse(fs.readFileSync(file)).both, true);
});
test('adding the Japanese list later (phone)', async () => {
  const file = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'jp-')), 'c.json');
  await catalog({ fetch: web().fetch, file, wait: 0 }).sync();
  const s = JSON.parse(fs.readFileSync(file)), jp = s.sets.filter((x) => x.lang === 'jp'); s.sets = s.sets.filter((x) => x.lang !== 'jp'); fs.writeFileSync(file, JSON.stringify(s));
  const c = catalog({ fetch: null, file }); assert.equal(c.has('566544'), false); assert.equal(c.hasSet('23599'), false);
  await c.add(jp); await c.add(jp);
  assert.equal(c.status().cards, 8); assert.ok(c.has('566544') && c.hasSet('23599')); assert.equal(c.set('23599').set.lang, 'jp'); assert.equal(ids(c.match({ name: 'Charizard ex', number: '201', total: '165' }))[0], '566544');
});
test('listings: Japanese cards need a Japanese title, English cards refuse one', async () => {
  const c = await make(), jp = c.find('566544'), en = c.find('517045'), ten = { grader: 'PSA', grade: '10' };
  for (const t of ['Charizard ex 201/165 SAR Pokemon 151 Japanese PSA 10', 'Charizard ex 201/165 sv2a PSA 10', '2023 Pokemon Japanese SV2a 151 Charizard ex #201 PSA 10', 'リザードン Charizard ex 201/165 PSA 10']) assert.ok(listingMatches(t, jp, ten), t);
  for (const t of ['Charizard ex 201/165 PSA 10', 'Charizard ex 201/165 Korean 151 PSA 10', 'Charizard ex 201/165 sv2a Chinese PSA 10', 'Charizard ex 185/165 Japanese PSA 10', 'Charizard ex 201/165 Japanese PSA 9', 'Charizard ex Japanese #201 Obsidian PSA 10']) assert.ok(!listingMatches(t, jp, ten), t);
  assert.ok(listingMatches('Charizard ex 199/165 Pokemon 151 PSA 10', en, ten)); assert.ok(!listingMatches('Charizard ex 199/165 Pokemon 151 Japanese PSA 10', en, ten));
  const plain = c.find('566200'), ball = c.find('566201');
  assert.ok(listingMatches('Pikachu 025/165 Japanese 151 PSA 10', plain, ten)); assert.ok(!listingMatches('Pikachu 025/165 Master Ball Japanese 151 PSA 10', plain, ten));
  assert.ok(listingMatches('Pikachu 025/165 Master Ball Reverse Holo Japanese PSA 10', ball, ten)); assert.ok(!listingMatches('Pikachu 025/165 Japanese PSA 10', ball, ten));
  const old = c.find('575604'); assert.ok(listingMatches('1996 Pokemon Japanese Base Set Charizard Holo PSA 10', old, ten)); assert.ok(!titleOk('1996 Japanese Charizard No Rarity PSA 10', old));
});
test('eBay search text says Japanese', async () => {
  const c = await make();
  assert.equal(searchText(c.find('566544'), { grader: 'PSA', grade: '10' }), 'Charizard ex Japanese 201/165 PSA 10');
  assert.equal(searchText(c.find('575604')), 'Charizard Japanese Base Set'); assert.equal(printedNumber(c.find('649575')), '001/M-P');
  assert.equal(searchText(c.find('517045')), 'Charizard ex 199/165');
});
test('sold prices work for Japanese cards, with and without a number', async () => {
  const c = await make();
  const run = (id, titles) => require('../lib/sold')({ cache: new Cache(null), fetch: async () => new Response(JSON.stringify({ tcgplayer_id: id, sales: titles.map((title, i) => ({ title, price_usd: 100, date: new Date(Date.now() - i * 864e5).toISOString(), platform: 'eBay', grader: 'PSA', grade: '10' })) })) }).graded(c.find(id), { grader: 'PSA', grade: '10', ver: 'regular' });
  assert.equal((await run('566544', ['2023 Pokemon Charizard EX #201 Pokemon Japanese Scarlet & Violet 151 PSA 10', 'Charizard ex 199/165 Pokemon 151 PSA 10'])).count, 1);
  assert.equal((await run('575604', ['1996 POKEMON BASE SET JAPANESE #6 CHARIZARD-HOLO PSA 10 #6', 'Charizard 4/102 Japanese PSA 10', 'Blastoise Japanese PSA 10'])).count, 1);
});
test('pictures: several at once, and TCGplayer\'s "coming soon" picture is never a match nor fetched again', async () => {
  const file = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'jp-')), 'p.bin'), jpg = (n) => fs.readFileSync(path.join(__dirname, 'pics', n + '.jpg')); let calls = 0;
  const fetch = async (u) => { calls++; return new Response(jpg(/\/(\w+)$/.exec(u)[1])); };
  const cards = [{ id: '1', image: 'x/517045' }, { id: '2', image: 'x/coming' }, { id: '3', image: 'x/246723' }];
  const a = pictures({ fetch, extra: file, wait: 0 }); await a.learn(cards); assert.equal(a.count(), 2); assert.equal(a.get('2'), null);
  const b = pictures({ fetch, base: [file], wait: 0 }); await b.learn(cards); assert.equal(b.count(), 2); assert.equal(calls, 3);
});
