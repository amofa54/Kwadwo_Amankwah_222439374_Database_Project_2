// Minimal service worker: makes the web app installable on a phone
// ("Add to Home screen"). Pages always come fresh from the server.
self.addEventListener('install', e => self.skipWaiting());
self.addEventListener('activate', e => self.clients.claim());
self.addEventListener('fetch', () => {});
