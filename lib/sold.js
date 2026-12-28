'use strict';
// Last eBay SOLD listings for a graded card.
// Main: PokeInvest (works without a key: 50 lookups a day; free key: 1,000 a month).
// Backup: CompsAPI, only when PokeInvest cannot help and a key is set.
const { getJson, HOUR, num, money, safeUrl, isoDate, ApiError } = require('./util');
const { listingMatches, titleOk, nameOk, numberOk, gradesIn, matchable, searchText, norm } = require('./text');
const { estimate } = require('./estimate');
const VERSIONS = require('./versions');
const { lookup, printingFor } = require('./worn');
const PI = { text: 'Prices by PokeInvest', url: 'https://www.pokeinvest.io' };

const onEbay = (platform, url) => {
  try { if (url) return /(^|\.)ebay\.[a-z.]+$/.test(new URL(url).hostname); } catch { /* fall through */ }
  return /^ebay/i.test(platform || '');
};
// "SWSH07: Evolving Skies", "Evolving Skies" and "Sword & Shield Evolving Skies" agree; "Base Set 2" and "Base Set" do not.
function sameSet(card, theirs) {
  const b = norm(theirs);
  if (/\bjapan(ese)?\b/.test(b) !== (card.lang === 'jp')) return false;
  if (card.lang === 'jp') { const own = norm(String(card.setName).replace(/\(Japanese\)$/, '')); return Boolean(own) && ` ${b} `.endsWith(` ${own} `); }
  return Boolean(b) && [card.setName, card.setFull].map(norm).filter(Boolean)
    .some((a) => a === b || (b !== 'base set' && a.endsWith(' ' + b)) || (a !== 'base set' && b.endsWith(' ' + a)));
}
const COND = { 'near mint': 'NM', 'lightly played': 'LP', 'moderately played': 'MP', 'heavily played': 'HP', damaged: 'DMG' };
const TYPE = { auction: 'auction', best_offer: 'best_offer', marketplace: 'buy_now' };

// The condition an eBay seller wrote in the title, when it is just one. "120 HP" is the card's health, so HP has to be spelled out.
const SAID = [['NM', /\bNM\b|\bnear[ -]?mint\b/i], ['LP', /\bLP\b|\blight(ly)? play/i], ['MP', /\bMP\b|\bmoderate(ly)? play/i], ['HP', /\bheav(y|ily) play/i], ['DMG', /\bDMG\b|\bdamaged\b/i]];
const said = (t) => { const all = SAID.filter((x) => x[1].test(t)); return all.length === 1 ? all[0][0] : null; };

module.exports = function sold({ fetch, cache, pokeKey, compsKey }) {
  // One lookup of a card's sales. extra: which grade, or none for everything.
  async function ask(card, ver, extra) {
    const own = (VERSIONS[ver] || {})[card.id]; // 1st Edition cards have an entry of their own
    const url = `https://www.pokeinvest.io/api/sales/${own ? 'pi_' + own : encodeURIComponent(card.id)}?` + new URLSearchParams(extra);
    const r = await getJson(fetch, url, { headers: pokeKey ? { 'X-API-Key': pokeKey } : {}, label: 'PokeInvest (sold prices)' });
    // Make sure the lookup landed on the same card before trusting its prices.
    if (String(r.tcgplayer_id == null ? '' : r.tcgplayer_id) !== String(card.id) && !(nameOk(r.name, card) && sameSet(card, r.set_name))) {
      throw new ApiError('NOT_FOUND', 'No matching sold prices were found for this card.');
    }
    return Array.isArray(r.sales) ? r.sales : [];
  }
  // A graded sale whose title agrees with the card and the grade, or null
  function slabSale(s, card, ver) {
    const t = String(s.title || ''), grade = /(\d+(?:\.\d)?)\s*$/.exec(String(s.grade == null ? '' : s.grade)), grader = String(s.grader || '').toUpperCase();
    const ebay = onEbay(s.platform, s.url); // other auction houses word their titles their own way
    if (!grade || !grader || !(ebay || s.platform && !/^ebay/i.test(s.platform)) || !titleOk(t, card, ver) ||
      !(numberOk(t, card, true) || !ebay && !/#\s*[a-z]*\d|\d\/\d/i.test(t)) || !(ebay && card.number || nameOk(t, card)) ||
      !gradesIn(t).every((g) => g.grader === grader && Number(g.grade) === Number(grade[1]))) return null;
    return { grader, grade: String(Number(grade[1])), title: t, price: num(s.price_usd), date: isoDate(s.date), url: safeUrl(s.url), type: TYPE[s.sale_type] || 'buy_now', from: ebay ? 'eBay' : String(s.platform).slice(0, 40) };
  }
  async function fromPoke(card, want) {
    const sales = (await ask(card, want.ver, { grade: `${want.grader} ${want.grade}`, limit: pokeKey ? '200' : '50' })).map((s) => slabSale(s, card, want.ver))
      .filter((s) => s && s.grader === want.grader && Number(s.grade) === Number(want.grade)).map(({ grader, grade, ...s }) => s);
    return { sales, source: 'eBay sold listings, collected by PokeInvest', attribution: PI };
  }
  // The same card in every grade, for when the grade asked for hardly ever sells. One lookup, kept for a day.
  async function grades(card, ver) {
    return cache.get(`all1:${card.id}:${ver || 'regular'}`, 24 * HOUR, async () => {
      let rows = [];
      try { rows = await ask(card, ver, { limit: pokeKey ? '500' : '50' }); } catch (e) { if (e.code !== 'NOT_FOUND') throw e; }
      return { sales: rows.map((s) => slabSale(s, card, ver)).filter((s) => s && s.price > 0 && s.date).sort((a, b) => b.date.localeCompare(a.date)).slice(0, 200), attribution: PI };
    });
  }
  async function fromComps(card, want) {
    const q = searchText(card, want);
    const r = await getJson(fetch, 'https://api.compsapi.com/v1/sold?' + new URLSearchParams({ q, source: 'ebay', days: '365', size: '100' }),
      { headers: { 'X-API-Key': compsKey }, label: 'CompsAPI (eBay)' });
    const sales = (Array.isArray(r.items) ? r.items : []).filter((s) => listingMatches(s.title, card, want)).map((s) => ({
      title: String(s.title), price: num(s.price), date: isoDate(s.last_sold), url: safeUrl(s.url),
      type: s.best_offer ? 'best_offer' : /auction/i.test(s.format || '') ? 'auction' : 'buy_now',
    }));
    return { sales, source: 'eBay sold listings, collected by CompsAPI', attribution: null };
  }
  // No sales listed: PokeInvest's own middle price for exactly this grader and grade.
  async function middle(card, want) {
    const own = (VERSIONS[want.ver] || {})[card.id], usual = printingFor(Object.keys(card.prices || {}));
    const kind = /1st edition/i.test(usual) ? 'first' : /reverse/i.test(usual) ? 'reverse' : 'regular';
    // Its sales are not split by printing, so without an entry of its own the version has to be the clear one.
    if (!own && (usual === null || (want.ver && want.ver !== 'any' && want.ver !== kind))) return null;
    const r = await lookup({ fetch, cache, key: pokeKey }, own ? 'pi_' + own : card.id);
    if (!r || (r.tcg !== String(card.id) && !(nameOk(r.name, card) && sameSet(card, r.set)))) return null;
    const { grader, grade, ...x } = r.graded.find((g) => g.grader === want.grader && g.grade === want.grade) || {};
    return x.price ? x : null;
  }
  async function graded(card, want) {
    const r = await listed(card, want);
    return r.history.length ? r : { ...r, middle: await middle(card, want) };
  }
  async function listed(card, want) {
    return cache.get(`sold6:${card.id}:${want.grader}${want.grade}:${want.ver || 'regular'}`, 12 * HOUR, async () => {
      let r, err;
      try { r = await fromPoke(card, want); } catch (e) { err = e; }
      if ((!r || !r.sales.length) && compsKey && matchable(card)) {
        try { r = await fromComps(card, want); } catch (e) { if (!r) throw e; }
      }
      if (!r) { if (err.code !== 'NOT_FOUND') throw err; r = { sales: [], source: 'eBay sold listings, collected by PokeInvest', attribution: PI }; }
      const every = r.sales.filter((s) => s.price > 0 && s.date).sort((a, b) => b.date.localeCompare(a.date));
      const all = every.filter((s) => !s.from || s.from === 'eBay'); // only eBay sales set the value
      const sales = every.slice(0, 200), last5 = all.slice(0, 5); // every sale keeps its title and link
      const { usedSales = [], oddSales = [], ...value } = estimate(all) || {};
      const history = all.slice(0, 200).reverse().map((s) => ({ date: s.date, price: s.price, ...(usedSales.includes(s) && { used: true }), ...(oddSales.includes(s) && { odd: true }) })); // oldest first, for the chart
      return { ...r, sales, history, estimate: value.price ? value : null, count: sales.length, average: last5.length ? money(last5.reduce((t, s) => t + s.price, 0) / last5.length) : null };
    });
  }
  // Ungraded copies that sold lately, newest first. One lookup, kept for a day.
  async function recent(card, ver) {
    return cache.get(`raw2:${card.id}:${ver}`, 24 * HOUR, async () => {
      const own = (VERSIONS[ver] || {})[card.id];
      let r;
      try { r = await getJson(fetch, `https://www.pokeinvest.io/api/sales/${own ? 'pi_' + own : encodeURIComponent(card.id)}?grade=raw&limit=${pokeKey ? 200 : 50}`, { headers: pokeKey ? { 'X-API-Key': pokeKey } : {}, label: 'PokeInvest (sold prices)' }); }
      catch (e) { if (e.code !== 'NOT_FOUND') throw e; r = {}; }
      const same = String(r.tcgplayer_id == null ? '' : r.tcgplayer_id) === String(card.id) || (nameOk(r.name, card) && sameSet(card, r.set_name));
      let sales = (same && Array.isArray(r.sales) ? r.sales : []).filter((s) => s.grade == null && s.grader == null).map((s) => {
        const title = String(s.title || ''), date = isoDate(s.date), price = num(s.price_usd);
        if (!(price > 0) || !date) return null;
        if (/^tcgplayer$/i.test(s.platform || '')) { // "Charizard · Lightly Played · Holofoil · English"
          const [name, cond, printing, lang] = title.split(' · ');
          if (lang && /^japanese$/i.test(lang) !== (card.lang === 'jp')) return null;
          const first = /1st edition/i.test(printing || ''), rev = /reverse/i.test(printing || '');
          if (printing && ver !== 'any' && (first ? 'first' : rev ? 'reverse' : 'regular') !== ver) return null;
          return { title: name, price, date, url: null, type: 'buy_now', from: 'TCGplayer', condition: COND[String(cond).toLowerCase()] || null, printing: printing || null };
        }
        if (!onEbay(s.platform, s.url) || gradesIn(title).length || !titleOk(title, card, ver) || !numberOk(title, card, true) || !(card.number || nameOk(title, card))) return null;
        return { title: title.replace(/\s(\S+\/\S+)$/, (m, n) => (title.indexOf(n) < title.length - n.length ? '' : m)), price, date, url: safeUrl(s.url), type: TYPE[s.sale_type] || 'buy_now', from: 'eBay', condition: said(title), printing: null };
      }).filter(Boolean).sort((a, b) => b.date.localeCompare(a.date));
      // Far below the rest is nearly always a copy or a badly damaged card.
      const mid = sales.map((s) => s.price).sort((a, b) => a - b)[sales.length >> 1], all = sales.length;
      if (all > 4) sales = sales.filter((s) => s.price >= mid * 0.25);
      return { sales: sales.slice(0, 80), dropped: all - sales.length, attribution: PI };
    });
  }
  return { graded, recent, grades };
};
