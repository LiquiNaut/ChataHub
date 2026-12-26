import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// Outlives page visits
let connectionLost = false

const CHANGING = "form:not([method=dialog]) :is([type=submit], button:not([type]), [type=checkbox], [type=file]), input[type=file], [data-needs-connection]"

// A weak signal must not flash all the time
const QUIET = 60 * 1000

// Glass, banner and switched-off forms without a connection
export default class extends Controller {
  static targets = ["banner", "text", "glass", "title", "hint"]

  connect() {
    this.savedAt = document.querySelector("meta[name=offline-since]")?.content
    // This page came from the server
    if (!this.savedAt && navigator.onLine && !document.documentElement.hasAttribute("data-turbo-preview")) connectionLost = false
    this.listeners = new AbortController()
    const { signal } = this.listeners
    window.addEventListener("offline", () => this.lose(), { signal })
    window.addEventListener("online", () => this.recover(), { signal })
    document.addEventListener("turbo:fetch-request-error", (event) => this.requestFailed(event), { signal })
    document.addEventListener("submit", (event) => this.blockSubmit(event), { signal, capture: true })
    document.addEventListener("turbo:frame-load", () => this.render(), { signal })
    navigator.serviceWorker?.addEventListener("message", ({ data }) => this.showSaved(data.offline), { signal })
    // Old success messages are confusing
    if (this.savedAt) document.querySelectorAll("[data-controller=flash]").forEach((message) => message.remove())
    this.render()
  }

  disconnect() {
    this.listeners.abort()
    clearTimeout(this.glassTimer)
  }

  retry() {
    connectionLost = false
    Turbo.visit(window.location.href, { action: "replace" })
  }

  lose() {
    connectionLost = true
    this.render()
  }

  recover() {
    connectionLost = false
    this.savedAt || this.missing ? this.retry() : this.render()
  }

  showSaved(savedAt) {
    if (!savedAt) return
    this.savedAt = savedAt
    this.render()
  }

  // Hovered links fail silently
  requestFailed({ target }) {
    if (!target.matches?.("turbo-frame, form")) return
    this.missing = target.matches("turbo-frame")
    this.lose()
  }

  blockSubmit(event) {
    if (!this.offline || event.target.method === "dialog") return
    event.preventDefault()
    event.stopImmediatePropagation()
  }

  render() {
    this.bannerTarget.hidden = !this.offline
    document.documentElement.toggleAttribute("data-offline", this.offline)
    if (this.offline) {
      this.textTarget.textContent = this.message
      document.querySelectorAll(CHANGING).forEach((field) => {
        if (field.disabled) return
        field.disabled = true
        field.dataset.offlineDisabled = ""
      })
    } else {
      document.querySelectorAll("[data-offline-disabled]").forEach((field) => {
        field.disabled = false
        delete field.dataset.offlineDisabled
      })
    }
    this.announce()
  }

  // Only when the connection changes, survives a reload
  announce() {
    const { offlineShown, offlineShownAt } = sessionStorage
    if (this.offline && !offlineShown && Date.now() - (offlineShownAt || 0) > QUIET) {
      sessionStorage.offlineShown = "true"
      sessionStorage.offlineShownAt = Date.now()
      this.showGlass("Nemáš spojenie", "Naposledy otvorené stránky sa dajú čítať, meniť sa nedá nič.", 2200)
    } else if (!this.offline && offlineShown) {
      delete sessionStorage.offlineShown
      this.showGlass("Spojenie obnovené", "Všetko zase funguje.", 1500)
    }
  }

  showGlass(title, hint, duration) {
    this.glassTarget.toggleAttribute("data-restored", !this.offline)
    this.glassTarget.showPopover()
    this.titleTarget.textContent = title
    this.hintTarget.textContent = hint
    clearTimeout(this.glassTimer)
    this.glassTimer = setTimeout(() => this.hideGlass(), duration)
  }

  hideGlass() {
    this.glassTarget.hidePopover()
  }

  get offline() {
    return connectionLost || !!this.savedAt
  }

  get message() {
    const time = this.savedAt || document.querySelector("meta[name=rendered-at]").content
    return `${this.missing ? "Toto nie je uložené" : "Bez spojenia"} · stav z ${formatTime(time)}`
  }
}

function formatTime(iso) {
  return new Date(iso).toLocaleString("sk", { timeZone: "Europe/Bratislava", day: "numeric", month: "numeric", hour: "numeric", minute: "2-digit" })
}
