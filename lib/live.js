'use strict';
// Auctions and Buy It Now listings that are on eBay right now.
// eBay's own API is used when its keys are set (5,000 calls a day), otherwise CompsAPI (100 a month free).
const { getJson, HOUR, num, money, safeUrl, isoDate, ApiError } = require('./util');
const { listingMatches, matchable, searchText: queryFor } = require('./text');

const searchUrl = (card, want) => 'https://www.ebay.com/sch/i.html?' + new URLSearchParams({ _nkw: 'pokemon ' + queryFor(card, want) });

function shape(rows, card, want, floor) {
  const ok = rows.filter((x) => x.price > 0 && x.url && listingMatches(x.title, card, want));
  const auctions = ok.filter((x) => x.auction && x.endsAt && Date.parse(x.endsAt) > Date.now())
    .sort((a, b) => a.endsAt.localeCompare(b.endsAt)).slice(0, 8)
    .map(({ title, price, bids, endsAt, url, image }) => ({ title, price, bids, endsAt, url, image }));
  const bin = ok.filter((x) => !x.auction && x.price >= (floor || 0))
    .map(({ title, price, shipping, url, image }) => ({ title, price, shipping, total: money(price + (shipping || 0)), url, image }))
    .sort((a, b) => a.total - b.total);
  return { auctions, buyNow: bin[0] || null };
}

module.exports = function live({ fetch, cache, compsKey, ebayId, ebaySecret }) {
  const useEbay = Boolean(ebayId && ebaySecret);
  let token = null;

  async function ebayToken() {
    if (token && Date.now() < token.until) return token.value;
    const r = await getJson(fetch, 'https://api.ebay.com/identity/v1/oauth2/token', {
      method: 'POST', label: 'eBay',
      headers: { Authorization: 'Basic ' + Buffer.from(`${ebayId}:${ebaySecret}`).toString('base64'), 'Content-Type': 'application/x-www-form-urlencoded' },
      body: 'grant_type=client_credentials&scope=' + encodeURIComponent('https://api.ebay.com/oauth/api_scope'),
    });
    if (!r.access_token) throw new ApiError('NO_KEY', 'eBay did not accept the keys in your .env file.');
    token = { value: r.access_token, until: Date.now() + (num(r.expires_in) || 3600) * 900 };
    return token.value;
  }
  async function ebay(q, auction, floor) {
    const p = new URLSearchParams({
      q, category_ids: '183454', limit: '200', sort: auction ? 'endingSoonest' : 'price',
      filter: `buyingOptions:{${auction ? 'AUCTION' : 'FIXED_PRICE'}}` + (!auction && floor ? `,price:[${floor}..],priceCurrency:USD` : ''),
    });
    const r = await getJson(fetch, 'https://api.ebay.com/buy/browse/v1/item_summary/search?' + p, {
      label: 'eBay', headers: { Authorization: 'Bearer ' + (await ebayToken()), 'X-EBAY-C-MARKETPLACE-ID': 'EBAY_US' },
    });
    return (Array.isArray(r.itemSummaries) ? r.itemSummaries : []).map((x) => {
      const pr = (auction && x.currentBidPrice) || x.price || {};
      const ship = ((x.shippingOptions || [])[0] || {}).shippingCost;
      return {
        title: x.title, price: pr.currency && pr.currency !== 'USD' ? null : num(pr.value), shipping: ship && ship.currency === 'USD' ? num(ship.value) : null,
        bids: num(x.bidCount) || 0, endsAt: isoDate(x.itemEndDate), url: safeUrl(x.itemWebUrl), image: safeUrl(x.image && x.image.imageUrl), auction,
      };
    });
  }
  async function comps(q, auction, floor) {
    const p = new URLSearchParams({ q, format: auction ? 'auction' : 'bin', sort: auction ? 'ending_soonest' : 'price_asc', per_page: '200' });
    if (!auction && floor) p.set('min_price', String(floor));
    const r = await getJson(fetch, 'https://api.compsapi.com/v1/active?' + p, { label: 'CompsAPI (eBay)', headers: { 'X-API-Key': compsKey } });
    return (Array.isArray(r.items) ? r.items : []).map((x) => ({
      title: x.title, price: num(x.price_usd) !== null ? num(x.price_usd) : !x.currency || x.currency === 'USD' ? num(x.price) : null,
      shipping: x.shipping === null || !x.currency || x.currency === 'USD' ? num(x.shipping) : null, bids: num(x.bids) || 0,
      endsAt: isoDate(x.ends_at), url: safeUrl(x.url), image: safeUrl(x.image), auction,
    }));
  }
  // floor: very cheap "raw" listings are nearly always fakes or other items, so they are skipped.
  async function get(card, want, floor) {
    if (!useEbay && !compsKey) throw new ApiError('NO_KEY', 'Live eBay listings need a free key. See README, step 3.');
    // Nothing in a title could prove it is this card, so do not spend a lookup on it.
    if (!matchable(card)) return { auctions: [], buyNow: null, searchUrl: searchUrl(card, want), source: useEbay ? 'eBay' : 'eBay, through CompsAPI' };
    const key = `live:${card.id}:${want ? want.grader + want.grade + ':' + (want.ver || 'regular') : 'raw'}`;
    return cache.get(key, (useEbay ? 0.25 : 1) * HOUR, async () => {
      const q = queryFor(card, want), run = useEbay ? ebay : comps;
      const [a, b] = await Promise.all([run(q, true), run(q, false, floor)]);
      return { ...shape([...a, ...b], card, want, floor), searchUrl: searchUrl(card, want), source: useEbay ? 'eBay' : 'eBay, through CompsAPI' };
    }).then((r) => ({ ...r, auctions: r.auctions.filter((x) => Date.parse(x.endsAt) > Date.now()) }));
  }
  return { get, ready: useEbay || Boolean(compsKey) };
};
module.exports.searchUrl = searchUrl;
module.exports.queryFor = queryFor;
