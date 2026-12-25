'use strict';
// What a graded card is worth now, from its eBay sales.
// Weird sales are left out, newer sales count more, and the answer says how sure it is.
const { money } = require('./util');
const DAY = 86400e3;
const HALF_LIFE = 45;            // a sale this many days older counts half as much
const MOST = 30;                 // newest sales looked at
const median = (a) => { const s = [...a].sort((x, y) => x - y), m = s.length >> 1; return s.length % 2 ? s[m] : (s[m - 1] + s[m]) / 2; };

// A sale is weird when it is far from the sales around the same time. Comparing with
// neighbours, not with all sales, keeps a real rise or drop from looking weird.
function oddOnes(sales) {
  if (sales.length < 5) return sales.map(() => false); // too few to say which one is wrong
  const logs = sales.map((s) => Math.log(s.price));
  const off = logs.map((v, i) => {
    const from = Math.max(0, Math.min(i - 2, logs.length - 5));
    return v - median(logs.slice(from, from + 5).filter((_, k) => from + k !== i));
  });
  const limit = Math.max(Math.log(1.5), 3.5 * 1.4826 * median(off.map(Math.abs)));
  return off.map((d) => Math.abs(d) > limit);
}

// sales: [{ price, date }] newest first. Returns null when there are none.
function estimate(sales, now = Date.now()) {
  const year = sales.filter((s) => now - Date.parse(s.date) <= 365 * DAY);
  const rows = (year.length >= 3 ? year : sales).slice(0, MOST);
  if (!rows.length) return null;
  const odd = oddOnes(rows), used = rows.filter((_, i) => !odd[i]), ignored = rows.filter((_, i) => odd[i]);
  const age = (s) => Math.max(0, (now - Date.parse(s.date)) / DAY);
  const newest = age(used[0]);
  const weight = used.map((s) => 0.5 ** ((age(s) - newest) / HALF_LIFE)), total = weight.reduce((a, b) => a + b, 0);
  const price = used.reduce((t, s, i) => t + s.price * weight[i], 0) / total;
  const spread = Math.sqrt(used.reduce((t, s, i) => t + weight[i] * Math.log(s.price / price) ** 2, 0) / total);
  const recent = used.filter((s) => age(s) <= 90).length;

  const level = recent >= 6 && spread <= 0.15 ? 'high' : used.length >= 3 && newest <= 120 && spread <= 0.3 ? 'medium' : 'low';
  const why = [];
  if (used.length < 3) why.push(used.length === 1 ? 'only 1 sale' : 'only 2 sales');
  else if (recent < 6) why.push(recent ? `only ${recent} in the last 3 months` : 'none in the last 3 months');
  if (used.length > 1 && spread > 0.15) why.push('prices vary a lot');
  if (!why.length) why.push('plenty of recent sales at similar prices');
  const wide = Math.exp(1.28 * Math.max(spread, 0.04)); // about 8 in 10 sales should land inside
  return {
    price: money(price), low: used.length > 2 ? money(price / wide) : null, high: used.length > 2 ? money(price * wide) : null,
    level, why: why.join(', '), used: used.length, ignored: ignored.length, usedSales: used, oddSales: ignored,
  };
}
module.exports = { estimate };
