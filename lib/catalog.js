'use strict';
// Every Pokemon card TCGplayer lists, with pictures and market prices.
// Source: TCGCSV (https://tcgcsv.com), a free daily copy of TCGplayer's catalog.
// Their rules: name the app, wait between requests, sync at most once a day.
const fs = require('fs');
const { ApiError, num, isoDate, HOUR } = require('./util');
const { details } = require('./details');
const { words, norm, sameNum, normNum, similar } = require('./text');
const BASE = 'https://tcgcsv.com';
const POKEMON = 3;
const VERSION = 2; // goes up when more is kept per card, so everyone downloads the list again
const WAIT = 120;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const DECKS = 2282; // World Championship Decks: reprints with gold borders, shown last

const setLabel = (n) => String(n || '').replace(/^(?:ME|SV|SWSH|SM|XY)\d*[a-z]?:\s+/, '').replace(/^(?:SM|XY|BW) - /, '').trim();
const field = (p, name) => { const e = (p.extendedData || []).find((x) => x && x.name === name); return e && e.value != null ? String(e.value).trim() : ''; };
const isCard = (p) => field(p, 'Rarity') !== 'Code Card' && !/^code card\b/i.test(p.name || '') && Boolean(field(p, 'Number') || field(p, 'Card Type') || field(p, 'Rarity'));

// "Charizard ex - 199/165 (Cosmos Holo)" -> name without the number, base, variant
function splitName(raw, printed) {
  const first = String(printed || '').split('/')[0];
  let name = String(raw || '').replace(/\s+-\s+([A-Z]{0,5}\d+[a-z]?)(?:\/[A-Z]{0,5}\d+)?(?=\s*(?:$|[([]))/i, (m, n) => (sameNum(n, first) ? ' ' : m));
  name = name.replace(/\s*\(([A-Z]{0,5}\d+[a-z]?)(?:\/[A-Z]{0,5}\d+)?\)/gi, (m, n) => (sameNum(n, first) ? '' : m)).replace(/\s+/g, ' ').trim();
  const parts = [...name.matchAll(/[([]([^)\]]+)[)\]]/g)].map((m) => m[1].trim());
  const base = name.replace(/\s*[([][^)\]]*[)\]]/g, ' ').replace(/\s+/g, ' ').trim();
  return { name, base: base || name, variant: parts.join(' ') || null };
}

function toRows(products, prices) {
  const by = new Map();
  for (const p of prices) {
    if (!p || !p.productId) continue;
    const t = by.get(p.productId) || {};
    t[p.subTypeName || 'Normal'] = [num(p.marketPrice), num(p.lowPrice), num(p.midPrice), num(p.highPrice)];
    by.set(p.productId, t);
  }
  return products.filter((p) => p && p.productId && p.name && isCard(p)).map((p) => ({
    i: p.productId, n: p.name, u: field(p, 'Number') || null, r: field(p, 'Rarity') || null,
    g: p.imageCount === 0 || !/^https:\/\//.test(p.imageUrl || '') ? null : p.imageUrl, l: /^https:\/\/www\.tcgplayer\.com\//.test(p.url || '') ? p.url : null, p: by.get(p.productId) || {}, x: details(p.extendedData),
  }));
}

module.exports = function catalog({ fetch, file, wait = WAIT, log = () => {} }) {
  let store = { v: VERSION, stamp: null, syncedAt: null, sets: [] };
  let cards = [], byId = new Map(), setInfo = [], names = [];
  const st = { state: 'loading', setsDone: 0, setsTotal: 0, message: null };
  let running = null;

  if (file) try {
    const s = JSON.parse(fs.readFileSync(file, 'utf8'));
    if (s && s.v === VERSION && Array.isArray(s.sets)) store = s;
  } catch { /* first run */ }

  function indexSet(s) {
    // TCGplayer gives undated old promo sets today's date, so a "new" set with an old id has no known year.
    const guess = s.id < 5000 && Date.parse(s.date) > Date.parse('2024-01-01');
    const year = guess || !s.date ? null : Number(s.date.slice(0, 4)) || null;
    const setName = setLabel(s.name);
    const list = s.cards.map((c) => {
      const [a, b] = String(c.u || '').split('/');
      const nm = splitName(c.n, c.u);
      const markets = Object.values(c.p).map((x) => x[0]).filter((x) => x > 0);
      return {
        id: String(c.i), ...nm, number: a ? a.trim().replace(/^([A-Za-z]*)0+(?=\d)/, '$1') : null, setTotal: b ? b.trim().replace(/^([A-Za-z]*)0+(?=\d)/, '$1') : null,
        setId: String(s.id), setName, setFull: s.name, year, rarity: c.r && c.r !== 'None' ? c.r : null,
        image: c.g, imageLarge: c.g && c.g.replace(/_200w(?=\.\w+$)/, '_in_1000x1000'), tcgplayerUrl: c.l,
        // The plainest printing's price stands for the card in lists.
        market: markets.length ? Math.min(...markets) : null, prices: c.p, details: c.x || {},
        nw: words(nm.name), sw: words(`${s.name} ${s.abbr || ''}`), key: norm(nm.base),
      };
    });
    const top = list.filter((c) => c.image).sort((x, y) => (y.market || 0) - (x.market || 0))[0];
    return { info: { id: String(s.id), name: setName, year, cards: list.length, image: top ? top.image : null, sort: guess ? '0' : s.date || '0' }, list };
  }
  let built = new Map();
  function rebuild() {
    const next = new Map();
    for (const s of store.sets) next.set(s, built.get(s) || indexSet(s));
    built = next;
    const all = [...next.values()];
    cards = all.flatMap((x) => x.list);
    byId = new Map(cards.map((c) => [c.id, c]));
    setInfo = all.map((x) => x.info).filter((x) => x.cards).sort((a, b) => b.sort.localeCompare(a.sort) || a.name.localeCompare(b.name));
    names = [...new Set(cards.map((c) => c.key))];
  }
  rebuild();
  if (cards.length && store.syncedAt) st.state = 'ready';

  async function get(path, text) {
    let last = '';
    for (let n = 0; n < 3; n++) {
      if (n) await sleep(wait * 15 * n);
      try {
        const res = await fetch(BASE + path, { headers: { 'User-Agent': 'CardValueApp/1.0.0', Accept: text ? 'text/plain' : 'application/json' }, signal: AbortSignal.timeout(45000) });
        if (res.status === 403 || res.status === 429) throw Object.assign(new Error('The card list site asked us to slow down. Close the app and try again in 15 minutes.'), { stop: true });
        if (!res.ok) { last = `code ${res.status}`; continue; }
        if (text) return (await res.text()).trim();
        const j = await res.json();
        if (!j || !Array.isArray(j.results)) { last = 'unreadable reply'; continue; }
        return j.results;
      } catch (e) { if (e.stop) throw e; last = 'no connection'; }
    }
    throw new Error(`Could not download the card list (${last}). Check your internet, then restart the app.`);
  }
  async function save() {
    if (!file) return;
    // Windows virus scanners can hold a new file for a moment, so try the swap a few times.
    try {
      await fs.promises.writeFile(file + '.tmp', JSON.stringify(store));
      for (let n = 0; ; n++) {
        try { await fs.promises.rename(file + '.tmp', file); return; } catch (e) { if (n >= 5) throw e; await sleep(200 * (n + 1)); }
      }
    } catch { log('  Could not save the card list to disk. The app still works, but it will download again next time.'); }
  }

  async function doSync() {
    const fresh = store.syncedAt && Date.now() - Date.parse(store.syncedAt) < 20 * HOUR;
    if (fresh) { st.state = 'ready'; return; }
    if (!store.syncedAt) { st.state = 'loading'; st.message = null; }
    const stamp = await get('/last-updated.txt', true);
    if (store.syncedAt && store.stamp === stamp) { st.state = 'ready'; return; }
    const groups = await get(`/tcgplayer/${POKEMON}/groups`);
    const old = new Map(store.sets.map((s) => [s.id, s]));
    const have = Boolean(store.syncedAt);
    // Half-finished first download with the same data: keep what we already got.
    const keep = !have && store.stamp === stamp;
    const order = groups.filter((g) => g && g.groupId).sort((a, b) => String(b.publishedOn).localeCompare(String(a.publishedOn)));
    if (!have) store.stamp = stamp; // on a daily refresh, only once every set is in
    st.setsTotal = order.length; st.setsDone = 0;
    const live = new Set(order.map((g) => g.groupId));
    store.sets = store.sets.filter((s) => live.has(s.id) && (have || keep));
    let failed = 0;
    for (const g of order) {
      if (!(keep && old.has(g.groupId))) {
        try {
          const products = await get(`/tcgplayer/${POKEMON}/${g.groupId}/products`); await sleep(wait);
          const prices = await get(`/tcgplayer/${POKEMON}/${g.groupId}/prices`); await sleep(wait);
          const row = { id: g.groupId, name: String(g.name || ''), abbr: g.abbreviation || '', date: String(g.publishedOn || '').slice(0, 10), cards: toRows(products, prices) };
          const at = store.sets.findIndex((s) => s.id === row.id);
          if (at >= 0) store.sets[at] = row; else store.sets.push(row);
        } catch (e) { if (e.stop || ++failed > 5) throw e; }
      }
      st.setsDone++;
      if (!have && (st.setsDone < 5 || st.setsDone % 5 === 0)) rebuild();
      if (st.setsDone % 25 === 0) { await save(); log(`  Card list: ${st.setsDone} of ${st.setsTotal} sets, ${cards.length.toLocaleString('en-US')} cards`); }
    }
    // With gaps, leave it unfinished so the next start fetches what is missing.
    if (!failed) { store.syncedAt = new Date().toISOString(); store.stamp = stamp; } else if (!have) store.syncedAt = null;
    rebuild(); await save();
    st.state = 'ready'; st.message = failed ? `${failed} set(s) could not be downloaded. They will be tried again next time.` : null;
    log(`  Card list ready: ${cards.length.toLocaleString('en-US')} cards in ${setInfo.length} sets.`);
  }
  function sync() {
    if (!running) running = doSync().catch((e) => {
      st.message = e.message; st.state = store.syncedAt ? 'ready' : 'error';
      rebuild(); log('  ' + e.message);
      return save().catch(() => {});
    }).finally(() => { running = null; });
    return running;
  }

  const firstEd = (prices) => { const k = Object.keys(prices).find((x) => /1st edition/i.test(x)); return k ? { printing: k, market: prices[k][0] } : null; };
  // Without a market price, the lowest listing is the next best thing to show.
  const lowest = (prices) => { const l = Object.values(prices).map((x) => x[1] || x[2]).filter((x) => x > 0); return l.length ? Math.min(...l) : null; };
  const show = ({ id, name, number, setTotal, setId, setName, year, rarity, image, imageLarge, market, tcgplayerUrl, prices }) => ({ id, name, number, setTotal, setId, setName, year, rarity, image, imageLarge, market, ...(market === null && { listing: lowest(prices) }), tcgplayerUrl, first: firstEd(prices) });
  const ready = () => { if (!cards.length) throw new ApiError('UPSTREAM', st.state === 'error' ? st.message : 'The card list is still downloading. Try again in a moment.', 503); };
  const page = (o) => Math.max(0, Math.min(1e6, Math.floor(Number(o) || 0)));

  function search(q, offset) {
    let text = String(q || '').slice(0, 100), number = null, total = null;
    const pair = /#?\b([a-z]{0,5}\d+[a-z]?)\s*\/\s*([a-z]{0,5}\d+)\b/i.exec(text);
    if (pair) { number = pair[1]; total = pair[2]; text = text.replace(pair[0], ' '); }
    const all = words(text);
    if (!all.length && !number) throw new ApiError('BAD_REQUEST', 'Type a card name, set or number.');
    ready();
    const joined = all.join(' ');
    const hits = [];
    for (const c of cards) {
      if (number && !(sameNum(c.number, number) && sameNum(c.setTotal, total))) continue;
      let inName = 0, ok = true;
      for (const w of all) {
        if (c.nw.some((x) => x.startsWith(w))) inName++;
        else if (!(c.sw.some((x) => x.startsWith(w)) || (/\d/.test(w) && c.number && normNum(c.number) === normNum(w)))) { ok = false; break; }
      }
      if (!ok) continue;
      const score = (joined && c.key === joined ? 8 : 0) + (all.length && c.nw[0] === all[0] ? 3 : 0) + (inName ? 2 : 0) - (c.setId === String(DECKS) ? 9 : 0) - (c.variant && /error|misprint|staff|stamp|jumbo/i.test(c.variant) ? 1 : 0);
      hits.push([c, score]);
    }
    if (!hits.length && joined && !/^\d+$/.test(joined)) {
      const list = match({ name: joined, number, total }).cards;
      return { cards: list, total: list.length };
    }
    hits.sort((a, b) => b[1] - a[1] || (b[0].market || 0) - (a[0].market || 0));
    const o = page(offset);
    return { cards: hits.slice(o, o + 40).map((x) => show(x[0])), total: hits.length };
  }

  // Best guesses for text read from a photo, allowing for misread letters.
  // near: "id:score,..." lists the cards whose picture looks most like the photo.
  // A graded card's label ("1999 POKEMON GAME / CHARIZARD-HOLO / #4") says which card is inside. The picture only helps out.
  function matchLabel(label, looks, closest) {
    label = String(label).slice(0, 600);
    const said = [...new Set(words(label))], sure = new Set(), maybe = new Set(), hits = new Map();
    for (const m of label.matchAll(/#\s?([A-Z]{0,5}\d{1,3}[a-z]?)\b|\b([A-Z]{0,4}\d{1,3})\/[A-Z]{0,4}\d{2,3}\b/gi)) sure.add(normNum(m[1] || m[2]));
    for (const w of said) if (/^[a-z]{0,5}\d{1,3}$/.test(w)) maybe.add(normNum(w));
    const years = said.filter((w) => /^(199[5-9]|20[0-3]\d)$/.test(w)).map(Number);
    const has = (w) => {
      if (!hits.has(w)) hits.set(w, said.includes(w) ? 1 : w.length > 3 ? Math.max(0, ...said.filter((x) => Math.abs(x.length - w.length) < 3 && x.length > 3).map((x) => similar(x, w)).filter((v) => v >= 0.7)) : 0);
      return hits.get(w);
    };
    const share = (list) => { let all = 0, hit = 0; for (const w of list) { all += w.length; hit += w.length * has(w); } return all ? hit / all : 0; };
    const digits = (n) => normNum(String(n).replace(/^[a-z]+/i, ''));
    const rows = cards.filter((c) => !isJumbo(c)).map((c) => {
      const like = looks.has(c.id) ? Math.max(0, 1 - (closest - looks.get(c.id)) / 0.15) * Math.min(1, closest / 0.7) : 0;
      const n = normNum(c.number), num = !n ? 0 : sure.has(n) ? 1 : sure.has(digits(n)) ? 0.8 : maybe.has(n) ? 0.4 : 0, called = share(words(c.name.replace(/[([].*$/, ''))), extra = share(words((/[([](.*)$/.exec(c.name) || [])[1]));
      if (called < 0.5 && !like) return [c, 0];
      const year = c.year && years.some((y) => Math.abs(y - c.year) < 2) ? 1 : c.year && years.length ? -1 : 0, set = share(c.sw.filter((w) => !/^(set|and|the|promos?|cards?|pokemon)$/.test(w)));
      const ok = called >= 0.7 && (num >= 0.8 || num && (set > 0.4 || year > 0)) || called >= 0.85 && set > 0.6;
      return [c, 0.7 * called + 0.4 * num + 0.25 * set + 0.12 * year + 0.05 * extra + 0.75 * like - (c.setId === String(DECKS) ? 0.1 : 0) - (c.variant && share(words(c.variant)) < 0.5 ? 0.08 : 0), ok];
    }).filter((x) => x[1] >= 0.5).sort((a, b) => b[1] - a[1] || (b[0].market || 0) - (a[0].market || 0));
    return { cards: rows.slice(0, 12).map((x) => show(x[0])), sure: Boolean(rows[0] && rows[0][2]) };
  }
  function match({ name, number, total, near, label }) {
    name = String(name || '').slice(0, 60); number = String(number || '').slice(0, 10); total = String(total || '').slice(0, 10);
    const looks = new Map([...String(near || '').slice(0, 2000).matchAll(/(\d{1,12}):(\d?\.\d+|1)(?=,|$)/g)].map((m) => [m[1], Number(m[2])]));
    const closest = Math.max(0, ...looks.values());
    if (label && words(label).length) {
      ready();
      const by = matchLabel(label, looks, closest);
      if (by.cards.length) return by;
    }
    if (!looks.size && !words(name).length && !normNum(number)) throw new ApiError('BAD_REQUEST', 'Could not read a name or number.');
    ready();
    const want = norm(name), sim = new Map();
    if (want) for (const n of names) {
      const s = similar(n, want);
      const part = n.split(' ').some((x) => x.length > 3 && want.split(' ').includes(x)) ? 0.7 : 0;
      if (Math.max(s, part) >= 0.45) sim.set(n, Math.max(s, part));
    }
    return { cards: cards.filter((c) => !isJumbo(c)).map((c) => {
      const s = sim.get(c.key) || 0, n = number && c.number && sameNum(c.number, number), t = total && c.setTotal && sameNum(c.setTotal, total);
      // A clear picture match leads; the number then tells reprints with the same art apart.
      const like = looks.has(c.id) ? Math.max(0, 1 - (closest - looks.get(c.id)) / 0.15) * Math.min(1, closest / 0.7) : 0;
      return [c, 1.3 * like + 0.55 * s + (n ? 0.3 : 0) + (t ? 0.15 : 0) - (c.setId === String(DECKS) ? 0.1 : 0) - (c.variant ? 0.01 : 0)];
    }).filter((x) => x[1] >= 0.3).sort((a, b) => b[1] - a[1] || (b[0].market || 0) - (a[0].market || 0)).slice(0, 12).map((x) => show(x[0])) };
  }

  // Jumbo cards share their art with the normal card, which is nearly always the one in the photo.
  function isJumbo(c) { return c.setId === '1528'; }

  function find(id) {
    if (!/^\d{1,12}$/.test(id || '')) throw new ApiError('BAD_REQUEST', 'That card link is not valid.');
    ready();
    const c = byId.get(String(id));
    if (!c) throw new ApiError('NOT_FOUND', st.state === 'loading' ? 'That card has not been downloaded yet. Try again in a minute.' : 'That card was not found.');
    return c;
  }
  function set(id, sort, offset) {
    ready();
    const info = setInfo.find((s) => s.id === String(id));
    if (!info) throw new ApiError('NOT_FOUND', 'That set was not found.');
    const list = cards.filter((c) => c.setId === info.id);
    const key = (c) => { const m = /^([a-z]*)(\d+)/.exec(normNum(c.number)); return m ? [m[1], Number(m[2])] : ['~', 0]; };
    if (sort === 'price') list.sort((a, b) => (b.market || 0) - (a.market || 0));
    else list.sort((a, b) => { const x = key(a), y = key(b); return x[0].localeCompare(y[0]) || x[1] - y[1] || a.name.localeCompare(b.name); });
    const o = page(offset);
    return { set: { id: info.id, name: info.name, year: info.year, cards: info.cards }, cards: list.slice(o, o + 60).map(show), total: list.length };
  }
  return {
    sync, search, match, has: (id) => byId.has(id), scannable: (id) => byId.has(id) && !isJumbo(byId.get(id)), all: () => cards.map((c) => ({ id: c.id, image: c.image })), find, show, set,
    sets: () => { ready(); return { sets: setInfo.map(({ sort, ...s }) => s) }; },
    status: () => ({ ...st, cards: cards.length, updatedAt: isoDate(store.syncedAt || null) }),
    updatedAt: () => isoDate(store.stamp) || isoDate(store.syncedAt),
  };
};
Object.assign(module.exports, { splitName, setLabel, toRows, VERSION });
