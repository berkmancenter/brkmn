import { Controller } from '@hotwired/stimulus'

// Slides a <details> open and closed instead of showing and hiding its content
// at once: its height goes from the summary to the whole box and back. The
// content is cut off only while it moves, so focus rings are not cut later.
// A click while it moves turns it back from where it is.
export default class extends Controller {
  static targets = ['summary']
  static classes = ['closing']
  static values = { duration: { type: Number, default: 250 } }

  disconnect() {
    this.animation?.cancel()
  }

  toggle(event) {
    if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return

    event.preventDefault()
    const from = this.element.getBoundingClientRect().height
    this.animation?.cancel()

    if (this.element.open && !this.closing) {
      this.#setClosing(true)
      const to = this.summaryTarget.getBoundingClientRect().height
      this.#animate(from, to, () => {
        this.element.open = false
      })
    } else {
      this.#setClosing(false)
      this.element.open = true
      this.#animate(from, this.element.getBoundingClientRect().height)
    }
  }

  #animate(from, to, onFinish = () => {}) {
    this.element.style.overflow = 'hidden'
    this.animation = this.element.animate(
      { height: [`${from}px`, `${to}px`] },
      { duration: this.durationValue, easing: 'ease-out' },
    )
    this.animation.onfinish = () => {
      onFinish()
      this.animation = null
      this.#setClosing(false)
      this.element.style.overflow = ''
    }
  }

  // While it closes it is still open, the class turns the arrow back already
  #setClosing(closing) {
    this.closing = closing
    if (this.hasClosingClass) {
      this.element.classList.toggle(this.closingClass, closing)
    }
  }
}
