import { Controller } from '@hotwired/stimulus'

// Redirect page of a short link: counts down, then opens the destination.
// location.replace() keeps this page out of the history, so Back goes to
// the page before the short link and not here again.
export default class extends Controller {
  static targets = ['count', 'unit']
  static values = { url: String, seconds: Number }

  connect() {
    this.destination = this.webUrl(this.urlValue)
    if (!this.destination) return

    // From the clock, timers of a tab in the background run late
    this.endsAt = Date.now() + this.secondsValue * 1000
    this.timer = setInterval(() => this.tick(), 250)
    this.tick()
  }

  disconnect() {
    clearInterval(this.timer)
  }

  // Go now: a plain click replaces this page too, a new tab or window
  // (modifier keys) is left to the browser
  go(event) {
    if (!this.destination) return
    const modified =
      event.metaKey || event.ctrlKey || event.shiftKey || event.altKey
    if (event.button !== 0 || modified) return

    event.preventDefault()
    this.redirect()
  }

  tick() {
    const left = Math.max(0, Math.ceil((this.endsAt - Date.now()) / 1000))
    if (left !== this.left) {
      this.left = left
      const unit = left === 1 ? 'second' : 'seconds'
      this.countTargets.forEach((target) => (target.textContent = left))
      this.unitTargets.forEach((target) => (target.textContent = unit))
    }

    if (left === 0) this.redirect()
  }

  redirect() {
    clearInterval(this.timer)
    window.location.replace(this.destination)
  }

  // Only http(s) addresses, the page never sends anything else
  webUrl(value) {
    try {
      const url = new URL(value)
      return ['http:', 'https:'].includes(url.protocol) ? url.href : null
    } catch {
      return null
    }
  }
}
