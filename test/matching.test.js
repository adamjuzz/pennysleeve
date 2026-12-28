'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const T = require('../lib/text');
const { Cache } = require('../lib/util');
const live = require('../lib/live');
const sold = require('../lib/sold');
const just = require('../lib/justtcg');

const card = (o) => ({ id: '1', variant: null, setTotal: null, setId: '1', year: null, rarity: null, setFull: o.setName, ...o, name: o.name || o.base + (o.variant ? ` (${o.variant})` : '') });
const PSA10 = { grader: 'PSA', grade: '10' };
const umbreon = card({ id: '246723', base: 'Umbreon VMAX', variant: 'Alternate Art Secret', number: '215', setTotal: '203', setName: 'Evolving Skies', setFull: 'SWSH07: Evolving Skies', year: 2021 });
const zard = card({ id: '42382', base: 'Charizard', number: '4', setTotal: '102', setName: 'Base Set', year: 1999 });
const shadow = card({ ...zard, id: '106999', setName: 'Base Set (Shadowless)', setFull: 'Base Set (Shadowless)' });
const classic = card({ ...zard, id: '250000', setName: 'Celebrations: Classic Collection', setFull: 'Celebrations: Classic Collection', year: 2021 });
const mew = (o) => card({ base: 'Pikachu', number: '25', setTotal: '165', setName: '151', setFull: 'SV: Scarlet & Violet 151', year: 2023, ...o });
const yes = (c, want, ...titles) => { for (const t of titles) assert.equal(T.listingMatches(t, c, want), true, 'should accept: ' + t); };
const no = (c, want, ...titles) => { for (const t of titles) assert.equal(T.listingMatches(t, c, want), false, 'should reject: ' + t); };

test('raw: matches on the base name and ignores benign variant words', () => {
  yes(umbreon, null, 'Umbreon VMAX 215/203 Evolving Skies NM', 'Pokemon Umbreon V-MAX Alt Art Moonbreon 215/203', 'Umbreon VMAX #215 Evolving Skies Secret Rare Near Mint');
  no(umbreon, null, 'Umbreon V 189/203 Evolving Skies', 'Umbreon VMAX 095/203 Evolving Skies', 'Umbreon VMAX TG23/TG30 Brilliant Stars', 'Sylveon VMAX 212/203',
    'Umbreon VMAX 215/203 PSA 10', 'Umbreon VMAX 215/203 PSA Gem Mint', 'Umbreon VMAX 215/203 proxy', 'Umbreon VMAX 215/203 Japanese', 'Umbreon VMAX 215/203 x4', 'Lot of Umbreon VMAX 215/203', 'Umbreon VMAX 215/203 Metal Gold');
  yes({ ...umbreon, base: undefined }, null, 'Umbreon VMAX 215/203');
});
test('graded: exact grader and grade only', () => {
  yes(umbreon, PSA10, 'PSA 10 Umbreon VMAX 215/203 Evolving Skies', '2021 Pokemon Evolving Skies Umbreon VMAX #215 PSA GEM MT 10', 'Umbreon VMAX 215/203 PSA GRADED 10.');
  no(umbreon, PSA10, 'PSA 9 Umbreon VMAX 215/203', 'CGC 10 Umbreon VMAX 215/203', 'Umbreon VMAX 215/203 PSA 10 or BGS 9.5', 'Umbreon VMAX 215/203', 'Umbreon VMAX 215/203 PSA ready');
  yes(umbreon, { grader: 'BGS', grade: '9.5' }, 'BGS 9.5 Umbreon VMAX 215/203');
  no(umbreon, { grader: 'BGS', grade: '9' }, 'BGS 9.5 Umbreon VMAX 215/203');
});
test('name spellings', () => {
  yes(card({ base: "Farfetch'd", number: '27', setTotal: '102', setName: 'Base Set' }), null, 'Farfetch’d 27/102 Base Set', 'Farfetchd 27/102');
  yes(card({ base: 'M Charizard EX', number: '69', setTotal: '106', setName: 'Flashfire' }), null, 'Mega Charizard-EX 69/106 Flashfire');
  yes(card({ base: 'Pikachu & Zekrom GX', number: '33', setTotal: '181', setName: 'Team Up' }), null, 'Pikachu Zekrom GX Tag Team 33/181');
  yes(card({ base: 'Umbreon Star', number: '17', setTotal: '17', setName: 'POP Series 5' }), null, 'Umbreon ★ 17/17 POP Series 5', 'Umbreon Gold Star 17/17');
  yes(card({ base: 'Charizard G LV.X', number: '143', setTotal: '147', setName: 'Supreme Victors' }), null, 'Charizard G Lv X 143/147');
  yes(card({ base: 'Metal Energy', number: '163', setTotal: '172', setName: 'Brilliant Stars' }), null, 'Metal Energy 163/172');
  no(card({ base: 'Metal Energy', number: '163', setTotal: '172', setName: 'Brilliant Stars' }), null, 'Metal Energy lot 163/172');
});
test('reverse holo is rejected, except pattern cards which are reverse holos', () => {
  const p = mew(), ball = mew({ variant: 'Master Ball Pattern' }), poke = mew({ variant: 'Poke Ball Pattern' });
  yes(p, null, 'Pikachu 025/165 Pokemon 151 NM');
  no(p, null, 'Pikachu 025/165 Reverse Holo', 'Pikachu 025/165 Rev Holo 151', 'Pikachu 025/165 Master Ball', 'Pikachu 025/165 Pokeball Reverse', 'Pikachu 025/165 Cosmos Holo');
  yes(ball, null, 'Pikachu 025/165 Master Ball Reverse Holo', 'Pikachu 025/165 Masterball');
  no(ball, null, 'Pikachu 025/165', 'Pikachu 025/165 Poke Ball Reverse Holo');
  yes(poke, null, 'Pikachu 025/165 Poké Ball Reverse Holo', 'Pikachu 025/165 Pokeball Pattern');
  no(poke, null, 'Pikachu 025/165 Master Ball', 'Pikachu 025/165 Reverse Holo');
});
test('a Poke Ball trainer card is not a ball-pattern card', () => {
  const c = card({ base: 'Ultra Ball', number: '196', setTotal: '198', setName: 'Scarlet & Violet' });
  yes(c, null, 'Ultra Ball 196/198'); no(c, null, 'Ultra Ball 196/198 Reverse Holo');
});
test('distinctive versions must be named, and only on the right card', () => {
  const v = (variant) => card({ base: 'Pikachu', number: '58', setTotal: '102', setName: 'Base Set', variant });
  const plain = v(null);
  const cases = { 'Cosmos Holo': 'cosmos holo', 'Prerelease Staff': 'staff prerelease stamp', Prerelease: 'pre-release', 'Red Cheeks': 'red cheeks error', 'Black Dot Error': 'black dot', Misprint: 'misprinted', 'W Stamped Promo': 'W stamp', 'League Promo': 'league stamped',
    Winner: 'winner', CoroCoro: 'coro coro', 'Regional Championships': 'regional championship stamp', 'GameStop Exclusive': 'gamestop stamped' };
  for (const [name, words] of Object.entries(cases)) {
    yes(v(name), null, `Pikachu 58/102 ${words}`);
    no(v(name), null, 'Pikachu 58/102 Base Set NM');
    no(plain, null, `Pikachu 58/102 ${words}`);
  }
  no(v('Prerelease'), null, 'Pikachu 58/102 prerelease STAFF');
  no(v('Cosmos Holo'), null, 'Pikachu 58/102 cosmos holo league stamped');
  yes(plain, null, 'Pikachu 58/102 yellow cheeks Base Set');
});
test('Base Set: shadowless, 1st edition and same-number reprints', () => {
  yes(zard, null, 'Charizard 4/102 Base Set Holo Unlimited 1999', 'Charizard #4 Base Set');
  no(zard, null, 'Charizard 4/102 Shadowless', 'Charizard 4/102 1st Edition', 'Charizard 4/102 1st-Edition', 'Charizard 4/102 First Ed.', 'Charizard 4/102 Celebrations 25th Anniversary', 'Charizard 4/102 Classic Collection',
    'Charizard 4/130 Base Set 2', '2005 World Championships Charizard 4/102', 'Charizard 4/102 Jumbo');
  yes(shadow, null, 'Charizard 4/102 Shadowless Base Set');
  no(shadow, null, 'Charizard 4/102 Base Set', 'Charizard 4/102 1st Edition Shadowless');
  yes(classic, null, 'Charizard 4/102 Celebrations Classic Collection', 'Charizard 4/102 25th Anniversary 2021');
  no(classic, null, 'Charizard 4/102 Base Set 1999');
  no(card({ base: 'Blastoise', number: '2', setTotal: '102', setName: 'Base Set' }), null, 'Blastoise Base Set 2 Holo');
});
test('World Championship deck cards stay in their own set', () => {
  const wc = card({ base: 'Gardevoir', number: '7', setTotal: '100', setName: 'World Championship Decks' });
  yes(wc, null, 'Gardevoir 7/100 2007 World Championships', 'Gardevoir 7/100 World Championship Deck');
  no(wc, null, 'Gardevoir 7/100 Holo');
  no({ ...wc, setName: 'Secret Wonders', setFull: 'Secret Wonders' }, null, 'Gardevoir 7/100 World Champion Deck', 'Gardevoir 7/100 WCD', 'Gardevoir 7/100 2007 Worlds');
});
test('lettered, promo and set-name numbers', () => {
  yes(card({ base: 'Umbreon', number: 'TG13', setTotal: 'TG30', setName: 'Trainer Gallery' }), null, 'Umbreon TG13/TG30', 'Umbreon TG13');
  const xy = card({ base: 'Charizard EX', number: 'XY17', setName: 'XY Promos' });
  yes(xy, null, 'Charizard EX XY17 Promo', 'Charizard-EX XY 17'); no(xy, null, 'Charizard EX XY121 Promo', 'Charizard EX 17');
  const svp = card({ base: 'Pikachu with Grey Felt Hat', number: '85', setName: 'Scarlet & Violet Promo Cards' });
  yes(svp, null, 'Pikachu with Grey Felt Hat SVP085', 'Pikachu with Grey Felt Hat 085');
  const m = mew({ base: 'Mew ex', number: '151' });
  yes(m, null, 'Mew ex 151/165', 'Mew ex #151 Pokemon 151'); no(m, null, 'Mew ex Pokemon 151 SIR', 'Mew ex 205/165 151');
});
test('cards without a number need a real clue', () => {
  const c = card({ base: 'Pikachu', number: null, setName: 'Jungle Promos', variant: 'Snap Contest' });
  yes(c, null, 'Pikachu Snap Contest promo'); no(c, null, 'Pikachu promo holo', 'Pikachu 60/64 Jungle', 'Raichu Snap Contest');
  no(card({ base: 'Pikachu', number: null, setName: 'Miscellaneous Cards & Products' }), null, 'Pikachu card', 'Pikachu Miscellaneous Cards & Products');
});
test('search text uses the printed number', () => {
  const q = live.queryFor;
  assert.equal(q(umbreon, PSA10), 'Umbreon VMAX 215/203 PSA 10');
  assert.equal(q(card({ base: 'Pikachu', number: '53', setTotal: '202', setName: 'Sword & Shield', year: 2020 })), 'Pikachu 053/202');
  assert.equal(q(card({ base: 'Pikachu', number: '5', setTotal: '25', setName: 'Celebrations', year: 2021 })), 'Pikachu 005/025');
  assert.equal(q(zard), 'Charizard 4/102');
  assert.equal(q(shadow), 'Charizard 4/102 shadowless');
  assert.equal(q(classic), 'Charizard 4/102 celebrations');
  assert.equal(q(mew({ variant: 'Master Ball Pattern' })), 'Pikachu 025/165 master ball');
  assert.equal(q(card({ base: 'Charizard', number: 'TG3', setTotal: 'TG30', setName: 'x' })), 'Charizard TG03');
  assert.match(live.searchUrl(zard, null), /_nkw=pokemon\+Charizard\+4%2F102$/);
});

function fake(body) {
  const calls = [];
  return { calls, fetch: async (u) => { calls.push(new URL(u)); const b = typeof body === 'function' ? body(new URL(u)) : body; return { ok: true, status: 200, json: async () => b }; } };
}
const sale = (title, price, day, more) => ({ title, price_usd: price, date: `2026-12-${day}`, url: 'https://www.ebay.com/itm/' + day, platform: 'eBay', grader: 'PSA', grade: '10', sale_type: 'auction', ...more });

test('sold: looks up by product id and filters sales', async () => {
  const f = fake({ name: 'Moonbreon', set_name: 'odd', tcgplayer_id: 246723, sales: [
    sale('Umbreon VMAX 215/203 PSA 10', 1000, '10'), sale('Umbreon VMAX #215 PSA 10', 1100, '12'), sale('Umbreon VMAX 215/203 PSA 9', 1, '13'),
    sale('Umbreon VMAX 215/203 Japanese PSA 10', 1, '14'), sale('Umbreon VMAX 095/203 PSA 10', 1, '15'), sale('Umbreon VMAX 215/203 PSA 10', 1, '16', { url: 'https://example.com/x' })] });
  const r = await sold({ fetch: f.fetch, cache: new Cache() }).graded(umbreon, PSA10);
  assert.equal(f.calls[0].pathname, '/api/sales/246723');
  assert.deepEqual(r.sales.map((s) => s.price), [1100, 1000]);
  assert.equal(r.average, 1050);
  assert.deepEqual(r.history.map((s) => s.price), [1000, 1100]);
});
test('sold: other auction houses are listed but never set the value', async () => {
  const f = fake({ tcgplayer_id: 246723, sales: [sale('Umbreon VMAX #215 PSA 10', 1000, '10'), sale('2021 Pokemon Evolving Skies Umbreon VMAX PSA 10', 9000, '12', { platform: 'Fanatics Collect', url: 'https://www.fanaticscollect.com/x' })] });
  const r = await sold({ fetch: f.fetch, cache: new Cache() }).graded(umbreon, PSA10);
  assert.deepEqual(r.sales.map((s) => [s.price, s.from]), [[9000, 'Fanatics Collect'], [1000, 'eBay']]);
  assert.equal(r.average, 1000);
  assert.deepEqual(r.history.map((s) => s.price), [1000]);
});
test('sold: every grade of the same card, without raw copies or other cards', async () => {
  const f = fake({ tcgplayer_id: 246723, sales: [sale('Umbreon VMAX 215/203 PSA 9', 500, '10', { grade: 'PSA 9' }), sale('Umbreon VMAX 215/203 CGC 9.5', 700, '12', { grader: 'CGC', grade: '9.5' }),
    sale('Umbreon VMAX 215/203', 300, '13', { grader: null, grade: null }), sale('Umbreon VMAX 095/203 PSA 9', 20, '14', { grade: '9' }), sale('Umbreon VMAX 215/203 PSA 8', 20, '14', { grade: '9' })] });
  const r = await sold({ fetch: f.fetch, cache: new Cache() }).grades(umbreon, 'regular');
  assert.deepEqual(r.sales.map((s) => [s.grader, s.grade, s.price]), [['CGC', '9.5', 700], ['PSA', '9', 500]]);
});
test('sold: a busy price service is asked again, but not for ever', async () => {
  let n = 0;
  const run = (bad) => { n = 0; return sold({ cache: new Cache(), fetch: async () => { if (++n <= bad) { if (n % 2) throw new TypeError('Failed to fetch'); return new Response('busy', { status: 504 }); } return new Response(JSON.stringify({ tcgplayer_id: 246723, sales: [sale('Umbreon VMAX 215/203 PSA 10', 100, '10')] })); } }).graded(umbreon, PSA10); };
  assert.equal((await run(2)).count, 1); assert.equal(n, 3);
  await assert.rejects(run(9), { code: 'UPSTREAM' }); assert.equal(n, 3);
});
test('sold: without the same id, name and set must both agree', async () => {
  const run = async (c, top) => (await sold({ fetch: fake({ ...top, sales: [sale(`${c.base} ${c.number}/${c.setTotal} PSA 10`, 50, '10')] }).fetch, cache: new Cache() }).graded(c, PSA10)).count;
  assert.equal(await run(umbreon, { name: 'Umbreon VMAX', set_name: 'Evolving Skies' }), 1);
  assert.equal(await run(umbreon, { name: 'Umbreon VMAX', set_name: 'Sword & Shield Evolving Skies' }), 1);
  assert.equal(await run(umbreon, { name: 'Umbreon VMAX' }), 0);
  assert.equal(await run(umbreon, { name: 'Sylveon VMAX', set_name: 'Evolving Skies' }), 0);
  assert.equal(await run(zard, { name: 'Charizard', set_name: 'Base Set 2' }), 0);
  assert.equal(await run(zard, { name: 'Charizard', set_name: 'Expedition Base Set' }), 0);
});
test('live: cheapest right listing, and no lookup for unprovable cards', async () => {
  const end = new Date(Date.now() + 864e5).toISOString();
  const f = fake((u) => ({ items: u.searchParams.get('format') === 'auction' ? [{ title: 'Charizard 4/102 Base Set', price: 90, ends_at: end, url: 'https://www.ebay.com/itm/1' }]
    : [{ title: 'Charizard 4/102 Celebrations', price: 60, url: 'https://www.ebay.com/itm/2' }, { title: 'Charizard 4/102 Base Set LP', price: 200, shipping: 5, url: 'https://www.ebay.com/itm/3' }] }));
  const l = live({ fetch: f.fetch, cache: new Cache(), compsKey: 'k' });
  const r = await l.get(zard, null, 0);
  assert.equal(r.auctions.length, 1); assert.equal(r.buyNow.total, 205);
  assert.equal(f.calls[0].searchParams.get('q'), 'Charizard 4/102');
  const none = await l.get(card({ id: '9', base: 'Pikachu', number: null, setName: 'Promo Cards' }), null, 0);
  assert.equal(none.buyNow, null); assert.equal(f.calls.length, 2);
});
test('justtcg: one lookup by product id, wrong ids refused, misses remembered', async () => {
  const row = (id) => ({ tcgplayerId: id, name: 'x', variants: [{ condition: 'Near Mint', printing: 'Holofoil', price: 900, lastUpdated: 1766000000 }] });
  const ok = fake({ data: [row('5'), row('246723')] });
  assert.deepEqual((await just({ fetch: ok.fetch, cache: new Cache(), key: 'k' }).prices(umbreon)).prices, [{ printing: 'Holofoil', condition: 'NM', price: 900 }]);
  assert.equal(ok.calls[0].search, '?tcgplayerId=246723');
  const bad = fake({ data: [row('5')] }), j = just({ fetch: bad.fetch, cache: new Cache(), key: 'k' });
  assert.equal(await j.prices(umbreon), null); assert.equal(await j.prices(umbreon), null);
  assert.equal(bad.calls.length, 1);
});
