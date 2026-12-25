import { Turbo } from "@hotwired/turbo-rails"

export function reloadFrame(frame) {
  const date = frame.contains(document.activeElement) && document.activeElement.dataset.date

  // Keyboard users keep their day
  if (date) frame.addEventListener("turbo:frame-render", () => frame.querySelector(`[data-date="${date}"]`)?.focus({ preventScroll: true }), { once: true })
  frame.src ? frame.reload() : (frame.src = window.location.href)
}

// Stream action, skipped in the tab that caused it
Turbo.StreamActions.reload_frame = function () {
  if (Turbo.session.recentRequests.has(this.getAttribute("request-id"))) return
  this.targetElements.forEach(reloadFrame)
}
