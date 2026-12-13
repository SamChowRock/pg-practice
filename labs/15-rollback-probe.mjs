import assert from 'node:assert/strict'
import { HttpError, makePool, transaction } from '../app/db.js'

const mode = process.argv[2]
if (!['autocommit', 'atomic'].includes(mode)) {
  throw Error('用法：node labs/15-rollback-probe.mjs autocommit 或 atomic')
}
const url = process.env.TEST_DATABASE_URL
if (!url || new URL(url).pathname !== '/pg_course_test') {
  throw Error('请在项目根目录先执行 source scripts/env.sh，连接 pg_course_test')
}

// 独占一个单连接池，两个提交模式都使用本会话的临时库存表。
const pool = makePool(url, { max: 1 })
const query = (sql, values) => pool.query(sql, values)
async function reserveBoth(run) {
  for (const [sku, quantity] of [[101, 1], [103, 2]]) {
    const held = await run(
      'UPDATE pg_temp.course18_stock SET qty=qty-$2 WHERE sku=$1 AND qty >= $2',
      [sku, quantity],
    )
    if (held.rowCount === 0) throw new HttpError(409, 'stock unavailable')
  }
}

try {
  assert.equal((await query('SELECT current_database() AS db')).rows[0].db, 'pg_course_test')
  await query('CREATE TEMP TABLE course18_stock (sku integer PRIMARY KEY, qty integer NOT NULL)')
  await query('INSERT INTO pg_temp.course18_stock VALUES (101,1),(103,1)')
  const attempt = mode === 'atomic' ? transaction(pool, reserveBoth) : reserveBoth(query)
  await assert.rejects(attempt, { status: 409, message: 'stock unavailable' })
  const { rows: [first] } = await query('SELECT qty FROM pg_temp.course18_stock WHERE sku=101')
  console.log(mode, '业务拒绝 409，第一项余量', first.qty)
  assert.equal(first.qty, 1, '第二项缺货，第一项也应保留原库存')
} finally {
  await pool.end()
}
