import { Controller } from "@hotwired/stimulus"

// Keeps the opened item visible in its scrolling list
export default class extends Controller {
  show({ target }) {
    if (!target.open) return

    const list = this.element.getBoundingClientRect()
    const item = target.getBoundingClientRect()
    const below = Math.max(0, item.bottom - list.bottom)
    this.element.scrollTop += Math.min(below, item.top - list.top)
  }
}
