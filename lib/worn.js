'use strict';
// What copies really sold for. Source: PokeInvest, one lookup per card, shared by raw and graded prices.
const { getJson, HOUR, num } = require('./util');
const NAMES = { lightly_played: 'LP', moderately_played: 'MP', heavily_played: 'HP' };

// The sales are not split by printing, so they are only used where it is clear which printing they are:
// cards with one printing, and old cards whose other printing is the 1st Edition.
// A card with no printings listed at all has just the one, without a name.
function printingFor(all) {
  if (!all.length) return '';
  const usual = all.filter((p) => !/1st edition/i.test(p));
  return all.length === 1 ? all[0] : usual.length === 1 ? usual[0] : null;
}
// PokeInvest's own middle price. With too few sales, or only old ones, it gives the latest sale instead.
function middle(x) {
  const price = x && num(x.median_usd), sales = x && num(x.sales);
  if (!(price > 0 && sales > 0)) return null;
  return { price, sales, last: x.basis === 'last', date: (x.newest_sale && x.newest_sale.date) || null };
}
// id: a TCGplayer id, or PokeInvest's own (pi_...). null when it has nothing for the card.
function lookup({ fetch, cache, key }, id) {
  return cache.get('sales:' + id, 24 * HOUR, async () => {
    let r;
    try { r = await getJson(fetch, 'https://www.pokeinvest.io/api/prices/' + encodeURIComponent(id), { headers: key ? { 'X-API-Key': key } : {}, label: 'PokeInvest (sold prices)' }); }
    catch (e) { if (e.code === 'NOT_FOUND') return null; throw e; }
    const by = (r.ungraded && r.ungraded.by_condition) || {};
    return {
      tcg: r.tcgplayer_id == null ? null : String(r.tcgplayer_id), name: r.name, set: r.set_name, all: middle(r.ungraded),
      by: Object.keys(NAMES).filter((k) => by[k] && num(by[k].median_usd) > 0 && by[k].sales >= 3).map((k) => ({ condition: NAMES[k], price: num(by[k].median_usd), sales: by[k].sales })),
      // "10" and "Pristine 10" are different grades, so only plain numbers are kept.
      graded: (Array.isArray(r.graded) ? r.graded : []).filter((g) => /^\d+(\.\d)?$/.test(String(g.grade)) && middle(g)).map((g) => ({ grader: String(g.grader).toUpperCase(), grade: String(Number(g.grade)), ...middle(g) })),
    };
  });
}
module.exports = function worn({ fetch, cache, key }) {
  if (!key) return null;
  async function sold(card) {
    const got = await lookup({ fetch, cache, key }, card.id);
    return got && (got.tcg === null || got.tcg === String(card.id)) ? got : null;
  }
  return {
    async prices(card) {
      const printing = printingFor(Object.keys(card.prices)), top = printing && card.prices[printing][0];
      if (!(top > 0)) return [];
      const got = await sold(card);
      // A worse copy can't be worth more than a better one: those sales were mislabelled.
      let most = top;
      return (got ? got.by : []).filter((x) => x.price < most && (most = x.price)).map((x) => ({ printing, ...x }));
    },
    // For a card TCGplayer has no price or listing for: the middle of all its ungraded sales, any condition.
    async middle(card) {
      const printing = printingFor(Object.keys(card.prices));
      if (printing === null || (card.prices[printing] || []).some((x) => x > 0)) return null;
      const got = await sold(card);
      return got && got.all ? { printing, ...got.all } : null;
    },
  };
};
Object.assign(module.exports, { printingFor, lookup });
