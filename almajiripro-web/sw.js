// Bump VERSION for every new release. Never cache API or account responses.
const VERSION = 'almajiripro-v5';
const SHELL = ['./', './index.html', './manifest.webmanifest',
  './circle_core.js', './circles.js', './circles.css',
  './icons/icon-192.png', './icons/icon-512.png', './icons/icon-maskable-512.png'];
const assets = new Set(SHELL.map(path => new URL(path,self.registration.scope).href));
self.addEventListener('install', event => {
  event.waitUntil(caches.open(VERSION).then(c=>c.addAll(SHELL)).then(()=>self.skipWaiting()));
});
self.addEventListener('activate', event => {
  event.waitUntil(caches.keys()
    .then(keys=>Promise.all(keys.filter(k=>k.startsWith('almajiripro-v') && k!==VERSION).map(k=>caches.delete(k))))
    .then(()=>self.clients.claim()));
});
self.addEventListener('fetch', event => {
  const req=event.request;
  if(req.method!=='GET' || !assets.has(req.url))return;
  if(req.mode==='navigate'){
    event.respondWith(fetch(req).catch(()=>caches.match(req,{cacheName:VERSION})));
    return;
  }
  event.respondWith(caches.match(req,{cacheName:VERSION}).then(hit=>hit||fetch(req)));
});
