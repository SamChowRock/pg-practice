import assert from 'node:assert/strict'
import { makePool } from '../app/db.js'
import { deliverOne } from '../app/worker.js'

const input = process.env.TEST_DATABASE_URL
if (!input || new URL(input).pathname !== '/pg_course_test') {
  throw Error('请先在项目根目录执行 source scripts/env.sh，连接 pg_course_test')
}
const url = new URL(input)
url.searchParams.set('options', '-c search_path=pg_temp,pg_catalog')
const pool = makePool(url.toString(), { max: 1 })
const orderId = '70001'

// 生产者只为本次模拟留下一个待发事件。投递代码只能访问当前会话的临时表。
async function seed() {
  assert.equal((await pool.query('SELECT current_database() AS db')).rows[0].db, 'pg_course_test')
  for (const table of ['outbox_events', 'processed_events', 'delivery_receipts']) {
    await pool.query(`CREATE TEMP TABLE ${table} (LIKE public.${table} INCLUDING ALL)`)
  }
  await pool.query(
    "INSERT INTO pg_temp.outbox_events(order_id,kind,payload) VALUES($1,'order.paid',$2)",
    [orderId, JSON.stringify({ order_id: orderId, amount_cents: '3500' })],
  )
}

async function inspect(stage) {
  const { rows: [event] } = await pool.query(`
    SELECT e.attempts, e.lease_token, e.sent_at IS NOT NULL AS confirmed,
           (SELECT count(*)::int FROM pg_temp.processed_events
            WHERE consumer='inbox' AND event_id=e.id) AS marks,
           (SELECT count(*)::int FROM pg_temp.delivery_receipts
            WHERE consumer='inbox' AND event_id=e.id) AS receipts
    FROM pg_temp.outbox_events e WHERE e.order_id=$1`, [orderId])
  console.log(stage, '领取', event.attempts, '去重记录', event.marks,
    '收件记录', event.receipts, '已确认', event.confirmed)
  return event
}

// 暂停点位于消费者提交后，此时这次投递没有占用数据库连接。
function startDelivery() {
  const reached = Promise.withResolvers()
  const resume = Promise.withResolvers()
  const result = deliverOne(pool, { orderId, afterConsume: async () => {
    reached.resolve()
    await resume.promise
  } })
  const paused = Promise.race([reached.promise, result.then(() => {
    throw Error('投递提前结束，未到达消费者提交后的暂停点')
  })])
  return { paused, resume: resume.resolve, result }
}

let a, b
try {
  await seed()
  await inspect('任务就绪')
  a = startDelivery()
  await a.paused
  const first = await inspect('A 已投递')
  assert.ok(first.lease_token)
  await pool.query(
    "UPDATE pg_temp.outbox_events SET lease_until=now()-interval '1 second' WHERE order_id=$1",
    [orderId],
  )
  b = startDelivery()
  await b.paused
  const second = await inspect('B 已重领并投递')
  assert.ok(second.lease_token)
  assert.notEqual(first.lease_token, second.lease_token)
  a.resume()
  assert.equal(await a.result, false)
  const stale = await inspect('A 确认零行')
  assert.equal(stale.lease_token, second.lease_token)
  assert.equal(stale.confirmed, false)
  b.resume()
  assert.equal(await b.result, true)
  const done = await inspect('B 确认一行')
  assert.equal(done.lease_token, null)
  assert.equal(done.confirmed, true)
  assert.deepEqual([done.attempts, done.marks, done.receipts], [2, 1, 1])
} finally {
  a?.resume()
  b?.resume()
  await Promise.allSettled([a?.result, b?.result])
  await pool.end()
}
