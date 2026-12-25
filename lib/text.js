'use strict';
// Matching rules: is this listing really the card (and grade) we asked for?

const norm = (s) => String(s || '').normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase()
  .replace(/['’.]/g, '').replace(/&/g, ' ').replace(/[^a-z0-9]+/g, ' ').trim();
const words = (s) => norm(s).split(' ').filter(Boolean);
const normNum = (s) => String(s == null ? '' : s).trim().toLowerCase().replace(/^([a-z]*)0+(?=\d)/, '$1');
const sameNum = (a, b) => normNum(a) !== '' && normNum(a) === normNum(b);

const JUNK = /\b(lot|lots|bundle|proxy|proxies|custom|replica|reprint|fake|orica|fan ?art|digital|online code|code card|metal|gold plated|sticker|jumbo|oversized?|pick (your|a)|you pick|u pick|choose|playset|repack|mystery|empty|case only|slab case|coin|pin|keychain|key ?chain|signed|autograph(ed)?|magnet|poster|acrylic|extended art case|x\s?[2-9]|[2-9]\s?x|ready|candidate|potential|worthy|psa\s?10\s?\?)\b/i;
const FOREIGN = /\b(japanese|japan|jpn?|korean|chinese|german|deutsch|french|francais|italian|italiano|spanish|espanol|portuguese|thai|indonesian)\b/i;
const OTHER = /\b(korean|chinese|german|deutsch|french|francais|italian|italiano|spanish|espanol|portuguese|thai|indonesian)\b/i;
const FIRST_ED = /\b(1\s?st|first|1)[\s-]*ed(ition|t|n)?\b|\b1st\b(?!\s+(gen|generation|movie|place|anniversary|partner)\b)/i;
const GRADERS = ['PSA', 'BGS', 'CGC', 'SGC', 'TAG', 'ACE'];
const GRADED = /\b(psa|bgs|cgc|sgc|beckett)\b|\b(tag|ace|ags|gma|hga)\s*(gem|mint|mt|nm|ex|vg|pristine|grade[d]?|[-: ])*\s*\d|\b(graded|slab|slabbed)\b/i;
const phrase = '(?:\\s|-|:|grade[d]?|gem|mint|mt|nm|near|ex|vg|good|pristine|perfect|black label|\\+)*';

// Words that mean "a different version of the card". All are tested on norm() text.
// If the card has one, the title must too; if the title has one, the card must too.
//   set:     also required when only the set name says it (reprint sets that keep the original numbers)
//   softFor: not checked when the card has any of these other marks ("Prerelease stamp", "Black Dot error")
const MARKS = [
  { id: 'cosmos', re: /\bcosmos?\b/, q: 'cosmos' },
  { id: 'cracked ice', re: /\bcracked ice\b/ },
  { id: 'crosshatch', re: /\bcross ?hatch\b/ },
  { id: 'snowflake', re: /\bsnowflake\b|\b(holiday|advent) calendar\b/, q: 'calendar' },
  { id: 'staff', re: /\bstaff\b/ },
  { id: 'prerelease', re: /\bpre ?release\b/ },
  { id: 'corocoro', re: /\bcoro ?coro\b/ },
  { id: 'winner', re: /\b(winners?|finalists?)\b/, q: 'winner' },
  { id: 'league', re: /\bleague\b/ },
  { id: 'championship', re: /\b(championships?|regionals?|nationals)\b/ },
  { id: 'pokemon center', re: /\bpokemon cent(er|re)\b/ },
  { id: 'gamestop', re: /\bgame ?stop\b/ },
  { id: 'eb games', re: /\beb games\b/ },
  { id: 'toys r us', re: /\btoys r us\b/ },
  { id: 'build a bear', re: /\bbuild a bear\b/ },
  { id: 'burger king', re: /\bburger king\b/ },
  { id: 'mcdonalds', re: /\bmc ?donalds?\b/ },
  ...['master', 'poke', 'friend', 'love', 'quick', 'dusk', 'great', 'ultra', 'premier'].map((b) => ({ id: `${b} ball`, re: new RegExp(`\\b${b} ?ball\\b`), pattern: true })),
  { id: 'energy symbol', re: /\benergy (symbol|pattern)\b/, pattern: true },
  { id: 'red cheeks', re: /\bred cheeks?\b/ },
  { id: 'black dot', re: /\bblack dot\b/ },
  { id: 'error', re: /\b(errors?|misprint(ed)?|mis ?cut|no (set )?symbol)\b/, q: 'error', softFor: ['red cheeks', 'black dot'] },
  { id: 'jumbo', re: /\b(jumbo|oversized?)\b/, set: true, q: 'jumbo' },
  { id: 'no rarity', re: /\bno rarity\b/, set: true },
  { id: 'shadowless', re: /\bshadowless\b/, set: true },
  { id: 'prize pack', re: /\bprize pack\b/, set: true },
  { id: 'trick or trade', re: /\btrick or trade\b/, set: true },
  { id: 'classic collection', re: /\bcelebrations?\b|\bclassic collection\b|\b25th anniv/, set: true, setRe: /\bclassic collection\b/, q: 'celebrations' },
  { id: 'world championship', re: /\bworlds? champ[a-z]*\b|\bworlds (deck|20\d\d)\b|\b20\d\d worlds\b|\bwcd\b/, set: true, q: 'world championship' },
  { id: 'stamp', re: /\bstamp(ed)?\b/, q: 'stamp', softFor: ['snowflake', 'staff', 'prerelease', 'corocoro', 'winner', 'league', 'championship', 'pokemon center', 'gamestop', 'eb games', 'toys r us', 'build a bear', 'burger king', 'prize pack', 'trick or trade', 'classic collection', 'world championship'] },
];

// Japanese cards. The early sets have no numbers, and sellers use the names of the English sets that followed.
const isJp = (card) => card.lang === 'jp';
const JP_SETS = [[/^expansion pack/, 'Base Set', 'base basic'], [/^pokemon jungle/, 'Jungle', 'jungle'], [/^mystery of the fossils/, 'Fossil', 'fossil'], [/^rocket gang$/, 'Team Rocket', 'rocket'],
  [/^leaders stadium/, 'Gym Heroes', 'gym leaders'], [/^challenge from the darkness/, 'Gym Challenge', 'gym'], [/^gold silver to a new world/, 'Neo Genesis', 'neo genesis'], [/^crossing the ruins/, 'Neo Discovery', 'neo discovery'],
  [/^awakening legends/, 'Neo Revelation', 'neo revelation'], [/^darkness and to light/, 'Neo Destiny', 'neo destiny'], [/^vending machine/, 'Vending', 'vending']];
const JP_PLAIN = new Set('japanese japan pokemon card cards expansion pack set the of and to a in promo promos promotional unnumbered era energies'.split(' '));
const jpSet = (card) => String(card.setName || '').replace(/\s*\(Japanese\)$/, '');
const jpAlias = (card) => JP_SETS.find((x) => x[0].test(norm(jpSet(card)))) || [null, '', ''];
const jpCode = (card, title) => /\d/.test(card.code || '') && words(title).includes(norm(card.code)); // "SV2a"
const jpTitle = (title, card) => /\b(japanese|japan|jpn?|jap)\b/.test(norm(title)) || /[\u3040-\u30ff]/.test(title) || jpCode(card, title);

const baseName = (card) => card.base || String(card.name || '').replace(/\s*[([][^)\]]*[)\]]/g, ' ').trim() || String(card.name || '');
const ownText = (card) => norm(`${card.name || ''} ${card.variant || ''}`);
const setText = (card) => norm(`${card.setName || ''} ${card.setFull || ''}`);
const needs = (card) => {
  const own = ownText(card), set = setText(card);
  const hit = MARKS.filter((m) => m.re.test(own) || (m.set && (m.setRe || m.re).test(set)));
  return hit.filter((m) => !(m.softFor && hit.some((x) => m.softFor.includes(x.id))));
};
// Extra search words that find the right version, e.g. "shadowless"
const searchWords = (card) => {
  const base = norm(baseName(card));
  return needs(card).filter((m) => !m.re.test(base)).map((m) => m.q || m.id);
};

function marksOk(title, card, ver) {
  // Every 1st Edition Base Set card is shadowless, so sellers often leave that word out.
  const t = norm(title), all = `${ownText(card)} | ${setText(card)}`, need = needs(card).filter((m) => !(ver === 'first' && m.id === 'shadowless'));
  if (!need.every((m) => m.re.test(t))) return false;
  const ids = need.map((m) => m.id);
  for (const m of MARKS) {
    if (!m.re.test(t) || m.re.test(all)) continue;
    if (m.softFor && m.softFor.some((id) => ids.includes(id))) continue;
    // "2005 World Championships" on a World Championship deck card says both
    if (m.id === 'championship' && ids.includes('world championship')) continue;
    return false;
  }
  // Ball and energy patterns are printed on the reverse holo, so sellers say both.
  const mirror = isJp(card) && /\bmirror\b/.test(ownText(card)); // the Japanese name for a reverse holo, listed as a card of its own
  const rev = /\brev(erse)?( ?holo(foil)?)?\b/.test(t) || (isJp(card) && /\bmirror\b/.test(t));
  if (mirror) return rev;
  if (ver === 'reverse' && !rev) return false;
  if (rev && ver !== 'reverse' && ver !== 'any' && !/\breverse\b/.test(ownText(card)) && !need.some((m) => m.pattern && !m.re.test(norm(baseName(card))))) return false;
  // Same card in Base Set 2 can have a number that reads like the original's.
  if (/\bbase set 2\b/.test(t) && /base set 2(?!\s*\/|\d)/i.test(title) && !/\bbase set 2\b/.test(setText(card))) return false;
  return true;
}

// Everything that rules a listing out whatever its name and number say.
// ver: regular (default), first (1st Edition), reverse (reverse holo), any (the card has only one version)
function titleOk(title, card, ver = 'regular') {
  if (!title || (isJp(card) ? OTHER.test(norm(title)) || !jpTitle(title, card) : FOREIGN.test(norm(title)))) return false;
  const first = FIRST_ED.test(title);
  if (ver === 'first' ? !first || /\bunlimited\b/i.test(title) : first && ver !== 'any') return false;
  const known = ` ${ownText(card)} ${setText(card)} `;
  // "Metal Energy" or "Custom Catcher" are real cards: a junk word in the card's own name is fine.
  for (const m of String(title).matchAll(new RegExp(JUNK.source, 'gi'))) if (!known.includes(` ${norm(m[0])} `)) return false;
  return marksOk(title, card, ver);
}

// Different spellings of the same name, made equal on both sides.
const nameText = (s) => ` ${norm(String(s || '').replace(/[★☆]/g, ' star ').replace(/♀/g, ' f ').replace(/♂/g, ' m '))} `
  .replace(/ v (max|star|union) /g, ' v$1 ').replace(/ (?:lv|level) x /g, ' lvx ').replace(/ (poke|master|great|ultra|quick|dusk)ball /g, ' $1 ball ')
  .replace(/ hooh /g, ' ho oh ').replace(/ mega /g, ' m ').replace(/ nidoran (fe)?male /g, (m, f) => (f ? ' nidoran f ' : ' nidoran m '));
function nameOk(title, card) {
  const have = new Set(nameText(title).split(' '));
  const want = nameText(baseName(card)).split(' ').filter((w) => w && w !== 'and');
  return want.length > 0 && want.every((w) => have.has(w));
}

// For cards without a printed number: words from the set or variant that really single it out.
const PLAIN = new Set(('pokemon tcg card cards set sets promo promos series and the of a in or with by for from miscellaneous products exclusive exclusives special deck decks theme kit ' +
  'base black white star stars energy energies basic trainer ' +
  'secret full art alternate alternative alt rare ultra hyper rainbow holo holofoil foil non reverse normal gold silver shiny illustration double common uncommon version unnumbered ' +
  'team scarlet violet sword shield sun moon diamond pearl platinum heartgold soulsilver xy ex gx v vmax vstar sv swsh sm bw me dp hgss mega evolution').split(' '));
function clues(card) {
  if (isJp(card)) {
    const own = new Set(words(baseName(card)));
    return [...new Set([...words(`${card.variant || ''} ${jpSet(card)}`).filter((w) => w.length > 1 && !PLAIN.has(w) && !/^\d+$/.test(w)), ...words(jpAlias(card)[2])])].filter((w) => !JP_PLAIN.has(w) && !own.has(w));
  }
  const own = new Set(words(baseName(card)));
  return [...new Set(words(`${card.variant || ''} ${card.setName || ''}`))].filter((w) => w.length > 1 && !PLAIN.has(w) && !own.has(w) && (w === '151' || !/^\d+$/.test(w)));
}
const matchable = (card) => Boolean(normNum(card.number)) || clues(card).length > 0;

function gradesIn(title) {
  const out = [];
  const re = new RegExp(`\\b(psa|bgs|beckett|cgc|sgc|tag|ace)\\b${phrase}(10|[1-9](?:\\.5)?)(?![\\d/]|\\.\\d)`, 'gi');
  for (const m of String(title).matchAll(re)) {
    out.push({ grader: m[1].toUpperCase().replace('BECKETT', 'BGS'), grade: m[2], text: m[0] });
  }
  return out;
}

const PAIRS = /([a-z]{0,5}\d+[a-z]?)\s*\/\s*([a-z]{0,5}\d+)/g;
// matched: the sale already came listed under this very card
function numberOk(title, card, matched) {
  const plain = String(title).toLowerCase(), want = normNum(card.number);
  const pairs = [...plain.matchAll(PAIRS)];
  if (!want) {
    // No printed number: a "58/102" in the title means it is some other card.
    const have = new Set(words(title));
    if (matched && isJp(card)) return !pairs.length;
    return !pairs.length && clues(card).some((w) => have.has(w));
  }
  const letters = /[a-z]/i.test(want);
  if (pairs.length) return pairs.some((p) => sameNum(p[1], want) && (letters || !card.setTotal || sameNum(p[2], card.setTotal)));
  let rest = plain;
  for (const g of gradesIn(plain)) rest = rest.replace(g.text.toLowerCase(), ' ');
  const promo = /\bpromos?\b/.test(setText(card));
  const tokens = rest.split(/[^a-z0-9]+/);
  const hits = tokens.filter((t, i) => {
    if (sameNum(t, want)) return true;
    if (letters) return /^[a-z]+$/.test(tokens[i - 1] || '') && /^\d/.test(t) && sameNum(tokens[i - 1] + t, want); // "SWSH 050"
    return promo && sameNum(t.replace(/^(svp|mep|swsh|sm|xy|bw|dp|hgss)(?=\d)/, ''), want); // "SVP085"
  }).length;
  // Mew 151 from the set "151": the set's own name is not the card number.
  if (words(card.setName).includes(want)) return hits > 1 || new RegExp(`#\\s*0*${want}\\b`).test(plain);
  return hits > 0;
}

// want = {grader, grade} for slabs, or null for raw cards
function listingMatches(title, card, want) {
  if (!titleOk(title, card, want ? want.ver : undefined) || !nameOk(title, card) || !numberOk(title, card)) return false;
  // "#4" alone fits many sets, so without "4/102" the title has to name the set.
  if (/^\d+$/.test(normNum(card.number)) && !String(title).toLowerCase().match(PAIRS)) {
    if (isJp(card)) {
      const have = new Set(words(title)), set = words(jpSet(card)).filter((w) => !JP_PLAIN.has(w));
      if (set.length && !jpCode(card, title) && !set.every((w) => have.has(w)) && !/\bpromo/.test(setText(card))) return false;
    } else {
    const have = new Set(words(title)), set = words(card.setName).filter((w) => !['set', 'scarlet', 'violet', 'promo', 'promos', 'cards', 'and'].includes(w));
    if (set.length && !set.every((w) => have.has(w)) && !/\bpromos?\b/.test(setText(card))) return false;
    }
  }
  if (!want) return !GRADED.test(title);
  const g = gradesIn(title);
  return g.length > 0 && g.every((x) => x.grader === want.grader && Number(x.grade) === Number(want.grade));
}

// The number the way it is printed on the card: 053/202 from 2020 on, 4/102 before.
function printedNumber(card) {
  const n = String(card.number || ''), t = String(card.setTotal || '');
  if (!n) return '';
  const set = String(card.setFull || '');
  const modern = isJp(card) || (card.year >= 2020 || /^(SWSH|SV|ME)\d*[a-z]?:/i.test(set)) && !/classic collection|mcdonald|world championship/i.test(`${set} ${card.setName || ''}`);
  if (/^\d+$/.test(n)) {
    const pad = (x) => (modern ? x.padStart(3, '0') : x);
    return /^\d+$/.test(t) ? `${pad(n)}/${pad(t)}` : isJp(card) && t ? `${pad(n)}/${t}` : pad(n);
  }
  const m = /^([a-z]+)(\d+)$/i.exec(n);
  if (!m) return n;
  const size = { SWSH: 3, SV: modern ? 3 : 1, TG: 2, GG: 2, XY: 2, SM: 2, BW: 2, DP: 2, HGSS: 2 }[m[1].toUpperCase()] || 1;
  return m[1] + m[2].padStart(size, '0');
}
// Search text for eBay. Cards without a number are searched by set name instead.
function searchText(card, want) {
  const n = printedNumber(card);
  const ver = want && want.ver;
  const extra = searchWords(card).filter((w) => !(ver === 'first' && w === 'shadowless')).concat(ver === 'first' ? '1st Edition' : ver === 'reverse' ? 'reverse holo' : []).join(' ');
  if (isJp(card)) return [baseName(card), 'Japanese', n || jpAlias(card)[1] || (extra ? '' : jpSet(card)), extra, want && `${want.grader} ${want.grade}`].filter(Boolean).join(' ').replace(/\s+/g, ' ').trim();
  return [baseName(card), n || (extra ? '' : card.setName), extra, want && `${want.grader} ${want.grade}`].filter(Boolean).join(' ').replace(/\s+/g, ' ').trim();
}

// 0..1 similarity (edit distance) for OCR mistakes
function similar(a, b) {
  a = norm(a); b = norm(b);
  if (!a || !b) return 0;
  if (a === b) return 1;
  let prev = Array.from({ length: b.length + 1 }, (_, i) => i);
  for (let i = 1; i <= a.length; i++) {
    const cur = [i];
    for (let j = 1; j <= b.length; j++) cur[j] = Math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1));
    prev = cur;
  }
  return 1 - prev[b.length] / Math.max(a.length, b.length);
}
module.exports = { norm, words, normNum, sameNum, listingMatches, titleOk, nameOk, numberOk, gradesIn, matchable, printedNumber, searchText, baseName, similar, JUNK, FOREIGN, FIRST_ED, GRADERS };
