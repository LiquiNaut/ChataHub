import { Controller } from "@hotwired/stimulus"

// Select all and a button with the count
export default class extends Controller {
  static targets = ["all", "item", "count", "submit"]

  connect() {
    this.update()
  }

  toggleAll() {
    this.itemTargets.forEach((item) => item.checked = this.allTarget.checked)
    this.update()
  }

  update() {
    const count = this.itemTargets.filter((item) => item.checked).length

    this.allTarget.checked = count === this.itemTargets.length
    this.allTarget.indeterminate = count > 0 && !this.allTarget.checked
    this.countTarget.textContent = count ? ` (${count})` : ""
    this.submitTarget.disabled = !count
  }
}
