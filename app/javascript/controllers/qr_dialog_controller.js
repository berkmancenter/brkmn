import { Controller } from '@hotwired/stimulus'

export default class extends Controller {
  static targets = ['size', 'downloadPng', 'openPng', 'status']
  static values = { pngBaseUrl: String }

  updateSize() {
    const size = this.sizeTarget.value
    this.downloadPngTarget.href = `${this.pngBaseUrlValue}?size=${encodeURIComponent(size)}&download=1`
    this.openPngTarget.href = `${this.pngBaseUrlValue}?size=${encodeURIComponent(size)}`
    this.#setStatus('')
  }

  async copyImage() {
    const size = this.sizeTarget.value
    const imageUrl = `${this.pngBaseUrlValue}?size=${encodeURIComponent(size)}`

    if (
      !navigator.clipboard ||
      typeof navigator.clipboard.write !== 'function' ||
      typeof window.ClipboardItem === 'undefined'
    ) {
      this.#setStatus(
        'Copying images is not supported in this browser. Use Download PNG or Download SVG instead.',
      )
      return
    }

    try {
      this.#setStatus('Copying PNG…')
      const response = await fetch(imageUrl)
      if (!response.ok) throw new Error(`HTTP ${response.status}`)

      const blob = await response.blob()
      await navigator.clipboard.write([
        new window.ClipboardItem({ [blob.type || 'image/png']: blob }),
      ])
      this.#setStatus(`Copied ${size} × ${size} px PNG to clipboard.`)
    } catch (error) {
      console.error('Failed to copy QR code image:', error)
      this.#setStatus(
        'Could not copy image to clipboard. Use Download PNG instead.',
      )
    }
  }

  #setStatus(message) {
    if (this.hasStatusTarget) this.statusTarget.textContent = message
  }
}
