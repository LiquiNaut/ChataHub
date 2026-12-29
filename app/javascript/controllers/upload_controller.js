import { Controller } from "@hotwired/stimulus"

const LOST = Symbol("lost connection")
const SIGNED_OUT = Symbol("signed out")
// A dead connection may never answer
const TIMEOUT = 5 * 60 * 1000
const FIRST_DELAY = 2000
const LONGEST_DELAY = 60 * 1000

// One request per photo, a lost signal only delays it
export default class extends Controller {
  static targets = ["input", "status"]
  static values = { url: String, frame: String }

  connect() {
    // Back shows the page as it was left
    if (!this.statusTarget.textContent) return
    this.statusTarget.textContent = ""
    this.inputTarget.disabled = false
  }

  disconnect() {
    this.finish()
  }

  async send() {
    const files = [...this.inputTarget.files]
    const problems = []
    let saved = 0
    let signedOut = false
    this.start()

    for (const [index, file] of files.entries()) {
      const error = await this.deliver(file, index, files.length)
      if (!this.uploading) return
      if (error === SIGNED_OUT) {
        signedOut = true
        problems.push("Prihlásenie vypršalo. Prihlás sa a vyber zvyšné fotky znova.")
        break
      }
      error ? problems.push(`${file.name}: ${error}`) : saved++
    }

    this.finish()
    this.inputTarget.value = ""
    this.inputTarget.disabled = false
    this.statusTarget.textContent = [`Nahrané fotky: ${saved} z ${files.length}.`, ...problems].join("\n")
    // It would leave for the sign-in page
    if (!signedOut) this.showGallery()
  }

  start() {
    this.inputTarget.disabled = true
    this.uploading = new AbortController()
    const { signal } = this.uploading
    window.addEventListener("beforeunload", (event) => event.preventDefault(), { signal })
    document.addEventListener("turbo:before-visit", (event) => {
      if (!window.confirm("Fotky sa ešte nahrávajú. Ak odídeš, zvyšné sa nenahrajú.")) event.preventDefault()
    }, { signal })
  }

  finish() {
    this.uploading?.abort()
    this.uploading = null
  }

  // Repeats until the server answers, it skips duplicates
  async deliver(file, index, count) {
    for (let delay = FIRST_DELAY; this.uploading; delay = Math.min(delay * 2, LONGEST_DELAY)) {
      this.statusTarget.textContent = `Nahrávam ${index + 1} z ${count}…`
      const result = await this.upload(file)
      if (result !== LOST || !this.uploading) return result
      // Looks the same as a lost connection
      if (!await readable(file)) return "súbor sa už nedá prečítať, vyber ho znova"

      this.statusTarget.textContent = `Čakám na pripojenie, zostáva ${count - index} z ${count}.\nNechaj appku otvorenú, nahrávanie bude pokračovať samo.`
      await this.connection(delay)
    }
  }

  // Error text, nothing when saved
  async upload(file) {
    const body = new FormData()
    body.append("photo[image]", file)
    const request = new AbortController()
    const timer = setTimeout(() => request.abort(), TIMEOUT)
    this.uploading.signal.addEventListener("abort", () => request.abort(), { signal: request.signal })
    try {
      const response = await fetch(this.urlValue, {
        method: "POST", body, signal: request.signal,
        headers: { Accept: "application/json", "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content }
      })
      if (response.status === 201) return
      if ([502, 503, 504].includes(response.status)) return LOST
      const json = response.headers.get("Content-Type")?.includes("json")
      // Without a session the token fails first
      if (response.status === 401 || (response.status === 422 && !json)) return SIGNED_OUT
      return json ? (await response.json()).error : "nepodarilo sa nahrať, skús to znova"
    } catch {
      return LOST
    } finally {
      clearTimeout(timer)
    }
  }

  // Phones may claim to be online, so time counts too
  connection(delay) {
    return new Promise((resolve) => {
      const timer = setTimeout(resolve, delay)
      const now = () => { clearTimeout(timer); resolve() }
      window.addEventListener("online", now, { once: true, signal: this.uploading.signal })
      this.uploading.signal.addEventListener("abort", now, { once: true })
    })
  }

  showGallery() {
    const frame = document.getElementById(this.frameValue)
    if (!frame) return
    const url = new URL(this.urlValue, window.location.origin).href
    frame.src === url ? frame.reload() : (frame.src = url)
  }
}

async function readable(file) {
  try {
    await file.slice(0, 1).arrayBuffer()
    return true
  } catch {
    return false
  }
}
