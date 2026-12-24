import { Controller } from "@hotwired/stimulus"

// Dismissible flash, notices hide themselves
export default class extends Controller {
  static values = { timeout: Number }

  connect() {
    if (this.timeoutValue) this.timer = setTimeout(() => this.dismiss(), this.timeoutValue)
  }

  disconnect() {
    clearTimeout(this.timer)
  }

  dismiss() {
    this.element.classList.add("opacity-0")
    setTimeout(() => this.element.remove(), 200)
  }
}
