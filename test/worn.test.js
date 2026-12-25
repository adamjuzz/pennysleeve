'use strict';
const test = require('node:test'), assert = require('node:assert/strict');
const { Cache } = require('../lib/util'), worn = require('../lib/worn');
const answer = (by) => async () => new Response(JSON.stringify({ tcgplayer_id: '5', ungraded: { by_condition: by } }), { headers: { 'content-type': 'application/json' } });
const run = (prices, by) => worn({ fetch: answer(by), cache: new Cache(), key: 'k' }).prices({ id: '5', prices });
const row = (median_usd, sales = 9) => ({ median_usd, sales });
test('real prices by condition: only where the printing is clear, enough sales, and worse is never dearer', async () => {
  const by = { near_mint: row(90), lightly_played: row(60), moderately_played: row(70), heavily_played: row(20) };
  assert.deepEqual((await run({ Holofoil: [100] }, by)).map((x) => [x.condition, x.price]), [['LP', 60], ['HP', 20]]);
  assert.deepEqual((await run({ '1st Edition': [300], Unlimited: [100] }, by)).map((x) => x.printing), ['Unlimited', 'Unlimited']);
  assert.deepEqual(await run({ Normal: [100], 'Reverse Holofoil': [120] }, by), []);
  assert.deepEqual(await run({ Holofoil: [100] }, { lightly_played: row(60, 2) }), []);
  assert.equal(worn({ fetch: null, cache: null, key: '' }), null);
});
