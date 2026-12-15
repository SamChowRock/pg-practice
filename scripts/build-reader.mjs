import { existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { marked, Parser, Renderer } from 'marked'
import GithubSlugger from 'github-slugger'
import { createHighlighter } from 'shiki'
import { joinLabMarkup, startJoinLab } from './join-lab.mjs'

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..')
const read = file => readFileSync(path.join(root, file), 'utf8')
const pages = new Map()
const partOrder = [
  'sql-statements', 'table-design', 'foundations', 'queries', 'order-model',
  'node', 'concurrency', 'performance', 'operations', 'reliability', 'appendices',
]

function escape(value) {
  return value.replaceAll('&', '&amp;').replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;').replaceAll('"', '&quot;')
}

function loadPage(file, id, part, chapter) {
  const md = read(file)
  const heading = /^# (.+)\n+/.exec(md)
  if (!heading) throw new Error(`缺少标题 ${file}`)
  const title = heading[1]
  const body = md.slice(heading[0].length)
  const leadingBookmarks = /^(?:<a id="[\w-]+"><\/a>)+\n+/.exec(body)?.[0] || ''
  const page = { file, id, title, part, chapter, leadingBookmarks, body: body.slice(leadingBookmarks.length) }
  pages.set(file, page)
  return page
}

const home = loadPage('README.md', 'start')
const outline = loadPage('OUTLINE.md', 'contents')
const parts = partOrder.map(name => {
  const base = `book/${name}`
  const part = loadPage(`${base}/README.md`, `part-${name}`)
  const entries = readdirSync(path.join(root, base), { withFileTypes: true })
  const folders = name === 'appendices'
    ? ['supabase', 'a-tenants', 'b-indexes', 'c-replication', 'd-rules', 'dictionary']
    : entries.filter(entry => entry.isDirectory()).map(entry => entry.name).sort()
  part.chapters = folders.map(folder => {
    const dir = `${base}/${folder}`
    const id = `${name}-${folder.replace(/^\d+-/, '')}`
    const chapter = loadPage(`${dir}/README.md`, id, part)
    const sections = readdirSync(path.join(root, dir)).filter(file => /^\d+-.*\.md$/.test(file)).sort()
    chapter.sections = sections.map(file => loadPage(`${dir}/${file}`, `${id}-${file.split('-')[0]}`, part, chapter))
    if (!chapter.sections.length) throw new Error(`本章没有小节 ${dir}`)
    if (['sql-statements', 'table-design'].includes(name)) writeLessonSql(name, folder, chapter)
    return chapter
  })
  return part
})

// A chapter's replay uses exactly the executable SQL blocks in reading order.
function writeLessonSql(series, folder, chapter) {
  const directory = path.join(root, 'labs', series)
  mkdirSync(directory, { recursive: true })
  const lines = [`-- ${chapter.title}`, '-- 在课程库的同一连接中按顺序执行。']
  for (const page of [chapter, ...chapter.sections]) {
    const blocks = []
    let subheading = ''
    marked.walkTokens(marked.lexer(page.body), token => {
      if (token.type === 'heading') subheading = token.text
      if (token.type !== 'code' || token.lang !== 'sql') return
      blocks.push(subheading ? `-- ${subheading}\n${token.text}` : token.text)
      subheading = ''
    })
    if (blocks.length) lines.push('', `-- ${page.title}`, blocks.join('\n\n'))
  }
  writeFileSync(path.join(directory, folder + '.sql'), lines.join('\n') + '\n')
}

const theme = 'github-dark'
const highlighter = await createHighlighter({ themes: [theme], langs: ['sql', 'shellscript', 'javascript', 'dotenv'] })
const languages = new Set(highlighter.getLoadedLanguages())
const images = new Map()
const textParser = new Parser()
const globalSlugs = new GithubSlugger()

// Each source file is a reading page. Its local Markdown fragments share the one offline document.
const reserved = new Set([...pages.values()].map(page => page.id))
for (const page of pages.values()) {
  for (const match of (page.leadingBookmarks + page.body).matchAll(/\bid="([^"]+)"/g)) reserved.add(match[1])
}
for (const page of pages.values()) {
  const localSlugs = new GithubSlugger()
  page.headings = new Map()
  page.tokens = marked.lexer(page.body)
  marked.walkTokens(page.tokens, token => {
    if (token.type !== 'heading') return
    const label = textParser.parseInline(token.tokens, textParser.textRenderer)
    const local = localSlugs.slug(label)
    let id = globalSlugs.slug(label)
    while (reserved.has(id)) id = globalSlugs.slug(label)
    token.bookId = id
    page.headings.set(local, { id, label, depth: token.depth })
  })
}

function relativeFile(source, file) {
  return path.posix.normalize(path.posix.join(path.posix.dirname(source), decodeURIComponent(file)))
}

function resolveHref(page, href) {
  if (/^(?:[a-z][\w+.-]*:|\/\/)/i.test(href)) return href
  const [file, hash] = href.split('#')
  const target = file ? relativeFile(page.file, file) : page.file
  if (target === 'index.html') return '#' + (hash || outline.id)
  const dest = pages.get(target)
  if (dest) return '#' + (dest.headings.get(decodeURIComponent(hash || ''))?.id || hash || dest.id)
  if (!existsSync(path.join(root, target))) throw new Error(`${page.file} 引用了不存在的文件 ${target}`)
  return target + (hash ? '#' + hash : '')
}

function bookImage(page, token) {
  const file = relativeFile(page.file, token.href)
  if (!images.has(file)) {
    const data = readFileSync(path.join(root, file))
    const ext = path.posix.extname(file).slice(1)
    const mime = { png: 'image/png', svg: 'image/svg+xml', jpg: 'image/jpeg', jpeg: 'image/jpeg' }[ext]
    if (!mime) throw new Error(`无法嵌入插图 ${file}`)
    let dimensions = ''
    if (ext === 'png') dimensions = ` width="${data.readUInt32BE(16)}" height="${data.readUInt32BE(20)}"`
    if (ext === 'svg') {
      const viewBox = /\bviewBox="[^"]*?\s([\d.]+)\s([\d.]+)"/.exec(data.toString('utf8', 0, 1000))
      if (viewBox) dimensions = ` width="${Math.round(Number(viewBox[1]))}" height="${Math.round(Number(viewBox[2]))}"`
    }
    images.set(file, `<img${dimensions} loading="lazy" src="data:${mime};base64,${data.toString('base64')}"`)
  }
  const alt = escape(textParser.parseInline(token.tokens, textParser.textRenderer))
  return `<a class="original-image" href="${escape(encodeURI(file))}" title="查看原图">${images.get(file)} alt="${alt}"></a>`
}

class BookRenderer extends Renderer {
  constructor(page) {
    super()
    this.page = page
  }
  heading({ depth, tokens, bookId }) {
    return `<h${depth} id="${escape(bookId)}" tabindex="-1">${this.parser.parseInline(tokens)}</h${depth}>\n`
  }
  link(token) {
    return super.link({ ...token, href: resolveHref(this.page, token.href) })
  }
  image(token) {
    return bookImage(this.page, token)
  }
  paragraph(token) {
    const only = token.tokens.length === 1 && token.tokens[0]
    if (only?.type === 'image') return `<figure class="book-image">${this.image(only)}</figure>\n`
    if (only?.type === 'link' && this.page.chapter?.id === 'sql-statements-joins' && resolveHref(this.page, only.href) === '#join-lab') {
      return joinLabMarkup
    }
    return super.paragraph(token)
  }
  table(token) {
    return `<div class="table-scroll">${super.table(token)}</div>\n`
  }
  code(token) {
    if (!languages.has(token.lang)) return super.code(token)
    return highlighter.codeToHtml(token.text, { lang: token.lang, theme }) + '\n'
  }
}

function titleHtml(page) {
  return marked.parseInline(page.title)
}
function pageLink(page, label = titleHtml(page)) {
  return `<a href="#${page.id}">${label}</a>`
}

function readerPage(page) {
  const headings = [...page.headings.values()].filter(heading => heading.depth === 2)
  const links = headings.map(({ id, label }) => `<a href="#${escape(id)}">${escape(label)}</a>`).join('\n')
  const aside = links ? `<aside aria-label="本页目录">
<div class="desktop-index"><strong>本页目录</strong>${links}</div>
<details class="mobile-index"><summary>本页目录</summary>${links}</details></aside>` : ''
  const crumbs = [page.part, page.chapter].filter(Boolean).map(parent => pageLink(parent))
  const trail = crumbs.length ? `<p class="crumb">${crumbs.join(' <span aria-hidden="true">/</span> ')}</p>` : ''
  let body = marked.parser(page.tokens, { renderer: new BookRenderer(page) })
  if (page === home) body = body.replace('<a href="#contents">打开离线图文版</a> · ', '')
  return `<main class="reader" id="${page.id}" data-page>${aside}<article>
${page.leadingBookmarks}${trail}<h1 tabindex="-1">${titleHtml(page)}</h1>
${body}</article></main>`
}

const outcomes = new Map()
for (const table of outline.tokens.filter(token => token.type === 'table')) {
  for (const [name, result] of table.rows) {
    const link = name.tokens.find(token => token.type === 'link')
    outcomes.set(relativeFile(outline.file, link.href), marked.Parser.parseInline(result.tokens))
  }
}

function partSection(part) {
  const goals = []
  const chapters = part.chapters.map(chapter => {
    const numbered = /^(第 \d+ 章|[A-D])　(.+)$/.exec(chapter.title)
    const label = numbered ? `<span class="chapter-num">${escape(numbered[1])}</span><span>${marked.parseInline(numbered[2])}</span>` : titleHtml(chapter)
    if (part !== parts.at(-1)) {
      const outcome = outcomes.get(chapter.file)
      if (!outcome) throw new Error(`目录缺少本章的练习结果 ${chapter.file}`)
      goals.push(`<li>${pageLink(chapter, escape(numbered[1]))} ${outcome}</li>`)
    }
    return `<h4>${pageLink(chapter, label)}</h4>`
  }).join('\n')
  const checks = goals.length ? `<details class="checks"><summary>用哪些结果核对本篇练习</summary><ul>${goals.join('\n')}</ul></details>` : ''
  const heading = [...outline.headings.values()].find(({ label }) => label === part.title)
  return `<section class="part"><h3 id="${escape(heading.id)}">${pageLink(part)}</h3><div class="chapter-list">${chapters}</div>${checks}</section>`
}

const groups = [
  { id: 'contents-sql', title: '系统学习 SQL', parts: parts.slice(0, 1) },
  { id: 'contents-design', title: '从业务规则设计表', parts: parts.slice(1, 2) },
  { id: 'contents-orders', title: '接手交易库，交付订单报表', parts: parts.slice(2, 5) },
  { id: 'contents-service', title: '实现接口，处理并发与慢查询', parts: parts.slice(5, 8) },
  { id: 'contents-release', title: '发布、排障与恢复', parts: parts.slice(8, 10) },
  { id: 'contents-appendices', title: '选读与数据字典', parts: parts.slice(10) },
]
function groupRange(group) {
  const number = chapter => chapter.title.match(/^第 (\d+) 章/)?.[1]
  const first = number(group.parts[0].chapters[0])
  const last = number(group.parts.at(-1).chapters.at(-1))
  return first ? `第 ${first}–${last} 章` : '附录'
}

const firstSection = parts[0].chapters[0].sections[0]
const intro = home.tokens.find(token => token.type === 'paragraph')
const coverTitle = home.title.split(/\s+/).map(word => `<span>${escape(word)}</span>`).join(' ')
const sections = groups.map(group =>
  `<h2 id="${group.id}" tabindex="-1">${group.title}</h2>${group.parts.map(partSection).join('\n')}`).join('\n')
const overviewIndex = groups.map(group =>
  `<a href="#${group.id}">${group.title}<span>${groupRange(group)}</span></a>`).join('\n')

const contents = `<main class="contents" id="${outline.id}" data-page>
<header class="overview"><div class="overview-copy"><h1 tabindex="-1">${coverTitle}</h1>
<p>${marked.Parser.parseInline(intro.tokens)}</p>
<div class="entry-links"><a class="start" href="#${firstSection.id}">从第一节开始算小计 <span aria-hidden="true">→</span></a>
<a href="#sql-statements-join-grain-03">直接看这笔错账</a></div></div>
<div class="overview-index"><strong>按学习任务选读</strong>${overviewIndex}</div></header>
<div class="course-links">
<p>前两篇可分别学习。已经会写 SQL 和设计表？${pageLink(parts[2], '从第三篇接手交易库 →')}</p>
<p><a href="https://github.com/SamChowRock/pg-practice">GitHub 仓库</a>
<a href="https://github.com/SamChowRock/pg-practice/archive/refs/heads/main.zip">下载公开版 ZIP</a></p></div>
<details class="intro"><summary>第一次跟做，需要准备什么？</summary>
<p>打开随书文件夹，或下载并解压公开版 ZIP。看到同一目录下有 app、book、labs、scripts 和 sql，就找到了项目根目录。第一节会带你启动 PostgreSQL 18、用 DBeaver 连库并核对结果。已有 Supabase 练习项目，也可以在浏览器里运行第一条查询。</p>
<p>先看题目和输入，再展开提示或参考解法。整章 SQL 会连同答案一起执行，适合另开连接核对。换过连接后，留意小节里的实验恢复步骤。</p>
<p><a href="#course-setup">在 Mac 上连接课程库</a> · ${pageLink(pages.get('book/appendices/supabase/README.md'), '在 Supabase 练习')} · ${pageLink(home, '查看跟做指南')}</p></details>
${sections}</main>`

const navigation = `<nav aria-label="阅读导航"><div class="bar">
<a class="brand" href="#${outline.id}">${titleHtml(home)}</a>
<a href="#${outline.id}">全书目录</a><a href="#course-setup">练习环境</a>
${pageLink(pages.get('book/appendices/dictionary/README.md'), '数据字典')}
<button class="find-book" hidden aria-haspopup="dialog" aria-controls="book-search"><svg width="15" height="15" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><circle cx="8" cy="8" r="6"/><path d="M13 13L18 18"/></svg>搜全书</button>
<label class="theme-control" hidden><select class="theme-select" aria-label="页面主题" title="页面主题">
<option value="system">跟随系统</option><option value="light">浅色模式</option><option value="dark">深色模式</option>
</select></label></div></nav>`

const imageDialog = `<dialog class="lightbox" aria-labelledby="image-title">
<div class="image-tools"><strong id="image-title">原图</strong><button type="button" class="image-scale" aria-pressed="false">原始尺寸</button>
<form method="dialog"><button type="submit" autofocus>关闭</button></form></div>
<div class="image-canvas"></div></dialog>`

const searchDialog = `<dialog id="book-search" aria-labelledby="search-label">
<form method="dialog"><label for="book-query" id="search-label">搜索全书</label><button>关闭</button></form>
<input type="search" id="book-query" autocomplete="off" autofocus placeholder="搜章节、SQL 语法或错误码">
<p role="status" aria-live="polite"></p><ol></ol></dialog>`

const html = `<!doctype html><html lang="zh-CN"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>${escape(home.title)}</title>
<script>${read('assets/epp-book/theme.js')}</script>
<style>${read('assets/epp-book/book.css')}</style>
<style>${read('scripts/reader.css')}</style></head>
<body><a class="skip" href="#reading-main">跳到正文</a>${navigation}
<div id="reading-main" tabindex="-1">${contents}
${[...pages.values()].filter(page => page !== outline).map(readerPage).join('\n')}</div>
${imageDialog}${searchDialog}
<script>(${startJoinLab.toString()})();\n${read('scripts/reader-runtime.js')}</script></body></html>`

highlighter.dispose()
writeFileSync(path.join(root, 'index.html'), html)
const chapters = parts.slice(0, -1).flatMap(part => part.chapters)
const sectionCount = chapters.reduce((sum, chapter) => sum + chapter.sections.length, 0)
console.log(`已生成离线版，正文 ${chapters.length} 章、${sectionCount} 节，另含选读与字典。已同步前两篇的逐章 SQL。`)
