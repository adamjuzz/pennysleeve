'use strict';
// What ungraded copies really sold for, by condition. Source: PokeInvest, one lookup per card.
const { getJson, HOUR, num } = require('./util');
const NAMES = { lightly_played: 'LP', moderately_played: 'MP', heavily_played: 'HP' };

// The sales are not split by printing, so they are only used where it is clear which printing they are:
// cards with one printing, and old cards whose other printing is the 1st Edition.
function printingFor(all) {
  const usual = all.filter((p) => !/1st edition/i.test(p));
  return all.length === 1 ? all[0] : usual.length === 1 ? usual[0] : null;
}
module.exports = function worn({ fetch, cache, key }) {
  if (!key) return null;
  return {
    async prices(card) {
      const printing = printingFor(Object.keys(card.prices)), top = printing && card.prices[printing][0];
      if (!(top > 0)) return [];
      const got = await cache.get('worn:' + card.id, 24 * HOUR, async () => {
        let r;
        try { r = await getJson(fetch, 'https://www.pokeinvest.io/api/prices/' + encodeURIComponent(card.id), { headers: { 'X-API-Key': key }, label: 'PokeInvest (sold prices)' }); }
        catch (e) { if (e.code === 'NOT_FOUND') return []; throw e; }
        if (String(r.tcgplayer_id == null ? card.id : r.tcgplayer_id) !== String(card.id)) return [];
        const by = (r.ungraded && r.ungraded.by_condition) || {};
        return Object.keys(NAMES).filter((k) => by[k] && num(by[k].median_usd) > 0 && by[k].sales >= 3).map((k) => ({ condition: NAMES[k], price: num(by[k].median_usd), sales: by[k].sales }));
      });
      // A worse copy can't be worth more than a better one: those sales were mislabelled.
      let most = top;
      return got.filter((x) => x.price < most && (most = x.price)).map((x) => ({ printing, ...x }));
    },
  };
};
module.exports.printingFor = printingFor;
