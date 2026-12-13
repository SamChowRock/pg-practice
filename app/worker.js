import { randomUUID } from 'node:crypto'
import { pathToFileURL } from 'node:url'
import { makePool, transaction } from './db.js'

export async function consume(pool, event, consumer = 'inbox') {
  return transaction(pool, async (run) => {
    const mark = await run(
      'INSERT INTO processed_events(consumer,event_id) VALUES($1,$2) ON CONFLICT DO NOTHING',
      [consumer, event.id],
    )
    if (!mark.rowCount) return false
    await run('INSERT INTO delivery_receipts(consumer,event_id,message) VALUES ($1,$2,$3)', [
      consumer,
      event.id,
      `订单 ${event.payload.order_id} 已收款 ${event.payload.amount_cents} 分`,
    ])
    return true
  })
}
export async function deliverOne(pool, { orderId = null, afterConsume } = {}) {
  const token = randomUUID()
  const event = await transaction(
    pool,
    async (run) =>
      (
        await run(
          `WITH candidate AS (
    SELECT id FROM outbox_events WHERE sent_at IS NULL AND (lease_until IS NULL OR lease_until<=now())
      AND ($2::bigint IS NULL OR order_id=$2) ORDER BY id FOR UPDATE SKIP LOCKED LIMIT 1
    ) UPDATE outbox_events e SET lease_token=$1, lease_until=now()+interval '30 seconds',
      attempts=attempts+1 FROM candidate c WHERE e.id=c.id RETURNING e.*`,
          [token, orderId],
        )
      ).rows[0],
  )
  if (!event) return false
  await consume(pool, event)
  if (afterConsume) await afterConsume()
  const ack = await pool.query(
    'UPDATE outbox_events SET sent_at=now(),lease_token=NULL,lease_until=NULL WHERE id=$1 AND lease_token=$2',
    [event.id, token],
  )
  return ack.rowCount === 1
}
if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const pool = makePool()
  try {
    let count = 0
    while (await deliverOne(pool)) count++
    console.log('acknowledged', count)
  } finally {
    await pool.end()
  }
}
