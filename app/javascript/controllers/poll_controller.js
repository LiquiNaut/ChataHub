import { Controller } from "@hotwired/stimulus"

// Reloads its frame until the content settles
export default class extends Controller {
  static targets = ["waiting"]
  static values = { interval: { type: Number, default: 2000 }, limit: { type: Number, default: 15 } }

  connect() {
    this.count = 0
    this.timer = setInterval(() => this.reload(), this.intervalValue)
  }

  disconnect() {
    clearInterval(this.timer)
  }

  reload() {
    if (!this.hasWaitingTarget || this.count++ >= this.limitValue) return clearInterval(this.timer)
    this.element.src ? this.element.reload() : (this.element.src = window.location.href)
  }
}
