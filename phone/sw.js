/* Keeps the app's files on the phone, so it opens and scans without waiting for downloads. */
'use strict';
const BOX = 'pennysleeve-1';
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (e) => e.waitUntil((async () => {
  for (const k of await caches.keys()) if (k.startsWith('pennysleeve-') && k !== BOX) await caches.delete(k);
  await self.clients.claim();
})()));

async function keep(req, res) {
  if (!res.ok || res.status !== 200) return;
  try {
    const box = await caches.open(BOX), url = new URL(req.url);
    // a new card list or picture list takes the place of the old one
    if (url.searchParams.has('v')) for (const old of await box.keys()) { const o = new URL(old.url); if (o.pathname === url.pathname && o.search !== url.search) await box.delete(old); }
    await box.put(req, res);
  } catch { /* the phone is full: it still works, only slower */ }
}
async function saved(e) {
  const hit = await caches.match(e.request);
  if (hit) return hit;
  const res = await fetch(e.request);
  e.waitUntil(keep(e.request, res.clone()));
  return res;
}
// Always the newest, unless the internet is slow or gone
async function newest(e) {
  const net = fetch(e.request, { cache: 'no-cache' }).then((res) => { e.waitUntil(keep(e.request, res.clone())); return res; });
  net.catch(() => {});
  const late = new Promise((go) => setTimeout(go, 2500));
  const first = await Promise.race([net.catch(() => null), late]);
  if (first && first.ok) return first;
  return (await caches.match(e.request)) || net;
}
self.addEventListener('fetch', (e) => {
  const url = new URL(e.request.url);
  if (e.request.method !== 'GET' || url.origin !== location.origin) return;
  e.respondWith(url.searchParams.has('v') || /\/(vendor|fonts)\//.test(url.pathname) ? saved(e) : newest(e));
});
