import { Controller } from "@hotwired/stimulus"

// Select all, action shows with a selection
export default class extends Controller {
  static targets = ["all", "item", "status", "submit"]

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
    this.statusTarget.textContent = count ? `Vybrané: ${count}` : "Vybrať všetky"
    this.submitTarget.hidden = !count
  }
}
