import { Turbo } from "@hotwired/turbo-rails"

// Redirects and error pages leave the frame
document.addEventListener("turbo:frame-missing", (event) => {
  const { response, visit } = event.detail

  event.preventDefault()
  // A second request shows the kept flash
  response.ok ? Turbo.visit(response.url) : visit(response)
})
