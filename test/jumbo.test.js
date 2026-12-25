'use strict';
const test = require('node:test'), assert = require('node:assert/strict'), fs = require('fs'), os = require('os'), path = require('path');
const catalog = require('../lib/catalog');
test('a scan never answers with a jumbo card', () => {
  const file = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'jumbo-')), 'c.json');
  const card = (i) => ({ i, n: 'Charizard', u: '4/102', r: 'Holo Rare', g: null, l: null, p: { Holofoil: [100, 90, 100, 120] } });
  fs.writeFileSync(file, JSON.stringify({ v: catalog.VERSION, stamp: '2026-12-01T00:00:00Z', syncedAt: '2026-12-01T00:00:00Z', sets: [
    { id: 1528, name: 'Jumbo Cards', abbr: 'JUM', date: '2000-01-01', cards: [card(11)] }, { id: 604, name: 'Base Set', abbr: 'BS', date: '1999-01-09', cards: [card(22)] }] }));
  const c = catalog({ file, fetch: null });
  assert.deepEqual(c.match({ name: 'Charizard', number: '4', total: '102', near: '11:0.99,22:0.9' }).cards.map((x) => x.id), ['22']);
  assert.equal(c.scannable('11'), false); assert.equal(c.scannable('22'), true); assert.equal(c.has('11'), true);
});
