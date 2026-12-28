'use strict';
const { ApiError } = require('./util');
const { GRADERS } = require('./text');

function wanted(grader, grade) {
  if (!grader && !grade) return null;
  const g = String(grader || '').toUpperCase();
  if (!GRADERS.includes(g) || !/^(10|[1-9](\.5)?)$/.test(String(grade || ''))) throw new ApiError('BAD_REQUEST', 'Pick a grading company and a grade from 1 to 10.');
  return { grader: g, grade: String(grade) };
}

const kind = (p) => (/1st edition/i.test(p) ? 'first' : /reverse/i.test(p) ? 'reverse' : 'regular');
// Which version eBay listings have to be, from the printing picked in the app.
function version(card, printing) {
  const all = Object.keys(card.prices), kinds = new Set(all.map(kind));
  if (kinds.size === 1 && !kinds.has('regular')) return 'any';
  if (printing && (all.includes(printing) || kinds.has(kind(printing)))) return kind(printing);
  return kind(all.find((k) => card.market !== null && card.prices[k][0] === card.market) || '');
}

module.exports = function service({ env, fetch, cache, catalog, pictures }) {
  const just = require('./justtcg')({ fetch, cache, key: env.JUSTTCG_API_KEY });
  const worn = require('./worn')({ fetch, cache, key: env.POKEINVEST_API_KEY });
  const sold = require('./sold')({ fetch, cache, pokeKey: env.POKEINVEST_API_KEY, compsKey: env.COMPSAPI_KEY });
  const live = require('./live')({ fetch, cache, compsKey: env.COMPSAPI_KEY, ebayId: env.EBAY_CLIENT_ID, ebaySecret: env.EBAY_CLIENT_SECRET });
  function ask(id, grader, grade, printing) {
    const want = wanted(grader, grade);
    if (!want) throw new ApiError('BAD_REQUEST', 'Pick a grading company and a grade.');
    const c = catalog.find(id);
    return [c, { ...want, ver: version(c, printing) }];
  }
  return {
    wanted,
    status: async () => ({ demo: false, sources: { prices: true, ebay: live.ready }, conditionPrices: Boolean(just), catalog: catalog.status() }),
    search: async (q, offset) => catalog.search(q, offset),
    match: async (m) => catalog.match(m),
    look: async (f) => {
      if (!pictures || !pictures.count()) throw new ApiError('UPSTREAM', 'The card pictures are not ready.', 503);
      return { looks: pictures.look(f, 60).map((near) => {
        const have = near.filter((x) => catalog.scannable(x.id)).slice(0, 40);
        return { near: have, print: have.length ? pictures.get(have[0].id) : null };
      }) };
    },
    // Market prices for many cards at once, straight from the card list.
    // listings: the lowest listing, for printings without a market price.
    prices: async (ids) => {
      const prices = {}, listings = {};
      for (const id of [...new Set(String(ids || '').split(','))].slice(0, 500).filter((x) => catalog.has(x))) {
        const p = catalog.find(id).prices, some = (rows) => Object.fromEntries(rows.filter((x) => x[1] > 0));
        prices[id] = some(Object.keys(p).map((k) => [k, p[k][0]]));
        const l = some(Object.keys(p).filter((k) => !(p[k][0] > 0)).map((k) => [k, p[k][1] || p[k][2]]));
        if (Object.keys(l).length) listings[id] = l;
      }
      return { prices, listings };
    },
    sets: async () => catalog.sets(),
    set: async (id, sort, offset) => catalog.set(id, sort, offset),
    // quick: only what is already in the card list, with no lookups
    async card(id, quick) {
      const c = catalog.find(id);
      let j = null, played = [], middle = null, missed = worn ? null : 'NO_KEY', note = just || worn ? null : 'Add a free key to see real prices by condition.';
      if (worn && !just && !quick) try { played = await worn.prices(c); } catch (e) { note = e.message; }
      if (worn && !quick) try { middle = await worn.middle(c); } catch (e) { missed = e.code; }
      if (just && !quick) {
        try { j = await just.prices(c); if (!j) note = 'No prices by condition were found for this card.'; } catch (e) { note = e.message; }
      }
      const marketByPrinting = {}, ranges = {};
      for (const [k, [m, low, mid, high]] of Object.entries(c.prices)) {
        if (m > 0) marketByPrinting[k] = m;
        ranges[k] = { low, mid, high };
      }
      const prices = j ? j.prices : played;
      // The printing whose price is shown in search comes first, so both screens agree.
      const first = Object.keys(marketByPrinting).filter((k) => marketByPrinting[k] === c.market);
      const rest = Object.keys(c.prices).sort((a, b) => (marketByPrinting[b] ? 1 : 0) - (marketByPrinting[a] ? 1 : 0));
      return {
        card: catalog.show(c), details: c.details, prices, marketByPrinting, ranges, conditionPrices: prices.length > 0,
        printings: [...new Set([...first, ...rest, ...prices.map((p) => p.printing)])],
        updatedAt: (j && j.updatedAt) || catalog.updatedAt(), note, sold: Boolean(middle) || (!j && played.length > 0),
        middle, missed, // sales of any condition, only when TCGplayer has nothing; or why they could not be fetched
        source: j ? 'TCGplayer prices, through JustTCG' : 'TCGplayer market price, through TCGCSV',
      };
    },
    // eBay is only used for graded cards. Raw prices come from TCGplayer.
    graded: async (id, grader, grade, printing) => { const [c, want] = ask(id, grader, grade, printing); return sold.graded(c, want); },
    grades: async (id, printing) => { const c = catalog.find(id); return sold.grades(c, version(c, printing)); },
    recent: async (id, printing) => { const c = catalog.find(id); return sold.recent(c, version(c, printing)); },
    live: async (id, grader, grade, printing) => { const [c, want] = ask(id, grader, grade, printing); return live.get(c, want, 0); },
  };
};
module.exports.wanted = wanted;
