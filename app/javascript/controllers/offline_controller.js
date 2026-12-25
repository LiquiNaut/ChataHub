import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// Outlives page visits
let connectionLost = false

const CHANGING = "form:not([method=dialog]) :is([type=submit], button:not([type]), [type=checkbox], [type=file]), input[type=file]"

// Banner and switched-off forms without a connection
export default class extends Controller {
  static targets = ["text"]

  connect() {
    this.savedAt = document.querySelector("meta[name=offline-since]")?.content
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
    this.element.hidden = !this.offline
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
  }

  get offline() {
    return connectionLost || !!this.savedAt
  }

  get message() {
    const time = this.savedAt || document.querySelector("meta[name=rendered-at]").content
    const reason = navigator.onLine ? "Server neodpovedá" : "Si offline"
    const saved = `${reason}, stav z ${formatTime(time)}.`
    return this.missing ? `${saved} Toto nie je uložené.` : `${saved} Dá sa len čítať.`
  }
}

function formatTime(iso) {
  return new Date(iso).toLocaleString("sk", { timeZone: "Europe/Bratislava", day: "numeric", month: "numeric", hour: "numeric", minute: "2-digit" })
}
