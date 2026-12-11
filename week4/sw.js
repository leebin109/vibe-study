// =====================================================
// 5주차: 서비스 워커 (Service Worker)
// 페이지와 인터넷 사이에 서 있는 "문지기"예요.
// - 처음 열 때 앱 파일들을 폰에 복사해 둬요 (캐시)
// - 인터넷이 끊기면 복사본을 보여줘요 (오프라인)
// - 인터넷이 되면 새 버전을 받아서 복사본도 바꿔요 (업데이트)
// =====================================================

// 앱 파일을 크게 바꿨을 때 이 이름의 숫자를 올리면, 예전 복사본을 지우고 새로 받아요
const CACHE_NAME = "todo-terminal-v3";

// 오프라인에서도 열려야 하는 파일들
const APP_FILES = [
  "./",
  "index.html",
  "manifest.webmanifest",
  "icons/icon-180.png",
  "icons/icon-192.png",
  "icons/icon-512.png",
  "icons/icon-maskable-512.png",
];

// 1) 설치: 앱 파일들을 캐시에 복사
self.addEventListener("install", (event) => {
  event.waitUntil(caches.open(CACHE_NAME).then((cache) => cache.addAll(APP_FILES)));
  self.skipWaiting(); // 기다리지 않고 바로 새 문지기로 교체
});

// 2) 활성화: 이름이 다른 예전 캐시는 지우기
self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches.keys().then((names) =>
      Promise.all(names.filter((n) => n !== CACHE_NAME).map((n) => caches.delete(n)))
    )
  );
  self.clients.claim(); // 이미 열려 있는 화면도 바로 맡기
});

// 3) 요청 가로채기
self.addEventListener("fetch", (event) => {
  const req = event.request;
  if (req.method !== "GET" || new URL(req.url).origin !== location.origin) return;

  if (req.mode === "navigate") {
    // 페이지(HTML): 인터넷 먼저 → 성공하면 복사본도 갱신 → 실패하면(오프라인) 복사본
    event.respondWith(
      fetch(req)
        .then((res) => {
          const copy = res.clone();
          caches.open(CACHE_NAME).then((cache) => cache.put(req, copy));
          return res;
        })
        .catch(() => caches.match(req, { ignoreSearch: true }).then((hit) => hit || caches.match("index.html")))
    );
  } else {
    // 아이콘 같은 파일: 복사본 먼저 → 없으면 인터넷
    event.respondWith(caches.match(req).then((hit) => hit || fetch(req)));
  }
});
