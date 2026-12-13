export const joinLabMarkup = `
<figure id="join-lab" class="join-lab" aria-labelledby="join-lab-title">
  <figcaption id="join-lab-title">动手配对　同样的十六格会交出几行？</figcaption>
  <noscript><p>上表列出了十六个候选格和 INNER JOIN 命中的四行。沿着每张拣货票读一行，即可逐格核对。</p></noscript>
  <div class="join-controls" hidden>
  <p>行标题是拣货票，列标题是货位，括号内是规格号。先预测保留哪些记录，再切换连接方式核对。</p>
  <fieldset><legend>连接方式</legend>
    ${['INNER','LEFT','RIGHT','FULL','CROSS'].map(type =>
      `<label><input type="radio" name="join-kind" value="${type}" ${type === 'INNER' ? 'checked' : ''}> ${type}</label>`
    ).join('')}
  </fieldset>
  <label class="null-option"><input type="checkbox" name="null-equal"> 用 <code>IS NOT DISTINCT FROM</code> 匹配两个空键</label>
  <p class="join-count" aria-live="polite"></p>
  <div class="join-panels">
    <div class="table-scroll"><table class="join-matrix"><caption>两张表的候选配对</caption><thead></thead><tbody></tbody></table></div>
    <div class="table-scroll"><table class="join-output"><caption>查询实际会返回的配对</caption><thead><tr><th scope="col">拣货票</th><th scope="col">货位</th></tr></thead><tbody></tbody></table></div>
  </div>
  <p class="join-explanation"></p>
  <details><summary>查看可在 PostgreSQL 中运行的完整 SQL</summary><pre><code></code></pre></details>
  </div>
</figure>`

// This function is embedded in the offline reader and runs without dependencies.
export function startJoinLab() {
  const lab = document.getElementById('join-lab')
  if (!lab) return
  const tickets = [[11, 101], [12, 101], [13, 102], [14, null]]
  const bins = [['A', 101], ['B', 101], ['C', 103], ['D', null]]
  const matrixHead = lab.querySelector('.join-matrix thead')
  const matrixBody = lab.querySelector('.join-matrix tbody')
  const resultBody = lab.querySelector('.join-output tbody')
  const nullEqual = lab.querySelector('[name="null-equal"]')
  const display = value => value === null ? 'NULL' : String(value)

  function header(row, label, scope, key) {
    const cell = document.createElement('th')
    cell.scope = scope
    cell.textContent = label
    const keyLabel = document.createElement('span')
    keyLabel.className = 'join-key'
    keyLabel.textContent = `（${display(key)}）`
    cell.append(keyLabel)
    row.append(cell)
  }

  const headings = matrixHead.insertRow()
  header(headings, '票号', 'col', '规格')
  for (const [bin, sku] of bins) header(headings, bin, 'col', sku)

  function draw() {
    const kind = lab.querySelector('[name="join-kind"]:checked').value
    const cross = kind === 'CROSS'
    nullEqual.disabled = cross
    const pairs = []
    const matchedBins = new Set()
    let matches = 0
    matrixBody.replaceChildren()
    resultBody.replaceChildren()

    for (const [ticket, leftKey] of tickets) {
      const gridRow = matrixBody.insertRow()
      header(gridRow, String(ticket), 'row', leftKey)
      let ticketMatched = false
      for (const [bin, rightKey] of bins) {
        const unknown = !cross && !nullEqual.checked && (leftKey === null || rightKey === null)
        const match = cross || (!unknown && leftKey === rightKey)
        const cell = gridRow.insertCell()
        cell.textContent = cross ? '配对' : match ? '真' : unknown ? '未知' : '假'
        cell.className = match ? 'pair-yes' : 'pair-no'
        if (match) {
          pairs.push([ticket, bin])
          matchedBins.add(bin)
          ticketMatched = true
          matches++
        }
      }
      if (!ticketMatched && (kind === 'LEFT' || kind === 'FULL')) pairs.push([ticket, null])
    }
    if (kind === 'RIGHT' || kind === 'FULL') {
      for (const [bin] of bins) if (!matchedBins.has(bin)) pairs.push([null, bin])
    }
    for (const pair of pairs) {
      const row = resultBody.insertRow()
      for (const id of pair) {
        const cell = row.insertCell()
        cell.textContent = display(id)
        if (id === null) cell.className = 'unmatched'
      }
    }
    const operator = nullEqual.checked ? 'IS NOT DISTINCT FROM' : '='
    let condition = cross ? '' : ' ON q.sku_id ' + operator + ' b.sku_id'
    const nullSafeFull = kind === 'FULL' && nullEqual.checked
    if (nullSafeFull) condition += '\n    AND (q.sku_id IS NULL) = (b.sku_id IS NULL)'
    lab.querySelector('.join-count').textContent =
      `${kind} JOIN 返回 ${pairs.length} 行，其中 ${matches} 行是双方配对，${pairs.length - matches} 行由外连接补出。`
    const explanation = cross
      ? 'CROSS JOIN 直接输出所有组合，票与货位的规格可以不同。'
      : '在候选格中只有“真”能配对。结果表里的 NULL 表示那一侧没有记录，票 14 和货位 D 自身则是编号存在、规格缺失。'
    lab.querySelector('.join-explanation').textContent = explanation + (nullSafeFull
      ? ' PostgreSQL 18 在此 FULL JOIN 中还需要一个可做哈希或归并连接的等值条件。下面的 SQL 同时比较两边是否为空，再用 IS NOT DISTINCT FROM 核对具体规格。' : '')
    lab.querySelector('pre code').textContent =
      `WITH q(ticket_no, sku_id) AS (VALUES (11, 101), (12, 101), (13, 102), (14, NULL::integer)),\n` +
      `     b(bin_code, sku_id) AS (VALUES ('A', 101), ('B', 101), ('C', 103), ('D', NULL::integer))\n` +
      `SELECT q.ticket_no, b.bin_code\nFROM q ${kind} JOIN b${condition}\nORDER BY q.ticket_no NULLS LAST, b.bin_code NULLS LAST;`
  }
  lab.addEventListener('change', draw)
  draw()
  lab.querySelector('.join-controls').hidden = false
}
