import { Controller } from "@hotwired/stimulus"

// Shows the identifier fields that match the selected mode. Each panel lists the modes
// it belongs to in data-modes. A hidden required input would block submit, so required
// follows visibility.
export default class extends Controller {
  static targets = ["mode", "panel"]

  connect() {
    this.toggle()
  }

  toggle() {
    const mode = this.modeTarget.value
    this.panelTargets.forEach((panel) => {
      const show = (panel.dataset.modes || "").split(/\s+/).includes(mode)
      panel.classList.toggle("d-none", !show)
      panel.querySelectorAll("[data-required-when-shown]").forEach((input) => {
        input.required = show
      })
    })
  }
}
