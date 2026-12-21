import { Controller } from '@hotwired/stimulus'

const TOAST_TIME = 2200 // ms a toast stays on the screen

export default class extends Controller {
  static targets = []

  copy(event) {
    event.preventDefault()

    // Retrieve the URL from the data attribute
    const urlToCopy = event.currentTarget.dataset.url

    navigator.clipboard
      .writeText(urlToCopy)
      .then(() => {
        this.toast('URL copied to clipboard!')
      })
      .catch((err) => {
        console.error('Failed to copy text: ', err)
      })
  }

  // A short message at the bottom of the screen, read out by screen readers
  toast(message) {
    let region = document.querySelector('.toast-region')
    if (!region) {
      region = document.createElement('div')
      region.className = 'toast-region'
      region.setAttribute('role', 'status')
      region.setAttribute('aria-live', 'polite')
      document.body.append(region)
    }

    const toast = document.createElement('div')
    toast.className = 'toast'
    toast.textContent = message
    region.replaceChildren(toast)

    setTimeout(() => {
      toast.classList.add('toast--leaving')
      setTimeout(() => toast.remove(), 250)
    }, TOAST_TIME)
  }
}
