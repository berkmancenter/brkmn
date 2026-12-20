import { Controller } from '@hotwired/stimulus'

const GAP = 4 // px between the button and the menu

// The row's "more actions" menu is a popover: the browser opens it from the
// button and closes it on Escape or a click elsewhere. It is drawn above the
// page, so the table's scrolling box doesn't cut it, and placed here below
// the button, its right edge at the button's right edge.
export default class extends Controller {
  static targets = ['toggle', 'menu']

  place(event) {
    if (event.newState !== 'open') return

    const button = this.toggleTarget.getBoundingClientRect()
    const page = document.documentElement
    this.menuTarget.style.top = `${window.scrollY + button.bottom + GAP}px`
    this.menuTarget.style.right = `${page.clientWidth - window.scrollX - button.right}px`
  }

  // Shown now, so it can be measured: above the button when it doesn't fit
  // below it (the last rows of a long list).
  keepInView(event) {
    if (event.newState !== 'open') return

    const menu = this.menuTarget.getBoundingClientRect()
    if (menu.bottom <= window.innerHeight) return

    const button = this.toggleTarget.getBoundingClientRect()
    const top = button.top - GAP - menu.height
    if (top >= 0) this.menuTarget.style.top = `${window.scrollY + top}px`
  }

  close() {
    if (this.menuTarget.matches(':popover-open')) this.menuTarget.hidePopover()
  }
}
