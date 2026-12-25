// Saves pages for reading offline
if ("serviceWorker" in navigator) {
  const firstVisit = !navigator.serviceWorker.controller

  if (firstVisit) navigator.serviceWorker.addEventListener("controllerchange", saveThisPage, { once: true })
  navigator.serviceWorker.register("/service-worker.js").catch(() => {})
  // Browsers may ask, so installed app only
  if (window.matchMedia("(display-mode: standalone)").matches) navigator.storage?.persist?.()
}

// It loaded before the worker started
function saveThisPage() {
  const assets = performance.getEntriesByType("resource").map((entry) => entry.name).filter((url) => new URL(url).pathname.startsWith("/assets/"))
  assets.forEach((url) => fetch(url).catch(() => {}))
  fetch(window.location.href, { headers: { Accept: "text/html" } }).catch(() => {})
}
