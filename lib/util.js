'use strict';
const fs = require('fs');

class ApiError extends Error {
  constructor(code, message, status) {
    super(message);
    this.code = code;
    this.status = status || { NO_KEY: 503, LIMIT: 429, NOT_FOUND: 404, BAD_REQUEST: 400, UPSTREAM: 502 }[code] || 500;
  }
}

// Reads KEY=value lines. Real environment variables win over the file.
function loadEnv(file, base = process.env) {
  const out = {};
  try {
    for (const line of fs.readFileSync(file, 'utf8').replace(/^\uFEFF/, '').split(/\r?\n/)) {
      const m = /^\s*([A-Z0-9_]+)\s*=\s*(.*?)\s*$/.exec(line);
      if (m) out[m[1]] = m[2].replace(/^(["'])(.*)\1$/, '$2');
    }
  } catch { /* no .env yet: fine */ }
  return { ...out, ...base };
}

// GET/POST JSON with a timeout, turning failures into plain-English errors.
async function getJson(fetchFn, url, { headers = {}, label, ...rest } = {}) {
  let res;
  // PokeInvest is busy now and then and answers the next try. In a browser its error page looks like no answer at all.
  for (let turn = 0, from = Date.now(); ; turn++) {
    let slow = false;
    res = null;
    try {
      res = await fetchFn(url, {
        ...rest,
        headers: { Accept: 'application/json', 'User-Agent': 'CardValueApp/1.0 (personal use)', ...headers },
        signal: AbortSignal.timeout(15000),
      });
    } catch (e) { slow = Boolean(e) && e.name === 'TimeoutError'; }
    if (res && res.status < 500 || slow || turn > 1 || !label.startsWith('PokeInvest') || Date.now() - from > 12000) break;
    await new Promise((go) => setTimeout(go, getJson.wait * (turn + 1)));
  }
  if (!res) throw new ApiError('UPSTREAM', `Could not reach ${label}. Check your internet and try again.`);
  if (res.status === 429 || res.status === 402) throw new ApiError('LIMIT', `The free limit for ${label} is used up for now. Try again later.`);
  if (res.status === 401 || res.status === 403 && !label.startsWith('PokeInvest')) throw new ApiError('NO_KEY', `${label} did not accept the key. Check that the key you saved is right.`);
  if (res.status === 404) throw new ApiError('NOT_FOUND', `${label} has nothing for this card.`);
  if (!res.ok) throw new ApiError('UPSTREAM', `${label} had a problem (code ${res.status}). Try again later.`);
  try { return await res.json(); } catch { throw new ApiError('UPSTREAM', `${label} sent back something unreadable.`); }
}

getJson.wait = 700;

// Small cache, optionally saved to disk so restarts do not burn free lookups.
class Cache {
  constructor(file, max = 1500) {
    this.file = file; this.max = max; this.map = new Map(); this.pending = new Map(); this.timer = null;
    if (file) try { this.map = new Map(JSON.parse(fs.readFileSync(file, 'utf8'))); } catch { /* first run */ }
  }
  async get(key, ttlMs, make) {
    const hit = this.map.get(key);
    if (hit && Date.now() < hit.t) return hit.v;
    if (this.pending.has(key)) return this.pending.get(key);
    const p = (async () => {
      const v = await make();
      this.map.delete(key);
      this.map.set(key, { t: Date.now() + ttlMs, v });
      while (this.map.size > this.max) this.map.delete(this.map.keys().next().value);
      this.save();
      return v;
    })().finally(() => this.pending.delete(key));
    this.pending.set(key, p);
    return p;
  }
  save() {
    if (!this.file || this.timer) return;
    this.timer = setTimeout(() => {
      this.timer = null;
      fs.writeFile(this.file, JSON.stringify([...this.map]), () => {});
    }, 1000);
    if (this.timer.unref) this.timer.unref(); // browsers have no unref
  }
}

const num = (x) => {
  if (x === null || x === undefined || x === '') return null;
  const n = Number(x);
  return Number.isFinite(n) ? n : null;
};
const money = (n) => Math.round(n * 100) / 100;
const safeUrl = (u) => {
  try { const x = new URL(u); return /^https?:$/.test(x.protocol) ? x.href : null; } catch { return null; }
};
const isoDate = (x) => {
  if (!x) return null;
  const d = new Date(typeof x === 'number' && x < 1e12 ? x * 1000 : x);
  return Number.isNaN(d.getTime()) ? null : d.toISOString();
};
const HOUR = 3600e3;
module.exports = { ApiError, loadEnv, getJson, Cache, num, money, safeUrl, isoDate, HOUR };
