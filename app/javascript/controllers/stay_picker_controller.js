import { Controller } from "@hotwired/stimulus"

// Picks check-in, then check-out
export default class extends Controller {
  static targets = ["range", "details", "continue", "waiting"]
  static values = { taken: Array, price: Number, url: String }

  connect() {
    this.taken = new Set(this.takenValue)
    this.render()
  }

  pick({ currentTarget }) {
    const date = currentTarget.dataset.date

    if (this.checkIn && !this.checkOut && date > this.checkIn && this.nightsFree(this.checkIn, date)) {
      this.checkOut = date
    } else if (!this.taken.has(date)) {
      this.checkIn = date
      this.checkOut = null
    }
    this.render()
  }

  // Clicks outside days, nav and card
  clickOutside(event) {
    if (!this.checkIn || event.target.closest("[data-date], [data-stay-picker-keep]")) return
    this.clear()
  }

  clear() {
    this.checkIn = this.checkOut = null
    this.render()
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

const toDate = (iso) => new Date(`${iso}T00:00:00Z`)

function nextDay(iso) {
  const date = toDate(iso)
  date.setUTCDate(date.getUTCDate() + 1)
  return date.toISOString().slice(0, 10)
}

function daysBetween(from, to) {
  return Math.round((toDate(to) - toDate(from)) / 86400000)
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

function nightsWord(count) {
  if (count === 1) return "1 noc"
  if (count <= 4) return `${count} noci`
  return `${count} nocí`
}

function formatMoney(cents) {
  return `${(cents / 100).toFixed(2).replace(".", ",")}\u00a0€`
}
