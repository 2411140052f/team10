import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["button", "areaInput", "detailInput", "combinedInput", "errorMessage"]
  static values = { autoSubmit: Boolean, required: Boolean }

  connect() {
    this.updateUI()
    this.syncCombinedValue()

    if (this.requiredValue) {
      this.form = this.element.closest("form")
      if (this.form) {
        this.boundValidate = this.validateOnSubmit.bind(this)
        this.form.addEventListener("submit", this.boundValidate)
      }
    }
  }

  disconnect() {
    if (this.form && this.boundValidate) {
      this.form.removeEventListener("submit", this.boundValidate)
    }
  }

  select(event) {
    const selectedPlace = event.currentTarget.dataset.place
    const currentArea = this.areaInputTarget.value

    if (this.autoSubmitValue) {
      if (currentArea === selectedPlace) {
        this.areaInputTarget.value = ""
        this.detailInputTarget.value = ""
      } else {
        this.areaInputTarget.value = selectedPlace
        this.detailInputTarget.value = ""
      }
      this.updateUI()
      this.syncCombinedValue()
      this.element.closest("form")?.submit()
    } else {
      this.areaInputTarget.value = selectedPlace
      this.clearError()
      this.updateUI()
      this.syncCombinedValue()
      this.detailInputTarget.focus()
    }
  }

  updateDetail() {
    this.syncCombinedValue()
  }

  validateOnSubmit(event) {
    if (!this.areaInputTarget.value.trim()) {
      event.preventDefault()
      this.showError()
    }
  }

  showError() {
    if (this.hasErrorMessageTarget) {
      this.errorMessageTarget.classList.remove("d-none")
    }
  }

  clearError() {
    if (this.hasErrorMessageTarget) {
      this.errorMessageTarget.classList.add("d-none")
    }
  }

  updateUI() {
    const area = this.areaInputTarget.value
    this.detailInputTarget.disabled = !area

    this.buttonTargets.forEach((button) => {
      const isSelected = button.dataset.place === area
      button.setAttribute("aria-pressed", isSelected ? "true" : "false")
      button.classList.toggle("btn-primary", isSelected)
      button.classList.toggle("btn-outline-secondary", !isSelected)
    })
  }

  syncCombinedValue() {
    if (!this.hasCombinedInputTarget) return

    const area = this.areaInputTarget.value.trim()
    const detail = this.detailInputTarget.value.trim()
    this.combinedInputTarget.value = area ? (detail ? `${area} ${detail}` : area) : ""
  }
}
