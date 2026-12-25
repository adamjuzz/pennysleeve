'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs'), os = require('os'), path = require('path');
const P = require('../public/print');
const pictures = require('../lib/pictures');

// Made-up "cards": smooth colour patterns, different for each seed.
const art = (seed) => (u, v, c) => { for (let n = 0; n < 3; n++) c[n] = 120 + 60 * Math.sin(seed * (n + 1) + u * (5 + seed % 4)) + 50 * Math.cos(seed * 2.3 + v * (7 + n + seed % 3)); };
const changed = (f, how) => (u, v, c) => { f(u, v, c); how(c, u, v); };
const alike = (a, b) => P.alike(P.print(a), P.print(b));

test('fingerprint: dark, tinted, unevenly lit photos still match; other cards do not', () => {
  const a = art(3);
  assert.ok(alike(a, a) > 0.999);
  assert.ok(alike(a, changed(a, (c) => { c[0] *= 0.25; c[1] *= 0.3; c[2] *= 0.38; })) > 0.93);
  assert.ok(alike(a, changed(a, (c, u) => { for (let n = 0; n < 3; n++) c[n] *= 0.75 + 0.5 * u; })) > 0.9);
  for (const s of [5, 8, 11, 14]) assert.ok(alike(a, art(s)) < 0.6, String(s));
});
test('pictures: finds the closest, learns new ones once, remembers them', async () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'pic-')), extra = path.join(dir, 'new.bin'); let calls = 0;
  const jpg = (id) => fs.readFileSync(path.join(__dirname, 'pics', id + '.jpg'));
  const fetch = async (u) => { calls++; const id = /(\d+)_200w/.exec(u)[1]; return id === '9' ? new Response('', { status: 403 }) : new Response(jpg(id)); };
  const cards = ['517045', '246723', '9'].map((id) => ({ id, image: `https://x/${id}_200w.jpg` })).concat({ id: '10', image: null });
  const p = pictures({ fetch, extra, wait: 0 });
  assert.equal(await p.learn(cards), 2); assert.equal(p.count(), 2); assert.equal(calls, 3);
  const again = pictures({ fetch, extra, wait: 0 }); assert.equal(again.count(), 2);
  const q = Buffer.from(pictures.printOf(jpg('246723')).buffer).toString('base64url');
  const [near] = again.look(q, 5); assert.equal(near[0].id, '246723'); assert.ok(near[0].score > 0.97); assert.ok(near[1].score < 0.6);
  assert.equal(again.get('246723'), q); assert.equal(again.get('1'), null);
  assert.throws(() => again.look('abc', 5), { code: 'BAD_REQUEST' }); assert.throws(() => again.look('', 5), { code: 'BAD_REQUEST' });
});
