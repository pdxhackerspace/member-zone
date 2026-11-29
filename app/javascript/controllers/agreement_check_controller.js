import { Controller } from "@hotwired/stimulus"

// Submits the check form when the box changes, so a click is remembered without a second button.
// The button stays in the form for browsers without JavaScript.
export default class extends Controller {
  submit() {
    this.element.requestSubmit()
  }
}
