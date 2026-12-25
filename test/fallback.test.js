'use strict';
const test = require('node:test'), assert = require('node:assert/strict');
const { Cache } = require('../lib/util'), VERSIONS = require('../lib/versions');
const service = require('../lib/service');
const json = (x) => new Response(JSON.stringify(x), { headers: { 'content-type': 'application/json' } });
const sum = (median_usd, sales, basis = 'median') => ({ median_usd, sales, basis, newest_sale: { date: '2026-12-01', usd: median_usd } });
function make(card, answers, env = { POKEINVEST_API_KEY: 'k' }) {
  const c = { id: '5', name: 'Mew', number: '1', setTotal: '9', setName: 'Promo', setFull: 'Promo', market: null, details: {}, ...card }, asked = [];
  const fetch = async (u) => {
    const p = new URL(u).pathname.replace('/api/', ''); asked.push(p);
    return p in answers ? answers[p] instanceof Response ? answers[p] : json(answers[p]) : new Response('{}', { status: 404 });
  };
  const catalog = { find: () => c, has: (id) => id === c.id, show: (x) => x, updatedAt: () => null, status: () => ({}) };
  return { api: service({ env, fetch, cache: new Cache(null), catalog }), asked };
}
test('raw: a printing with a price comes first', async () => {
  const { api } = make({ market: 65, prices: { Normal: [null, 50, 75, 100], '1st Edition': [null, 9, 9, 9], Holofoil: [65, 52, 60, 90] } }, {});
  assert.deepEqual((await api.card('5', true)).printings, ['Holofoil', 'Normal', '1st Edition']);
});
test('raw: sales are looked up only when TCGplayer has no price and no listing', async () => {
  const sold = { 'prices/5': { tcgplayer_id: '5', ungraded: sum(12.5, 4) } };
  const listed = make({ prices: { Normal: [null, 50, 75, 100] } }, sold); assert.equal((await listed.api.card('5')).middle, null); assert.equal(listed.asked.length, 0);
  const none = make({ prices: {} }, sold); assert.deepEqual((await none.api.card('5')).middle, { printing: '', price: 12.5, sales: 4, last: false, date: '2026-12-01' });
  const quick = make({ prices: {} }, sold); assert.equal((await quick.api.card('5', true)).middle, null); assert.equal(quick.asked.length, 0);
  const unclear = make({ prices: { Normal: [null, null, null, null], 'Reverse Holofoil': [null, null, null, null] } }, sold); assert.equal((await unclear.api.card('5')).middle, null);
  const other = make({ prices: {} }, { 'prices/5': { tcgplayer_id: '6', ungraded: sum(12.5, 4) } }); assert.equal((await other.api.card('5')).middle, null);
  const full = make({ prices: {} }, { 'prices/5': new Response('{}', { status: 429 }) }); assert.equal((await full.api.card('5')).missed, 'LIMIT');
});
test('collection: listings are kept apart from market prices', async () => {
  const r = await make({ prices: { Normal: [null, 50, 75, 100], Holofoil: [65, 52, 60, 90], Odd: [null, null, 7, 8] } }, {}).api.prices('5');
  assert.deepEqual(r, { prices: { 5: { Holofoil: 65 } }, listings: { 5: { Normal: 50, Odd: 7 } } });
});
const graded = [{ grader: 'PSA', grade: '9', ...sum(30, 4) }, { grader: 'CGC', grade: 'Pristine 10', ...sum(900, 2) }, { grader: 'PSA', grade: '10', ...sum(90, 1, 'last') }];
test('graded: with no eBay sales, the middle for exactly that grader and grade', async () => {
  const a = { 'sales/5': { tcgplayer_id: '5', sales: [] }, 'prices/5': { tcgplayer_id: '5', graded, ungraded: sum(3, 9) } };
  const { api, asked } = make({ prices: { Holofoil: [3] } }, a);
  const r = await api.graded('5', 'PSA', '9'); assert.equal(r.estimate, null); assert.deepEqual(r.middle, { price: 30, sales: 4, last: false, date: '2026-12-01' });
  assert.equal((await api.graded('5', 'PSA', '10')).middle.last, true);
  for (const [g, n] of [['CGC', '10'], ['BGS', '9'], ['PSA', '8']]) assert.equal((await api.graded('5', g, n)).middle, null, g + n);
  assert.equal(asked.filter((x) => x === 'prices/5').length, 1); // one lookup serves every grade
  assert.equal((await make({ prices: { Normal: [3], 'Reverse Holofoil': [5] } }, a).api.graded('5', 'PSA', '9', 'Normal')).middle, null); // which printing sold is unknown
});
test('graded: 1st Edition uses its own entry, never the usual one', async () => {
  const id = Object.keys(VERSIONS.first)[0], pi = 'pi_' + VERSIONS.first[id], prices = { '1st Edition': [300], Unlimited: [100] };
  const usual = { ['prices/' + id]: { tcgplayer_id: id, graded } };
  const own = make({ id, prices }, { ...usual, ['prices/' + pi]: { tcgplayer_id: id, graded: [{ grader: 'PSA', grade: '9', ...sum(800, 3) }] } });
  assert.equal((await own.api.graded(id, 'PSA', '9', '1st Edition')).middle.price, 800);
  assert.equal((await own.api.graded(id, 'PSA', '9', 'Unlimited')).middle.price, 30);
  assert.equal((await make({ prices }, { 'prices/5': { tcgplayer_id: '5', graded } }).api.graded('5', 'PSA', '9', '1st Edition')).middle, null);
});
