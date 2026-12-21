import { Controller } from '@hotwired/stimulus'

// The search form below the header bar. It stays open on the search results
// page (the address has ?search=), there the toggle does nothing.
export default class extends Controller {
  toggle() {
    if (this.searching) return

    this.form.classList.toggle('header-items-item-search-active')
    if (this.isOpen) this.focusField()
  }

  // "/" opens the search from anywhere, unless someone is typing in a field
  openFromKeyboard(event) {
    if (event.key !== '/' || event.ctrlKey || event.metaKey || event.altKey)
      return
    if (event.target.closest('input, textarea, select, [contenteditable]'))
      return
    if (document.querySelector('dialog[open]')) return

    event.preventDefault()
    this.form.classList.add('header-items-item-search-active')
    this.focusField()
  }

  close() {
    if (this.searching || !this.isOpen) return

    this.form.classList.remove('header-items-item-search-active')
  }

  focusField() {
    // After the opening animation, so the page doesn't jump
    setTimeout(() => {
      if (this.isOpen) this.form.querySelector('#search')?.focus()
    }, 50)
  }

  get form() {
    return this.element.querySelector('.search')
  }

  get isOpen() {
    return this.form.classList.contains('header-items-item-search-active')
  }

  get searching() {
    return Boolean(new URLSearchParams(window.location.search).get('search'))
  }
}
