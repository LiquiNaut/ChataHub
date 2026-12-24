import { Turbo } from "@hotwired/turbo-rails"

// Styled modal for data-turbo-confirm
Turbo.config.forms.confirm = (message, form) => {
  const dialog = document.getElementById("confirm-dialog")
  if (!dialog) return Promise.resolve(confirm(message))

  dialog.querySelector("[data-confirm-title]").textContent = form.dataset.confirmTitle || "Naozaj?"
  dialog.querySelector("[data-confirm-message]").textContent = message
  const accept = dialog.querySelector("[data-confirm-accept]")
  accept.textContent = form.dataset.confirmAccept || "Potvrdiť"
  accept.className = form.dataset.confirmTone === "primary" ? dialog.dataset.tonePrimary : dialog.dataset.toneDanger
  dialog.returnValue = ""
  dialog.showModal()

  return new Promise((resolve) => {
    dialog.addEventListener("close", () => resolve(dialog.returnValue === "accept"), { once: true })
  })
}
