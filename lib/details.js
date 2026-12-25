'use strict';
// The rest of what TCGplayer lists for a card: HP, attacks, weakness, card text and so on.
const TYPES = { G: 'Grass', R: 'Fire', W: 'Water', L: 'Lightning', P: 'Psychic', F: 'Fighting', D: 'Darkness', M: 'Metal', N: 'Dragon', Y: 'Fairy', C: 'Colorless' };
const ENTITY = { amp: '&', lt: '<', gt: '>', quot: '"', apos: "'", nbsp: ' ', eacute: 'é', times: '×', rsquo: '’', lsquo: '‘', rdquo: '”', ldquo: '“', ndash: '–', mdash: '—', hellip: '…' };
const point = (n, m) => (n > 31 && n <= 0x10ffff ? String.fromCodePoint(n) : m);

// TCGplayer's text has HTML in it. Plain text comes out, with line breaks kept.
function plain(v) {
  return String(v == null ? '' : v).replace(/\r?\n/g, ' ').replace(/<br\s*\/?>|<\/(p|li|div)>/gi, '\n').replace(/<\/?[a-z][^>]*>/gi, '')
    .replace(/&(?:#(\d+)|#x([0-9a-f]+)|([a-z]+));/gi, (m, d, x, n) => (d ? point(Number(d), m) : x ? point(parseInt(x, 16), m) : ENTITY[n.toLowerCase()] || m))
    .split('\n').map((l) => l.replace(/\s+/g, ' ').trim()).filter(Boolean).join('\n');
}
// "Fx2" -> "Fighting ×2", "Fire" and anything unfamiliar stay as they are.
function typed(v) {
  const m = /^([GRWLPFDMNYC]|[A-Z][a-z]+)?\s*([x×+-])?\s*(\d+)?$/.exec(v);
  if (!m || !m[1] || /^none$/i.test(v)) return /^none$/i.test(v) ? '' : v;
  return (TYPES[m[1]] || m[1]) + (m[3] ? ' ' + (m[2] || '').replace('x', '×') + m[3] : '');
}
// "[RRC] Fire Spin (100)" + text below it
function attack(v) {
  const [head, ...rest] = plain(v).split('\n');
  const m = /^(?:\[([^\]]*)\]\s*)?(.*?)\s*(?:\((\d+[x×+-]?)\))?$/.exec(head || '');
  if (!m || !m[2]) return null;
  let cost = [];
  if (m[1] && /^(\d*[GRWLPFDMNYC])+$/.test(m[1])) for (const [, n, t] of m[1].matchAll(/(\d*)([GRWLPFDMNYC])/g)) cost.push((n ? n + ' ' : '') + TYPES[t]);
  else if (m[1]) cost = [m[1]];
  const same = []; // Fire, Fire, Colorless -> 2 Fire, Colorless
  for (const c of cost) { const l = same[same.length - 1]; if (l && l.c === c) l.n++; else same.push({ c, n: 1 }); }
  return { name: m[2], cost: same.map((s) => (s.n > 1 ? s.n + ' ' : '') + s.c).join(', '), damage: (m[3] || '').replace('x', '×'), text: rest.join('\n') };
}

function details(extended) {
  const all = {};
  for (const e of Array.isArray(extended) ? extended : []) if (e && e.name && e.value != null) all[String(e.name).toLowerCase().replace(/[^a-z0-9]/g, '')] = String(e.value);
  const out = {
    hp: plain(all.hp), stage: plain(all.stage), type: plain(all.cardtype), text: plain(all.cardtext || all.description),
    attacks: Object.keys(all).filter((k) => /^attack\d+$/.test(k)).sort((a, b) => a.slice(6) - b.slice(6)).map((k) => attack(all[k])).filter(Boolean),
    weakness: typed(plain(all.weakness)), resistance: typed(plain(all.resistance)), retreat: plain(all.retreatcost), flavor: plain(all.flavortext), artist: plain(all.artist),
  };
  for (const k of Object.keys(out)) if (!out[k].length) delete out[k];
  return out;
}
module.exports = { details, plain };
