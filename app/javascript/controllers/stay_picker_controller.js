import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"
import { daysBetween, formatMoney, nightsWord, toDate } from "stay_format"

// Picks check-in, then check-out
export default class extends Controller {
  static targets = ["range", "details", "continue", "waiting", "checkIn", "checkOut", "stay"]
  static values = { taken: Array, price: Number, url: String }

  connect() {
    this.taken = new Set(this.takenValue)
    this.render()
  }

  pick({ currentTarget }) {
    const { date, stayUrl } = currentTarget.dataset

    if (this.checkIn && !this.checkOut && date > this.checkIn && this.nightsFree(this.checkIn, date)) {
      this.checkOut = date
    } else if (stayUrl) {
      Turbo.visit(stayUrl, { frame: "stay" })
      return
    } else {
      this.checkIn = date
      this.checkOut = null
    }
    this.render()
    this.fillForm()
  }

  // Clicks outside days, nav and panel
  clickOutside(event) {
    if (event.target.closest("[data-date]")) return
    this.clear(event)
  }

  clear({ target }) {
    if (!this.checkIn || target.closest?.("[data-stay-picker-keep], dialog")) return
    this.checkIn = this.checkOut = null
    this.render()
    this.fillForm()
  }

  // Panel form follows the calendar
  fillForm() {
    if (!this.hasCheckInTarget || !this.hasCheckOutTarget) return
    this.checkInTarget.value = this.checkIn || ""
    this.checkOutTarget.value = this.checkOut || ""
    this.filling = true
    this.checkInTarget.dispatchEvent(new Event("input", { bubbles: true }))
    this.filling = false
  }

  // Calendar follows typed dates
  readForm({ target }) {
    if (this.filling || ![this.checkInTarget, this.checkOutTarget].includes(target)) return
    const [from, to] = [this.checkInTarget.value, this.checkOutTarget.value]
    this.checkIn = from || null
    this.checkOut = from && to > from ? to : null
    this.render()
  }

  // Form loaded after a pick
  checkOutTargetConnected(field) {
    if (this.checkIn && !field.value) this.fillForm()
  }

  openStay() {
    if (this.stayTarget.open) return
    const beside = window.matchMedia("(min-width: 64rem)").matches
    beside ? this.stayTarget.show() : this.stayTarget.showModal()
  }

  closeStay() {
    this.stayTarget.close()
  }

  // Redirects from a panel leave it
  leaveFrame(event) {
    event.preventDefault()
    Turbo.visit(event.detail.response.url)
  }

  render() {
    this.element.querySelectorAll("[data-date]").forEach((cell) => {
      const date = cell.dataset.date
      const selected = this.checkOut ? date >= this.checkIn && date < this.checkOut : date === this.checkIn
      cell.setAttribute("aria-pressed", selected ? "true" : "false")
      cell.toggleAttribute("data-end", date === this.checkOut)
    })
    this.renderSummary()
  }

  renderSummary() {
    const nights = this.checkOut ? daysBetween(this.checkIn, this.checkOut) : 0

    if (nights) {
      this.rangeTarget.textContent = formatRange(this.checkIn, this.checkOut)
      this.detailsTarget.textContent = `${nightsWord(nights)} · od ${formatMoney(nights * this.priceValue)}`
      const url = new URL(this.urlValue, window.location.origin)
      url.searchParams.set("check_in", this.checkIn)
      url.searchParams.set("check_out", this.checkOut)
      this.continueTarget.href = url.pathname + url.search
    } else {
      this.rangeTarget.textContent = this.checkIn ? `Od ${formatDate(this.checkIn)}` : "Vyber termín"
      this.waitingTarget.textContent = this.checkIn ? "Ťukni na deň odchodu" : "Ťukni na deň príchodu"
    }
    this.detailsTarget.hidden = !nights
    this.continueTarget.hidden = !nights
    this.waitingTarget.hidden = !!nights
  }

  nightsFree(from, to) {
    for (let date = from; date < to; date = nextDay(date)) {
      if (this.taken.has(date)) return false
    }
    return true
  }
}

function nextDay(iso) {
  const date = toDate(iso)
  date.setUTCDate(date.getUTCDate() + 1)
  return date.toISOString().slice(0, 10)
}

function formatDate(iso) {
  const [year, month, day] = iso.split("-").map(Number)
  return `${day}. ${month}. ${year}`
}

// Same as FormatHelper#format_stay
function formatRange(from, to) {
  const [fromYear, fromMonth, fromDay] = from.split("-").map(Number)
  let start = `${fromDay}. ${fromMonth}. ${fromYear}`
  if (fromYear === Number(to.slice(0, 4))) start = from.slice(5, 7) === to.slice(5, 7) ? `${fromDay}.` : `${fromDay}. ${fromMonth}.`
  return `${start} – ${formatDate(to)}`
}
