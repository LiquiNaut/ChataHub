// Shared by the stay controllers
export const toDate = (iso) => new Date(`${iso}T00:00:00Z`)

export function daysBetween(from, to) {
  return Math.round((toDate(to) - toDate(from)) / 86400000)
}

export const nightsWord = (count) => pluralize(count, "noc", "noci", "nocí")
export const personsWord = (count) => pluralize(count, "osoba", "osoby", "osôb")

export function formatMoney(cents) {
  return `${(cents / 100).toFixed(2).replace(".", ",")}\u00a0€`
}

function pluralize(count, one, few, other) {
  const word = count === 1 ? one : count >= 2 && count <= 4 ? few : other
  return `${count} ${word}`
}
