import { createHash } from 'node:crypto'
import { HttpError } from './db.js'
const fail = (status, message) => {
  throw new HttpError(status, message)
}
export function integer(value, allowZero = false) {
  if (typeof value !== 'string' && !Number.isSafeInteger(value)) fail(400, 'invalid integer')
  const s = String(value)
  if (
    s.length > 19 ||
    !/^(0|[1-9][0-9]*)$/.test(s) ||
    (!allowZero && s === '0') ||
    BigInt(s) > 9223372036854775807n
  )
    fail(400, 'integer out of range')
  return s
}
const label = (value) => {
  if (typeof value !== 'string' || !value.trim() || value.length > 128 || value.includes('\0'))
    fail(400, 'invalid text key')
  return value
}
const stamp = 'to_char(created_at AT TIME ZONE \'UTC\',\'YYYY-MM-DD"T"HH24:MI:SS.US"Z"\')'
const fields = 'id,customer_id,status,total_cents,' + stamp + ' AS created_at'
const lines = async (run, ids) =>
  (
    await run(
      'SELECT order_id,sku_id,quantity,unit_price_cents FROM order_items WHERE order_id=ANY($1::bigint[]) ORDER BY order_id,sku_id',
      [ids],
    )
  ).rows
export async function detail(run, id) {
  const {
    rows: [row],
  } = await run('SELECT ' + fields + ' FROM orders WHERE id=$1', [id])
  if (!row) fail(404, 'order missing')
  row.items = await lines(run, [id])
  return row
}
export async function list(run, params) {
  const customer = integer(params.get('customer_id'))
  const sort = params.get('sort') ?? 'newest'
  const config = new Map([
    ['newest', ['DESC', '<']],
    ['oldest', ['ASC', '>']],
  ]).get(sort)
  if (!config) fail(400, 'invalid sort')
  const [direction, op] = config
  const limit = Number(integer(params.get('limit') ?? '10'))
  if (limit > 50) fail(400, 'limit exceeds 50')
  const args = [customer, limit + 1]
  let boundary = ''
  if (params.has('cursor')) {
    try {
      const [c, s, t, id] = JSON.parse(Buffer.from(params.get('cursor'), 'base64url').toString())
      if (c !== customer || s !== sort || !/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{6}Z$/.test(t))
        throw Error()
      args.push(t, integer(id))
    } catch {
      fail(400, 'invalid cursor')
    }
    boundary = ' AND (created_at,id) ' + op + ' ($3::timestamptz,$4::bigint)'
  }
  const { rows } = await run(
    `SELECT ${fields} FROM orders
     WHERE customer_id=$1 ${boundary}
     ORDER BY orders.created_at ${direction}, id ${direction} LIMIT $2`,
    args,
  )
  const more = rows.length > limit
  if (more) rows.pop()
  const byId = new Map()
  for (const order of rows) {
    order.items = []
    byId.set(order.id, order)
  }
  if (rows.length) {
    for (const item of await lines(run, [...byId.keys()])) {
      byId.get(item.order_id).items.push(item)
    }
  }
  const last = rows.at(-1)
  const next_cursor = more
    ? Buffer.from(JSON.stringify([customer, sort, last.created_at, last.id])).toString('base64url')
    : null
  return { orders: rows, next_cursor }
}

export async function create(run, body) {
  const customer = integer(body.customer_id),
    key = label(body.checkout_key)
  if (!Array.isArray(body.items) || !body.items.length || body.items.length > 100)
    fail(400, 'expected 1–100 items')
  const quantities = new Map()
  for (const item of body.items) {
    if (!Number.isInteger(item?.quantity) || item.quantity < 1 || item.quantity > 2147483647)
      fail(400, 'invalid quantity')
    const sku = integer(item.sku_id)
    const total = (quantities.get(sku) ?? 0) + item.quantity
    if (total > 2147483647) fail(400, 'combined quantity exceeds integer range')
    quantities.set(sku, total)
  }
  const items = [...quantities]
    .map(([sku_id, quantity]) => ({ sku_id, quantity }))
    .sort((a, b) => a.sku_id.length - b.sku_id.length || a.sku_id.localeCompare(b.sku_id, 'en'))
  const hash = createHash('sha256').update(JSON.stringify(items)).digest('hex')
  const {
    rows: [inserted],
  } = await run(
    `INSERT INTO orders(customer_id,checkout_key,request_hash)
    VALUES($1,$2,$3) ON CONFLICT(customer_id,checkout_key) DO NOTHING RETURNING id`,
    [customer, key, hash],
  )
  if (!inserted) {
    const {
      rows: [existing],
    } = await run('SELECT id,request_hash FROM orders WHERE customer_id=$1 AND checkout_key=$2', [
      customer,
      key,
    ])
    if (existing.request_hash !== hash) fail(409, 'checkout key reused with different items')
    return { status: 200, data: { id: existing.id } }
  }
  const { id } = inserted
  for (const { sku_id, quantity } of items) {
    const held = await run(
      'UPDATE inventory SET available_qty=available_qty-$2 WHERE sku_id=$1 AND available_qty>=$2 RETURNING sku_id',
      [sku_id, quantity],
    )
    if (!held.rowCount) fail(409, 'stock unavailable')
    await run(
      `INSERT INTO order_items(order_id,sku_id,quantity,unit_price_cents)
      SELECT $1,id,$3,current_price_cents FROM skus WHERE id=$2`,
      [id, sku_id, quantity],
    )
    await run(
      "INSERT INTO stock_movements(order_id,sku_id,delta,reason) VALUES ($1,$2,$3,'reserve')",
      [id, sku_id, -quantity],
    )
  }
  await run(
    'UPDATE orders SET total_cents=(SELECT sum(unit_price_cents::numeric*quantity) FROM order_items WHERE order_id=$1) WHERE id=$1',
    [id],
  )
  return { status: 201, data: { id } }
}

async function lockOrder(run, id) {
  const {
    rows: [o],
  } = await run('SELECT id,status,total_cents FROM orders WHERE id=$1 FOR UPDATE', [id])
  if (!o) fail(404, 'order missing')
  return o
}
export async function cancel(run, id) {
  const o = await lockOrder(run, id)
  if (o.status === 'paid') fail(409, 'order already paid')
  if (o.status === 'cancelled') return o
  for (const { sku_id, quantity } of await lines(run, [id])) {
    await run('UPDATE inventory SET available_qty=available_qty+$2 WHERE sku_id=$1', [
      sku_id,
      quantity,
    ])
    await run(
      "INSERT INTO stock_movements(order_id,sku_id,delta,reason) VALUES ($1,$2,$3,'release')",
      [id, sku_id, quantity],
    )
  }
  await run("UPDATE orders SET status='cancelled' WHERE id=$1", [id])
  return { ...o, status: 'cancelled' }
}
export async function payment(run, body) {
  const id = integer(body.order_id),
    amount = integer(body.amount_cents, true)
  const provider = label(body.provider),
    ref = label(body.provider_ref),
    event = label(body.event_id),
    status = body.provider_status
  if (!['pending', 'failed', 'succeeded'].includes(status)) fail(400, 'invalid provider status')
  const o = await lockOrder(run, id)
  const ev = await run(
    `INSERT INTO payment_events(provider,event_id,order_id,provider_ref,provider_status,amount_cents)
    VALUES($1,$2,$3,$4,$5,$6) ON CONFLICT DO NOTHING`,
    [provider, event, id, ref, status, amount],
  )
  if (!ev.rowCount) {
    const same = await run(
      `SELECT 1 FROM payment_events WHERE provider=$1 AND event_id=$2 AND order_id=$3
      AND provider_ref=$4 AND provider_status=$5 AND amount_cents=$6`,
      [provider, event, id, ref, status, amount],
    )
    if (!same.rowCount) fail(409, 'event identity conflict')
    return { result: 'replayed' }
  }
  const {
    rows: [attempt],
  } = await run(
    `INSERT INTO payment_attempts(order_id,provider,provider_ref,provider_status,amount_cents)
    VALUES($1,$2,$3,$4,$5) ON CONFLICT(provider,provider_ref) DO UPDATE SET provider_status=CASE
      WHEN 'succeeded' IN (payment_attempts.provider_status,excluded.provider_status) THEN 'succeeded'
      WHEN 'failed' IN (payment_attempts.provider_status,excluded.provider_status) THEN 'failed' ELSE 'pending' END
    WHERE payment_attempts.order_id=excluded.order_id AND payment_attempts.amount_cents=excluded.amount_cents
    RETURNING id,applied_at`,
    [id, provider, ref, status, amount],
  )
  if (!attempt) return { result: 'conflicting_transaction_identity' }
  if (attempt.applied_at) return { result: 'already_applied' }
  if (status !== 'succeeded') return { result: 'recorded' }
  if (o.status !== 'pending_payment' || o.total_cents !== amount)
    return { result: 'requires_reconciliation' }
  await run('UPDATE payment_attempts SET applied_at=now() WHERE id=$1', [attempt.id])
  await run("UPDATE orders SET status='paid',paid_at=now() WHERE id=$1", [id])
  await run("INSERT INTO outbox_events(order_id,kind,payload) VALUES($1,'order.paid',$2)", [
    id,
    JSON.stringify({ order_id: id, amount_cents: amount }),
  ])
  return { result: 'applied' }
}
