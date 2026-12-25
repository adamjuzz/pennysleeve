'use strict';
const test = require('node:test'), assert = require('node:assert/strict');
const { Cache } = require('../lib/util');
test('every sale found is listed with its title and link, not only the last five', async () => {
  const card = { id: '42382', name: 'Charizard', number: '4', setTotal: '102', setName: 'Base Set', setFull: 'Base Set', year: 1999 };
  const sales = Array.from({ length: 23 }, (_, i) => ({ title: 'Charizard 4/102 Base Set PSA 9', price_usd: 1000 + i, date: new Date(Date.now() - i * 864e5).toISOString(), url: 'https://www.ebay.com/itm/' + (1000 + i), platform: 'ebay', grader: 'PSA', grade: '9', sale_type: 'auction' }));
  const fetch = async () => new Response(JSON.stringify({ tcgplayer_id: 42382, name: 'Charizard', set_name: 'Base Set', sales }), { headers: { 'content-type': 'application/json' } });
  const r = await require('../lib/sold')({ fetch, cache: new Cache() }).graded(card, { grader: 'PSA', grade: '9' });
  assert.equal(r.sales.length, 23); assert.ok(r.sales.every((s) => s.title && s.url)); assert.equal(r.average, 1002);
});
