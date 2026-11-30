import { Controller } from "@hotwired/stimulus"

// The pause-training modal is shared by every member in a list. Bootstrap hands the
// button that opened it to show.bs.modal as relatedTarget; that button carries the form
// URL and the member's name.
export default class extends Controller {
  static targets = ["form", "name", "reason"]

  prepare(event) {
    const trigger = event.relatedTarget
    if (!trigger) return

    this.formTarget.action = trigger.dataset.pauseUrl
    this.nameTarget.textContent = trigger.dataset.memberName
    this.reasonTarget.value = ""
  }
}
