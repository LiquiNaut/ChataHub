import { Controller } from "@hotwired/stimulus"
import { daysBetween, formatMoney, nightsWord, personsWord } from "stay_format"

// Live estimate, server sets the price
export default class extends Controller {
  static targets = ["checkIn", "checkOut", "companion", "guests", "kind", "people", "agreed", "line", "sum", "total", "warning", "weather", "weatherDay", "weatherGuess"]
  static values = { price: Number, capacity: Number }

  connect() {
    this.update()
  }

  addGuest() {
    this.guestsTarget.stepUp()
    this.update()
  }

  removeGuest() {
    this.guestsTarget.stepDown()
    this.update()
  }

  update(event) {
    // Hidden fields must not block submitting
    const block = this.kindTargets.some((kind) => kind.checked && kind.value === "block")
    this.peopleTargets.forEach((fields) => fields.disabled = block)
    // Other dates need another agreement
    if (this.hasAgreedTarget && [this.checkInTarget, this.checkOutTarget].includes(event?.target)) this.agreedTarget.checked = false
    const total = this.nights * this.persons * this.priceValue
    this.sumTarget.hidden = !this.nights
    this.lineTarget.textContent = !this.nights ? `${formatMoney(this.priceValue)} za osobu a noc` : `${nightsWord(this.nights)} × ${personsWord(this.persons)} × ${formatMoney(this.priceValue)}`
    this.totalTarget.textContent = formatMoney(total)
    this.warningTarget.hidden = this.persons <= this.capacityValue
    this.updateWeather()
  }

  // Chosen dates only, none are too distant
  updateWeather() {
    if (!this.hasWeatherTarget) return
    const [from, to] = [this.checkInTarget.value, this.checkOutTarget.value]
    this.weatherDayTargets.forEach((item) => item.hidden = !this.nights || item.dataset.day < from || item.dataset.day > to)
    this.weatherGuessTargets.forEach((text) => text.hidden = to < text.dataset.day)
    this.weatherTarget.hidden = this.weatherDayTargets.every((item) => item.hidden)
  }

  get nights() {
    const [from, to] = [this.checkInTarget.value, this.checkOutTarget.value]
    return from && to ? Math.max(daysBetween(from, to), 0) : 0
  }

  get persons() {
    const guests = Math.max(parseInt(this.guestsTarget.value, 10) || 0, 0)
    return 1 + this.companionTargets.filter((box) => box.checked).length + guests
  }
}
