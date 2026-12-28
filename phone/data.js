/* Phone version: does on the phone what server.js does on a computer. Loaded before scanner.js and app.js. */
(function () {
  'use strict';
  var P = window.CardPrint, need = window.CardParts, ApiError = need('./util').ApiError;
  var state = { state: 'loading', setsDone: 0, setsTotal: 0 }, info = {}, cards = null, art = null, extraArt = null;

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
  function later(ms) { return new Promise(function (go) { setTimeout(go, ms); }); }
  function text(b) { return new TextDecoder().decode(b); }
  // info.json says which card list and pictures are newest; the rest is kept on the phone until it changes (sw.js).
  var told = null;
  function news() { return told || (told = load('info.json').then(function (b) { info = JSON.parse(text(b))[0]; }, function (e) { told = null; throw e; })); }
  function stamp(v) { return v ? '?v=' + v : ''; }
  function start() {
    state.state = 'loading';
    cards = Promise.all([news().then(function () { return load('cards.json' + stamp(info.cards)); })]).then(function (r) {
      need.file = JSON.stringify({ v: need('./catalog').VERSION, stamp: info.updated, syncedAt: info.updated, sets: JSON.parse(text(r[0])) });
      var c = need('./catalog')({ file: 'cards', fetch: null });
      need.file = null; state = { state: 'ready' };
      setTimeout(function () { dispatchEvent(new Event('cardsready')); }, 0);
      return c;
    });
    cards.catch(function () { state = { state: 'error', message: 'The card list didn’t load. Check your internet.' }; cards = null; });
    return cards;
  }
  /* ---------- things that must not get lost ---------- */
  // Safari and the Home Screen icon don't share localStorage, and a phone short of room can empty it.
  // So the key is also kept in CacheStorage (which both can see; sw.js leaves this box alone) and IndexedDB,
  // and the collection is copied to IndexedDB. Whatever is newest wins.
  var KEY = 'pennysleeve.v3.key', BOX = 'ps-settings', SLOT = new URL('ps-saved-key', location.href.split(/[?#]/)[0]).href;
  var PRE = 'pennysleeve.v3.', KEPT = ['owned', 'worth', 'recents', 'scans', 'watch'], atStart = {}, copied = false, held = '', fromLink = false;
  function read(k) { try { return localStorage.getItem(k) || ''; } catch (e) { return ''; } }
  function write(k, v) { try { localStorage.setItem(k, v); return true; } catch (e) { return false; } }
  function soon(p) { return Promise.race([p, new Promise(function (go) { setTimeout(go, 1500); })]).catch(function () { /* nothing there */ }); }
  var opened = null;
  function db() {
    return opened || (opened = new Promise(function (ok, no) {
      var q = indexedDB.open('pennysleeve', 1);
      q.onupgradeneeded = function () { q.result.createObjectStore('kept'); };
      q.onsuccess = function () { q.result.onclose = function () { opened = null; }; ok(q.result); };
      q.onerror = function () { opened = null; no(q.error); };
    }));
  }
  // An iPhone can drop the connection while the app is in the background: open it again once.
  async function kept(mode, work) {
    for (var n = 0; ; n++) try {
      var d = await db();
      return await new Promise(function (ok, no) {
        var t = d.transaction('kept', mode), q = work(t.objectStore('kept'));
        t.oncomplete = function () { ok(q.result); }; t.onerror = t.onabort = function () { no(t.error); };
      });
    } catch (e) { opened = null; if (n) throw e; }
  }
  function getKept(name) { return kept('readonly', function (s) { return s.get(name); }); }
  function putKept(name, v) { return kept('readwrite', function (s) { return s.put(v, name); }).catch(function () { /* one copy fewer */ }); }

  function goodKey(k) { return typeof k === 'string' && /^[\x21-\x7e]{8,200}$/.test(k); }
  // Whatever was pasted, the whole link or a message with the key in it included
  function tidyKey(t) { t = String(t || '').trim(); var m = /pk_[A-Za-z]+_[A-Za-z0-9_-]{10,}/.exec(t); return m ? m[0] : t.replace(/^.*#\/?key=/, ''); }
  function keyNow() { return read(KEY) || held; }
  function spreadKey(k, at) {
    var row = { key: k, at: at };
    held = k; write(KEY, k); write(KEY + '.at', String(at));
    putKept('key', row);
    if (window.caches) caches.open(BOX).then(function (b) { return b.put(SLOT, new Response(JSON.stringify(row))); }).catch(function () { /* one copy fewer */ });
  }
  function saveKey(k, link) { service = null; spreadKey(k, Date.now()); tellKey(link); }
  function tellKey(link) { setTimeout(function () { dispatchEvent(new CustomEvent('keyready', { detail: { link: link } })); }, 0); }
  async function findKey() {
    var mine = { key: keyNow(), at: Number(read(KEY + '.at')) || 0 };
    var others = await Promise.all([
      soon(window.caches ? caches.open(BOX).then(function (b) { return b.match(SLOT); }).then(function (r) { return r && r.json(); }) : Promise.resolve()),
      soon(getKept('key'))
    ]);
    if (keyNow() !== mine.key) return; // one was just saved
    var best = [mine].concat(others).filter(function (r) { return r && goodKey(r.key); }).sort(function (a, b) { return (b.at || 0) - (a.at || 0); })[0];
    if (!best) return;
    spreadKey(best.key, best.at || Date.now());
    if (best.key !== mine.key) { service = null; tellKey(false); }
  }
  // A setup link, #key=..., saves the key and takes it out of the address.
  function takeLink() {
    var m = /^#\/?key=([^&]+)/.exec(location.hash), k = '';
    if (!m) return;
    try { k = decodeURIComponent(m[1]).trim(); } catch (e) { /* not a key */ }
    k = tidyKey(k);
    if (!goodKey(k)) { history.replaceState(history.state, '', location.pathname + location.search); return; }
    fromLink = true;
    if (k !== keyNow()) saveKey(k, true);
    // In Safari the key stays in the address and the manifest goes, so an icon added from here opens with the key every time.
    var m2 = document.querySelector('link[rel=manifest]');
    if (navigator.standalone === false) { if (m2) m2.remove(); }
    else history.replaceState(history.state, '', location.pathname + location.search);
  }
  takeLink();
  ['popstate', 'hashchange'].forEach(function (t) { addEventListener(t, takeLink); }); // the link tapped while the page is already open
  var keyReady = findKey().catch(function () { /* asks for it when needed */ });
  document.addEventListener('visibilitychange', function () { if (!document.hidden && !keyNow()) keyReady = findKey().catch(function () {}); });

  KEPT.forEach(function (n) { atStart[n] = read(PRE + n); });
  function putCopy(n, text) { if (text) putKept(n, { at: Number(read(PRE + n + '.at')) || Date.now(), v: text }); }
  // Called after every save. Until the older copy has been looked at, it is left alone.
  function keep(n, text) { if (KEPT.indexOf(n) < 0) return; write(PRE + n + '.at', String(Date.now())); if (copied) putCopy(n, text); }
  function together(n, now, old) {
    var name = function (r) { return n === 'owned' ? r.key : n === 'worth' ? r.date : n === 'scans' ? r.id : r.card.id; }, a = JSON.parse(now), have = a.map(name);
    var all = a.concat(JSON.parse(old).filter(function (r) { return have.indexOf(name(r)) < 0; }));
    return JSON.stringify(n === 'worth' ? all.sort(function (x, y) { return x.date < y.date ? -1 : 1; }) : all);
  }
  (async function () {
    var back = false;
    for (var i = 0; i < KEPT.length; i++) try {
      var n = KEPT[i], old = await getKept(n), now = read(PRE + n), at = Number(read(PRE + n + '.at')) || 0;
      if (!old || !old.v) { putCopy(n, now); continue; }
      var text = !now ? old.v : !atStart[n] ? together(n, now, old.v) : old.at > at ? old.v : now;
      if (text !== now && write(PRE + n, text)) { write(PRE + n + '.at', String(now ? Date.now() : old.at)); back = true; }
      putCopy(n, text);
    } catch (e) { /* this one has no second copy */ }
    copied = true;
    if (back) dispatchEvent(new Event('cardsback'));
  })();

  start();
  function ready() { return cards || start(); }

  /* ---------- finding pictures ---------- */
  function prints() {
    return art || (art = news().then(function () { return load('prints.bin' + stamp(info.prints)); }).then(unpack).catch(function (e) { art = null; throw e; }));
  }
  // Done in slices, so the screen keeps moving
  async function unpack(b) {
    var row = 4 + P.SIZE, n = b.byteLength / row | 0, v = new DataView(b), ids = [], all = new Int8Array(n * P.SIZE);
    for (var i = 0; i < n; i++) ids.push(String(v.getUint32(i * row, true)));
    // A quarter-size copy of every picture, to rule nearly all of them out quickly
    var rough = new Int16Array(n * ROUGH), one = new Int16Array(ROUGH);
    for (i = 0; i < n; i++) {
      all.set(new Int8Array(b, i * row + 4, P.SIZE), i * P.SIZE);
      shrink(all, i * P.SIZE, one); rough.set(one, i * ROUGH);
      if (i % 6000 === 5999) await later(0);
    }
    return { ids: ids, all: all, rough: rough };
  }
  // 12 x 16 light cells and two lots of 6 x 8 colour cells, added up two by two
  var ROUGH = 72, KEEP = 600, CELL = (function () {
    var c = new Uint8Array(P.SIZE), i;
    for (i = 0; i < 192; i++) c[i] = (i / 24 | 0) * 6 + (i % 12 >> 1);
    for (i = 0; i < 48; i++) { c[192 + i] = 48 + (i / 12 | 0) * 3 + (i % 6 >> 1); c[240 + i] = c[192 + i] + 12; }
    return c;
  })();
  function shrink(a, o, out) { out.fill(0); for (var i = 0; i < P.SIZE; i++) out[CELL[i]] += a[o + i]; }
  function closest(a, q, n) {
    var best = [], floor = -Infinity, all = a.all, S = P.SIZE, N = a.ids.length, small = new Int16Array(ROUGH), rough = a.rough, t, i, r, o;
    shrink(q, 0, small);
    var sums = new Int32Array(N), top = 1, bins = new Int32Array(1001);
    for (r = 0, o = 0; r < N; r++, o += ROUGH) {
      t = 0;
      for (i = 0; i < ROUGH; i += 4) t += rough[o + i] * small[i] + rough[o + i + 1] * small[i + 1] + rough[o + i + 2] * small[i + 2] + rough[o + i + 3] * small[i + 3];
      sums[r] = t; if (t > top) top = t;
    }
    for (r = 0; r < N; r++) if (sums[r] > 0) bins[sums[r] / top * 1000 | 0]++;
    var cut = 1000, count = 0; while (cut > 0 && (count += bins[cut]) < KEEP) cut--;
    cut = cut / 1000 * top - 1;
    for (r = 0; r < N; r++) {
      if (sums[r] < cut) continue;
      t = 0; o = r * S;
      for (i = 0; i < S; i++) t += all[o + i] * q[i];
      if (t <= floor) continue;
      var k = best.length; while (k && best[k - 1].t < t) k--;
      best.splice(k, 0, { a: a, r: r, t: t });
      if (best.length > n) best.pop();
      if (best.length === n) floor = best[n - 1].t;
    }
    return best;
  }
  async function look(list) {
    var a = await prints(), c = await ready(), out = [];
    // Japanese pictures still arriving: worth a short wait only when nearly there
    if (list.length && jp.state === 'loading' && jp.part > 0.7) await Promise.race([jp.done, later(2000)]);
    for (var i = 0; i < list.length; i++) {
      var q = P.pack(list[i]), best = closest(a, q, 60);
      if (extraArt) best = best.concat(closest(extraArt, q, 60)).sort(function (x, y) { return y.t - x.t; });
      best = best.filter(function (b) { return c.scannable(b.a.ids[b.r]); }).slice(0, 40);
      var f = null;
      if (best.length) { var s = String.fromCharCode.apply(null, new Uint8Array(best[0].a.all.buffer, best[0].r * P.SIZE, P.SIZE)); f = btoa(s); }
      out.push({ near: best.map(function (b) { return { id: b.a.ids[b.r], score: Math.round(b.t / P.SCALE / P.SCALE * 1e4) / 1e4 }; }), print: f });
      if (i % 6 === 5) await new Promise(function (go) { setTimeout(go, 0); });
    }
    return out;
  }

  /* ---------- Japanese cards ---------- */
  // They come in after the English ones, so the app opens just as fast. state: waiting, loading, ready, none or error
  var jp = { state: 'waiting', part: 0, done: null }, finishJp;
  jp.done = new Promise(function (go) { finishJp = go; }); // never fails: without them the app just has the English cards
  async function japanese() {
    if (jp.state !== 'waiting' && jp.state !== 'error') return;
    try {
      var c = await ready(), got = [0, 0];
      if (!info.cardsJp) { jp.state = 'none'; finishJp(); return; }
      jp.state = 'loading';
      var step = function (n) { return function (b) { got[n] = b; jp.part = (got[0] + got[1]) / (info.bytesJp || Infinity); }; };
      var both = await Promise.all([load('cards-jp.json' + stamp(info.cardsJp), step(0)), load('prints-jp.bin' + stamp(info.printsJp), step(1))]);
      var sets = JSON.parse(text(both[0])); both[0] = null;
      await c.add(sets);
      extraArt = await unpack(both[1]);
      jp.state = 'ready'; finishJp();
      dispatchEvent(new Event('cardsready'));
    } catch (e) { jp.state = 'error'; finishJp(); setTimeout(japanese, 30000); }
  }
  // Is this about a Japanese card that has not arrived yet?
  function needsJp(path, p, c) {
    if (jp.state !== 'waiting' && jp.state !== 'loading') return false;
    if (path === 'search') return /\b(jp|jpn|japan\w*)\b|\b(sv|sm|s|m|xy|bw|cp|dp|pt|l)\d+[a-z+]{1,2}\b|\/\s*[a-z]{1,4}-p\b/i.test(p.q || '');
    if (path === 'prices') return String(p.ids || '').split(',').some(function (id) { return id && !c.has(id); });
    if (path === 'card' || path === 'graded' || path === 'recent' || path === 'grades') return !c.has(String(p.id));
    if (path === 'set') return !c.hasSet(String(p.id));
    return path === 'sets' && p.lang === 'jp';
  }

  /* ---------- what the app asks for ---------- */
  var PRICES = 'pennysleeve.v3.prices', service = null;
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
    if (!service) service = need('./service')({ env: { POKEINVEST_API_KEY: keyNow() }, fetch: send, cache: new (need('./util').Cache)(PRICES, 40), catalog: c, pictures: null });
    return service;
  }
  var extra = {};
  function details(set, id) {
    extra[set] = extra[set] || load('details/' + set + '.json').then(function (b) { return new Map(JSON.parse(text(b))); }).catch(function () { delete extra[set]; return new Map(); });
    return extra[set].then(function (m) { return m.get(Number(id)) || {}; });
  }
  async function api(path, p) {
    if (path === 'status') return { demo: false, sources: { prices: true, ebay: false }, conditionPrices: false, catalog: Object.assign({ japanese: jp.state }, state) };
    if (path === 'live') throw new ApiError('NO_KEY', 'eBay listings aren’t set up yet.');
    var paid = path === 'graded' || path === 'recent' || path === 'grades';
    if (paid || path === 'card' && !p.quick) await keyReady; // a key kept elsewhere on the phone comes back first
    if (paid && !keyNow()) throw new ApiError('NO_KEY', 'Sold prices need your free key.');
    var c;
    try { c = await ready(); } catch (e) { throw new ApiError('UPSTREAM', 'The card list didn’t load. Check your internet and try again.'); }
    if (needsJp(path, p || {}, c)) await Promise.race([jp.done, later(20000)]);
    var s = serviceFor(c);
    if (path === 'search') return s.search(p.q, p.offset);
    if (path === 'match') return s.match(p);
    if (path === 'sets') return s.sets();
    if (path === 'set') return s.set(p.id, p.sort, p.offset);
    if (path === 'prices') return s.prices(p.ids);
    if (path === 'recent') return s.recent(p.id, p.printing);
    if (path === 'grades') return s.grades(p.id, p.printing);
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
    key = tidyKey(key);
    if (!goodKey(key)) return 'That doesn’t look like a key.';
    try {
      var r = await send('https://www.pokeinvest.io/api/prices/42382', { headers: { 'X-API-Key': key } });
      if (r.status === 401 || r.status === 403) return 'PokeInvest didn’t accept that key.';
      if (!r.ok && r.status !== 429) return 'PokeInvest had a problem. Try again later.';
    } catch (e) { return 'Couldn’t reach PokeInvest. Check your internet.'; }
    saveKey(key, false);
    return '';
  }
  function backup(data) {
    var file = new File([JSON.stringify(data)], 'pennysleeve-collection.json', { type: 'application/json' });
    if (navigator.canShare && navigator.canShare({ files: [file] })) { navigator.share({ files: [file] }).catch(function () { /* closed */ }); return; }
    var a = document.createElement('a'); a.href = URL.createObjectURL(file); a.download = file.name; a.click();
    setTimeout(function () { URL.revokeObjectURL(a.href); }, 60000);
  }
  if (navigator.storage && navigator.storage.persist) navigator.storage.persist().catch(function () { /* the browser decides */ });
  ready().then(prints).catch(function () { /* loads when first needed */ }).then(japanese); // so the first scan is quick

  if ('serviceWorker' in navigator && /^https?:$/.test(location.protocol)) navigator.serviceWorker.register('sw.js').catch(function () { /* just slower */ });

  window.CardData = { api: api, look: look, tryKey: tryKey, hasKey: function () { return !!keyNow(); }, keyFromLink: fromLink, keep: keep, backup: backup };
})();
