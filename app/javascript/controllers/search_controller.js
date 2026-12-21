import { Controller } from '@hotwired/stimulus'

// The search form below the header bar. It stays open on the search results
// page (the address has ?search=), there the toggle does nothing.
export default class extends Controller {
  toggle() {
    if (this.searching) return

    this.form.classList.toggle('header-items-item-search-active')
    if (this.isOpen) this.focusField()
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
