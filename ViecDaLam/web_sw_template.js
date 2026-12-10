
// Font Google (Roboto, Noto) Flutter tải lúc chạy -> cache lại để offline.
const FONT_HOSTS = ['fonts.gstatic.com', 'fonts.googleapis.com'];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE).then((c) => c.addAll(FILES)).then(() => self.skipWaiting()),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(
        keys.filter((k) => k.startsWith('viec-') && k !== CACHE && k !== 'viec-fonts')
          .map((k) => caches.delete(k)),
      ))
      .then(() => self.clients.claim()),
  );
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);

  if (FONT_HOSTS.includes(url.hostname)) {
    event.respondWith(
      caches.open('viec-fonts').then(async (c) => {
        const hit = await c.match(req);
        if (hit) return hit;
        const res = await fetch(req);
        if (res.ok || res.type === 'opaque') c.put(req, res.clone());
        return res;
      }),
    );
    return;
  }
  if (url.origin !== self.location.origin) return;

  // Mở trang -> trả index.html trong cache (offline vẫn mở được).
  if (req.mode === 'navigate') {
    event.respondWith(
      caches.match('./', { cacheName: CACHE })
        .then((hit) => hit || fetch(req)),
    );
    return;
  }
  // File tĩnh: cache trước, không có mới lên mạng.
  event.respondWith(
    caches.match(req, { cacheName: CACHE, ignoreSearch: true })
      .then((hit) => hit || fetch(req)),
  );
});
