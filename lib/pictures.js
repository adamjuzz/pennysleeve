'use strict';
// Finds cards by their picture. data/prints.bin holds a fingerprint of every card picture, made ahead of time.
// Cards released later are added here, a few at a time, after the daily card list update.
const fs = require('fs');
const P = require('../public/print');
const decode = require('./vendor/jpeg-decoder');
const { ApiError } = require('./util');
const ROW = 4 + P.SIZE; // card id, then the fingerprint
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

function printOf(jpeg) {
  const im = decode(jpeg, { useTArray: true, maxMemoryUsageInMB: 256, maxResolutionInMP: 20 });
  const at = P.fromPixels(im.data, im.width, im.height);
  // Cards printed sideways are pictured lying down. Stand them up, like the card in a photo.
  return P.pack(P.print(im.width > im.height * 1.1 ? (u, v, c) => at(v, 1 - u, c) : at));
}

module.exports = function pictures({ fetch, base, extra, wait = 150, log = () => {} }) {
  const ids = [], at = new Map();
  let all = new Int8Array(0), used = 0, running = null;
  function add(id, print) {
    if (at.has(id)) return;
    if ((used + 1) * P.SIZE > all.length) { const n = new Int8Array(Math.max(1024 * P.SIZE, all.length * 1.5 | 0)); n.set(all); all = n; }
    all.set(print, used * P.SIZE); at.set(id, used++); ids.push(id);
  }
  function load(file) {
    let b; try { b = fs.readFileSync(file); } catch { return; }
    for (let o = 0; o + ROW <= b.length; o += ROW) add(String(b.readUInt32LE(o)), new Int8Array(b.buffer, b.byteOffset + o + 4, P.SIZE));
  }
  if (base) load(base);
  if (extra) load(extra);

  // The closest cards to one fingerprint.
  function closest(q, n) {
    const best = []; let floor = -Infinity;
    for (let r = 0, o = 0; r < used; r++, o += P.SIZE) {
      let t = 0;
      for (let i = 0; i < P.SIZE; i++) t += all[o + i] * q[i];
      if (t <= floor) continue;
      let k = best.length; while (k && best[k - 1][1] < t) k--;
      best.splice(k, 0, [ids[r], t]);
      if (best.length > n) best.pop();
      if (best.length === n) floor = best[n - 1][1];
    }
    return best.map(([id, t]) => ({ id, score: Math.round(t / P.SCALE / P.SCALE * 1e4) / 1e4 }));
  }
  function look(text, n) {
    const b = Buffer.from(String(text || ''), 'base64url'), out = [];
    if (!b.length || b.length % P.SIZE || b.length > 40 * P.SIZE) throw new ApiError('BAD_REQUEST', 'That photo could not be compared.');
    for (let o = 0; o < b.length; o += P.SIZE) out.push(closest(new Int8Array(b.buffer, b.byteOffset + o, P.SIZE), n));
    return out;
  }
  const get = (id) => { const r = at.get(String(id)); return r === undefined ? null : Buffer.from(all.buffer, all.byteOffset + r * P.SIZE, P.SIZE).toString('base64url'); };

  // cards: [{ id, image }]. Pictures not seen yet are fetched slowly in the background.
  async function doLearn(cards) {
    const todo = cards.filter((c) => c.image && !at.has(String(c.id)));
    let bad = 0, done = 0; // a few old cards have no picture; many failures in a row mean a real problem
    for (const c of todo) {
      try {
        const res = await fetch(c.image, { headers: { 'User-Agent': 'CardValueApp/1.0.0' }, signal: AbortSignal.timeout(20000) });
        if (res.status === 429) break;
        if (!res.ok) throw new Error(String(res.status));
        const p = printOf(Buffer.from(await res.arrayBuffer())), row = Buffer.alloc(ROW);
        row.writeUInt32LE(Number(c.id)); row.set(new Uint8Array(p.buffer), 4);
        add(String(c.id), p); done++; bad = 0;
        if (extra) await fs.promises.appendFile(extra, row);
      } catch { if (++bad >= 25) break; }
      await sleep(wait);
    }
    if (done) log(`  Learned the pictures of ${done.toLocaleString('en-US')} new cards, so the scanner knows them.`);
    return done;
  }
  const learn = (cards) => running || (running = doLearn(cards).finally(() => { running = null; }));
  return { look, get, learn, count: () => used };
};
Object.assign(module.exports, { printOf, ROW });
