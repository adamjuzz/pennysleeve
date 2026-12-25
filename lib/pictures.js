'use strict';
// Finds cards by their picture. data/prints.bin holds a fingerprint of every card picture, made ahead of time.
// Cards released later are added here, a few at a time, after the daily card list update.
const fs = require('fs');
const P = require('../public/print');
const decode = require('./vendor/jpeg-decoder');
const { ApiError } = require('./util');
const ROW = 4 + P.SIZE; // card id, then the fingerprint
// TCGplayer's 'Image Coming Soon' picture. Cards that only have that are kept as a row of zeros: known, but never found by picture.
const STAND_IN = new Int8Array(Buffer.from('IiAdFg8N_ggMCQYDIsEOEwUB-AgMCQYDIcEbFwMB-voJCQYDFMEaFQIL_gT6AwYDE8EaFP8C_fjx6QMDIswSFAIB_v4E9P4CIswAFA77-f7o5ecAIsEbFAT-_P7w_f4BIskbFAYIDwTq9vgBIsERFAj1-gDo5uL__8EcFAQCAPIE8P4CI-IGFAoBAf_17gMDI8EOFAP8_vj8AwYDI8EcFAQF__0JCQYEIsEcFAP1-QgMCQYEIyAdFAQIBA4MCQcEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA', 'base64url'));
const standIn = (p) => P.alike(p, STAND_IN) > 0.99 * Math.sqrt(P.alike(p, p) * P.alike(STAND_IN, STAND_IN));
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

function printOf(jpeg) {
  const im = decode(jpeg, { useTArray: true, maxMemoryUsageInMB: 256, maxResolutionInMP: 20 });
  const at = P.fromPixels(im.data, im.width, im.height);
  // Cards printed sideways are pictured lying down. Stand them up, like the card in a photo.
  return P.pack(P.print(im.width > im.height * 1.1 ? (u, v, c) => at(v, 1 - u, c) : at));
}

// base: one file or a list of files made ahead of time. extra: where newly learned ones are kept.
module.exports = function pictures({ fetch, base, extra, wait = 150, atOnce = 8, log = () => {} }) {
  const ids = [], at = new Map(), blank = new Set(); // blank: TCGplayer only has a stand-in picture for these
  let all = new Int8Array(0), used = 0, running = null;
  function add(id, print) {
    if (at.has(id)) return;
    if (print.every((x) => x === 0)) { blank.add(id); return; }
    if ((used + 1) * P.SIZE > all.length) { const n = new Int8Array(Math.max(1024 * P.SIZE, all.length * 1.5 | 0)); n.set(all); all = n; }
    all.set(print, used * P.SIZE); at.set(id, used++); ids.push(id);
  }
  function load(file) {
    let b; try { b = fs.readFileSync(file); } catch { return; }
    for (let o = 0; o + ROW <= b.length; o += ROW) add(String(b.readUInt32LE(o)), new Int8Array(b.buffer, b.byteOffset + o + 4, P.SIZE));
  }
  for (const f of [].concat(base || [])) load(f);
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
    const todo = cards.filter((c) => c.image && !at.has(String(c.id)) && !blank.has(String(c.id)));
    let bad = 0, done = 0, next = 0, stop = false; // a few old cards have no picture; many failures in a row mean a real problem
    async function one(c) {
      try {
        const res = await fetch(c.image, { headers: { 'User-Agent': 'CardValueApp/1.0.0' }, signal: AbortSignal.timeout(20000) });
        if (res.status === 429) { stop = true; return; }
        if (!res.ok) throw new Error(String(res.status));
        let p = printOf(Buffer.from(await res.arrayBuffer()));
        if (standIn(p)) p = new Int8Array(P.SIZE);
        const row = Buffer.alloc(ROW);
        row.writeUInt32LE(Number(c.id)); row.set(new Uint8Array(p.buffer), 4);
        add(String(c.id), p); bad = 0; if (++done % 1000 === 0) log(`  Pictures: ${done.toLocaleString('en-US')} of ${todo.length.toLocaleString('en-US')}`);
        if (extra) await fs.promises.appendFile(extra, row);
      } catch { if (++bad >= 25 + atOnce) stop = true; }
      await sleep(wait);
    }
    await Promise.all(Array.from({ length: atOnce }, async () => { while (!stop && next < todo.length) await one(todo[next++]); }));
    if (done) log(`  Learned the pictures of ${done.toLocaleString('en-US')} new cards, so the scanner knows them.`);
    return done;
  }
  const learn = (cards) => running || (running = doLearn(cards).finally(() => { running = null; }));
  return { look, get, learn, count: () => used };
};
Object.assign(module.exports, { printOf, standIn, ROW });
