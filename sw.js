/* Önce internet, olmazsa saklanan kopya. Oyun kayıtlarına dokunmaz. */
const NAME='amerikano-genel-v1';
self.addEventListener('install',e=>{e.waitUntil(caches.open(NAME).then(c=>c.addAll(['./','manifest.webmanifest','icon-192.png'])));self.skipWaiting()});
self.addEventListener('activate',e=>e.waitUntil((async()=>{
  for(const k of await caches.keys())if(k.startsWith('amerikano-genel-')&&k!==NAME)await caches.delete(k);
  await self.clients.claim();
})()));
self.addEventListener('fetch',e=>{
  if(e.request.method!=='GET')return;
  e.respondWith((async()=>{
    const c=await caches.open(NAME);
    try{const r=await fetch(e.request);if(r.ok||r.type==='opaque')c.put(e.request,r.clone());return r}
    catch(err){const r=await c.match(e.request,{ignoreSearch:e.request.mode==='navigate'})||(e.request.mode==='navigate'&&await c.match('./'));if(r)return r;throw err}
  })());
});
