// Oyun önceden kök adresteydi, şimdi oyna/ altında. Eski tarayıcı önbelleğini
// temizleyip kendini kaldırır.
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    for (const name of ['flutter-app-cache', 'flutter-temp-cache', 'flutter-app-manifest']) {
      await caches.delete(name);
    }
    await self.registration.unregister();
  })());
});
