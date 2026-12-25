import { Controller } from "@hotwired/stimulus"

// One request per photo, a lost signal costs only one
export default class extends Controller {
  static targets = ["input", "status"]
  static values = { url: String, frame: String }

  async send() {
    const files = [...this.inputTarget.files]
    const failed = []
    this.inputTarget.disabled = true

    for (const [index, file] of files.entries()) {
      this.statusTarget.textContent = `Nahrávam ${index + 1} z ${files.length}…`
      const error = await this.upload(file)
      if (error) failed.push(`${file.name}: ${error}`)
    }

    this.inputTarget.value = ""
    this.inputTarget.disabled = false
    this.statusTarget.textContent = [`Nahrané fotky: ${files.length - failed.length} z ${files.length}.`, ...failed].join("\n")
    this.showGallery()
  }

  // Error text, nothing when saved
  async upload(file) {
    const body = new FormData()
    body.append("photo[image]", file)
    try {
      const response = await fetch(this.urlValue, {
        method: "POST", body,
        headers: { Accept: "application/json", "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content }
      })
      if (response.status === 201) return
      return (await response.json()).error
    } catch {
      return "nepodarilo sa nahrať, skús to znova"
    }
  }

  showGallery() {
    const frame = document.getElementById(this.frameValue)
    if (!frame) return
    const url = new URL(this.urlValue, window.location.origin).href
    frame.src === url ? frame.reload() : (frame.src = url)
  }
}
