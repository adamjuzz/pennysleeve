'use strict';
// TCGplayer-based prices split by condition. Needs a free key from justtcg.com.
// Cards are looked up only by TCGplayer product id (justtcg.com/docs), one request per card.
const { getJson, HOUR, num, isoDate } = require('./util');
const { norm } = require('./text');
const BASE = 'https://api.justtcg.com/v1/cards';
const COND = { 'near mint': 'NM', nm: 'NM', 'lightly played': 'LP', lp: 'LP', 'moderately played': 'MP', mp: 'MP', 'heavily played': 'HP', hp: 'HP', damaged: 'DMG', dmg: 'DMG' };

const pick = (rows, card) => rows.find((r) => r && r.tcgplayerId != null && String(r.tcgplayerId) === String(card.id)) || null;

module.exports = function justtcg({ fetch, cache, key }) {
  if (!key) return null;
  const call = async (params) => {
    const r = await getJson(fetch, BASE + '?' + new URLSearchParams(params), { headers: { 'x-api-key': key }, label: 'JustTCG (condition prices)' });
    return Array.isArray(r && r.data) ? r.data : [];
  };
  async function prices(card) {
    return cache.get('just:' + card.id, 12 * HOUR, async () => {
      const row = pick(await call({ tcgplayerId: card.id }), card);
      if (!row) return null; // remembered too, so a missing card does not eat the free limit
      const out = [], seen = new Set();
      let updated = 0;
      for (const v of Array.isArray(row.variants) ? row.variants : []) {
        const condition = COND[norm(v.condition)], price = num(v.price);
        const printing = String(v.printing || 'Normal'), k = printing + condition;
        if (!condition || price === null || price <= 0 || seen.has(k) || (v.language && !(card.lang === 'jp' ? /^ja/i : /^en/i).test(v.language))) continue;
        seen.add(k);
        out.push({ printing, condition, price });
        updated = Math.max(updated, num(v.lastUpdated) || 0);
      }
      return out.length ? { prices: out, updatedAt: isoDate(updated) } : null;
    });
  }
  return { prices };
};
module.exports.pick = pick;
