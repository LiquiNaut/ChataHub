const SAVE_AGAIN_AFTER = 10 * 60 * 1000
let savedAt = 0
let queue = Promise.resolve()

// Saves pages for reading offline
if ("serviceWorker" in navigator) {
  if (!navigator.serviceWorker.controller) {
    navigator.serviceWorker.addEventListener("controllerchange", () => {
      saveThisPage()
      saveMainPages()
    }, { once: true })
  }
  navigator.serviceWorker.register("/service-worker.js").catch(() => {})
  document.addEventListener("turbo:load", saveMainPages)
  // Browsers may ask, so installed app only
  if (window.matchMedia("(display-mode: standalone)").matches) navigator.storage?.persist?.()
}

// It loaded before the worker started
function saveThisPage() {
  const assets = performance.getEntriesByType("resource").map((entry) => entry.name).filter((url) => new URL(url).pathname.startsWith("/assets/"))
  save([ ...assets, window.location.href ])
}

// Nobody opens them all before leaving
function saveMainPages() {
  const pages = document.querySelector("meta[name=offline-pages]")?.content
  // Somebody else may sign in next
  if (!pages) return savedAt = 0
  if (!navigator.serviceWorker.controller || document.querySelector("meta[name=offline-since]")) return
  if (Date.now() - savedAt < SAVE_AGAIN_AFTER) return

  savedAt = Date.now()
  save(pages.split(" "))
}

// One by one, the user goes first
function save(urls) {
  urls.forEach((url) => queue = queue.then(() => fetch(url, { headers: { Accept: "text/html", "X-Offline-Save": "1" }, priority: "low" })).catch(() => {}))
}
