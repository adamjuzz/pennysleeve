/* Phone version: does on the phone what server.js does on a computer. Loaded before scanner.js and app.js. */
(function () {
  'use strict';
  var P = window.CardPrint, need = window.CardParts, ApiError = need('./util').ApiError;
  var state = { state: 'loading', setsDone: 0, setsTotal: 0 }, info = {}, cards = null, art = null;

  async function load(file, step) {
    for (var n = 0; ; n++) try {
      var r = await fetch(file);
      if (!r.ok) throw new Error(file);
      if (!step || !r.body) return await r.arrayBuffer();
      var parts = [], got = 0, rd = r.body.getReader();
      for (;;) { var c = await rd.read(); if (c.done) break; parts.push(c.value); got += c.value.length; step(got); }
      var all = new Uint8Array(got), at = 0; parts.forEach(function (p) { all.set(p, at); at += p.length; });
      return all.buffer;
    } catch (e) { if (n > 1) throw e; await new Promise(function (go) { setTimeout(go, 800 * (n + 1)); }); }
  }
  function text(b) { return new TextDecoder().decode(b); }
  function start() {
    state.state = 'loading';
    cards = Promise.all([load('info.json').then(function (b) { info = JSON.parse(text(b))[0]; return b; }).then(function () { return load('cards.json'); })]).then(function (r) {
      need.file = JSON.stringify({ v: need('./catalog').VERSION, stamp: info.updated, syncedAt: info.updated, sets: JSON.parse(text(r[0])) });
      var c = need('./catalog')({ file: 'cards', fetch: null });
      need.file = null; state = { state: 'ready' };
      setTimeout(function () { dispatchEvent(new Event('cardsready')); }, 0);
      return c;
    });
    cards.catch(function () { state = { state: 'error', message: 'The card list didn’t load. Check your internet.' }; cards = null; });
    return cards;
  }
  start();
  function ready() { return cards || start(); }

  /* ---------- finding pictures ---------- */
  function prints() {
    return art || (art = load('prints.bin').then(function (b) {
      var row = 4 + P.SIZE, n = b.byteLength / row | 0, v = new DataView(b), ids = [], all = new Int8Array(n * P.SIZE);
      for (var i = 0; i < n; i++) { ids.push(String(v.getUint32(i * row, true))); all.set(new Int8Array(b, i * row + 4, P.SIZE), i * P.SIZE); }
      return { ids: ids, all: all };
    }).catch(function (e) { art = null; throw e; }));
  }
  function closest(a, q, n) {
    var best = [], floor = -Infinity, all = a.all, S = P.SIZE;
    for (var r = 0, o = 0; r < a.ids.length; r++, o += S) {
      var t = 0;
      for (var i = 0; i < S; i++) t += all[o + i] * q[i];
      if (t <= floor) continue;
      var k = best.length; while (k && best[k - 1].t < t) k--;
      best.splice(k, 0, { r: r, t: t });
      if (best.length > n) best.pop();
      if (best.length === n) floor = best[n - 1].t;
    }
    return best;
  }
  async function look(list) {
    var a = await prints(), c = await ready(), out = [];
    for (var i = 0; i < list.length; i++) {
      var best = closest(a, P.pack(list[i]), 60).filter(function (b) { return c.scannable(a.ids[b.r]); }).slice(0, 40);
      var f = null;
      if (best.length) { var s = String.fromCharCode.apply(null, new Uint8Array(a.all.buffer, best[0].r * P.SIZE, P.SIZE)); f = btoa(s); }
      out.push({ near: best.map(function (b) { return { id: a.ids[b.r], score: Math.round(b.t / P.SCALE / P.SCALE * 1e4) / 1e4 }; }), print: f });
      if (i % 6 === 5) await new Promise(function (go) { setTimeout(go, 0); });
    }
    return out;
  }

  /* ---------- what the app asks for ---------- */
  var KEY = 'pennysleeve.v3.key', PRICES = 'pennysleeve.v3.prices', service = null;
  function read(k) { try { return localStorage.getItem(k) || ''; } catch (e) { return ''; } }
  function write(k, v) { try { localStorage.setItem(k, v); return true; } catch (e) { return false; } }
  // Prices already looked up are kept on the phone for a day, to save free lookups.
  need.fs = {
    readFileSync: function (f) { if (f === PRICES) return read(PRICES); if (!need.file) throw new Error('none'); return need.file; },
    writeFile: function (f, text) { if (!write(f, text)) try { localStorage.removeItem(f); } catch (e) { /* not kept */ } }
  };
  function send(url, o) {
    var headers = Object.assign({}, o && o.headers);
    delete headers['User-Agent']; // the browser sends its own
    return fetch(url, Object.assign({}, o, { headers: headers, referrerPolicy: 'no-referrer' }));
  }
  function serviceFor(c) {
    if (!service) service = need('./service')({ env: { POKEINVEST_API_KEY: read(KEY) }, fetch: send, cache: new (need('./util').Cache)(PRICES, 40), catalog: c, pictures: null });
    return service;
  }
  var extra = {};
  function details(set, id) {
    extra[set] = extra[set] || load('details/' + set + '.json').then(function (b) { return new Map(JSON.parse(text(b))); }).catch(function () { delete extra[set]; return new Map(); });
    return extra[set].then(function (m) { return m.get(Number(id)) || {}; });
  }
  async function api(path, p) {
    if (path === 'status') return { demo: false, sources: { prices: true, ebay: false }, conditionPrices: false, catalog: Object.assign({}, state) };
    if (path === 'live') throw new ApiError('NO_KEY', 'eBay listings aren’t set up yet.');
    if (path === 'graded' && !read(KEY)) throw new ApiError('NO_KEY', 'Add your free key in Settings.');
    var c;
    try { c = await ready(); } catch (e) { throw new ApiError('UPSTREAM', 'The card list didn’t load. Check your internet and try again.'); }
    var s = serviceFor(c);
    if (path === 'search') return s.search(p.q, p.offset);
    if (path === 'match') return s.match(p);
    if (path === 'sets') return s.sets();
    if (path === 'set') return s.set(p.id, p.sort, p.offset);
    if (path === 'prices') return s.prices(p.ids);
    if (path === 'graded') return s.graded(p.id, p.grader, p.grade, p.printing);
    if (path === 'card') {
      if (p.quick) return s.card(p.id, true);
      var both = await Promise.all([s.card(p.id), details(c.find(String(p.id)).setId, p.id)]);
      return Object.assign({}, both[0], { details: both[1] });
    }
    throw new ApiError('NOT_FOUND', 'Not found.');
  }

  /* ---------- settings ---------- */
  // Returns what is wrong with the key, or '' after saving it.
  async function tryKey(key) {
    if (!/^[\x21-\x7e]{8,200}$/.test(key)) return 'That doesn’t look like a key.';
    try {
      var r = await send('https://www.pokeinvest.io/api/prices/42382', { headers: { 'X-API-Key': key } });
      if (r.status === 401 || r.status === 403) return 'PokeInvest didn’t accept that key.';
      if (!r.ok && r.status !== 429) return 'PokeInvest had a problem. Try again later.';
    } catch (e) { return 'Couldn’t reach PokeInvest. Check your internet.'; }
    if (!write(KEY, key)) return 'This phone wouldn’t save the key. Turn off Private Browsing and try again.';
    service = null;
    return '';
  }
  function backup(data) {
    var file = new File([JSON.stringify(data)], 'pennysleeve-collection.json', { type: 'application/json' });
    if (navigator.canShare && navigator.canShare({ files: [file] })) { navigator.share({ files: [file] }).catch(function () { /* closed */ }); return; }
    var a = document.createElement('a'); a.href = URL.createObjectURL(file); a.download = file.name; a.click();
    setTimeout(function () { URL.revokeObjectURL(a.href); }, 60000);
  }
  if (navigator.storage && navigator.storage.persist) navigator.storage.persist().catch(function () { /* the browser decides */ });
  ready().then(prints).catch(function () { /* loads when first needed */ }); // so the first scan is quick

  window.CardData = { api: api, look: look, tryKey: tryKey, hasKey: function () { return !!read(KEY); }, backup: backup };
})();
