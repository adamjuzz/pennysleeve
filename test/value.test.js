'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const { estimate } = require('../lib/estimate');
const { details } = require('../lib/details');
const NOW = Date.parse('2026-12-25T00:00:00Z');
const at = (days, price) => ({ price, date: new Date(NOW - days * 864e5).toISOString() });
const run = (rows) => estimate(rows.map((r) => at(...r)), NOW);
const near = (a, b, pct) => assert.ok(Math.abs(a / b - 1) < pct, `${a} is not near ${b}`);

test('estimate: steady recent sales are high confidence', () => {
  const r = run([[1, 100], [4, 104], [9, 98], [15, 101], [22, 97], [30, 103], [41, 100]]);
  near(r.price, 100, 0.03); assert.equal(r.level, 'high'); assert.equal(r.ignored, 0); assert.ok(r.low < 97 && r.high > 104);
});
test('estimate: weird high and low sales are left out, wherever they fall', () => {
  for (const bad of [5, 40, 260, 1500]) for (let i = 0; i < 8; i++) {
    const rows = [100, 104, 98, 101, 97, 103, 99, 102]; rows[i] = bad;
    const r = run(rows.map((p, k) => [k * 5, p]));
    assert.equal(r.ignored, 1, `${bad} at ${i}`); near(r.price, 100, 0.04);
  }
});
test('estimate: a real rise or drop is followed, not thrown away', () => {
  const up = run([[1, 200], [3, 195], [6, 205], [8, 198], [60, 100], [70, 102], [80, 98], [90, 101]]);
  assert.equal(up.ignored, 0); assert.ok(up.price > 155, String(up.price)); assert.notEqual(up.level, 'high');
  const slide = run(Array.from({ length: 12 }, (_, i) => [i * 10, 100 * 1.08 ** i])); assert.equal(slide.ignored, 0); assert.ok(slide.price < 150);
});
test('estimate: few, old or scattered sales are low confidence', () => {
  assert.equal(run([]), null);
  const one = run([[3, 50]]); assert.equal(one.price, 50); assert.equal(one.level, 'low'); assert.equal(one.low, null);
  assert.equal(run([[1, 50], [2, 52]]).level, 'low');
  assert.equal(run([[200, 50], [210, 51], [220, 52], [230, 50]]).level, 'low');
  assert.equal(run([[1, 50], [2, 120], [3, 60], [4, 180], [5, 45], [6, 140]]).level, 'low');
  assert.equal(run([[10, 50], [30, 52], [50, 49]]).level, 'medium');
});
test('details: attacks, types and text, with HTML removed', () => {
  const d = details([{ name: 'HP', value: '120' }, { name: 'Attack 2', value: '[C] Tap (10x)' }, { name: 'Attack 1', value: '[RRRR] Fire Spin (100)\r\n<br>Discard 2 Energy cards &amp; <em>rest</em>.' },
    { name: 'Weakness', value: 'Wx2' }, { name: 'Resistance', value: 'None' }, { name: 'RetreatCost', value: '3' }, { name: 'CardText', value: '<strong>Pokemon Power</strong><br>a &lt; b' }]);
  assert.deepEqual(d, { hp: '120', text: 'Pokemon Power\na < b', attacks: [{ name: 'Fire Spin', cost: '4 Fire', damage: '100', text: 'Discard 2 Energy cards & rest.' }, { name: 'Tap', cost: 'Colorless', damage: '10×', text: '' }], weakness: 'Water ×2', retreat: '3' });
  assert.deepEqual(details(undefined), {});
});
