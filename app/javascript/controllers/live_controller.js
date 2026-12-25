import { Controller } from "@hotwired/stimulus"
import { reloadFrame } from "reload_frame"

// Catches up after a lost connection or Back
export default class extends Controller {
  static values = { frame: String, seen: Boolean }

  connect() {
    this.observer = new MutationObserver(() => this.changed())
    this.observer.observe(this.element, { attributeFilter: ["connected"] })
  }

  disconnect() {
    this.observer.disconnect()
  }

  changed() {
    if (!this.element.hasAttribute("connected")) return
    if (this.seenValue) reloadFrame(document.getElementById(this.frameValue))
    this.seenValue = true
  }
}
