import { Controller } from '@hotwired/stimulus'

export default class extends Controller {
  static targets = ['input', 'status']
  static values = { url: String }

  connect() {
    this.timer = null
    this.abortController = null
  }

  disconnect() {
    clearTimeout(this.timer)
    if (this.abortController) this.abortController.abort()
  }

  check() {
    clearTimeout(this.timer)
    const value = this.inputTarget.value.trim()

    if (!value) {
      this.#renderStatus('', '')
      return
    }

    this.timer = setTimeout(() => this.#fetchAvailability(value), 250)
  }

  async #fetchAvailability(code) {
    if (this.abortController) this.abortController.abort()
    this.abortController = new AbortController()

    try {
      const url = `${this.urlValue}?shortened=${encodeURIComponent(code)}`
      const response = await fetch(url, {
        headers: { Accept: 'application/json' },
        signal: this.abortController.signal,
      })
      if (!response.ok) return

      const data = await response.json()
      if (this.inputTarget.value.trim() !== code) return

      if (data.status === 'empty') {
        this.#renderStatus('', '')
      } else if (data.available) {
        this.#renderStatus('Available', 'available')
      } else {
        this.#renderStatus(data.message || 'Not available', 'unavailable')
      }
    } catch (error) {
      if (error.name !== 'AbortError') {
        console.error('Shortcode availability check failed:', error)
      }
    }
  }

  #renderStatus(text, state) {
    this.statusTarget.textContent = text
    this.statusTarget.classList.remove(
      'shortcode-check__status--available',
      'shortcode-check__status--unavailable',
    )
    if (state) {
      this.statusTarget.classList.add(`shortcode-check__status--${state}`)
    }
  }
}
