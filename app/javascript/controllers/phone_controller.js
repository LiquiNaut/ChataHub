import { Controller } from "@hotwired/stimulus"

const HOME = "421"
// Digits after the country code
const FIXED = { 421: 9, 420: 9 }
const MAX_DIGITS = 15

// Lets only a phone number in and groups it
export default class extends Controller {
  format() {
    const input = this.element
    const atEnd = input.selectionStart === input.value.length
    const before = count(input.value.slice(0, input.selectionStart))
    const value = formatted(input.value)
    if (value === input.value) return

    input.value = value
    const caret = atEnd ? value.length : position(value, before)
    input.setSelectionRange(caret, caret)
  }
}

function formatted(value) {
  let digits = value.replace(/\D/g, "")
  const plus = value.trim().startsWith("+")
  if (!digits) return plus ? "+" : ""

  if (!plus) {
    // Maybe the start of 00
    if (digits === "0") return digits
    if (digits.startsWith("00")) digits = digits.slice(2)
    else if (digits.startsWith("0")) digits = HOME + digits.slice(1)
  }

  const code = Object.keys(FIXED).find((code) => digits.startsWith(code))
  if (!code) return `+${digits.slice(0, MAX_DIGITS)}`

  let rest = digits.slice(code.length)
  // 0901 written after the prefix
  if (code === HOME) rest = rest.replace(/^0/, "")
  return [ `+${code}`, ...(rest.slice(0, FIXED[code]).match(/\d{1,3}/g) || []) ].join(" ")
}

function count(text) {
  return text.replace(/[^\d+]/g, "").length
}

// Same digit as before, spaces may have moved
function position(value, wanted) {
  let index = 0
  while (index < value.length && count(value.slice(0, index)) < wanted) index++
  return index
}
