// Read-only offline mode, network always first
const PAGES = "chatahub-pages-v5"
const ASSETS = "chatahub-assets-v1"
const OFFLINE_PAGE = "/offline.html"
const SIGN_IN = "/users/sign_in"
// Never the calendar token, it is secret
const READABLE = /^\/($|calendar$|board$|reservations$|reservations\/\d+$|profile$|contacts$|guide$)/
const PATIENCE = 3000
const MAX_AGE = 14 * 24 * 60 * 60 * 1000
const MAX_ASSETS = 120

// Grows when pages are forgotten
let generation = 0

self.addEventListener("install", (event) => {
  const page = new Request(OFFLINE_PAGE, { cache: "reload" })
  event.waitUntil(caches.open(ASSETS).then((cache) => cache.add(page)).then(() => self.skipWaiting()))
})

self.addEventListener("activate", (event) => {
  event.waitUntil(removeOldCaches().then(() => self.clients.claim()))
})

self.addEventListener("fetch", (event) => {
  const { request } = event
  const url = new URL(request.url)
  if (url.origin !== self.location.origin) return

  if (request.method !== "GET") {
    if (url.pathname === "/users/sign_out") event.waitUntil(forgetPages())
  } else if (url.pathname.startsWith("/assets/")) {
    event.respondWith(asset(event))
  } else if (request.mode === "navigate" || request.headers.get("Accept")?.includes("text/html")) {
    event.respondWith(page(event, url))
  }
})

async function page(event, url) {
  const frame = event.request.headers.get("Turbo-Frame")
  const saved = READABLE.test(url.pathname) && await findPage(url, frame)
  const started = generation
  const network = fetch(event.request).then(async (response) => {
    await remember(response.clone(), url, frame, started)
    return response
  })
  event.waitUntil(network.catch(() => {}))

  try {
    return await (saved ? Promise.race([ network, giveUp() ]) : network)
  } catch {
    if (saved && started === generation) return stale(saved, event, frame)
    // The frame keeps what it shows
    if (frame) return Response.error()

    const offline = await caches.match(OFFLINE_PAGE)
    return new Response(await offline.text(), { status: 503, headers: { "Content-Type": "text/html; charset=utf-8" } })
  }
}

function giveUp() {
  return new Promise((_, reject) => setTimeout(() => reject(new Error("Too slow")), PATIENCE))
}

// A frame and its page share the address
function keyFor(url, frame) {
  const key = new URL(url)
  key.hash = ""
  // Same page, two addresses
  if (key.pathname === "/") key.pathname = "/calendar"
  if (frame) key.searchParams.set("_frame", frame)
  return key.href
}

async function findPage(url, frame) {
  const cache = await caches.open(PAGES)
  const saved = frame && await cache.match(keyFor(url, frame)) || await cache.match(keyFor(url))
  return saved && !expired(saved) ? saved : null
}

async function remember(response, url, frame, started) {
  // Signed out or expired, nobody may read on
  if (response.ok && new URL(response.url).pathname === SIGN_IN) return forgetPages()
  if (!response.ok || response.redirected || !READABLE.test(url.pathname)) return
  if (!response.headers.get("Content-Type")?.startsWith("text/html")) return

  const headers = { "Content-Type": "text/html; charset=utf-8", "X-Saved-At": new Date().toISOString() }
  // Its nonce matches the saved page
  const policy = response.headers.get("Content-Security-Policy")
  if (policy) headers["Content-Security-Policy"] = policy
  const copy = new Response(await response.text(), { headers })
  const cache = await caches.open(PAGES)
  if (started !== generation) return
  await cache.put(keyFor(url, frame), copy)
  // Signed out while saving
  if (started !== generation) return forgetPages()
  await removeExpired(cache)
}

async function stale(saved, event, frame) {
  const savedAt = saved.headers.get("X-Saved-At")
  if (frame) {
    const client = await self.clients.get(event.clientId)
    client?.postMessage({ offline: savedAt })
    return saved
  }
  const html = await saved.text()
  return new Response(html.replace("</head>", `<meta name="offline-since" content="${savedAt}"></head>`), { headers: saved.headers })
}

// File names change with their content
async function asset(event) {
  const saved = await caches.match(event.request)
  if (saved) return saved

  const response = await fetch(event.request)
  if (response.ok) event.waitUntil(saveAsset(event.request, response.clone()))
  return response
}

async function saveAsset(request, response) {
  const cache = await caches.open(ASSETS)
  await cache.put(request, response)
  const old = (await cache.keys()).filter((key) => new URL(key.url).pathname !== OFFLINE_PAGE).slice(0, -MAX_ASSETS)
  await Promise.all(old.map((key) => cache.delete(key)))
}

function forgetPages() {
  generation++
  return caches.delete(PAGES)
}

function expired(response) {
  return Date.now() - Date.parse(response.headers.get("X-Saved-At")) > MAX_AGE
}

async function removeExpired(cache) {
  for (const key of await cache.keys()) {
    const response = await cache.match(key)
    if (response && expired(response)) await cache.delete(key)
  }
}

async function removeOldCaches() {
  const names = await caches.keys()
  await Promise.all(names.filter((name) => name.startsWith("chatahub-") && ![ PAGES, ASSETS ].includes(name)).map((name) => caches.delete(name)))
}
