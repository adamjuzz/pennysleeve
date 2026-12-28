(function () {
  'use strict';

  var $ = function (id) { return document.getElementById(id); };
  // Short names for prices that are not a market price: a listing, or what copies sold for.
  var FROM = { low: 'Listing', mid: 'Listing', sold: 'Sold' };
  // Rule-of-thumb shares of the market price, used only when no real price by condition is available.
  var WORN = { NM: 1, LP: 0.85, MP: 0.7, HP: 0.5, DMG: 0.35 };
  var CONDITIONS = [['NM', 'Near Mint'], ['LP', 'Lightly Played'], ['MP', 'Moderately Played'], ['HP', 'Heavily Played'], ['DMG', 'Damaged']];
  var HALVES = ['10', '9.5', '9', '8.5', '8', '7.5', '7', '6.5', '6', '5.5', '5', '4.5', '4', '3.5', '3', '2.5', '2', '1.5', '1'];
  var GRADES = {
    PSA: HALVES.filter(function (g) { return g !== '9.5'; }),
    BGS: HALVES, CGC: HALVES, SGC: HALVES, TAG: HALVES, ACE: HALVES.filter(function (g) { return g.indexOf('.') < 0; })
  };
  var SALE_TYPES = { auction: 'Auction', best_offer: 'Best Offer', buy_now: 'Fixed Price' };

  /* ---------- small helpers ---------- */

  // Builds elements. Strings always become text nodes, never HTML.
  function h(tag, props, kids) {
    var el = document.createElement(tag);
    Object.keys(props || {}).forEach(function (k) {
      var v = props[k];
      if (v == null || v === false) return;
      if (k === 'class') el.className = v;
      else if (k === 'onclick') el.addEventListener('click', v);
      else el.setAttribute(k, v === true ? '' : v);
    });
    [].concat(kids == null ? [] : kids).forEach(function (kid) {
      if (kid != null && kid !== false) el.append(kid);
    });
    return el;
  }
  function fill(el, kids) {
    el.replaceChildren.apply(el, [].concat(kids).filter(Boolean));
  }
  function safeUrl(u) {
    if (typeof u !== 'string' || !u) return null;
    try {
      var x = new URL(u, location.origin);
      return x.protocol === 'https:' || x.protocol === 'http:' ? x.href : null;
    } catch (e) { return null; }
  }
  // A link when the address is safe, otherwise the same content without one.
  function ext(url, props, kids) {
    var href = safeUrl(url);
    if (!href) return h('div', props, kids);
    return h('a', Object.assign({ href: href, target: '_blank', rel: 'noopener noreferrer' }, props), kids);
  }
  var usd = new Intl.NumberFormat('en-US', { style: 'currency', currency: 'USD' });
  function isNum(n) { return typeof n === 'number' && isFinite(n); }
  function money(n) { return isNum(n) ? usd.format(n) : '–'; }
  // Short form for tight spots: cents only matter on small prices.
  function brief(n) { return n >= 1000 ? '$' + Math.round(n).toLocaleString('en-US') : money(n); }
  function plural(n, one, many) { return n + ' ' + (n === 1 ? one : many || one + 's'); }
  function day(iso) {
    var d = new Date(iso);
    if (!iso || isNaN(d)) return 'No date';
    // Midnight UTC means "a date with no time": keep it from slipping a day.
    var dateOnly = d.getTime() % 86400000 === 0;
    return d.toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric', timeZone: dateOnly ? 'UTC' : undefined });
  }
  function ago(iso) {
    var d = new Date(iso);
    if (!iso || isNaN(d)) return '–';
    var m = Math.round((Date.now() - d) / 60000);
    if (m < 2) return 'Just now';
    if (m < 60) return m + ' min ago';
    if (m < 1440) return plural(Math.round(m / 60), 'hour') + ' ago';
    return day(iso);
  }
  // TCGplayer sometimes repeats the number in the name: "Pikachu - 025/165".
  function cleanName(c) { return String(c.name || 'Unnamed card').replace(/\s+-\s+[\w-]*\d[\w-]*(\/[\w-]+)?\s*$/, ''); }
  function shortNumber(c) { return c.number ? '#' + String(c.number).split('/')[0] : ''; }
  function nameLine(c) { return (cleanName(c) + ' ' + shortNumber(c)).trim(); }
  function numberText(c) {
    if (!c.number) return '';
    return c.setTotal && String(c.number).indexOf('/') < 0 ? c.number + '/' + c.setTotal : String(c.number);
  }
  function setLine(c) { return [c.year, c.setName].filter(Boolean).join(' · ') || 'Pokemon'; }

  function shape(d) {
    var s = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
    s.setAttribute('viewBox', '0 0 24 24');
    s.setAttribute('aria-hidden', 'true');
    var p = document.createElementNS('http://www.w3.org/2000/svg', 'path');
    p.setAttribute('d', d);
    s.append(p);
    return s;
  }
  var FULL = {
    book: 'M21 5c-1.11-.35-2.33-.5-3.5-.5-1.95 0-4.05.4-5.5 1.5-1.45-1.1-3.55-1.5-5.5-1.5S2.45 4.9 1 6v14.65c0 .25.25.5.5.5.1 0 .15-.05.25-.05C3.1 20.45 5.05 20 6.5 20c1.95 0 4.05.4 5.5 1.5 1.35-.85 3.8-1.5 5.5-1.5 1.65 0 3.35.3 4.75 1.05.1.05.15.05.25.05.25 0 .5-.25.5-.5V6c-.6-.45-1.25-.75-2-1zm0 13.5c-1.1-.35-2.3-.5-3.5-.5-1.7 0-4.15.65-5.5 1.5V8c1.35-.85 3.8-1.5 5.5-1.5 1.2 0 2.4.15 3.5.5v11.5zM17.5 10.5c.88 0 1.73.09 2.5.26V9.24c-.79-.15-1.64-.24-2.5-.24-1.7 0-3.24.29-4.5.83v1.66c1.13-.64 2.7-.99 4.5-.99zM13 12.49v1.66c1.13-.64 2.7-.99 4.5-.99.88 0 1.73.09 2.5.26V11.9c-.79-.15-1.64-.24-2.5-.24-1.7 0-3.24.3-4.5.83zm4.5 1.84c-1.7 0-3.24.29-4.5.83v1.66c1.13-.64 2.7-.99 4.5-.99.88 0 1.73.09 2.5.26v-1.52c-.79-.16-1.64-.24-2.5-.24z',
    tune: 'M3 17v2h6v-2H3zM3 5v2h10V5H3zm10 16v-2h8v-2h-8v-2h-2v6h2zM7 9v2H3v2h4v2h2V9H7zm14 4v-2H11v2h10zm-6-4h2V7h4V5h-4V3h-2v6z',
    sort: 'M3 18h6v-2H3v2zM3 6v2h18V6H3zm0 7h12v-2H3v2z',
    save: 'M17 3H5a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h14c1.1 0 2-.9 2-2V7l-4-4zm-5 16c-1.66 0-3-1.34-3-3s1.34-3 3-3 3 1.34 3 3-1.34 3-3 3zm3-10H5V5h10v4z',
    close: 'M19 6.41 17.59 5 12 10.59 6.41 5 5 6.41 10.59 12 5 17.59 6.41 19 12 13.41 17.59 19 19 17.59 13.41 12z',
    search: 'M15.5 14h-.79l-.28-.27A6.471 6.471 0 0 0 16 9.5 6.5 6.5 0 1 0 9.5 16c1.61 0 3.09-.59 4.23-1.57l.27.28v.79l5 4.99L20.49 19l-4.99-5zm-6 0C7.01 14 5 11.99 5 9.5S7.01 5 9.5 5 14 7.01 14 9.5 11.99 14 9.5 14z'
  };
  function solid(name) { var s = shape(FULL[name]); s.setAttribute('class', 'full'); return s; }
  var ICONS = {
    back: 'M19 12H5M11 5.500L4.500 12l6.500 6.500', next: 'M9 5l7 7-7 7', card: 'M7 3h10a1.500 1.500 0 0 1 1.500 1.500v15A1.500 1.500 0 0 1 17 21H7a1.500 1.500 0 0 1-1.500-1.500v-15A1.500 1.500 0 0 1 7 3zM8.500 6h7v6h-7z',
    rows: 'M4 6h16M4 12h16M4 18h16', grid: 'M4 4h6.500v6.500H4zM13.500 4H20v6.500h-6.500zM4 13.500h6.500V20H4zM13.500 13.500H20V20h-6.500z'
  };

  // Tries each address in turn, then settles for a plain card shape (with a label where there's room).
  function picture(urls, alt, label, eager) {
    var box = h('span', { class: 'pic' }), left = [].concat(urls).map(safeUrl).filter(Boolean);
    function none() {
      box.classList.add('none');
      if (alt) { box.setAttribute('role', 'img'); box.setAttribute('aria-label', alt + ', no picture'); }
      fill(box, label ? h('span', { 'aria-hidden': 'true' }, label) : shape(ICONS.card));
    }
    if (!left.length) { none(); return box; }
    var img = h('img', { alt: alt || '', loading: eager ? 'eager' : 'lazy', decoding: 'async', referrerpolicy: 'no-referrer' });
    img.addEventListener('error', function () { if (left.length) img.src = left.shift(); else none(); });
    img.src = left.shift();
    box.append(img);
    return box;
  }

  /* ---------- API ---------- */

  var cache = new Map();
  var running = {};

  // One request per slot: starting a new one cancels the old, so late replies are dropped.
  function begin(slot) {
    if (running[slot]) running[slot].abort();
    return (running[slot] = new AbortController());
  }
  function fail(code, message) { var e = new Error(message); e.code = code; return e; }

  async function api(path, params, ctl, keepMs) {
    if (window.CardData) return window.CardData.api(path, params || {}); // phone version: the cards are on the phone
    var qs = new URLSearchParams();
    Object.keys(params || {}).forEach(function (k) { if (params[k] != null && params[k] !== '' && params[k] !== false) qs.set(k, params[k]); });
    var url = '/api/' + path + (String(qs) ? '?' + qs : '');
    var hit = cache.get(url);
    if (hit && Date.now() - hit.at < keepMs) return hit.data;
    var late = false;
    var timer = setTimeout(function () { late = true; if (ctl) ctl.abort(); }, 30000);
    var res, data;
    try {
      res = await fetch(url, { signal: ctl && ctl.signal, headers: { Accept: 'application/json' } });
      data = await res.json();
    } catch (e) {
      if (late) throw fail('SLOW', 'That took too long.');
      if (e.name === 'AbortError') throw e;
      if (res) throw fail('UPSTREAM', 'Something went wrong.');
      throw fail('OFFLINE', 'Can’t reach the app. Is it running, and are you on the same Wi‑Fi?');
    } finally { clearTimeout(timer); }
    if (!res.ok || (data && data.error)) {
      var er = (data && data.error) || {};
      throw fail(er.code || 'UPSTREAM', er.message || 'Something went wrong.');
    }
    data = data || {};
    if (keepMs) {
      if (cache.size > 80) cache.clear();
      cache.set(url, { at: Date.now(), data: data });
    }
    return data;
  }
  // True when a reply no longer matters. A timeout also aborts, but still needs showing.
  function stale(slot, ctl) { return running[slot] !== ctl; }

  function list(x) { return Array.isArray(x) ? x.filter(function (i) { return i && typeof i === 'object'; }) : []; }
  function cardsOf(d) { return list(d.cards).filter(function (c) { return c.id; }); }

  // One short line in the section that failed. The rest of the page carries on.
  function quiet(text, btn, onclick) {
    return h('p', { class: 'quiet' }, [text, btn && onclick && (typeof onclick === 'string' ? ext(onclick, { class: 'link' }, btn) : h('button', { class: 'link', type: 'button', onclick: onclick }, btn))]);
  }
  function problem(err, retry) {
    return quiet(err.code === 'LIMIT' ? 'Lookup limit reached. Try again later.' : err.message, 'Try again', retry);
  }
  function blank(title, text) { return h('div', { class: 'blank' }, [h('strong', {}, title), text]); }
  function ghosts(n) {
    var out = [];
    while (n--) out.push(h('li', { class: 'row ghost' }, h('div', {}, [h('span', { class: 'pic' }), h('span', { class: 'mid' }, [h('i', { style: 'width:40%' }), h('i', { style: 'width:75%' }), h('i', { style: 'width:25%' })])])));
    return h('ul', { 'aria-hidden': 'true' }, out);
  }

  /* ---------- status ---------- */

  // demo: undefined until the server answers, null if it can't be reached.
  // Sample and real data live under different keys and never mix.
  var demo, catalog = null, pollTimer = 0, lastDone;

  function refreshStatus() {
    clearTimeout(pollTimer);
    return api('status').then(function (s) { return s; }, function () { return null; }).then(function (s) {
      clearTimeout(pollTimer);
      if (!s) {
        if (demo === undefined) demo = null;
        catalogLine('Can’t reach the app. Is it running on your computer?', null, true);
        pollTimer = setTimeout(refreshStatus, 5000);
        return;
      }
      var now = s.demo === true, was = demo, before = catalog;
      demo = now;
      catalog = s.catalog && typeof s.catalog === 'object' ? s.catalog : null;
      showCatalog();
      $('demoBanner').hidden = !demo;
      if (typeof was === 'boolean' && was !== now) {
        cache.clear(); // never reuse sample answers as real ones, or the reverse
        known.clear();
        setList = null;
        reload();
        return;
      }
      if (was !== now) redraw();
      if (was === null && now !== was) reload(); // back after being out of reach
      if (!catalog) return;
      // More sets arrived: anything listed so far may be missing some.
      var finished = before && before.state !== 'ready' && catalog.state === 'ready';
      var japanese = before && before.japanese !== 'ready' && catalog.japanese === 'ready';
      if (finished || japanese || (catalog.state === 'loading' && catalog.setsDone !== lastDone)) {
        lastDone = catalog.setsDone;
        cache.clear();
        freshen(finished);
      }
      if (catalog.state === 'loading') pollTimer = setTimeout(refreshStatus, 3000);
      else if (catalog.state === 'error') pollTimer = setTimeout(refreshStatus, 20000);
    });
  }
  function reload() {
    shownQuery = shownSet = null;
    if (route.name === 'home') showHome();
    if (route.name === 'search') showSearch();
    if (route.name === 'sets') showSets();
    if (route.name === 'set') openSet();
    if (route.name === 'card') { cur = null; openCard(); }
  }
  function catalogLine(text, part, retry) {
    var box = $('catalog');
    box.hidden = !text;
    box.classList.toggle('thin', part !== null && part !== undefined);
    if (!text) return fill(box, []);
    var bar = part === null ? null : h('div', { class: 'track', 'aria-hidden': 'true' }, h('i', { style: 'width:' + (part * 100).toFixed(1) + '%' }));
    fill(box, [h('span', {}, text), retry && h('button', { type: 'button', class: 'link', onclick: refreshStatus }, 'Try again'), bar]);
  }
  function showCatalog() {
    var c = catalog;
    if (c && c.state === 'loading') {
      catalogLine(c.setsTotal ? 'Adding cards: ' + (c.setsDone || 0) + ' of ' + c.setsTotal + ' sets' : 'Adding cards…', c.setsTotal ? Math.min(1, (c.setsDone || 0) / c.setsTotal) : 0);
    } else if (c && c.state === 'error') {
      catalogLine(c.message || 'The card list didn’t load.', null, true);
    } else catalogLine('');
  }
  function busy() { return !!catalog && catalog.state === 'loading'; }
  // Quietly brings the screen up to date without disturbing a list someone is scrolling.
  function freshen(finished) {
    if (route.name === 'home') showStrip();
    if (route.name === 'sets') showSets();
    if (route.name === 'search' && route.q && (finished && scrollY < 200 || !$('searchBody').querySelector('a'))) search(route.q, true);
    if (route.name === 'set' && !$('setBody').querySelector('a')) openSet(true);
    if (route.name === 'card' && !$('cardMissing').hidden) { cur = null; openCard(); }
  }

  /* ---------- recently viewed, saved on this device ---------- */

  var mem = {};
  function withCard(rows) { return rows.filter(function (r) { return r.card && typeof r.card === 'object' && typeof r.card.id === 'string'; }); }
  function recents() { return withCard(saved('recents')); }
  function saveRecents(rows) { save('recents', rows); }
  function scans() { return withCard(saved('scans')); } // the last 50 cards scanned, newest first
  function watched() { return withCard(saved('watch')); }
  function showWatch() {
    var on = !!cur && watched().some(function (r) { return r.card.id === cur.id; }), b = $('watchBtn');
    b.hidden = !cur || !known.get(cur.id) || typeof demo !== 'boolean';
    b.setAttribute('aria-pressed', String(on)); b.setAttribute('aria-label', on ? 'Stop watching this card' : 'Watch this card');
  }
  $('watchBtn').addEventListener('click', function () {
    var id = cur.id, rows = watched(), on = rows.some(function (r) { return r.card.id === id; }), left = rows.filter(function (r) { return r.card.id !== id; });
    save('watch', on ? left : [Object.assign({ card: slimCard(known.get(id)), at: new Date().toISOString() }, cur.last && { price: cur.last.price, from: cur.last.from || null, estimate: !!cur.last.estimate, overall: cur.last.overall, printing: cur.last.printing, condition: cur.last.condition, grader: cur.last.grader, grade: cur.last.grade })].concat(left).slice(0, 200));
    showWatch(); toast(on ? 'Off your watchlist' : 'On your watchlist');
  });
  // Keeps the card, and the last price seen for it, at the top of the list.
  function remember(me, seen) {
    var card = known.get(me.id);
    if (!card || typeof demo !== 'boolean' || me.demo !== demo) return;
    var rows = recents(), old = rows.find(function (r) { return r.card.id === me.id; });
    var slim = slimCard(card);
    if (seen) { me.last = seen; repriceOwned(me.id, seen); showOwn(); }
    var row = Object.assign({}, old, seen, { card: slim, viewedAt: new Date().toISOString() });
    var eyes = watched(), eye = seen && eyes.find(function (r) { return r.card.id === me.id && (!isNum(r.price) || ownKey(me.id, r) === ownKey(me.id, seen)); });
    if (eye) { Object.assign(eye, { price: seen.price, from: seen.from || null, estimate: !!seen.estimate, overall: seen.overall, printing: seen.printing, condition: seen.condition, grader: seen.grader, grade: seen.grade }); save('watch', eyes); }
    showWatch();
    saveRecents([row].concat(rows.filter(function (r) { return r.card.id !== me.id; })).slice(0, 40));
  }
  function slimCard(card) {
    var slim = {};
    ['name', 'number', 'setTotal', 'setId', 'setName', 'year', 'rarity', 'image', 'imageLarge', 'market', 'listing', 'tcgplayerUrl', 'lang'].forEach(function (k) { slim[k] = card[k]; });
    slim.id = String(card.id);
    return slim;
  }
  function seenRow(word) {
    return function (r) {
      var c = r.card, priced = isNum(r.price), graded = priced && r.grader;
      return cardRow(c, cardHref(c.id, priced ? r : null), [word, day(r.viewedAt || r.at).replace(', ' + new Date().getFullYear(), '')],
        priced ? [r.from ? FROM[r.from] : graded || r.estimate ? 'Estimate' : r.overall ? 'Market' : r.condition, money(r.price)] : listPrice(c),
        r.grader ? h('span', { class: 'tag ' + r.grader }, (r.grader + ' ' + r.grade).trim()) : null);
    };
  }
  function showRecents() {
    if (demo === undefined) return;
    var rows = recents(), done = scans(), kind = route.name, watch = watched(), all = { scans: done, watch: watch }[kind] || rows;
    $('homeRecent').hidden = !rows.length;
    fill($('homeRecentList'), h('ul', {}, rows.slice(0, 5).map(seenRow('Viewed'))));
    $('homeScans').hidden = !done.length;
    fill($('homeScansList'), h('ul', {}, done.slice(0, 5).map(seenRow('Scanned'))));
    if (['recent', 'scans', 'watch'].indexOf(kind) < 0) return;
    var word = { scans: 'Scanned', watch: 'Watchlist' }[kind] || 'Viewed';
    $('recentTitle').textContent = word;
    document.querySelectorAll('[data-seen]').forEach(function (a) { if (a.dataset.seen === kind) a.setAttribute('aria-current', 'true'); else a.removeAttribute('aria-current'); });
    $('clearBtn').hidden = !all.length;
    fill($('recentBody'), all.length ? h('ul', {}, all.map(seenRow(kind === 'watch' ? 'Added' : word))) : blank('No cards yet', { scans: 'Cards you scan show up here.', watch: 'Tap the eye on a card to watch it.' }[kind] || 'Cards you open show up here.'));
  }
  $('clearBtn').addEventListener('click', function () { if (route.name === 'recent') saveRecents([]); else save(route.name, []); showRecents(); $('recentTitle').focus(); });
  function redraw() { showRecents(); showWorth(); if (route.name === 'collection') showCollection(); }
  addEventListener('storage', redraw);
  addEventListener('cardsback', redraw);

  // The dashboard: what the collection is worth over time, and its numbers.
  function worthChart(total) {
    var past = saved('worth').map(function (p) { return { t: Date.parse(p.date), date: p.date, price: p.price }; }).filter(function (p) { return isNum(p.t) && isNum(p.price); });
    return past.length > 1 ? chart({ id: 'worth', all: past, latest: '', at: '', every: 'All time', name: 'Collection value chart', label: 'Collection value over time. Use the arrow keys to read each day.' })
      : h('div', { class: 'chart' }, [h('p', { class: 'readout' }, [h('span', {}, 'Today'), h('strong', {}, money(total))]), h('p', { class: 'soon' }, 'Your chart starts tomorrow')]);
  }
  function stats(rows) {
    var bought = rows.filter(function (r) { return isNum(r.cost) && isNum(r.price); }), paid = bought.reduce(function (t, r) { return t + r.cost * r.qty; }, 0), now = worth(bought), top = rows.reduce(function (m, r) { return isNum(r.price) ? Math.max(m, r.price) : m; }, 0);
    return h('dl', { class: 'stats' }, [
      ['Total Cards', rows.reduce(function (t, r) { return t + r.qty; }, 0).toLocaleString('en-US')], ['Top Card', top ? money(top) : '–'],
      ['Amount Paid', bought.length ? money(paid) : '–'], ['Profit', bought.length ? (now < paid ? '−' : '') + money(Math.abs(now - paid)) : '–', now < paid ? 'down' : '']
    ].map(function (s) { return h('div', {}, [h('dt', {}, s[0]), h('dd', { class: s[2] || '' }, s[1])]); }));
  }
  function showWorth() {
    if (demo === undefined) return;
    var rows = owned(), box = $('homeWorth'), top = [h('div', { class: 'sec' }, h('h2', {}, 'Collection value')), h('p', { class: 'say' }, 'What all the cards in your collection are worth. It’s saved once a day to draw the chart.')];
    if (!rows.length) return fill(box, top.concat([h('div', { class: 'chart' }, h('p', { class: 'readout' }, [h('span', {}, 'Today'), h('strong', {}, money(0))])), h('p', { class: 'pad' }, h('a', { class: 'btn main as-link wide', href: '#/scan' }, 'Scan a card'))]));
    fill(box, top.concat([worthChart(worth(rows)), h('div', { class: 'sec' }, [h('h2', {}, 'Collection recap'), h('a', { class: 'link go', href: '#/collection' }, 'View Collection')]), stats(rows)]));
    freshPrices(rows);
  }
  function showHome() { showStrip(); showRecents(); showWorth(); }

  // A short note over the bottom of the screen.
  var toastTimer = 0;
  function toast(text) {
    $('toast').textContent = text; $('toast').hidden = false;
    clearTimeout(toastTimer); toastTimer = setTimeout(function () { $('toast').hidden = true; }, 4000);
  }
  // One line saying why there is no graded price, with a place to paste the key.
  function askKey(err) {
    var D = window.CardData, input = h('input', { type: 'text', 'aria-label': 'Your key', autocomplete: 'off', autocapitalize: 'off', autocorrect: 'off', spellcheck: 'false', enterkeyhint: 'done', placeholder: 'Paste your key' });
    var btn = h('button', { class: 'btn main', type: 'submit' }, 'Save'), line = h('p', { role: 'status' }, 'Add your key once to see graded prices.');
    // One tap: takes the key from what was copied
    var paste = navigator.clipboard && navigator.clipboard.readText && h('button', { class: 'btn', type: 'button', onclick: function () {
      navigator.clipboard.readText().then(function (t) { if (!t.trim()) throw new Error('empty'); input.value = t.trim(); form.requestSubmit(); }).catch(function () { line.textContent = 'Copy your key first, then tap Paste.'; });
    } }, 'Paste');
    var form = h('form', { class: 'ask-key' }, [line, h('div', {}, [input, paste, btn])]);
    form.addEventListener('submit', async function (e) {
      e.preventDefault();
      if (!input.value.trim() || btn.disabled) return;
      btn.disabled = true; line.textContent = 'Checking…';
      var bad = await D.tryKey(input.value.trim()); // when it's right, 'keyready' loads the price
      btn.disabled = false; if (bad) line.textContent = bad; else input.blur();
    });
    return form;
  }
  function needsKey(e) { return !!window.CardData && e.code === 'NO_KEY' && !window.CardData.hasKey(); }
  addEventListener('keyready', function (e) {
    if (e.detail && e.detail.link) toast('Graded prices are on');
    if (route.name === 'settings') return e.detail && e.detail.link && showSettings();
    if ($('scanOut').querySelector('.ask-key') && scan && scan.step === 'done') { scan.asked = scan.listed = null; showResult(); }
    if (route.name === 'card' && cur && $('gradedOut').querySelector('.ask-key')) loadGraded();
  });

  /* ---------- collection, saved on this device ---------- */

  function saved(name) {
    var k = 'pennysleeve.v3.' + (demo ? 'demo.' : '') + name, v = mem[k];
    try { v = JSON.parse(localStorage.getItem(k)) || v; } catch (e) { /* damaged or blocked: fall back to memory */ }
    return list(v);
  }
  function save(name, rows) {
    var k = 'pennysleeve.v3.' + (demo ? 'demo.' : '') + name;
    mem[k] = rows;
    try { localStorage.setItem(k, JSON.stringify(rows)); } catch (e) { /* kept for this visit only */ }
    if (window.CardData && !demo) window.CardData.keep(name, JSON.stringify(rows)); // a second copy, in case the phone clears this one
  }
  function owned() { return saved('owned').filter(function (r) { return r.key && r.card && typeof r.card.id === 'string' && r.qty > 0; }); }
  // The same card in another condition, grade or printing is a separate line.
  function ownKey(id, v) { return [id, v.printing || '', v.grader ? v.grader + ' ' + v.grade : v.condition].join('|'); }
  function repriceOwned(id, seen) {
    if (!isNum(seen.price)) return;
    var rows = owned(), hit = rows.find(function (r) { return r.key === ownKey(id, seen); });
    if (!hit) return;
    hit.price = seen.price; hit.at = seen.at; hit.overall = seen.overall; hit.estimate = !!seen.estimate; hit.share = seen.share || null; hit.from = seen.from || null;
    keepOwned(rows);
  }
  function worth(rows) { return rows.reduce(function (t, r) { return t + (isNum(r.price) ? r.price * r.qty : 0); }, 0); }
  function keepOwned(rows) {
    save('owned', rows);
    var today = new Date().toISOString().slice(0, 10), past = saved('worth').filter(function (p) { return p.date !== today && isNum(p.price); });
    save('worth', rows.length || past.length ? past.concat({ date: today, price: Math.round(worth(rows) * 100) / 100 }).slice(-1500) : []);
  }
  function gain(now, paid) {
    var d = now - paid, flat = Math.abs(d) < 0.005;
    return h('span', { class: flat ? '' : d > 0 ? 'up' : 'down' }, (flat ? '' : d > 0 ? '+' : '−') + money(Math.abs(d)) + (paid > 0 ? ' (' + Math.abs(d / paid * 100).toFixed(1) + '%)' : ''));
  }

  var ownSort = 'value', priced = 0, waiting = false;
  function showCollection() {
    if (demo === undefined) return;
    var rows = owned(), box = $('collectionBody'), busySel = box.contains(document.activeElement) && document.activeElement.tagName === 'SELECT';
    if (busySel && rows.length) { // someone is choosing an order: wait until they are done
      if (!waiting) { waiting = true; document.activeElement.addEventListener('blur', function () { setTimeout(function () { waiting = false; if (route.name === 'collection') showCollection(); }, 0); }, { once: true }); }
      return;
    }
    if (!rows.length) {
      return fill(box, [blank('No cards yet', 'Scan a card and tap “Add to collection” to track what it’s worth.'), h('p', { class: 'more' }, h('a', { class: 'btn main as-link', href: '#/scan' }, 'Scan a card'))]);
    }
    var total = worth(rows), missing = rows.filter(function (r) { return !isNum(r.price); }).length;
    var order = { value: function (a, b) { return (b.price || 0) * b.qty - (a.price || 0) * a.qty; }, newest: function (a, b) { return String(b.added).localeCompare(String(a.added)); }, name: function (a, b) { return cleanName(a.card).localeCompare(cleanName(b.card)); } };
    var select = h('select', { 'aria-label': 'Sort collection' }, [['value', 'Value'], ['newest', 'Newest'], ['name', 'Name']].map(function (o) { return h('option', { value: o[0] }, o[1]); }));
    select.value = ownSort;
    var ul = h('ul');
    function drawRows() { fill(ul, rows.sort(order[ownSort]).map(ownRow)); }
    select.addEventListener('change', function () { ownSort = select.value; drawRows(); });
    drawRows();
    fill(box, [
      worthChart(total), missing > 0 && h('p', { class: 'say' }, plural(missing, 'card') + ' without a price'), stats(rows),
      h('div', { class: 'sec' }, [h('h2', {}, 'Cards'), select]),
      ul,
      h('div', { class: 'foot-note' }, 'Saved on this device. Graded and condition values update when you open the card.')
    ]);
    freshPrices(rows);
  }
  function ownRow(r) {
    var up = isNum(r.cost) && isNum(r.price) && r.cost > 0 ? (r.price / r.cost - 1) * 100 : null;
    return cardRow(r.card, cardHref(r.card.id, r), ['Paid', isNum(r.cost) ? money(r.cost * r.qty) : '–'],
      [up === null ? 'Value' : (up >= 0 ? '+' : '−') + Math.abs(up).toFixed(1) + '%', isNum(r.price) ? money(r.price * r.qty) : '–', up === null ? '' : up >= 0 ? 'gain' : 'loss'],
      [h('span', { class: 'tag ' + (r.grader || '') }, r.grader ? r.grader + ' ' + r.grade : r.condition), /1st edition|reverse/i.test(r.printing || '') && h('span', { class: 'tag' }, r.printing), r.qty > 1 && h('span', { class: 'tag' }, '× ' + r.qty)]);
  }
  // Overall market prices refresh together, without using up any lookups.
  function follows(r) { return !r.grader && (!isNum(r.price) || r.overall !== false || r.share); }
  async function freshPrices(rows) {
    if (Date.now() - priced < 600000) return;
    var ids = rows.filter(function (r) { return follows(r); }).map(function (r) { return r.card.id; });
    if (!ids.length) return;
    priced = Date.now();
    try {
      var d = await api('prices', { ids: ids.slice(0, 500).join(',') }), now = owned(), changed = false;
      now.forEach(function (r) {
        if (!follows(r)) return;
        function find(all) { var p = (all || {})[r.card.id] || {}; return p[r.printing] || (!r.printing && Object.values(p)[0]); }
        var v = find(d.prices), had = isNum(r.price) && !r.from, low = !isNum(v) && !r.share && find(d.listings);
        if (isNum(v) && !had && WORN[r.condition] < 1) { r.share = WORN[r.condition]; r.estimate = r.overall = true; }
        if (isNum(v) && r.share) v = Math.round(v * r.share * 100) / 100;
        if (isNum(low)) v = low;
        if (isNum(v) && (v !== r.price || (r.from || null) !== (isNum(low) ? 'low' : null))) { r.overall = !had || r.overall !== false; r.price = v; r.from = isNum(low) ? 'low' : null; r.at = new Date().toISOString(); changed = true; }
      });
      keepOwned(now);
      if (changed) { if (route.name === 'collection') showCollection(); showWorth(); }
    } catch (e) { priced = 0; }
  }

  // The "Add to collection" button on a card, for the version being looked at.
  var editing = false;
  function version() {
    return { printing: $(pick.mode === 'graded' ? 'version' : 'printing').value || null, condition: pick.mode === 'graded' ? null : pick.condition, grader: pick.mode === 'graded' ? pick.grader : null, grade: pick.mode === 'graded' ? pick.grade : null };
  }
  function showOwn(focus) {
    var box = $('ownBox'), card = cur && known.get(cur.id);
    if (!card || typeof demo !== 'boolean') { fill(box, []); return; }
    var v = version(), key = ownKey(cur.id, v), have = owned().find(function (r) { return r.key === key; }), what = v.grader ? v.grader + ' ' + v.grade : v.condition;
    if (editing && editing !== key) editing = false;
    if (editing && box.querySelector('form') && !focus) return; // never wipe what someone is typing
    if (!editing) {
      fill(box, h('button', { type: 'button', class: 'btn' + (have ? '' : ' main'), onclick: function () { editing = key; showOwn(true); }, 'aria-label': have ? 'In collection: ' + have.qty + ' × ' + what : 'Add to collection' }, have ? 'Owned: ' + have.qty : 'Add'));
      return;
    }
    var qty = h('input', { id: 'ownQty', type: 'number', inputmode: 'numeric', min: 1, max: 9999, step: 1, required: true, value: have ? have.qty : 1 });
    var cost = h('input', { id: 'ownCost', type: 'number', inputmode: 'decimal', min: 0, max: 99999999, step: '0.01', placeholder: 'Optional', value: have && isNum(have.cost) ? have.cost : null });
    var form = h('form', {}, [
      h('p', { class: 'tip' }, [what, v.printing].filter(Boolean).join(' · ')),
      h('div', { class: 'picks' }, [h('div', {}, [h('label', { for: 'ownQty' }, 'How many'), qty]), h('div', {}, [h('label', { for: 'ownCost' }, 'Paid each ($)'), cost])]),
      h('div', { class: 'two' }, [h('button', { class: 'btn main', type: 'submit' }, 'Save'), h('button', { class: 'btn', type: 'button', onclick: function () { if (have) keepOwned(owned().filter(function (r) { return r.key !== key; })); done(); } }, have ? 'Remove' : 'Cancel')])
    ]);
    form.addEventListener('submit', function (e) {
      e.preventDefault();
      var n = Math.floor(Number(qty.value)), paid = cost.value === '' ? null : Number(cost.value), last = cur.last && ownKey(cur.id, cur.last) === key ? cur.last : null;
      if (!(n >= 1)) return;
      var row = Object.assign({ added: new Date().toISOString(), price: null, overall: null }, have, last && { price: last.price, at: last.at, overall: last.overall, estimate: !!last.estimate, share: last.share || null, from: last.from || null }, v, { key: key, card: slimCard(card), qty: n, cost: isNum(paid) && paid >= 0 ? paid : null });
      keepOwned([row].concat(owned().filter(function (r) { return r.key !== key; })));
      done();
    });
    function done() { editing = false; showOwn(); box.querySelector('button').focus({ preventScroll: true }); }
    fill(box, form);
    if (focus) qty.focus({ preventScroll: true });
  }

  var known = new Map(); // cards already seen, so a card page can show its name at once

  /* ---------- rows and grids ---------- */

  function cardHref(id, v) {
    var qs = new URLSearchParams();
    if (v && v.grader) { qs.set('view', 'graded'); if (v.printing) qs.set('printing', v.printing); if (v.grader !== 'PSA') qs.set('grader', v.grader); if (v.grade !== '10') qs.set('grade', v.grade); }
    else if (v) { if (v.printing) qs.set('printing', v.printing); if (v.condition && v.condition !== 'NM') qs.set('condition', v.condition); }
    return '#/card/' + encodeURIComponent(id) + (String(qs) ? '?' + qs : '');
  }
  function pair(k, v, cls) { return h('span', {}, [h('span', { class: 'k' }, k), h('span', { class: 'v ' + (cls || '') }, v)]); }
  function langTag(x) { return x && x.lang === 'jp' && h('span', { class: 'tag jp' }, 'Japanese'); }
  function cardRow(c, href, left, right, chip) {
    known.set(String(c.id), c);
    return h('li', { class: 'row' }, h('a', { href: href }, [
      picture([c.image, c.imageLarge]),
      h('span', { class: 'mid' }, [
        h('span', { class: 'src' }, setLine(c)), h('span', { class: 'title' }, nameLine(c)),
        (chip || c.rarity || c.lang === 'jp') && h('span', { class: 'tags' }, [].concat(chip, langTag(c), c.rarity && h('span', { class: 'tag' }, c.rarity))),
        h('span', { class: 'ends' }, [left && pair(left[0], left[1]), pair(right[0], right[1], right[2])])
      ])
    ]));
  }
  function resultRow(c) { return cardRow(c, cardHref(c.id), c.number ? ['Number', numberText(c)] : null, listPrice(c)); }
  // Shown in lists: the market price, or else the lowest listing, named as such.
  function listPrice(c) { return !isNum(c.market) && isNum(c.listing) ? [FROM.low, money(c.listing)] : ['Market', money(c.market)]; }
  // first: show and open the 1st Edition version
  function cell(c, named, first) {
    var price = first ? c.first.market : c.market, listed = !first && !isNum(price) && isNum(c.listing);
    if (listed) price = c.listing;
    known.set(String(c.id), c);
    return h('li', {}, h('a', { class: 'cell', href: cardHref(c.id, first ? { printing: c.first.printing } : null), 'aria-label': nameLine(c) + (c.lang === 'jp' ? ', Japanese' : '') + (first ? ', 1st Edition' : '') + ', ' + (listed ? 'lowest listing ' : '') + (isNum(price) ? money(price) : 'no price') }, [
      picture([c.image, c.imageLarge], '', cleanName(c)),
      named && langTag(c), named && h('span', { class: 'nm' }, cleanName(c)),
      h('span', { class: 'foot' }, [h('span', {}, shortNumber(c) || '–'), h('b', {}, (listed ? 'from ' : '') + brief(price))])
    ]));
  }

  // Fills box page by page: the next page loads when the end scrolls near, or from the button.
  function pager(o) {
    var got = o.first.length, ids = {}, stop = false;
    function fresh(cards) { return cards.filter(function (c) { return !ids[c.id] && (ids[c.id] = true); }); }
    var ul = h('ul', { class: o.cls || null }, fresh(o.first).map(o.draw));
    var btn = h('button', { type: 'button', class: 'link', onclick: next }, 'Load more'), end = h('div', { class: 'more' }, btn);
    var eye = 'IntersectionObserver' in window ? new IntersectionObserver(function (e) { if (e[0].isIntersecting && !stop) next(); }, { rootMargin: '600px' }) : null;
    async function next() {
      if (btn.disabled) return;
      btn.disabled = true;
      btn.textContent = 'Loading…';
      var ctl = begin(o.slot);
      try {
        var d = await o.load(got, ctl);
        if (stale(o.slot, ctl)) return;
        var cards = cardsOf(d);
        got += cards.length;
        ul.append.apply(ul, fresh(cards).map(o.draw));
        stop = false;
        if (!cards.length || got >= o.total) return finish();
        if (eye) { eye.unobserve(end); eye.observe(end); } // asks again if the end is still in view
      } catch (e) {
        if (stale(o.slot, ctl)) return;
        stop = true;
        btn.disabled = false;
        btn.textContent = 'Couldn’t load more. Try again';
        return;
      }
      btn.disabled = false;
      btn.textContent = 'Load more';
    }
    function finish() { if (eye) eye.disconnect(); end.remove(); }
    fill(o.box, [ul, end]);
    if (!got || got >= o.total) finish(); else if (eye) eye.observe(end);
  }
  function totalOf(d, cards) { return isNum(d.total) ? d.total : cards.length; }

  /* ---------- routes ---------- */

  var VIEWS = ['home', 'more', 'search', 'sets', 'set', 'scan', 'card', 'recent', 'collection', 'settings'];
  var TITLES = { home: 'Dashboard', more: 'More', watch: 'Watchlist', scans: 'Scanned', search: 'Sales', sets: 'Sets', set: 'Set', scan: 'Scan', card: 'Card', recent: 'Recent', collection: 'Collection', settings: 'Settings' };
  var route = { name: '' };
  var depth = (history.state && history.state.d) || 0;
  var scrolls = {};
  if ('scrollRestoration' in history) history.scrollRestoration = 'manual';
  document.querySelectorAll('.back').forEach(function (b) {
    b.append(shape(ICONS.back));
    b.addEventListener('click', function () { if (depth > 0) history.back(); else go(route.name === 'set' ? '#/sets' : route.name === 'card' ? '#/' : '#/more', true); });
  });

  // From the Home Screen the address never changes: an iPhone asks for the camera again after every change.
  // The screen is kept in the history entry instead, so going back and reloading still work.
  var LONE = navigator.standalone === true || matchMedia('(display-mode: standalone)').matches;
  var here = history.state && history.state.r || location.hash || '#/';
  function spot() { return LONE ? here : location.hash || '#/'; }
  function setSpot(how, hash) {
    if (!LONE) return history[how]({ d: depth }, '', hash);
    here = hash; history[how]({ d: depth, r: hash }, '');
  }
  function parse() {
    var raw = spot().replace(/^#\/?/, ''), cut = raw.indexOf('?');
    var path = cut < 0 ? raw : raw.slice(0, cut), qs = new URLSearchParams(cut < 0 ? '' : raw.slice(cut + 1));
    var m = /^(card|set)\/(.+)$/.exec(path);
    if (m) {
      var id = m[2];
      try { id = decodeURIComponent(id); } catch (e) { /* use as typed */ }
      return { name: m[1], id: id, qs: qs, sort: qs.get('sort') === 'price' ? 'price' : 'number' };
    }
    if (path === 'sets' || path === 'scan' || path === 'recent' || path === 'scans' || path === 'watch' || path === 'more' || path === 'collection' || path === 'settings' && window.CardData) return { name: path };
    var q = (qs.get('q') || '').trim();
    return q || path === 'sales' ? { name: 'search', q: q } : { name: 'home' };
  }
  function go(hash, replace) {
    if (replace) setSpot('replaceState', hash);
    else { scrolls[depth] = scrollY; depth++; setSpot('pushState', hash); }
    render(false);
  }
  function tidyUrl(hash) { setSpot('replaceState', hash); route = parse(); }

  addEventListener('popstate', function (e) {
    scrolls[depth] = scrollY;
    if (e.state && isNum(e.state.d)) { depth = e.state.d; here = e.state.r || location.hash || '#/'; render(true); }
    else { depth++; setSpot('replaceState', location.hash || '#/'); render(false); } // address typed by hand
  });
  document.addEventListener('click', function (e) {
    var a = e.target.closest && e.target.closest('a[href^="#/"]');
    if (!a || e.defaultPrevented || e.button || e.metaKey || e.ctrlKey || e.shiftKey || e.altKey) return;
    e.preventDefault();
    var to = a.getAttribute('href');
    // The Scan tab goes straight to the camera, ready for the next card.
    if (to === '#/scan') { if (scan && scan.step !== 'reading') scan = null; openCamera(); }
    if (to !== spot()) go(to);
    else { render(false); }
  });

  var rendered = false;
  function render(isBack) {
    route = parse();
    VIEWS.forEach(function (v) { $(v + 'View').hidden = (route.name === 'scans' || route.name === 'watch' ? 'recent' : route.name) !== v; });
    var tab = { scans: 'more', watch: 'more', set: 'more', sets: 'more', card: '', recent: 'more', settings: 'more' }[route.name];
    document.querySelectorAll('[data-tab]').forEach(function (a) {
      if (a.dataset.tab === (tab === undefined ? route.name : tab)) a.setAttribute('aria-current', 'page'); else a.removeAttribute('aria-current');
    });
    document.title = TITLES[route.name] + ' | Pennysleeve';
    if (route.name === 'home') showHome();
    if (route.name === 'search') showSearch();
    if (route.name === 'sets') showSets();
    if (route.name === 'set') openSet();
    if (route.name !== 'scan') { document.body.classList.remove('shooting'); document.querySelector('meta[name=theme-color]').content = '#ffffff'; }
    if (route.name === 'scan') { showScan(); openCamera(); } else restCamera();
    if (route.name === 'recent' || route.name === 'scans' || route.name === 'watch') showRecents();
    if (route.name === 'collection') showCollection();
    if (route.name === 'settings') showSettings();
    if (route.name === 'card') openCard(); // checks the status itself
    else refreshStatus();
    scrollTo(0, isBack ? scrolls[depth] || 0 : 0);
    if (rendered) $({ card: 'cardName', scans: 'recentTitle', watch: 'recentTitle' }[route.name] || route.name + 'Title').focus({ preventScroll: true });
    rendered = true;
  }

  /* ---------- search ---------- */

  var shownQuery = null, typing = 0, found = null, layout = 'rows';
  try { if (localStorage.getItem('pennysleeve.v3.layout') === 'grid') layout = 'grid'; } catch (e) { /* rows it is */ }

  function showSearch() {
    if ($('q').value.trim() !== route.q) $('q').value = route.q;
    panes(route.q);
    search(route.q);
  }
  function panes(q) {
    $('searchHero').hidden = $('searchWays').hidden = !!q;
    $('resultPane').hidden = !q;
    $('layoutBtn').hidden = !q;
    var other = layout === 'rows' ? 'grid' : 'rows';
    $('layoutBtn').setAttribute('aria-label', other === 'grid' ? 'Show as grid' : 'Show as list');
    fill($('layoutBtn'), shape(ICONS[other]));
  }
  $('layoutBtn').addEventListener('click', function () {
    layout = layout === 'rows' ? 'grid' : 'rows';
    try { localStorage.setItem('pennysleeve.v3.layout', layout); } catch (e) { /* just this visit */ }
    panes(route.q);
    if (found) drawResults();
  });
  function drawResults() {
    var q = found.q, grid = layout === 'grid';
    begin('more');
    pager({
      box: $('searchBody'), slot: 'more', first: found.cards, total: found.total, cls: grid ? 'grid' : '',
      draw: grid ? function (c) { return cell(c, true); } : resultRow,
      load: function (at, ctl) { return api('search', { q: q, offset: at }, ctl, 300000); }
    });
  }

  async function search(q, force) {
    if (q === shownQuery && !force) return;
    shownQuery = q;
    var ctl = begin('search'), status = $('searchStatus'), body = $('searchBody');
    begin('more');
    found = null;
    status.textContent = '';
    if (!q) return fill(body, []);
    if (!body.querySelector('.row')) fill(body, ghosts(6));
    try {
      var d = await api('search', { q: q }, ctl, 300000);
      if (stale('search', ctl)) return;
      var cards = cardsOf(d);
      found = { q: q, cards: cards, total: totalOf(d, cards) };
      status.textContent = cards.length ? found.total.toLocaleString('en-US') + (found.total === 1 ? ' card' : ' cards') : '';
      if (cards.length) drawResults();
      else fill(body, blank('No cards found', busy() ? 'Cards are still being added. Try again soon.' : 'Try just the name or the number.'));
    } catch (e) {
      if (stale('search', ctl)) return;
      shownQuery = null;
      fill(body, problem(e, function () { search(q, true); }));
    }
  }
  function searchNow() {
    clearTimeout(typing);
    if (route.name !== 'search') return;
    var q = $('q').value.trim();
    tidyUrl('#/sales' + (q ? '?q=' + encodeURIComponent(q) : ''));
    if (scrollY) scrollTo(0, 0);
    showSearch();
  }
  $('q').addEventListener('input', function () {
    begin('search'); // anything still on its way is for older text
    begin('more');
    shownQuery = null;
    clearTimeout(typing);
    typing = setTimeout(searchNow, 250);
  });
  $('searchForm').addEventListener('submit', function (e) {
    e.preventDefault();
    searchNow();
    if ($('q').value.trim()) $('q').blur(); // put the phone keyboard away
  });

  /* ---------- sets ---------- */

  var setList = null;
  function setHref(id) { return '#/set/' + encodeURIComponent(id); }
  function cardCount(n) { return isNum(n) ? n.toLocaleString('en-US') + (n === 1 ? ' card' : ' cards') : ''; }
  async function getSets(slot) {
    var ctl = begin(slot), d = await api('sets', null, ctl, busy() ? 2500 : 600000);
    if (stale(slot, ctl)) return null;
    return (setList = list(d.sets).filter(function (s) { return s.id != null; }));
  }
  async function showStrip() {
    var box = $('strip');
    if (!box.firstChild) fill(box, h('ul', { class: 'strip ghost', 'aria-hidden': 'true' }, [1, 2, 3, 4].map(function () { return h('li', {}, [h('span', { class: 'pic' }), h('i')]); })));
    try {
      var all = await getSets('strip');
      if (!all) return;
      var at = box.firstChild && box.firstChild.scrollLeft;
      var some = all.filter(function (s) { return s.lang !== 'jp'; });
      fill(box, all.length ? h('ul', { class: 'strip' }, (some.length ? some : all).slice(0, 12).map(function (s) {
        return h('li', {}, h('a', { href: setHref(s.id) }, [picture(s.image), h('b', {}, s.name || 'Unnamed set'), h('span', { class: 'dim' }, cardCount(s.cards))]));
      })) : quiet(busy() ? 'Sets appear here as they’re added.' : 'No sets yet.'));
      if (at) box.firstChild.scrollLeft = at;
    } catch (e) {
      if (e.name !== 'AbortError') fill(box, problem(e, showStrip));
    }
  }
  async function showSets() {
    if (setList) drawSets(); else fill($('setsBody'), ghosts(8));
    try { if (await getSets('sets')) drawSets(); } catch (e) {
      if (e.name !== 'AbortError' && !setList) fill($('setsBody'), problem(e, showSets));
    }
  }
  function drawSets() {
    var words = $('setQ').value.toLowerCase().split(/\s+/).filter(Boolean);
    var both = setList.some(function (s) { return s.lang === 'jp'; }) && setList.some(function (s) { return s.lang !== 'jp'; });
    $('langPills').hidden = !both;
    $('langPills').querySelectorAll('button').forEach(function (b) { b.setAttribute('aria-pressed', String(b.dataset.lang === setLang)); });
    var rows = setList.filter(function (s) {
      if (both && (s.lang === 'jp' ? 'jp' : 'en') !== setLang) return false;
      var text = (s.name + ' ' + (s.year || '')).toLowerCase();
      return words.every(function (w) { return text.indexOf(w) >= 0; });
    });
    $('setsCount').textContent = rows.length ? plural(rows.length, 'set') : '';
    fill($('setsBody'), rows.length ? h('ul', {}, rows.map(function (s) {
      return h('li', { class: 'row set-row' }, h('a', { href: setHref(s.id) }, [
        picture(s.image), h('span', { class: 'mid' }, [h('span', { class: 'title' }, s.name || 'Unnamed set'), h('span', { class: 'dim' }, [s.year, cardCount(s.cards), jpNote(s)].filter(Boolean).join(' · '))]), shape(ICONS.next)
      ]));
    })) : blank(words.length ? 'No sets found' : 'No sets yet', busy() ? 'Sets are still being added.' : words.length ? 'Try a shorter name.' : ''));
  }
  function jpNote(s) { return s.lang === 'jp' && !/japanese/i.test(s.name || '') && 'Japanese'; }
  var setLang = 'en';
  $('langPills').addEventListener('click', function (e) {
    var b = e.target.closest('button');
    if (!b || !setList) return;
    setLang = b.dataset.lang; scrollTo(0, 0); drawSets();
  });
  $('setQ').addEventListener('input', function () { if (setList) drawSets(); });

  var shownSet = null;
  async function openSet(force) {
    var id = route.id, sort = route.sort, want = id + ' ' + sort, same = shownSet && shownSet.id === id;
    document.querySelectorAll('[data-sort]').forEach(function (b) { b.setAttribute('aria-pressed', String(b.dataset.sort === sort)); });
    if (shownSet && shownSet.want === want && !force) return;
    shownSet = { id: id, want: want };
    var ctl = begin('set'), body = $('setBody');
    begin('setmore');
    if (!same) {
      var guess = (setList || []).find(function (s) { return String(s.id) === id; });
      head(guess);
      fill(body, h('ul', { class: 'grid ghost', 'aria-hidden': 'true' }, [1, 2, 3, 4, 5, 6, 7, 8, 9].map(function () { return h('li', {}, h('span', { class: 'pic' })); })));
    }
    function head(s) {
      $('setTitle').textContent = (s && s.name) || 'Set';
      $('setMeta').textContent = s ? [s.year, cardCount(s.cards), jpNote(s)].filter(Boolean).join(' · ') : '';
      document.title = ((s && s.name) || 'Set') + ' | Pennysleeve';
    }
    function load(at, c) { return api('set', { id: id, sort: sort, offset: at || null }, c, 300000); }
    try {
      var d = await load(0, ctl);
      if (stale('set', ctl)) return;
      var cards = cardsOf(d);
      head(Object.assign({}, d.set, isNum(d.total) ? { cards: d.total } : null));
      if (cards.length) pager({ box: body, slot: 'setmore', first: cards, total: totalOf(d, cards), cls: 'grid', draw: function (c) { return cell(c); }, load: load });
      else fill(body, blank('No cards yet', busy() ? 'This set is still being added.' : ''));
    } catch (e) {
      if (stale('set', ctl)) return;
      shownSet = null;
      fill(body, e.code === 'NOT_FOUND' ? blank('Set not found', busy() ? 'It may still be on its way.' : '') : problem(e, function () { openSet(true); }));
    }
  }
  document.querySelectorAll('[data-sort]').forEach(function (b) {
    b.addEventListener('click', function () {
      tidyUrl(setHref(route.id) + (b.dataset.sort === 'price' ? '?sort=price' : ''));
      scrollTo(0, 0);
      openSet();
    });
  });

  /* ---------- settings (phone version) ---------- */

  function showSettings() {
    var D = window.CardData, key = h('input', { id: 'keyIn', type: 'text', autocomplete: 'off', autocapitalize: 'off', autocorrect: 'off', spellcheck: 'false', placeholder: 'Paste your key' });
    var note = h('p', { class: 'tip', role: 'status' }), old = h('input', { type: 'file', accept: '.json,application/json', hidden: true, 'aria-label': 'Choose a saved collection' });
    var form = h('form', {}, [h('label', { for: 'keyIn' }, 'PokeInvest key'), key, h('button', { class: 'btn main', type: 'submit' }, 'Save key')]);
    form.addEventListener('submit', async function (e) {
      e.preventDefault();
      if (!key.value.trim()) return;
      note.textContent = 'Checking…';
      var bad = await D.tryKey(key.value.trim());
      note.textContent = bad || 'Key saved. Graded prices are on.';
      if (!bad) { key.value = ''; key.placeholder = 'Saved'; }
    });
    old.addEventListener('change', async function () {
      try {
        var d = JSON.parse(await old.files[0].text()), rows = list(d.owned).filter(function (r) { return r && typeof r.key === 'string' && r.card && typeof r.card.id === 'string' && r.qty > 0; });
        if (!rows.length) throw new Error('none');
        var have = owned();
        keepOwned(have.concat(rows.filter(function (r) { return !have.some(function (x) { return x.key === r.key; }); })));
        back.textContent = 'Your cards are back.';
      } catch (e) { back.textContent = 'That file isn’t a saved collection.'; }
    });
    var back = h('p', { class: 'tip', role: 'status' });
    if (D.hasKey()) { key.placeholder = 'Saved. Paste a new one to change it'; note.textContent = 'Graded prices are on.'; }
    fill($('settingsBody'), [
      h('p', { class: 'tip' }, 'The key turns on eBay sold prices for graded cards and real prices by condition. It stays on this phone.'), form, note,
      h('h2', {}, 'Your collection'), h('p', { class: 'tip' }, 'It’s saved on this phone only. Save a copy now and then so you can’t lose it.'),
      h('div', { class: 'two' }, [h('button', { class: 'btn', type: 'button', onclick: function () { D.backup({ owned: owned(), worth: saved('worth') }); } }, 'Save a copy'), h('button', { class: 'btn', type: 'button', onclick: function () { old.value = ''; old.click(); } }, 'Load a copy')]), old, back,
      h('h2', {}, 'Camera'), h('p', { class: 'tip' }, 'If your iPhone keeps asking to use the camera: open the iPhone’s Settings, then Apps, Safari, Camera, and choose Allow.')
    ]);
  }

  /* ---------- scan ---------- */

  // Live camera. A tap takes the picture and looks the card up; another tap starts the next one.
  var scan = null; // { step: 'reading' | 'done' | 'none', card, ... }
  // The camera is asked for once and then kept: every new request can make an iPhone ask for permission again.
  var cam = { stream: null, state: 'off', idle: 0, dead: 0 }; // off | asking | live | blocked
  var CAM_FLAG = 'pennysleeve.v3.camera';
  var returned = false;
  // Allowing the camera can reload the page, so remember to come back to this screen.
  function flag(v) { try { if (v) sessionStorage.setItem(CAM_FLAG, String(Date.now())); else sessionStorage.removeItem(CAM_FLAG); } catch (e) { /* no matter */ } }
  function comingBack() { try { return Date.now() - Number(sessionStorage.getItem(CAM_FLAG)) < 60000; } catch (e) { return false; } }

  // An iPhone turns the picture upright by itself, so the long side is the width here. 4K if it has it, and never a cut-down picture.
  var WANT = { facingMode: { ideal: 'environment' }, width: { ideal: 3840 }, height: { ideal: 2160 }, resizeMode: { ideal: 'none' } };

  // pressed: the person tapped the button, so asking again is fine
  async function openCamera(pressed) {
    clearTimeout(cam.idle);
    if (cam.state === 'live') return wakeCamera();
    if (cam.state === 'asking') return;
    if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) { cam.state = 'blocked'; showScan(); return; }
    if (cam.state === 'blocked' && pressed !== true) {
      var said = null;
      try { said = await navigator.permissions.query({ name: 'camera' }); } catch (e) { /* this browser won't say */ }
      if (!said || said.state !== 'granted' || cam.state !== 'blocked') return;
    }
    cam.state = 'asking'; flag(!returned);
    showScan();
    try {
      var stream = await navigator.mediaDevices.getUserMedia({ audio: false, video: WANT }), track = stream.getVideoTracks()[0];
      cam.stream = stream; cam.state = 'live';
      track.addEventListener('ended', function () { if (cam.stream === stream) { dropCamera(); if (route.name === 'scan' && !document.hidden) openCamera(); } });
      $('cam').srcObject = stream;
      sharpen(track);
    } catch (e) {
      // Saying yes for the first time also lands here, just before the page reloads by itself. Keep the reminder for that.
      cam.state = 'blocked';
      showScan();
      return;
    }
    flag(false);
    if (route.name === 'scan') wakeCamera(); else restCamera();
    showScan();
    if (window.CardScanner.warm) window.CardScanner.warm();
  }
  function sharpen(track) {
    var can = {}, now = {}, more = [];
    try { can = track.getCapabilities(); now = track.getSettings(); } catch (e) { /* it won't say */ }
    if (can.focusMode && can.focusMode.indexOf('continuous') >= 0) more.push({ focusMode: 'continuous' });
    if (can.zoom && can.zoom.min <= 1 && can.zoom.max >= 1 && isNum(now.zoom) && now.zoom !== 1) more.push({ zoom: 1 });
    if (more.length) track.applyConstraints(Object.assign({}, WANT, { advanced: more })).catch(function () { /* fine as it is */ });
  }
  function wakeCamera() {
    var stream = cam.stream, track = stream.getVideoTracks()[0];
    if (track.readyState === 'ended') { dropCamera(); return openCamera(); }
    track.enabled = true;
    $('cam').play().catch(function () { /* starts by itself */ });
    // Coming back to the app, the picture returns within a moment. If it never does, the camera has to be asked for again.
    clearTimeout(cam.dead);
    cam.dead = setTimeout(function () { if (cam.stream === stream && track.muted && route.name === 'scan' && !document.hidden) { dropCamera(); openCamera(); } }, 5000);
  }
  // Leaving the Scan screen only pauses. In a browser the camera goes off after two minutes; from the Home Screen that would mean asking again.
  function restCamera() {
    if (cam.state !== 'live') return;
    cam.stream.getVideoTracks()[0].enabled = false;
    $('cam').pause();
    clearTimeout(cam.dead); idleCamera();
  }
  function idleCamera() {
    clearTimeout(cam.idle);
    if (!LONE) cam.idle = setTimeout(function () { if (route.name !== 'scan' || document.hidden) dropCamera(); }, 120000);
  }
  function dropCamera() {
    clearTimeout(cam.idle); clearTimeout(cam.dead);
    if (cam.stream) cam.stream.getTracks().forEach(function (t) { t.stop(); });
    cam.stream = null; $('cam').srcObject = null;
    if (cam.state === 'live') cam.state = 'off';
  }
  document.addEventListener('visibilitychange', function () {
    if (route.name !== 'scan') return;
    if (document.hidden) { if (cam.state === 'live') idleCamera(); }
    else { showScan(); openCamera(); }
  });

  // The picture fills the screen. Only one of quite another shape (a computer's camera in a tall window) is shown whole.
  function fitCamera() {
    var v = $('cam'), box = $('scanView'), shape = v.videoWidth / v.videoHeight / (box.clientWidth / box.clientHeight);
    if (shape > 0 && isFinite(shape)) v.classList.toggle('whole', Math.min(shape, 1 / shape) < 0.6);
  }
  ['loadedmetadata', 'resize'].forEach(function (t) { $('cam').addEventListener(t, fitCamera); });
  addEventListener('resize', fitCamera);

  // Exactly the part of the picture that is on the screen.
  async function snap() {
    var v = $('cam');
    // the first picture can take a moment to arrive after the camera turns on
    for (var n = 0; n < 40 && cam.state === 'live' && !(v.videoWidth && v.readyState > 1); n++) await new Promise(function (go) { setTimeout(go, 50); });
    var a = v.getBoundingClientRect(), vw = v.videoWidth, vh = v.videoHeight;
    if (!vw || !vh || !a.width) return null;
    var k = Math[v.classList.contains('whole') ? 'min' : 'max'](a.width / vw, a.height / vh), w = Math.min(vw, a.width / k), t = Math.min(vh, a.height / k), s = Math.min(1, 2600 / Math.max(w, t));
    var c = document.createElement('canvas');
    c.width = Math.round(w * s); c.height = Math.round(t * s);
    // A hand is never quite still: of a few pictures in a row, the sharpest one is kept.
    var ink = c.getContext('2d'), test = document.createElement('canvas'), tw = test.width = Math.round(w * s * 0.4), th = test.height = Math.round(t * s * 0.4), look = test.getContext('2d', { willReadFrequently: true }), best = -1;
    for (var turn = 0; turn < 4 && cam.state === 'live'; turn++) {
      if (turn) await new Promise(function (go) { setTimeout(go, 45); });
      look.drawImage(v, (vw - w) / 2 + w * 0.3, (vh - t) / 2 + t * 0.12, w * 0.4, t * 0.4, 0, 0, tw, th);
      var D = look.getImageData(0, 0, tw, th).data, sharp = 0;
      for (var y = 0; y < th; y += 3) for (var x = 4; x < tw; x += 2) { var at = (y * tw + x) * 4, d = D[at + 1] - D[at - 3]; sharp += d * d; }
      if (sharp > best * 1.03) { best = sharp; ink.drawImage(v, (vw - w) / 2, (vh - t) / 2, w, t, 0, 0, c.width, c.height); }
    }
    return new Promise(function (done) { c.toBlob(function (b) { if (b) b.canvas = c; done(b); }, 'image/jpeg', 0.85); });
  }
  $('shoot').addEventListener('click', async function () {
    if (scan && scan.step === 'reading') return;
    if (scan && !(scan.step === 'none' && cam.state === 'live')) { // the next card
      scan = null; showScan();
      openCamera();
      return;
    }
    if (cam.state === 'live') {
      if (cam.snapping) return;
      cam.snapping = true;
      var pic = null, before = scan;
      try { pic = await snap(); } finally { cam.snapping = false; }
      if (pic && scan === before && route.name === 'scan') startScan(pic, snap);
      return;
    }
    openCamera(true);
  });
  $('scanBack').addEventListener('click', function () { if (scan && scan.step !== 'done') scan = null; if (depth > 0) history.back(); else go('#/', true); });
  $('scanPick').addEventListener('click', function () { $('camInput').click(); });
  $('camAgain').addEventListener('click', function () { openCamera(true); });
  $('camPhoto').addEventListener('click', function () { $('camInput').click(); });
  $('camInput').addEventListener('change', function () {
    var file = this.files && this.files[0];
    this.value = ''; // so the same photo can be used twice
    if (file) startScan(file);
  });

  function showScan() {
    var step = scan && scan.step, photo = !!scan && !(step === 'none' && cam.state === 'live');
    $('scanPhoto').hidden = !photo;
    $('cam').hidden = cam.state !== 'live' || step === 'done'; // keeps running under the photo, in case another look is needed
    $('scanView').classList.toggle('busy', step === 'reading');
    $('scanOut').hidden = step !== 'done';
    $('camHelp').hidden = !!scan || cam.state !== 'blocked';
    $('shutter').hidden = step === 'done';
    document.body.classList.toggle('shooting', route.name === 'scan' && step !== 'done');
    document.querySelector('meta[name=theme-color]').content = route.name === 'scan' && step !== 'done' ? '#000000' : '#ffffff';
    $('shoot').setAttribute('aria-label', step === 'done' || step === 'none' ? 'Scan another card' : 'Scan the card');
    $('scanTip').textContent = step === 'reading' ? 'Finding your card…' : step === 'none' ? scan.why : step === 'done' ? 'Tap to scan the next card'
      : cam.state === 'live' ? 'Tap to scan' : cam.state === 'blocked' ? '' : 'Starting the camera…';
  }

  // The one card in the photo, or null. last: no better photo is coming, so the likeliest card will do.
  async function whichCard(file, last) {
    var got = await window.CardScanner.identify(file, function () {}, !last) || {}, near = list(got.near), top = near[0] ? near[0].score : 0;
    if (!got.name && !got.number && !got.label && !near.length) return null;
    var r = await api('match', { name: got.name || '', number: got.number || '', total: got.total || '', label: got.label || '', text: got.text || '', near: near.slice(0, 40).map(function (x) { return x.id + ':' + x.score; }).join(',') }, null, 300000);
    var cards = cardsOf(r), sure = got.sure || got.name && got.number || r.sure || top >= 0.77;
    // An empty table can look a little like some card.
    return cards[0] && (sure || last && (top >= 0.72 && !(near[1] && top - near[1].score < 0.05) || got.slab)) ? { got: got, cards: cards, twin: r.twin && r.twin.id ? r.twin : null } : null;
  }
  // again: takes another photo with the live camera
  async function startScan(file, again) {
    var mine = scan = { step: 'reading' }, photo = $('scanPhoto');
    begin('match');
    if (photo.src) URL.revokeObjectURL(photo.src);
    photo.src = URL.createObjectURL(file);
    if (route.name === 'scan') showScan(); else go('#/scan');
    var none = 'Couldn’t read that one. Hold still, a little farther back, and tap again.';
    try {
      if (file.type && file.type.indexOf('image/') !== 0) throw new Error('not a photo');
      var hit = null, part = null;
      for (var turn = 0; file && !hit && turn < 3; turn++) {
        try { hit = await whichCard(file, !again || turn === 2); } catch (e) { if (!again || turn === 2 || e && e.code === 'TIMEOUT') throw e; }
        if (scan !== mine) return;
        // A slab whose grade didn't come through: look again, and keep what this look did find.
        if (hit && again && turn < 2 && (hit.got.slab ? !(hit.got.slab.grade && hit.got.slab.grader) : part)) { part = hit.got.slab || !part ? hit : part; hit = null; }
        if (!hit) file = again && turn < 2 ? await again() : null;
      }
      if (scan !== mine) return;
      hit = hit && (hit.got.slab || !part) ? hit : part;
      if (!hit) throw Object.assign(new Error(none), { code: 'NONE' });
      var got = hit.got, cards = hit.cards;
      var card = cards[0], stamp = !!(got.stamp && got.stamp.found);
      // Base Set's 1st Edition cards are listed in a set of their own, next to a twin that never had the stamp.
      if (stamp && !(card.first && card.first.printing)) card = cards.find(function (c) { return c.first && c.first.printing && cleanName(c) === cleanName(card) && numberText(c) === numberText(card); }) || card;
      mine.twin = hit.twin;
      known.set(String(card.id), card);
      var data = await api('card', { id: card.id, quick: 1 }, null, 300000);
      if (scan !== mine) return;
      mine.id = String(Date.now()); mine.at = new Date().toISOString();
      var first = stamp && card.first && card.first.printing, all = list(data.printings);
      mine.card = data.card || card; mine.data = data;
      mine.printing = first || all.find(function (p) { return !/1st edition/i.test(p); }) || all[0] || '';
      mine.condition = 'NM';
      var slab = got.slab;
      if (slab) {
        mine.slab = true;
        mine.grader = GRADES[slab.grader] ? slab.grader : '';
        mine.grade = (GRADES[mine.grader] || HALVES).indexOf(String(slab.grade)) >= 0 ? String(slab.grade) : '';
      }
      mine.step = 'done';
      showResult();
    } catch (e) {
      if (scan !== mine) return;
      mine.step = 'none';
      mine.why = e && e.code === 'NONE' || !e || !e.code || e.code === 'BAD_IMAGE' ? none : e.code === 'TIMEOUT' ? 'That took too long. Tap to try again.' : String(e.message || none);
    }
    if (route.name === 'scan') showScan();
  }
  $('scanPhoto').addEventListener('error', function () { if (scan) { scan.noPhoto = true; showScan(); } });

  // The sheet is built once per scan and then only updated: replacing a list someone just used opens it again on iPhone.
  function pickList(id, label, onpick) {
    var s = h('select', { id: id });
    s.addEventListener('change', function () { onpick(s.value); showResult(); });
    return { select: s, box: h('div', {}, [h('label', { for: id }, label), s]) };
  }
  function buildResult(r) {
    var ui = r.ui = { link: h('a', { class: 'scan-card' }), price: h('div', { class: 'scan-price' }), sales: h('div', { class: 'scan-sales' }), credit: ext('https://www.pokeinvest.io', { class: 'link small' }, 'Prices by PokeInvest') };
    ui.add = h('button', { type: 'button', class: 'icon', id: 'scanAdd' }, solid('save'));
    ui.next = h('button', { type: 'button', class: 'icon', id: 'scanNext', 'aria-label': 'Close and scan the next card', onclick: function () { $('shoot').click(); } }, solid('close'));
    ui.book = h('a', { class: 'icon', 'aria-label': 'Open this card' }, solid('book'));
    ui.sort = h('select', { 'aria-label': 'Sort sales' });
    ui.tune = h('button', { type: 'button', class: 'icon', 'aria-label': 'Condition, grade and printing', 'aria-expanded': 'true', onclick: function () { ui.opts.hidden = !ui.opts.hidden; ui.tune.setAttribute('aria-expanded', String(!ui.opts.hidden)); } }, solid('tune'));
    if (r.slab) {
      ui.grader = pickList('scanGrader', 'Graded by', function (x) { r.grader = x; if (GRADES[x].indexOf(r.grade) < 0) r.grade = ''; });
      ui.grade = pickList('scanGrade', 'Grade', function (x) { r.grade = x; });
    } else {
      ui.condition = pickList('scanCondition', 'Condition', function (x) { r.condition = x; });
      ui.conds = h('div', { class: 'conds', role: 'group', 'aria-label': 'Price by condition' }, CONDITIONS.map(function (x) {
        return h('button', { type: 'button', 'aria-label': x[1], onclick: function () { r.condition = x[0]; showResult(); } }, [h('span', { class: 'k' }, x[0]), h('span', { class: 'v' }, '–')]);
      }));
      ui.printing = pickList('scanPrinting', 'Printing', function (x) { r.printing = x; });
    }
    if (r.twin) {
      var pair = {}, now = r.card.lang === 'jp' ? 'jp' : 'en';
      pair[now] = r.card; pair[now === 'jp' ? 'en' : 'jp'] = r.twin;
      ui.lang = pickList('scanLang', 'Language', function (x) { known.set(String(pair[x].id), pair[x]); r.card = pair[x]; });
      options(ui.lang.select, [['en', 'English'], ['jp', 'Japanese']], now);
    }
    ui.add.addEventListener('click', function () { addScanned(r); });
    ui.opts = h('div', { class: 'scan-opts' }, [h('div', { class: 'picks' }, [ui.grader, ui.grade, ui.condition, ui.lang, ui.printing].filter(Boolean).map(function (p) { return p.box; })), ui.conds]);
    fill($('scanOut'), [
      h('div', { class: 'scan-top' }, [
        h('div', { class: 'bar' }, [h('p', { class: 'h1' }, 'Sales'), h('span', { class: 'icons' }, [h('a', { class: 'icon', href: '#/sales', 'aria-label': 'Search cards' }, solid('search')), ui.book, ui.tune, h('span', { class: 'icon sorter' }, [solid('sort'), ui.sort])])]),
        h('div', { class: 'scan-sum' }, [ui.link, ui.add, ui.next]), ui.price
      ]),
      ui.opts, ui.sales, h('p', { class: 'more' }, ui.credit),
      h('div', { class: 'floats' }, [h('button', { type: 'button', 'aria-label': 'Scan the next card', onclick: function () { $('shoot').click(); } }, document.querySelector('[data-tab=scan] svg').cloneNode(true)), h('a', { href: '#/sales', 'aria-label': 'Search cards' }, solid('search'))])
    ]);
    $('scanOut').scrollTop = 0;
  }
  // Puts the card itself on the sheet: once per scan, and again when the other language is picked.
  function drawScanned(r) {
    var c = r.card, ui = r.ui;
    ui.shown = c; r.asked = r.listed = null; r.sold = null; r.full = r.missed = false;
    ui.sum = h('span', { class: 'sum' });
    fill(ui.link, [picture([c.image, c.imageLarge], '', '', true), ui.sum]);
    function got(d) { if (scan !== r || r.card.id !== c.id) return false; if (d) r.data = d; return true; }
    if (String(r.data.card && r.data.card.id) !== String(c.id)) {
      r.data = { card: c };
      api('card', { id: c.id, quick: 1 }, null, 300000).then(function (d) { if (!r.full && got(d)) showResult(); }, function () { /* the full answer says what is wrong */ });
    }
    if (!r.slab) api('card', { id: c.id }, null, 300000).then(function (full) { if (got(full)) r.full = true; }, function () { if (got()) r.full = r.missed = true; }).then(function () { if (got()) showResult(); });
  }
  // Keeps the scan, with the price last shown for it, in the list on the phone.
  function noteScan(r) {
    var v = scanVersion(r), p = scanWorth(r), row = Object.assign({ id: r.id, at: r.at, card: slimCard(r.card), price: p.price, from: p.from || null, estimate: !!p.estimate, overall: r.slab ? false : p.overall }, v);
    var rows = scans(), old = rows.find(function (x) { return x.id === r.id; });
    if (old && JSON.stringify(old) === JSON.stringify(row)) return;
    save('scans', [row].concat(rows.filter(function (x) { return x.id !== r.id && !(x.card.id === row.card.id && (x.grader || '') === (row.grader || '') && (x.grade || '') === (row.grade || '')); })).slice(0, 50));
  }
  function scanVersion(r) { return { printing: r.printing || null, condition: r.slab ? null : r.condition, grader: r.slab ? r.grader : null, grade: r.slab ? r.grade : null }; }
  function scanOwned(r) { var key = ownKey(r.card.id, scanVersion(r)); return owned().find(function (o) { return o.key === key; }); }
  function scanWorth(r) {
    if (!r.slab) return rawPrice(r.data, r.printing, r.condition);
    return r.sold || { price: null };
  }
  function addScanned(r) {
    var c = r.card, v = scanVersion(r), have = scanOwned(r), p = scanWorth(r);
    var row = have ? Object.assign({}, have, { qty: have.qty + 1 }) : Object.assign({ added: new Date().toISOString(), price: p.price, at: p.at || null, overall: r.slab ? null : p.overall, estimate: !!p.estimate, share: p.share || null, from: p.from || null, cost: null }, v, { key: ownKey(c.id, v), card: slimCard(c), qty: 1 });
    keepOwned([row].concat(owned().filter(function (o) { return o.key !== row.key; })));
    toast(have ? 'Added. You have ' + row.qty : 'Added to your collection');
    showResult();
  }
  function showResult() {
    var r = scan, slab = !!r.slab, c = r.card;
    if (!r.ui || !$('scanOut').contains(r.ui.link)) buildResult(r);
    if (r.ui.shown !== c) drawScanned(r);
    var d = r.data;
    var prints = [].concat(d.printings || []).map(String);
    // Prices are kept by printing, so one is always chosen. The first ones are those with a price.
    if (prints.length && prints.indexOf(r.printing) < 0) r.printing = prints.find(function (p) { return !/1st edition/i.test(p); }) || prints[0];
    var ui = r.ui;
    if (ui.lang) ui.lang.select.value = c.lang === 'jp' ? 'jp' : 'en';
    var href = cardHref(c.id, Object.assign({}, slab ? { view: 'graded', grader: r.grader, grade: r.grade } : { condition: r.condition }, { printing: r.printing }));
    ui.link.setAttribute('href', href); ui.book.setAttribute('href', href);
    ui.sum.textContent = [slab ? 'Grade: ' + (r.grade || '?') + ', Grader: ' + (r.grader || '?') : 'Condition: ' + CONDITIONS.find(function (x) { return x[0] === r.condition; })[1],
      /1st edition|reverse/i.test(r.printing) && 'Printing: ' + r.printing, c.lang === 'jp' && 'Language: Japanese', 'Card: ' + [c.year, c.setName, nameLine(c)].filter(Boolean).join(' ')].filter(Boolean).join(', ');
    if (slab) {
      options(ui.grader.select, (r.grader ? [] : [['', 'Pick']]).concat(Object.keys(GRADES).map(same)), r.grader);
      options(ui.grade.select, (r.grade ? [] : [['', 'Pick']]).concat((GRADES[r.grader] || HALVES).map(same)), r.grade);
      gradedPrice(r);
    } else {
      var p = scanWorth(r), wait = p.price === null && !r.full;
      fill(ui.price, [p.price !== null && h('b', {}, money(p.price)), h('span', {}, wait ? 'Getting the price…' : p.price === null && r.missed ? 'Prices didn’t load. Try again later.' : priceNote(p, d))]);
      options(ui.condition.select, CONDITIONS, r.condition);
      ui.conds.hidden = p.price === null || !!p.from;
      CONDITIONS.forEach(function (x, i) {
        var b = ui.conds.children[i], q = rawPrice(d, r.printing, x[0]);
        b.setAttribute('aria-pressed', String(x[0] === r.condition));
        b.lastChild.textContent = q.price === null ? '–' : brief(q.price);
      });
      options(ui.printing.select, prints.map(same), r.printing);
      ui.printing.box.hidden = prints.length < 2;
      rawSales(r);
    }
    var have = scanOwned(r), now = scanWorth(r);
    if (have && !isNum(have.price) && isNum(now.price)) repriceOwned(c.id, Object.assign({ at: new Date().toISOString() }, now, scanVersion(r))); // added before its price arrived
    ui.add.setAttribute('aria-label', have ? 'In your collection: ' + have.qty + '. Add another' : 'Add to collection');
    ui.add.setAttribute('aria-pressed', String(!!have));
    noteScan(r);
    ui.add.disabled = slab && !(r.grader && r.grade);
    ui.credit.hidden = !!ui.sales.querySelector('.ask-key') || !!ui.price.querySelector('.ask-key');
  }
  // Under an ungraded card: copies that sold lately. The short wait saves the lookup when the next card is scanned right away.
  async function rawSales(r) {
    var c = r.card, box = r.ui.sales, key = c.id + '|' + r.printing;
    function draw() {
      var d = r.recent, rows = list(d.sales).filter(function (s) { return (!s.condition || s.condition === r.condition) && (!s.printing || !r.printing || s.printing === r.printing); }).map(function (s) { return Object.assign({ t: Date.parse(s.date) || 0 }, s); });
      var now = key + '|' + r.condition; if (r.drawn === now) return; r.drawn = now;
      fill(box, rows.length ? [salesList(rows, { card: c, sort: r.ui.sort }), h('p', { class: 'quiet' }, 'eBay sellers don’t always say the condition.' + (d.dropped ? ' ' + plural(d.dropped, 'very low sale') + ' left out, likely fakes or damaged.' : ''))] : quiet('No recent sales found.'));
    }
    if (r.listed === key) { if (r.recent) draw(); return; }
    r.listed = key; r.recent = r.drawn = null;
    function current() { return scan === r && r.listed === key && r.card.id === c.id; }
    fill(box, ghosts(3));
    await new Promise(function (go) { setTimeout(go, 1200); });
    if (!current()) return;
    try {
      var d = await api('recent', { id: c.id, printing: r.printing }, null, 300000);
      if (!current()) return;
      r.recent = d; draw();
    } catch (e) {
      if (!current()) return;
      fill(box, needsKey(e) ? askKey(e) : quiet(e.code === 'LIMIT' ? 'This month’s free lookups are used up.' : 'Recent sales didn’t load.'));
    }
    r.ui.credit.hidden = !!box.querySelector('.ask-key');
  }
  // A slab is worth its graded price, never the raw one.
  async function gradedPrice(r) {
    var want = [r.card.id, r.grader, r.grade, r.printing].join('|');
    if (r.asked === want) return; // already shown, or on its way
    r.asked = want; r.sold = null;
    var ebay = 'https://www.ebay.com/sch/i.html?' + new URLSearchParams({ _nkw: [r.card.lang === 'jp' ? 'Japanese' : '', /\//.test(numberText(r.card)) ? cleanName(r.card).replace(/\s*\(.*?\)/g, '') : cleanName(r.card).replace(/[()]/g, ''), numberText(r.card), /1st edition|reverse/i.test(r.printing) ? r.printing : '', r.grader + ' ' + r.grade].join(' ').replace(/\s+/g, ' ').trim(), LH_Sold: '1', LH_Complete: '1' });
    function current() { return scan === r && r.asked === want; }
    function say(big, small, link) { if (current()) fill(r.ui.price, [big && h('b', {}, big), h('span', {}, small), link && ext(ebay, { class: 'link' }, 'See sold on eBay')]); }
    fill(r.ui.sales, r.grade && r.grader ? ghosts(3) : []);
    if (!r.grade || !r.grader) return say('', r.grade ? 'Couldn’t read who graded it. Pick it below.' : r.grader ? 'Pick the grade below.' : 'Couldn’t read the grade. Pick it below.');
    say('', 'Getting the price…');
    try {
      var d = await api('graded', { id: r.card.id, grader: r.grader, grade: r.grade, printing: r.printing }, null, 300000), e = d.estimate || {}, m = d.middle || {}, at = new Date().toISOString();
      if (!current()) return;
      var rows = mergeSales(chartRows(d), list(d.sales));
      fill(r.ui.sales, rows.length ? salesList(rows, { card: r.card, sort: r.ui.sort }) : []);
      if (isNum(e.price)) { r.sold = { price: e.price, at: at }; say(money(e.price), 'From ' + plural(e.used, 'eBay sale'), true); }
      else if (isNum(m.price)) { r.sold = { price: m.price, at: at, from: 'sold' }; say(money(m.price), soldNote(m, r.grader + ' ' + r.grade + ' '), true); }
      else say('', 'No recent ' + r.grader + ' ' + r.grade + ' sales', true);
      if (r.sold) showResult();
      if (rows.length < 10) moreSales(r, rows, ebay, current);
    } catch (e) {
      if (!current()) return;
      fill(r.ui.sales, []);
      if (needsKey(e)) return fill(r.ui.price, askKey(e)); // stays while someone is typing
      say('', e.code === 'LIMIT' ? 'This month’s free lookups are used up.' : 'Graded prices didn’t load.', true);
      r.asked = null; // the next change asks again
    }
  }

  // Hardly any sales in this grade: the full eBay list one tap away, and the same card's sales in other grades.
  async function moreSales(r, rows, ebay, current) {
    var label = r.grader + ' ' + r.grade, sort = r.ui.sort, first = rows.length ? sort.onchange : null, box = h('div', {}, ghosts(2));
    r.ui.sales.append(h('div', { class: 'on-ebay' }, ext(ebay, { class: 'btn main' }, 'See all ' + label + ' sold on eBay')), box);
    try {
      var d = await api('grades', { id: r.card.id, printing: r.printing }, null, 300000);
      if (!current()) return;
      var other = list(d.sales).filter(function (s) { return s.grader + ' ' + s.grade !== label; }).map(function (s) { return Object.assign({ t: Date.parse(s.date) || 0 }, s); });
      fill(box, other.length ? [h('h2', { class: 'other' }, 'Other grades'), salesList(other, { card: r.card, sort: sort })] : []);
      var second = sort.onchange;
      if (other.length) sort.onchange = function () { if (first) first(); second(); };
    } catch (e) { fill(box, []); }
  }

  /* ---------- card page ---------- */

  var cur = null; // the open card: { id, data, demo, loadedAt }
  var pick = { mode: 'raw', printing: '', condition: 'NM', grader: 'PSA', grade: '10' };

  // Changes a list in place and only where needed. One that is open or in use is left alone until it's done with.
  function options(sel, pairs, value) {
    var now = Array.from(sel.options), alike = now.length === pairs.length && pairs.every(function (p, i) { return now[i].value === p[0]; });
    if (alike && pairs.every(function (p, i) { return now[i].textContent === p[1]; })) sel.later = null;
    else if (sel === document.activeElement) sel.later = pairs;
    else {
      sel.later = null;
      if (alike) pairs.forEach(function (p, i) { if (now[i].textContent !== p[1]) now[i].textContent = p[1]; });
      else fill(sel, pairs.map(function (p) { return h('option', { value: p[0] }, p[1]); }));
    }
    if (sel.value !== value) sel.value = value;
  }
  document.addEventListener('focusout', function (e) {
    var sel = e.target, rows = sel.later;
    if (!rows) return;
    sel.later = null;
    // After the choice itself has been dealt with.
    setTimeout(function () { if (!sel.later && sel !== document.activeElement) options(sel, rows, sel.value); }, 0);
  });
  // Picking an option by touch or mouse closes the list for good. With the arrow keys the list stays in use.
  var typed = false;
  document.addEventListener('keydown', function (e) { typed = e.target.tagName === 'SELECT'; }, true);
  ['pointerdown', 'touchstart'].forEach(function (t) { document.addEventListener(t, function () { typed = false; }, { capture: true, passive: true }); });
  document.addEventListener('change', function (e) { if (e.target.tagName === 'SELECT' && !typed) e.target.blur(); }, true);
  function same(v) { return [v, v]; }
  options($('condition'), CONDITIONS, 'NM');
  options($('grader'), Object.keys(GRADES).map(same), 'PSA');

  function readPicks(qs) {
    var c = qs.get('condition'), g = qs.get('grader'), n = qs.get('grade');
    pick = { mode: qs.get('view') === 'graded' ? 'graded' : 'raw', printing: qs.get('printing') || '', condition: 'NM', grader: 'PSA', grade: '10' };
    if (CONDITIONS.some(function (x) { return x[0] === c; })) pick.condition = c;
    if (Object.prototype.hasOwnProperty.call(GRADES, g)) pick.grader = g;
    if (GRADES[pick.grader].indexOf(n) >= 0) pick.grade = n;
  }
  function savePicks() {
    var qs = new URLSearchParams();
    if (pick.mode === 'graded') qs.set('view', 'graded');
    if (pick.grader !== 'PSA') qs.set('grader', pick.grader);
    if (pick.grade !== '10') qs.set('grade', pick.grade);
    if (pick.printing) qs.set('printing', pick.printing);
    if (pick.condition !== 'NM') qs.set('condition', pick.condition);
    tidyUrl('#/card/' + encodeURIComponent(cur.id) + (String(qs) ? '?' + qs : ''));
  }
  function showPicks() {
    document.querySelectorAll('input[name=mode]').forEach(function (r) { r.checked = r.value === pick.mode; });
    $('rawPane').hidden = pick.mode !== 'raw';
    $('gradedPane').hidden = pick.mode !== 'graded';
    $('livePane').hidden = pick.mode !== 'graded'; // raw prices are TCGplayer only
    $('condition').value = pick.condition;
    $('grader').value = pick.grader;
    options($('grade'), GRADES[pick.grader].map(same), pick.grade);
    showTags();
    showGrades();
    showOwn();
  }
  function showTags() {
    var c = cur && known.get(cur.id);
    fill($('cardTags'), [
      langTag(c), pick.mode === 'graded' && h('span', { class: 'tag ' + pick.grader }, pick.grader + ' ' + pick.grade),
      c && c.rarity && h('span', { class: 'tag' }, c.rarity)
    ]);
  }
  // Values already looked up for this card, by grade. The rest load when tapped, to save free lookups.
  var graded = {};
  function gradeKey(g) { return [cur.id, pick.printing || '', pick.grader, g].join('|'); }
  function showGrades() {
    if (!cur) return;
    var held = $('gradeStrip').contains(document.activeElement), few = ['10', '9', '8', '7', '6'];
    if (few.indexOf(pick.grade) < 0) few = few.slice(0, 4).concat(pick.grade).sort(function (a, b) { return b - a; });
    fill($('gradeStrip'), few.map(function (g) {
      var v = graded[gradeKey(g)];
      return h('button', { type: 'button', 'aria-pressed': String(g === pick.grade), 'aria-label': pick.grader + ' ' + g + ', ' + (isNum(v) ? money(v) : v === null ? 'no sales' : 'tap to load'),
        onclick: function () { pick.grade = $('grade').value = g; gradeChanged(); } }, [h('span', { class: 'k' }, pick.grader + ' ' + g), h('span', { class: 'v' }, isNum(v) ? brief(v) : v === null ? 'None' : 'Show')]);
    }));
    if (held) { var on = $('gradeStrip').querySelector('[aria-pressed=true]'); if (on) on.focus({ preventScroll: true }); }
  }
  function pairs(items) {
    return h('dl', { class: 'pairs' }, items.filter(Boolean).map(function (s) {
      return h('div', {}, [h('dt', { class: 'k' }, s[0]), h('dd', { class: 'v' }, [s[1], s[2] && h('span', { class: 'sub' }, ' ' + s[2])])]);
    }));
  }
  function bigPrice(n, notes) { return h('div', { class: 'price' }, [h('strong', {}, money(n))].concat(notes)); }

  // HP, attacks and the rest arrive with the card's prices.
  function extras() { return cur && cur.data && cur.data.details || {}; }
  function factPairs() {
    var x = extras();
    return [['Type', x.type], ['HP', x.hp], ['Stage', x.stage], ['Weakness', x.weakness], ['Resistance', x.resistance], ['Retreat cost', x.retreat], ['Artist', x.artist]]
      .filter(function (p) { return p[1]; });
  }
  function cardText() {
    var x = extras(), moves = list(x.attacks);
    return [
      moves.length > 0 && h('div', { class: 'sec' }, h('h2', {}, moves.length > 1 ? 'Attacks' : 'Attack')),
      moves.length > 0 && h('ul', { class: 'moves' }, moves.map(function (m) {
        return h('li', {}, [h('div', { class: 'move' }, [h('b', {}, m.name), m.damage && h('b', {}, m.damage)]), m.cost && h('span', { class: 'k' }, m.cost), m.text && h('p', {}, m.text)]);
      })),
      x.text && h('div', { class: 'sec' }, h('h2', {}, 'Card text')), x.text && h('p', { class: 'words' }, x.text),
      x.flavor && h('p', { class: 'words flavor' }, x.flavor)
    ];
  }

  var pictured = '';
  function showHead(c) {
    $('cardName').textContent = c ? nameLine(c) : 'Card';
    $('cardSet').textContent = c ? setLine(c) : '';
    var urls = c ? [c.imageLarge, c.image] : [], tag = cur.id + urls.join(' ');
    if (tag !== pictured) { // the same picture is never loaded twice
      pictured = tag;
      fill($('cardImg'), c ? picture(urls, cleanName(c), 'No picture', true) : h('span', { class: 'pic' }));
    }
    document.title = (c ? cleanName(c) : 'Card') + ' | Pennysleeve';
    fill($('facts'), c ? [h('div', { class: 'sec' }, h('h2', {}, 'Card details')), pairs([
      ['Set', c.setId ? h('a', { class: 'link', style: 'min-height:0;font-size:14px;font-weight:700', href: setHref(c.setId) }, c.setName || 'Open set') : c.setName || '–'],
      ['Number', numberText(c) || '–'], ['Rarity', c.rarity || '–'], ['Year', c.year ? String(c.year) : '–']
    ].concat(factPairs()))].concat(cardText()) : []);
    showTags();
  }

  function openCard() {
    var before = JSON.stringify(pick);
    readPicks(route.qs);
    if (cur && cur.id === route.id && Date.now() - cur.loadedAt < 60000 && before === JSON.stringify(pick) && $('cardMissing').hidden) {
      showHead(cur.data && cur.data.card || known.get(cur.id));
      refreshStatus();
      return;
    }
    var me = cur = { id: route.id, data: null, demo: undefined, loadedAt: Date.now() };
    editing = false;
    ['card', 'graded', 'live'].forEach(begin);
    $('cardMissing').hidden = true;
    $('cardBody').hidden = false;
    $('printWrap').hidden = $('versionWrap').hidden = true;
    options($('printing'), pick.printing ? [same(pick.printing)] : [], pick.printing);
    showPicks(); showWatch();
    showHead(known.get(me.id));
    ['rawOut', 'gradedOut'].forEach(function (id) { fill($(id), waiter()); });
    fill($('liveOut'), quiet('Loading…'));
    // Learn whether prices are sample or real before anything is remembered.
    var ready = refreshStatus();
    if (demo === undefined || demo === null) ready.then(start); else start();
    function start() {
      if (cur !== me || me.demo !== undefined) return;
      me.demo = demo;
      remember(me);
      loadRaw();
      if (pick.mode === 'graded') { loadGraded(); loadLive(); }
    }
  }

  // Holds the room for a price while it's on its way.
  function waiter() { return h('div', { class: 'price ghost wait' }, [h('span', { class: 'sr' }, 'Loading'), h('i', { style: 'width:45%;height:32px' }), h('i', { style: 'width:60%' }), h('i', { style: 'width:100%;height:150px;margin-top:18px' })]); }
  async function loadRaw() {
    var me = cur, ctl = begin('card');
    fill($('rawOut'), waiter());
    // What is already on the phone shows at once; the rest follows.
    if (window.CardData) api('card', { id: me.id, quick: 1 }).then(function (d) {
      if (stale('card', ctl) || me.data) return;
      me.data = d; me.quick = true;
      if (d.card && d.card.id) { known.set(me.id, d.card); showHead(d.card); }
      printings(d); showRaw();
    }, function () { /* the full answer says what is wrong */ });
    function printings(d) {
      var prints = Array.isArray(d.printings) && d.printings.length ? d.printings.map(String) : Object.keys(d.marketByPrinting || {});
      if (prints.indexOf(pick.printing) < 0) pick.printing = '';
      ['printing', 'version'].forEach(function (id) { options($(id), prints.map(same), pick.printing || prints[0] || ''); });
      $('printWrap').hidden = $('versionWrap').hidden = prints.length < 2;
    }
    try {
      var d = await api('card', { id: me.id }, ctl, 300000);
      if (stale('card', ctl)) return;
      me.data = d; me.quick = false;
      if (d.card && d.card.id) {
        known.set(me.id, d.card);
        showHead(d.card);
        me.first = true;
      }
      printings(d);
      // The graded price can arrive before the list of printings does.
      if (me.graded && !me.graded.printing) me.graded.printing = $('version').value || null;
      if (me.first) remember(me, me.graded);
      showOwn();
      showRaw();
    } catch (e) {
      if (stale('card', ctl)) return;
      if (e.code === 'NOT_FOUND' && !known.has(me.id)) {
        ['graded', 'live'].forEach(begin);
        $('cardBody').hidden = true;
        $('cardMissing').hidden = false;
        fill($('cardMissing'), [blank('Card not found', busy() ? 'It may still be on its way.' : 'Try searching for it.'), h('p', { class: 'more' }, h('a', { class: 'link', href: '#/' }, 'Search'))]);
        return;
      }
      fill($('rawOut'), problem(e, loadRaw));
    }
  }

  // The exact condition price, or the overall market price marked as such.
  function rawPrice(d, printing, condition) {
    var at = d.updatedAt && !isNaN(Date.parse(d.updatedAt)) ? d.updatedAt : new Date().toISOString();
    var row = d.conditionPrices === false ? null : list(d.prices).find(function (p) {
      return p.condition === condition && (!printing || p.printing === printing) && isNum(p.price);
    });
    var overall = (d.marketByPrinting || {})[printing];
    function share(p) { return condition !== 'NM' && overall > 0 ? p / overall : null; } // lets the collection follow the market
    if (row) return { price: row.price, at: at, overall: false, sales: row.sales || null, share: share(row.price) };
    if (!isNum(overall)) { // no market price: a listing, then what copies sold for. Neither says which condition it was.
      var r = (d.ranges || {})[printing] || {}, m = d.middle && (d.middle.printing || '') === (printing || '') ? d.middle : null, listed = r.low > 0 ? r.low : r.mid;
      if (listed > 0) return { price: listed, at: at, overall: true, from: r.low > 0 ? 'low' : 'mid' };
      return m ? { price: m.price, at: at, overall: true, from: 'sold', middle: m } : { price: null, at: at, overall: true };
    }
    if (condition === 'NM') return { price: overall, at: at, overall: true };
    // No sales for this condition: work down from the nearest better one that has a price.
    var order = CONDITIONS.map(function (c) { return c[0]; }), from = overall, start = 'NM';
    for (var i = order.indexOf(condition) - 1; i > 0; i--) {
      var better = list(d.prices).find(function (p) { return p.condition === order[i] && (!printing || p.printing === printing) && isNum(p.price); });
      if (better) { from = better.price; start = order[i]; break; }
    }
    var guess = Math.round(from * WORN[condition] / WORN[start] * 100) / 100;
    return { price: guess, at: at, overall: true, estimate: true, share: share(guess) };
  }

  function soldNote(m, what) {
    return m.last ? 'Latest ' + what + 'sale' + (m.date ? ', ' + day(m.date) : '') + ' (' + plural(m.sales, 'sale') + ' found)' : 'Middle of ' + plural(m.sales, 'recent ' + what + 'sale');
  }
  // Says where a price comes from, in one line.
  function priceNote(p, d) {
    if (p.price === null) return d.missed === 'NO_KEY' ? 'No TCGplayer price for this one' : d.missed ? 'Prices didn’t load. Try again later.' : 'No recent sales';
    if (p.from === 'sold') return soldNote(p.middle, '') + ', any condition';
    if (p.from) return (p.from === 'low' ? 'Lowest' : 'Middle') + ' listing on TCGplayer, any condition';
    return p.estimate ? 'Rough estimate' : p.sales ? 'Middle of ' + plural(p.sales, 'recent sale') : p.overall ? 'TCGplayer market price' : 'TCGplayer price';
  }

  function showRaw() {
    var me = cur, d = me && me.data;
    if (!d) return;
    var printing = $('printing').value, cond = CONDITIONS.find(function (c) { return c[0] === pick.condition; });
    var p = rawPrice(d, printing, cond[0]), exact = p.price !== null && !p.overall, any = list(d.prices).length > 0;
    var range = (d.ranges || {})[printing] || {}, held = $('rawOut').contains(document.activeElement);
    var why = d.conditionPrices === false ? null
      : 'No ' + cond[1] + ' price, so this is the overall one.';
    var url = d.card && d.card.tcgplayerUrl;
    if (me.quick && p.price === null) return; // the full answer may still have one
    fill($('rawOut'), [
      bigPrice(p.price, p.price === null ? [h('p', {}, priceNote(p, d) + '.')] : p.from ? [h('p', {}, priceNote(p, d))]
        : exact ? [h('p', {}, cond[1] + (p.sales ? ', middle price of ' + plural(p.sales, 'recent sale') : ' on TCGplayer'))] : p.estimate ? [h('p', {}, 'Estimated ' + cond[1] + ' price'), h('p', {}, 'Not enough recent sales, so this is a rough guess')] : [h('p', {}, 'Market price on TCGplayer'), why && h('p', {}, why)].filter(Boolean)),
      p.price === null || p.from ? null : h('div', { class: 'conds', role: 'group', 'aria-label': 'Price by condition' }, CONDITIONS.map(function (c) {
        var x = rawPrice(d, printing, c[0]), has = x.price !== null;
        return h('button', {
          type: 'button', 'aria-pressed': String(c[0] === pick.condition), 'aria-label': c[1] + ', ' + (has ? money(x.price) : 'no price'),
          onclick: function () { setCondition(c[0]); }
        }, [h('span', { class: 'k' }, c[0]), h('span', { class: 'v' }, has ? brief(x.price) : '–')]);
      })),
      pairs([
        ['Market price', money((d.marketByPrinting || {})[printing])], ['Lowest listing', money(range.low)],
        ['Mid', money(range.mid)], ['High', money(range.high)],
        ['Printing', printing || '–'], ['Updated', ago(d.updatedAt)]
      ]),
      h('div', { class: 'foot-note' }, [h('span', {}, ['Prices from TCGplayer', d.sold && ' and ', d.sold && ext('https://www.pokeinvest.io', { class: 'link' }, 'Prices by PokeInvest')].filter(Boolean)), safeUrl(url) && ext(url, { class: 'link' }, 'Open listing')])
    ]);
    if (held) { var on = $('rawOut').querySelector('[aria-pressed=true]'); if (on) on.focus({ preventScroll: true }); }
    if (pick.mode !== 'raw' || me.quick) return;
    $('say').textContent = (exact ? cond[1] + ' ' : p.estimate ? 'Estimated ' + cond[1] + ' ' : p.from ? priceNote(p, d) + ' ' : 'Market price ') + (p.price === null ? priceNote(p, d) : money(p.price));
    if (p.price !== null) remember(me, { price: p.price, at: p.at, overall: p.overall, estimate: p.estimate, share: p.share, from: p.from || null, printing: printing, condition: cond[0], grader: null, grade: null });
  }
  function setCondition(c) { pick.condition = c; $('condition').value = c; savePicks(); showRaw(); showOwn(); }

  // A plain eBay search, for when the app can't look listings up itself.
  function ebaySearch(sold) {
    var c = known.get(cur.id);
    if (!c) return null;
    var words = [c.lang === 'jp' ? 'Japanese' : '', cleanName(c).replace(/[()]/g, ''), numberText(c), /1st edition|reverse/i.test(pick.printing) ? pick.printing : '', pick.mode === 'graded' ? pick.grader + ' ' + pick.grade : ''].join(' ').trim();
    return 'https://www.ebay.com/sch/i.html?' + new URLSearchParams(Object.assign({ _nkw: words }, sold ? { LH_Sold: '1', LH_Complete: '1' } : { _sop: '15' }));
  }

  async function loadGraded() {
    var me = cur, ctl = begin('graded'), want = { grader: pick.grader, grade: pick.grade }, printing = pick.printing, label = want.grader + ' ' + want.grade, out = $('gradedOut');
    me.graded = null;
    fill(out, waiter());
    try {
      var d = await api('graded', { id: me.id, grader: want.grader, grade: want.grade, printing: printing }, ctl, 300000);
      if (stale('graded', ctl)) return;
      var sales = list(d.sales), n = sales.length, kids = [], est = d.estimate || {}, mid = d.middle || {}, value = isNum(est.price) ? est.price : isNum(mid.price) ? mid.price : null;
      var past = chartRows(d);
      if (!n && value !== null) {
        kids.push(bigPrice(value, [h('p', {}, soldNote(mid, label + ' '))]), quiet('No eBay sales to list.', 'See sold on eBay', ebaySearch(true)));
        $('say').textContent = soldNote(mid, label + ' ') + ', ' + money(value);
      } else if (!n) kids.push(quiet('No recent ' + label + ' sales.', 'See sold on eBay', ebaySearch(true)));
      else if (isNum(est.price)) {
        kids.push(bigPrice(est.price, [
          h('p', {}, 'Estimated ' + label + ' value from ' + plural(est.used, 'sale')),
          h('p', { class: 'sure ' + est.level }, [h('strong', {}, { high: 'High', medium: 'Medium', low: 'Low' }[est.level] + ' confidence'), ': ' + est.why]),
          isNum(est.low) && h('p', {}, 'Most sales land between ' + brief(est.low) + ' and ' + brief(est.high)),
          est.ignored > 0 && h('p', {}, plural(est.ignored, 'unusual sale') + ' left out'),
          change(past.filter(function (s) { return !s.odd; }), Math.min(n, 5))
        ].filter(Boolean)));
        $('say').textContent = label + ' estimate ' + money(est.price) + ', ' + est.level + ' confidence';
      } else if (value !== null) kids.push(bigPrice(value, [h('p', {}, soldNote(mid, label + ' '))]));
      else kids.push(quiet('No estimate for these sales.'));
      var grid = h('div'), all = mergeSales(past, sales), last = all.slice().sort(function (a, b) { return b.t - a.t; })[0];
      var showStats = function (rows, span) {
        var prices = rows.map(function (s) { return s.price; }), when = span ? 'past ' + span : '';
        fill(grid, pairs([
          ['Last sold', money(last.price), day(last.date).replace(/, \d{4}$/, '')], ['Sales', String(rows.length), when],
          ['High', money(Math.max.apply(null, prices)), when], ['Low', money(Math.min.apply(null, prices)), when]
        ]));
      };
      if (past.length > 1) {
        kids.push(chart({ id: 'sales', all: past, area: true, latest: 'Last sale ', at: 'Sold ', every: 'All sales', name: 'Sales chart',
          label: 'Sale prices over time. Use the arrow keys to read each sale.', onRange: showStats }), grid);
      } else if (all.length) { showStats(all, ''); kids.push(grid); }
      if (all.length) kids.push(salesList(all, { card: known.get(me.id) }));
      var a = d.attribution, text = a && a.text || d.source && 'Source: ' + d.source;
      if (text) kids.push(h('div', { class: 'foot-note' }, a && safeUrl(a.url) ? ext(a.url, { class: 'link' }, text) : text));
      fill(out, kids);
      if (cur === me) { graded[[me.id, printing || '', want.grader, want.grade].join('|')] = value; showGrades(); }
      if (value !== null) {
        me.graded = Object.assign({ price: value, from: isNum(est.price) ? null : 'sold', at: new Date().toISOString(), overall: false, printing: printing || $('version').value || null, condition: null }, want);
        remember(me, me.graded);
      }
    } catch (e) {
      if (stale('graded', ctl)) return;
      fill(out, needsKey(e) ? [askKey(e), ebaySearch(true) && quiet('Or look it up yourself.', 'See sold on eBay', ebaySearch(true))] : e.code === 'NO_KEY' && !window.CardData ? quiet('Graded sales aren’t set up yet.', 'See sold on eBay', ebaySearch(true)) : problem(e, loadGraded));
    }
  }

  function chartRows(d) {
    return list(d.history).map(function (s) { return { t: Date.parse(s.date), date: s.date, price: s.price, used: s.used, odd: s.odd }; })
      .filter(function (s) { return isNum(s.t) && isNum(s.price); }).sort(function (a, b) { return a.t - b.t; });
  }
  function mean(rows) { return rows.reduce(function (t, s) { return t + s.price; }, 0) / rows.length; }
  // Compares like with like: the last n sales against the n before them.
  function change(past, n) {
    if (n < 3 || past.length < n * 2) return null;
    var before = mean(past.slice(-2 * n, -n)), pct = (mean(past.slice(-n)) / before - 1) * 100;
    if (!isNum(pct)) return null;
    var flat = Math.abs(pct) < 0.05;
    return h('p', { class: 'change' }, [
      h('strong', { class: flat ? '' : pct > 0 ? 'up' : 'down' }, flat ? 'No change' : (pct > 0 ? '+' : '−') + Math.abs(pct).toFixed(1) + '%'),
      ' vs the ' + n + ' sales before'
    ]);
  }

  // Every charted sale, with the title and link filled in for the few that have them.
  function mergeSales(past, sales) {
    var left = sales.slice();
    var rows = past.map(function (p) {
      var i = left.findIndex(function (s) { return Date.parse(s.date) === p.t && s.price === p.price; });
      return i < 0 ? { date: p.date, t: p.t, price: p.price, odd: p.odd } : Object.assign({}, left.splice(i, 1)[0], { t: p.t, odd: p.odd });
    });
    return rows.concat(left.map(function (s) { return Object.assign({}, s, { t: Date.parse(s.date) || 0 }); }));
  }
  // o.card: whose picture goes with the sales. o.sort: a dropdown kept somewhere else on the screen.
  function salesList(rows, o) {
    var shown = o.sort ? rows.length : 10, box = h('div'), c = o.card || {};
    var order = {
      newest: function (a, b) { return b.t - a.t; },
      highest: function (a, b) { return b.price - a.price || b.t - a.t; },
      lowest: function (a, b) { return a.price - b.price || b.t - a.t; }
    };
    var select = o.sort || h('select', { 'aria-label': 'Sort sales' });
    if (!select.options.length) fill(select, [['newest', 'Newest'], ['highest', 'Highest'], ['lowest', 'Lowest']].map(function (x) { return h('option', { value: x[0] }, x[1]); }));
    select.onchange = draw;
    function draw() {
      var sorted = rows.slice().sort(order[select.value || 'newest']);
      fill(box, [h('ol', {}, sorted.slice(0, shown).map(function (s) {
        var body = [picture([c.image, c.imageLarge]), h('span', { class: 'mid' }, [
          h('span', { class: 'src' }, (s.from || 'eBay') + (s.grade ? ' - ' + s.grader + ' ' + s.grade : '') + (s.odd ? ' - left out' : '')), h('span', { class: 'title' }, s.title || nameLine(c)),
          h('span', { class: 'ends' }, [h('span', {}, [h('span', { class: 'k' }, [SALE_TYPES[s.type] || 'Sold', s.condition].filter(Boolean).join(' - ')), h('span', { class: 'when' }, day(s.date))]), pair('Price', money(s.price))])
        ])];
        return h('li', { class: 'row sale' }, safeUrl(s.url) ? ext(s.url, {}, body) : h('div', {}, body));
      })), rows.length > shown && h('div', { class: 'more' }, h('button', { type: 'button', class: 'link', onclick: function () { var at = shown; shown = rows.length; draw(); var next = box.querySelectorAll('li')[at]; next = next && next.querySelector('a'); if (next) next.focus({ preventScroll: true }); } }, 'Show all ' + rows.length))]);
    }
    draw();
    return o.sort ? box : h('section', { 'aria-labelledby': 'salesTitle' }, [h('div', { class: 'sec' }, [h('h2', { id: 'salesTitle' }, 'Sales'), select]), box]);
  }

  /* ---------- charts ---------- */

  var DAY = 86400000, RANGES = [['2W', 14, '2 weeks'], ['1M', 30, 'month'], ['3M', 91, '3 months'], ['6M', 182, '6 months'], ['1Y', 365, 'year'], ['2Y', 730, '2 years']];
  var ranges = {}, watches = {};

  function svg(tag, props, text) {
    var el = document.createElementNS('http://www.w3.org/2000/svg', tag);
    Object.keys(props).forEach(function (k) { el.setAttribute(k, props[k]); });
    if (text != null) el.textContent = text;
    return el;
  }
  // o: { id, all: [{ t, date, price, used }] oldest first, area, latest, at, every, name, label, onRange }. The bottom of the chart is always $0.
  function chart(o) {
    var all = o.all, range = ranges[o.id] || 'All', now = Date.now(), first = all[0].t;
    function inside(days) { return all.filter(function (s) { return s.t >= now - days * DAY; }); }
    var offered = RANGES.filter(function (r) { return first < now - r[1] * DAY && inside(r[1]).length > 1; });
    if (range !== 'All' && !offered.some(function (r) { return r[0] === range; })) range = 'All';

    var read = h('p', { class: 'readout' });
    var plot = h('div', { class: 'plot', role: 'slider', tabindex: '0', 'aria-label': o.label });
    var bar = h('div', { class: 'pills', role: 'group', 'aria-label': 'Time range' }, RANGES.concat([['All', 0, o.every]]).map(function (r) {
      return h('button', { type: 'button', disabled: r[1] > 0 && offered.indexOf(r) < 0, 'aria-label': r[2], 'aria-pressed': String(r[0] === range), onclick: function (e) {
        range = ranges[o.id] = r[0];
        bar.querySelectorAll('button').forEach(function (b) { b.setAttribute('aria-pressed', String(b === e.currentTarget)); });
        picked = -1;
        draw();
        tell();
      } }, r[0].toUpperCase());
    }));
    var rows, X, Y, H, mark, line, picked = -1;

    function span() { return offered.find(function (x) { return x[0] === range; }); }
    function tell() { var r = span(); if (o.onRange) o.onRange(r ? inside(r[1]) : all, r ? r[2] : ''); }
    function draw() {
      var W = Math.round(plot.clientWidth);
      H = plot.clientHeight;
      if (!W) return;
      var r = span();
      rows = r ? inside(r[1]) : all;
      var prices = rows.map(function (s) { return s.price; }), hi = Math.max.apply(null, prices) || 1;
      var t0 = rows[0].t, t1 = rows[rows.length - 1].t, right = W - 6;
      X = function (s) { return t1 === t0 ? W / 2 : 6 + (s.t - t0) / (t1 - t0) * (right - 6); };
      Y = function (v) { return H - v / hi * (H - 8); };
      var g = svg('svg', { width: W, height: H, viewBox: '0 0 ' + W + ' ' + H, 'aria-hidden': 'true' });
      g.append(svg('path', { class: 'area', d: 'M' + X(rows[0]) + ' ' + H + rows.map(function (s) { return 'L' + X(s).toFixed(1) + ' ' + Y(s.price).toFixed(1); }).join('') + 'L' + X(rows[rows.length - 1]) + ' ' + H + 'Z' }),
        svg('text', { class: 'own-mark', x: right - 8, y: H - 10, 'text-anchor': 'end' }, 'PENNYSLEEVE'));
      line = svg('line', { class: 'cross', y1: 0, y2: H });
      g.append(line, svg('polyline', { class: 'trend', points: rows.map(function (s) { return X(s).toFixed(1) + ',' + Y(s.price).toFixed(1); }).join(' ') }));
      rows.forEach(function (s) { // dots mark the sales in the estimate, or every sale when there are few
        if (s.used || rows.length < 9) g.append(svg('circle', { class: 'dot', cx: X(s), cy: Y(s.price), r: 3.5 }));
      });
      mark = svg('circle', { class: 'mark', r: 5.5 });
      g.append(mark);
      plot.replaceChildren(g);
      plot.setAttribute('aria-valuemin', 1);
      plot.setAttribute('aria-valuemax', rows.length);
      show(picked < 0 || picked >= rows.length ? -1 : picked);
    }
    function show(i) {
      picked = i;
      var at = i < 0 ? rows.length - 1 : i, s = rows[at];
      line.setAttribute('x1', X(s)); line.setAttribute('x2', X(s));
      line.style.visibility = i < 0 ? 'hidden' : 'visible';
      mark.setAttribute('cx', X(s)); mark.setAttribute('cy', Y(s.price));
      fill(read, [h('span', {}, (i < 0 ? o.latest : o.at) + day(s.date)), h('strong', {}, money(s.price))]);
      plot.setAttribute('aria-valuenow', at + 1);
      plot.setAttribute('aria-valuetext', day(s.date) + ', ' + money(s.price));
    }
    function point(e) {
      if (!rows) return;
      var x = e.clientX - plot.getBoundingClientRect().left, best = 0;
      rows.forEach(function (s, i) { if (Math.abs(X(s) - x) < Math.abs(X(rows[best]) - x)) best = i; });
      show(best);
    }
    plot.addEventListener('pointerdown', point);
    plot.addEventListener('pointermove', point);
    plot.addEventListener('pointerleave', function (e) { if (e.pointerType === 'mouse' && rows) show(-1); });
    plot.addEventListener('keydown', function (e) {
      if (!rows) return;
      var at = picked < 0 ? rows.length - 1 : picked, last = rows.length - 1;
      var to = { ArrowLeft: at - 1, ArrowDown: at - 1, ArrowRight: at + 1, ArrowUp: at + 1, Home: 0, End: last }[e.key];
      if (to === undefined) return;
      e.preventDefault();
      show(Math.max(0, Math.min(last, to)));
    });

    if (watches[o.id]) watches[o.id].disconnect();
    (watches[o.id] = new ResizeObserver(draw)).observe(plot); // also draws the first time it has a size
    tell();
    return h('section', { class: 'chart', 'aria-label': o.name }, [
      read, plot, bar
    ]);
  }

  /* ---------- live listings ---------- */

  function listing(x, chip, ends) {
    return h('li', { class: 'row' }, ext(x.url, {}, [picture(x.image), h('span', { class: 'mid' }, [
      h('span', { class: 'tags', style: 'margin:0 0 3px' }, chip), h('span', { class: 'title' }, x.title || 'eBay listing'), h('span', { class: 'ends' }, ends)
    ])]));
  }
  async function loadLive() {
    if (pick.mode !== 'graded') { begin('live'); return; }
    var ctl = begin('live'), what = pick.grader + ' ' + pick.grade, out = $('liveOut');
    $('liveScope').textContent = what;
    fill(out, quiet('Loading…'));
    try {
      var d = await api('live', { id: cur.id, grader: pick.grader, grade: pick.grade, printing: pick.printing }, ctl, 60000);
      if (stale('live', ctl)) return;
      var b = d.buyNow, auctions = list(d.auctions), rows = [];
      if (b) {
        var ship = isNum(b.shipping), total = isNum(b.total) ? b.total : isNum(b.price) ? b.price + (ship ? b.shipping : 0) : null;
        rows.push(listing(b, h('span', { class: 'tag best' }, 'Cheapest Buy It Now'), [
          pair('Price', money(b.price)), pair('Shipping', !ship ? 'Not listed' : b.shipping === 0 ? 'Free' : money(b.shipping)), pair(ship ? 'Total' : 'Before shipping', money(total))
        ]));
      }
      auctions.forEach(function (a) {
        rows.push(listing(a, h('span', { class: 'tag' }, 'Auction'), [
          h('span', {}, [h('span', { class: 'k' }, 'Time left'), h('time', { class: 'v', datetime: a.endsAt, 'data-ends': Date.parse(a.endsAt) })]),
          isNum(a.bids) && pair('Bids', String(a.bids)), pair(a.bids === 0 ? 'Starting bid' : 'Current bid', money(a.price))
        ]));
      });
      var more = safeUrl(d.searchUrl) || ebaySearch(false);
      fill(out, [
        !b && quiet('No ' + what + ' Buy It Now listings right now.'),
        rows.length && h('ul', {}, rows),
        !auctions.length && quiet('No ' + what + ' auctions right now.'),
        more && h('div', { class: 'foot-note' }, ext(more, { class: 'link' }, 'See all on eBay'))
      ]);
      tick();
    } catch (e) {
      if (stale('live', ctl)) return;
      fill(out, e.code === 'NO_KEY' ? quiet(window.CardData ? '' : 'eBay listings aren’t set up yet.', 'See ' + what + ' cards on eBay', ebaySearch(false)) : problem(e, loadLive));
    }
  }

  function tick() {
    document.querySelectorAll('[data-ends]').forEach(function (el) {
      var s = Math.floor((+el.getAttribute('data-ends') - Date.now()) / 1000), t;
      if (isNaN(s)) t = '–';
      else if (s <= 0) t = 'Ended';
      else {
        var d = Math.floor(s / 86400), hr = Math.floor(s / 3600) % 24, m = Math.floor(s / 60) % 60, sec = s % 60;
        t = (d ? d + 'd ' + hr + 'h' : hr ? hr + 'h ' + m + 'm' : m + 'm ' + sec + 's');
      }
      if (el.textContent !== t) el.textContent = t;
    });
  }
  setInterval(function () { if (route.name === 'card' && !document.hidden) tick(); }, 1000);

  document.querySelectorAll('input[name=mode]').forEach(function (r) {
    r.addEventListener('change', function () {
      pick.mode = r.value;
      savePicks(); showPicks(); loadLive();
      if (pick.mode === 'graded') loadGraded(); else showRaw();
    });
  });
  ['printing', 'version'].forEach(function (id) {
    $(id).addEventListener('change', function () {
      pick.printing = $('printing').value = $('version').value = this.value;
      savePicks(); showRaw(); showGrades(); showOwn();
      if (pick.mode === 'graded') { loadGraded(); loadLive(); }
    });
  });
  $('condition').addEventListener('change', function () { setCondition(this.value); });
  function gradeChanged() { savePicks(); showPicks(); loadGraded(); loadLive(); }
  $('grader').addEventListener('change', function () {
    pick.grader = this.value;
    if (GRADES[pick.grader].indexOf(pick.grade) < 0) pick.grade = '10';
    gradeChanged();
  });
  $('grade').addEventListener('change', function () { pick.grade = this.value; gradeChanged(); });

  history.replaceState(LONE ? { d: depth, r: here } : { d: depth }, '');
  if (window.CardData && window.CardData.keyFromLink) toast('Graded prices are on');
  ['gear', 'homeGear', 'moreGear', 'moreSettings'].forEach(function (id) { $(id).hidden = !window.CardData; });
  addEventListener('cardsready', function () { refreshStatus(); });
  returned = comingBack(); flag(false);
  render(false);
  if (returned && route.name !== 'scan') go('#/scan');
})();
