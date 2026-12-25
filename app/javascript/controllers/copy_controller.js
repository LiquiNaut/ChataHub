import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["source", "status"]

  async copy() {
    this.sourceTarget.select()
    const copied = await this.write(this.sourceTarget.value)
    this.statusTarget.textContent = copied ? "Skopírované." : "Adresa je označená, skopíruj ju ručne."
  }

  // Clipboard API needs HTTPS or localhost
  async write(text) {
    try {
      await navigator.clipboard.writeText(text)
      return true
    } catch {
      return document.execCommand("copy")
    }
  }
}
