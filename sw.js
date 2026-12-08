const CACHE='japonais-bientot-2';
const ASSETS=["./", "index.html", "manifest.webmanifest", "img/fuji.webp", "img/icon-180.png", "img/icon-192.png", "img/icon-512.png", "img/plum.webp", "img/rain.webp", "img/snow.webp", "img/wave.webp", "kanjivg.json", "three.min.js"];
self.addEventListener('install',e=>{e.waitUntil(caches.open(CACHE).then(c=>c.addAll(ASSETS)).then(()=>self.skipWaiting()))});
self.addEventListener('activate',e=>{e.waitUntil(caches.keys().then(ks=>Promise.all(ks.filter(k=>k!==CACHE).map(k=>caches.delete(k)))).then(()=>self.clients.claim()))});
self.addEventListener('fetch',e=>{
  if(e.request.method!=='GET'||/supabase\.co/.test(e.request.url))return;
  if(e.request.mode==='navigate'){e.respondWith(caches.match('index.html').then(hit=>hit||fetch(e.request)).catch(()=>caches.match('index.html')));return}
  e.respondWith(caches.match(e.request).then(hit=>hit||fetch(e.request).then(r=>{
    if(r.ok&&(e.request.url.startsWith(self.location.origin)||/fonts\.(googleapis|gstatic)\.com/.test(e.request.url))){const c=r.clone();caches.open(CACHE).then(cc=>cc.put(e.request,c))}
    return r}).catch(()=>caches.match('index.html'))));
});
