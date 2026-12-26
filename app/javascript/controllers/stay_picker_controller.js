import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"
import { daysBetween, formatMoney, nightsWord, toDate } from "stay_format"

// Picks check-in, then check-out
export default class extends Controller {
  static targets = ["range", "details", "continue", "hint", "bar", "booking", "checkIn", "checkOut", "stay", "title", "month"]
  static values = { price: Number, url: String }

  // First load and every reload, before paint
  monthTargetConnected() {
    this.render()
  }

  pick({ currentTarget }) {
    const { date, stayUrl } = currentTarget.dataset
    this.lostDates = false

    if (this.checkIn && !this.checkOut && date > this.checkIn && this.nightsFree(this.checkIn, date)) {
      this.checkOut = date
    } else if (stayUrl) {
      Turbo.visit(stayUrl, { frame: "stay" })
      return
    } else {
      this.checkIn = date
      this.checkOut = null
    }
    this.closeStay()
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
    this.checkInTarget.dispatchEvent(new Event("input", { bubbles: true }))
  }

  // Form loaded after a pick
  checkOutTargetConnected(field) {
    if (this.checkIn && !field.value) this.fillForm()
  }

  // Detail and its days belong together
  markStay() {
    const src = this.stayTarget.open && this.stayTarget.querySelector("turbo-frame").src
    const path = src && new URL(src).pathname
    this.element.querySelectorAll("[data-stay-url]").forEach((item) => item.toggleAttribute("data-open", item.dataset.stayUrl === path))
  }

  openStay() {
    this.titleTarget.textContent = this.stayTarget.querySelector("[data-panel-title]")?.dataset.panelTitle || "Rezervácia"
    if (this.stayTarget.open) return this.markStay()
    const beside = window.matchMedia("(min-width: 64rem)").matches
    beside ? this.stayTarget.show() : this.stayTarget.showModal()
    this.markStay()
  }

  closeStay() {
    this.stayTarget.close()
  }

  render() {
    this.taken = new Set(this.monthTarget.dataset.taken.split(" "))
    this.dropTakenDates()
    this.element.querySelectorAll("[data-date]").forEach((cell) => {
      const date = cell.dataset.date
      const selected = this.checkOut ? date >= this.checkIn && date < this.checkOut : date === this.checkIn
      cell.setAttribute("aria-pressed", selected ? "true" : "false")
      cell.toggleAttribute("data-end", date === this.checkOut)
    })
    this.renderSummary()
    this.markStay()
  }

  // Somebody was faster
  dropTakenDates() {
    if (!this.checkIn || this.nightsFree(this.checkIn, this.checkOut || nextDay(this.checkIn))) return
    this.checkIn = this.checkOut = null
    this.lostDates = true
    this.fillForm()
  }

  renderSummary() {
    const nights = this.checkOut ? daysBetween(this.checkIn, this.checkOut) : 0

    if (nights) {
      this.rangeTargets.forEach((range) => range.textContent = formatRange(this.checkIn, this.checkOut))
      this.detailsTarget.textContent = `${nightsWord(nights)} · od ${formatMoney(nights * this.priceValue)}`
      const url = new URL(this.urlValue, window.location.origin)
      url.searchParams.set("check_in", this.checkIn)
      url.searchParams.set("check_out", this.checkOut)
      this.continueTarget.href = url.pathname + url.search
    }
    const start = this.lostDates ? "Vybraný termín medzitým niekto obsadil. Vyber iný." : "Vyber v kalendári deň príchodu."
    const hint = this.checkIn ? `Príchod ${formatDate(this.checkIn)}. Teraz vyber deň odchodu.` : start
    this.hintTargets.forEach((target) => {
      target.textContent = hint
      target.hidden = !!nights
    })
    ;[...this.rangeTargets, this.barTarget, this.bookingTarget].forEach((target) => target.hidden = !nights)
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
