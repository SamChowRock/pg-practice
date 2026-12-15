(function startReader() {
  const contents = document.getElementById('contents')
  const skip = document.querySelector('.skip')
  const dialog = document.querySelector('.lightbox')
  const canvas = dialog.querySelector('.image-canvas')
  const original = new Image()
  const scale = dialog.querySelector('.image-scale')
  const search = document.getElementById('book-search')
  const find = document.querySelector('.find-book')
  let current
  let imageHash
  // Each visit gets its own position, even when the same lesson appears twice in history.
  const positions = new Map()
  let visit
  if ('scrollRestoration' in history) history.scrollRestoration = 'manual'
  function remember() {
    if (visit && visit === history.state?.readerVisit) positions.set(visit, window.scrollY)
  }
  window.addEventListener('scroll', remember, { passive: true })

  function showPage(event) {
    if (dialog.open && location.hash === imageHash) return
    if (dialog.open) dialog.close()
    if (search.open) search.close()
    visit = history.state?.readerVisit
    const previous = event?.type === 'hashchange' && positions.has(visit) ? positions.get(visit) : null
    if (!visit) {
      visit = Date.now() + '-' + positions.size
      try { history.replaceState({ readerVisit: visit }, '') } catch { visit = null }
    }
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
    if (previous !== null) window.scrollTo(0, previous)
    else if (atStart) window.scrollTo(0, 0)
    else target.scrollIntoView({ block: 'start' })
    remember()
  }

  // Index only when requested. Keep exercise solutions out of search snippets.
  if (typeof search.showModal === 'function') {
    const input = search.querySelector('input')
    const info = search.querySelector('[role="status"]')
    const results = search.querySelector('ol')
    const clean = value => value.replace(/\s+/g, ' ').trim()
    const normalize = value => clean(value).toLowerCase().replace(/第\s*0?(\d+)\s*章/g, '第$1章')
    let index
    function indexPage(article) {
      const title = article.querySelector('h1').textContent
      const parent = article.querySelector('.crumb a:last-of-type')?.textContent || ''
      const visible = [], folded = []
      for (const node of article.children) {
        if (node.matches('hr')) break
        if (node.matches('h1, .crumb, a[id]')) continue
        const group = node.matches('details') ? folded : visible
        group.push(clean(node.textContent))
      }
      const text = visible.join(' ')
      return { id: article.closest('main').id, title, parent, text,
        keys: [title, parent, text, folded.join(' ')].map(normalize) }
    }
    function updateResults() {
      const query = normalize(input.value)
      results.replaceChildren()
      if (!query) {
        info.textContent = '试试“第 23 章”“NOT EXISTS”“回滚”或“42P01”。'
        return
      }
      index ??= Array.from(document.querySelectorAll('main.reader article'), indexPage)
      const hits = index.map(page => ({ page, rank: page.keys.findIndex(key => key.includes(query)) }))
        .filter(hit => hit.rank >= 0).sort((a, b) => a.rank - b.rank)
      info.textContent = hits.length ? '找到 ' + hits.length + ' 页' : '没有匹配的内容，试试更短的词。'
      const rows = document.createDocumentFragment()
      for (const { page, rank } of hits) {
        const item = document.createElement('li')
        const link = document.createElement('a')
        link.href = '#' + page.id
        const title = document.createElement('strong')
        title.textContent = page.title
        const context = document.createElement('small')
        context.textContent = page.parent || '导读'
        const excerpt = document.createElement('span')
        const start = rank === 2 ? Math.max(0, page.keys[2].indexOf(query) - 22) : 0
        excerpt.textContent = rank === 3 ? '匹配内容在本节的折叠区域内。' :
          (start ? '…' : '') + page.text.slice(start, start + 78) + (page.text.length > start + 78 ? '…' : '')
        link.append(context, title, excerpt)
        item.append(link)
        rows.append(item)
      }
      results.append(rows)
      results.scrollTop = 0
    }
    find.hidden = false
    find.addEventListener('click', () => {
      search.showModal()
      input.select()
      updateResults()
    })
    input.addEventListener('input', updateResults)
    input.addEventListener('keydown', event => {
      if (event.isComposing) return
      if (event.key === 'Enter') results.querySelector('a')?.click()
      if (event.key === 'ArrowDown') results.querySelector('a')?.focus()
    })
    document.addEventListener('keydown', event => {
      if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === 'k' && !dialog.open) {
        event.preventDefault()
        if (search.open) input.select()
        else find.click()
      }
    })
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
    if (search.open) search.close()
    remember()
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
