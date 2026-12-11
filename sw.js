/* AI-HUB offline-first service worker */
const CACHE_NAME = 'ai-hub-offline-v31';
const APP_FILES = [
  './',
  './index.html',
  './manifest.webmanifest',
  './icon-192.png',
  './icon-512.png',
  './knowledge-index.json',
  './knowledge-packs/it-operations.json',
  './knowledge-packs/master-practice-questions.json',
  './knowledge-packs/audio-lectures-ja.json',
  './docs/AI-HUB-INTEGRATION-NOTES.md',
  './docs/IT-OPERATIONS-HANDBOOK.md',
  './docs/JAVA-PRACTICAL-MASTER.md',
  './docs/MASTER-TRAINING-CURRICULUM.md',
  './docs/NETWORK-COMMAND-MASTER.md',
  './docs/POWERSHELL-PRACTICAL-MASTER.md',
  './docs/WORKFLOW-PRACTICAL-PLAYBOOK.md',
  './docs/command-playbook.html',
  './docs/COMMAND-PLAYBOOK-APPLIED.md',
  './docs/command-builder.html',
  './docs/practice.html',
  './docs/flow-help.html',
  './docs/records.html',
  './docs/log-summary.html',
  './docs/flow-fields.html',
  './docs/command-finder.html',
  './docs/exercises.html'
];
const APP_BASE = new URL('./', self.registration.scope);

self.addEventListener('install', event => {
  event.waitUntil((async () => {
    const cache = await caches.open(CACHE_NAME);
    await cache.addAll(APP_FILES.map(path => new URL(path, APP_BASE).href));
    await self.skipWaiting();
  })());
});

self.addEventListener('activate', event => {
  event.waitUntil((async () => {
    const keys = await caches.keys();
    await Promise.all(keys.filter(key => key.startsWith('ai-hub-offline-') && key !== CACHE_NAME).map(key => caches.delete(key)));
    await self.clients.claim();
  })());
});

self.addEventListener('message', event => {
  if (event.data && event.data.type === 'AI_HUB_PRECACHE') {
    const reply = event.ports && event.ports[0];
    event.waitUntil((async () => {
      try {
        const cache = await caches.open(CACHE_NAME);
        await cache.addAll(APP_FILES.map(path => new URL(path, APP_BASE).href));
        if (reply) reply.postMessage({ ok: true, count: APP_FILES.length });
      } catch (error) {
        if (reply) reply.postMessage({ ok: false, error: error && error.message ? error.message : String(error) });
      }
    })());
  }
  if (event.data && event.data.type === 'AI_HUB_CACHE_AUDIO') {
    const reply = event.ports && event.ports[0];
    event.waitUntil((async () => {
      let saved = 0, skipped = 0;
      try {
        const cache = await caches.open(CACHE_NAME);
        const paths = Array.isArray(event.data.paths) ? event.data.paths : [];
        for (const path of paths) {
          try {
            const url = new URL(path, APP_BASE);
            if (url.origin !== self.location.origin || !(url.pathname.includes('/audio/lectures/voicevox/') || url.pathname.includes('/audio/lectures/en/'))) {
              skipped++;
              continue;
            }
            const response = await fetch(url.href, { cache: 'no-store' });
            if (!response.ok) { skipped++; continue; }
            await cache.put(url.href, response);
            saved++;
          } catch (_) { skipped++; }
        }
        if (reply) reply.postMessage({ ok: true, saved, skipped });
      } catch (error) {
        if (reply) reply.postMessage({ ok: false, error: error && error.message ? error.message : String(error) });
      }
    })());
  }
});

self.addEventListener('fetch', event => {
  const request = event.request;
  if (request.method !== 'GET') return;
  const url = new URL(request.url);
  if (url.origin !== self.location.origin) return;

  const isAppDocument = request.mode === 'navigate' || url.pathname.endsWith('.json') || url.pathname.endsWith('.md');
  if (isAppDocument) {
    event.respondWith((async () => {
      const cache = await caches.open(CACHE_NAME);
      try {
        const response = await fetch(request);
        if (response && response.ok) cache.put(request, response.clone());
        return response;
      } catch (error) {
        const cached = await cache.match(request) || await cache.match(new URL('./index.html', APP_BASE).href);
        if (cached) return cached;
        return new Response('オフラインです。オンライン時にAI-HUBを一度開いて教材を保存してください。', {
          status: 503, headers: { 'Content-Type': 'text/plain; charset=utf-8' }
        });
      }
    })());
    return;
  }

  event.respondWith((async () => {
    const cache = await caches.open(CACHE_NAME);
    const cached = await cache.match(request);
    const network = fetch(request).then(response => {
      if (response && response.ok) cache.put(request, response.clone());
      return response;
    }).catch(() => null);
    return cached || await network || new Response('', { status: 504 });
  })());
});
