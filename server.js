'use strict';
const http = require('http');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { loadEnv, Cache, ApiError } = require('./lib/util');
const PUBLIC = path.join(__dirname, 'public');
const MIME = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8', '.json': 'application/json', '.svg': 'image/svg+xml',
  '.png': 'image/png', '.jpg': 'image/jpeg', '.webp': 'image/webp', '.woff2': 'font/woff2', '.ico': 'image/x-icon', '.wasm': 'application/wasm', '.gz': 'application/octet-stream', '.traineddata': 'application/octet-stream' };

function sendJson(res, status, body) {
  res.writeHead(status, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' });
  res.end(JSON.stringify(body));
}
function serveFile(req, res, pathname, root) {
  let rel;
  try { rel = decodeURIComponent(pathname); } catch { return sendJson(res, 400, { error: { code: 'BAD_REQUEST', message: 'Bad address.' } }); }
  const file = path.resolve(root, '.' + path.sep + (rel === '/' ? 'index.html' : rel));
  const inside = file.startsWith(path.resolve(root) + path.sep);
  if (!inside || rel.includes('\0') || /(^|[\\/])\./.test(rel)) return sendJson(res, 404, { error: { code: 'NOT_FOUND', message: 'Not found.' } });
  fs.stat(file, (err, st) => {
    if (err || !st.isFile()) return sendJson(res, 404, { error: { code: 'NOT_FOUND', message: 'Not found.' } });
    res.writeHead(200, { 'Content-Type': MIME[path.extname(file).toLowerCase()] || 'application/octet-stream', 'Content-Length': st.size, 'X-Content-Type-Options': 'nosniff',
      'Cache-Control': rel.startsWith('/vendor/') ? 'public, max-age=604800' : 'no-cache' });
    if (req.method === 'HEAD') return res.end();
    fs.createReadStream(file).on('error', () => res.destroy()).pipe(res);
  });
}

function createServer({ api, root = PUBLIC }) {
  const routes = {
    '/api/status': () => api.status(),
    '/api/search': (p) => api.search(p.get('q'), p.get('offset')),
    '/api/prices': (p) => api.prices(p.get('ids')),
    '/api/sets': () => api.sets(),
    '/api/set': (p) => api.set(p.get('id'), p.get('sort'), p.get('offset')),
    '/api/match': (p) => api.match({ name: p.get('name'), number: p.get('number'), total: p.get('total'), near: p.get('near'), label: p.get('label'), text: p.get('text') }),
    '/api/look': (p) => api.look(p.get('f')),
    '/api/card': (p) => api.card(p.get('id')),
    '/api/grades': (p) => api.grades(p.get('id'), p.get('printing')),
    '/api/recent': (p) => api.recent(p.get('id'), p.get('printing')),
    '/api/graded': (p) => api.graded(p.get('id'), p.get('grader'), p.get('grade'), p.get('printing')),
    '/api/live': (p) => api.live(p.get('id'), p.get('grader'), p.get('grade'), p.get('printing')),
  };
  return http.createServer({ maxHeaderSize: 65536 }, async (req, res) => {
    if (req.method !== 'GET' && req.method !== 'HEAD') return sendJson(res, 405, { error: { code: 'BAD_REQUEST', message: 'Not allowed.' } });
    let url;
    try { url = new URL(req.url, 'http://x'); } catch { return sendJson(res, 400, { error: { code: 'BAD_REQUEST', message: 'Bad address.' } }); }
    if (!url.pathname.startsWith('/api/')) return serveFile(req, res, url.pathname, root);
    const run = Object.hasOwn(routes, url.pathname) ? routes[url.pathname] : null;
    if (!run) return sendJson(res, 404, { error: { code: 'NOT_FOUND', message: 'Not found.' } });
    try { sendJson(res, 200, await run(url.searchParams)); } catch (e) {
      if (!(e instanceof ApiError)) console.error(e);
      sendJson(res, e.status || 500, { error: { code: e.code && e instanceof ApiError ? e.code : 'UPSTREAM', message: e instanceof ApiError ? e.message : 'Something went wrong. Try again.' } });
    }
  });
}

function phoneAddresses() {
  const out = [];
  for (const [name, list] of Object.entries(os.networkInterfaces())) for (const a of list || []) {
    if (a.family !== 'IPv4' || a.internal || a.address.startsWith('169.254.')) continue;
    out.push({ ip: a.address, bad: /virtual|vethernet|vmware|vbox|docker|wsl|hyper|tailscale|vpn/i.test(name) || !/^(192\.168|10|172\.(1[6-9]|2\d|3[01]))\./.test(a.address), home: a.address.startsWith('192.168.') });
  }
  return out.sort((a, b) => a.bad - b.bad || b.home - a.home).map((x) => x.ip);
}

async function check(env) {
  const catalog = require('./lib/catalog')({ fetch, file: path.join(__dirname, '.catalog.json'), log: console.log });
  const api = require('./lib/service')({ env, fetch, cache: new Cache(null), catalog });
  let id = null;
  let failed = 0;
  const step = async (name, fn) => {
    try { console.log(`PASS  ${name}: ${await fn()}`); } catch (e) { if (e.skip) return console.log(`SKIP  ${name}: ${e.message}`); failed++; console.log(`FAIL  ${name}: ${e.message}`); }
  };
  const need = (ok, msg) => { if (!ok) throw new Error(msg); };
  const skip = (msg) => { throw Object.assign(new Error(msg), { skip: true }); };
  console.log('Getting the card list first. The very first time takes a few minutes.\n');
  await catalog.sync();
  console.log('\nChecking each source with Umbreon VMAX 215/203. Compare these with the real websites.\n');
  await step('Card search', async () => { const r = await api.search('umbreon vmax 215/203'); const hit = r.cards.find((c) => c.name.startsWith('Umbreon VMAX')); need(hit, (api && (await api.status()).catalog.message) || 'the test card was not found'); id = hit.id; const k = (await api.status()).catalog; return `${k.cards} cards in the list, test card picture: ${hit.image}`; });
  let c;
  await step('Overall TCGplayer price', async () => { c = await api.card(id); need(Object.keys(c.marketByPrinting).length, 'no price came back'); return JSON.stringify(c.marketByPrinting); });
  await step('TCGplayer price by condition', async () => {
    if (!env.JUSTTCG_API_KEY) skip('no JUSTTCG_API_KEY in .env');
    need(c && c.conditionPrices, (c && c.note) || 'card lookup failed'); return c.prices.map((p) => `${p.printing} ${p.condition} $${p.price}`).join(', ');
  });
  await step('eBay sold PSA 10', async () => { const r = await api.graded(id, 'PSA', '10'); need(r.count, 'no matching sales came back'); return `${r.count} sales, average $${r.average}`; });
  await step('eBay live PSA 10 listings', async () => {
    if (!(await api.status()).sources.ebay) skip('no COMPSAPI_KEY or eBay keys in .env');
    const r = await api.live(id, 'PSA', '10'); need(r.buyNow || r.auctions.length, 'no matching listings came back');
    return `${r.auctions.length} auctions, cheapest Buy It Now ${r.buyNow ? '$' + r.buyNow.total : 'none'}`;
  });
  console.log(failed ? `\n${failed} check(s) failed. Send this text to Claude to get it fixed.` : '\nNothing failed.');
  process.exitCode = failed ? 1 : 0;
}

if (require.main === module) {
  const env = loadEnv(path.join(__dirname, '.env'));
  if (process.argv.includes('--check')) check(env);
  else {
    const catalog = require('./lib/catalog')({ fetch, file: path.join(__dirname, '.catalog.json'), log: console.log });
    const pictures = require('./lib/pictures')({ fetch, base: ['prints.bin', 'prints-jp.bin'].map((f) => path.join(__dirname, 'data', f)), extra: path.join(__dirname, '.prints-new.bin'), log: console.log });
    const api = require('./lib/service')({ env, fetch, cache: new Cache(path.join(__dirname, '.cache-v3.json')), catalog, pictures });
    const update = () => catalog.sync().then(() => { if (catalog.status().state === 'ready') return pictures.learn(catalog.all()); });
    const port = Number(env.PORT) || 3000;
    createServer({ api }).on('error', (e) => {
      console.error(e.code === 'EADDRINUSE' ? `Port ${port} is already in use. Is the app already running in another window?` : e.message);
      process.exitCode = 1;
    }).listen(port, '0.0.0.0', () => {
      console.log(`\nThe card app is running.\n`);
      console.log(`  On this computer:  http://localhost:${port}`);
      const ips = phoneAddresses();
      if (ips.length) console.log(`  On your phone:     http://${ips[0]}:${port}   (same Wi-Fi)`);
      ips.slice(1, 3).forEach((ip) => console.log(`     if not, try:    http://${ip}:${port}`));
      if (!env.JUSTTCG_API_KEY) console.log('\n  No JUSTTCG_API_KEY yet: prices will not be split by condition.');
      if (!env.COMPSAPI_KEY && !env.EBAY_CLIENT_ID) console.log('  No COMPSAPI_KEY yet: live eBay listings are off.');
      console.log('\nLeave this window open while you use the app. Close it to stop.\n');
      if (catalog.status().state !== 'ready') console.log('Downloading every Pokemon card from TCGplayer. The first time takes a few minutes,\nbut you can start searching right away.\n');
      update();
      setInterval(update, 6 * 3600e3).unref();
      setInterval(() => { const s = catalog.status(); if (s.state === 'error' && !/slow down/.test(s.message || '')) update(); }, 60e3).unref();
    });
  }
}
module.exports = { createServer, phoneAddresses };
