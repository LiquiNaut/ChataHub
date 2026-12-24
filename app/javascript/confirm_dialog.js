import { Turbo } from "@hotwired/turbo-rails"

// Styled modal for data-turbo-confirm
Turbo.config.forms.confirm = (message, form) => {
  const dialog = document.getElementById("confirm-dialog")
  if (!dialog) return Promise.resolve(confirm(message))

  dialog.querySelector("[data-confirm-title]").textContent = form.dataset.confirmTitle || "Naozaj?"
  dialog.querySelector("[data-confirm-message]").textContent = message
  dialog.querySelector("[data-confirm-accept]").textContent = form.dataset.confirmAccept || "Potvrdiť"
  dialog.returnValue = ""
  dialog.showModal()

  return new Promise((resolve) => {
    dialog.addEventListener("close", () => resolve(dialog.returnValue === "accept"), { once: true })
  })
}
