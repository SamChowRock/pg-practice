(function startReader() {
  const contents = document.getElementById('contents')
  const skip = document.querySelector('.skip')
  const dialog = document.querySelector('.lightbox')
  const canvas = dialog.querySelector('.image-canvas')
  const original = new Image()
  const scale = dialog.querySelector('.image-scale')
  let current
  let imageHash

  function showPage(event) {
    if (dialog.open && location.hash === imageHash) return
    if (dialog.open) dialog.close()
    let hash
    try {
      hash = decodeURIComponent(location.hash.slice(1))
    } catch {
      hash = ''
    }
    const target = document.getElementById(hash)
    const page = target?.closest('main[data-page]') || contents
    const heading = page.querySelector('h1')
    current?.classList.remove('current')
    page.classList.add('current')
    document.documentElement.classList.add('reader-ready')
    document.title = heading.textContent
    skip.href = '#' + page.id

    const index = page.querySelector('.mobile-index')
    if (index) index.open = false
    for (const link of page.querySelectorAll('aside a')) {
      if (link.getAttribute('href') === '#' + hash) link.setAttribute('aria-current', 'location')
      else link.removeAttribute('aria-current')
    }
    const leadingAlias = target?.matches('a[id]:not([href])') &&
      Boolean(target.compareDocumentPosition(heading) & Node.DOCUMENT_POSITION_FOLLOWING)
    const atStart = !target || target === page || !page.contains(target) || leadingAlias
    let focus = heading
    if (!atStart) {
      for (let details = target.closest('details'); details; details = details.parentElement?.closest('details')) {
        details.open = true
      }
      focus = target.matches('details') ? target.querySelector('summary') : target
    }
    if (event && (current !== page || !atStart)) {
      if (!focus.hasAttribute('tabindex') && !focus.matches('a[href],summary,button')) focus.tabIndex = -1
      focus.focus({ preventScroll: true })
    }
    current = page
    if (atStart) window.scrollTo(0, 0)
    else target.scrollIntoView({ block: 'start' })
  }

  skip.addEventListener('click', event => {
    event.preventDefault()
    const heading = current.querySelector('h1')
    heading.focus({ preventScroll: true })
    heading.scrollIntoView()
  })
  document.addEventListener('click', event => {
    const link = event.target.closest('a[href]')
    if (!link || event.defaultPrevented || event.button !== 0 || event.metaKey || event.ctrlKey || event.altKey || event.shiftKey) return
    if (link.classList.contains('original-image') && typeof dialog.showModal === 'function') {
      event.preventDefault()
      const thumbnail = link.querySelector('img')
      original.src = thumbnail.currentSrc || thumbnail.src
      original.alt = thumbnail.alt
      canvas.replaceChildren(original)
      scale.setAttribute('aria-pressed', 'false')
      canvas.classList.remove('natural')
      imageHash = location.hash
      dialog.showModal()
    } else if (link.getAttribute('href').startsWith('#') && link.hash === location.hash) {
      event.preventDefault()
      showPage(event)
    }
  })
  scale.addEventListener('click', () => {
    scale.setAttribute('aria-pressed', String(canvas.classList.toggle('natural')))
    canvas.scrollTo(0, 0)
  })
  dialog.addEventListener('click', event => {
    if (event.target === dialog) dialog.close()
  })
  dialog.addEventListener('close', () => {
    canvas.replaceChildren()
    original.removeAttribute('src')
    original.alt = ''
  })
  window.addEventListener('hashchange', showPage)
  showPage()
})()
