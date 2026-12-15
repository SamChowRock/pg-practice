import test, { before, after } from 'node:test'
import assert from 'node:assert/strict'
import { once } from 'node:events'
import { randomUUID } from 'node:crypto'
import { makePool, transaction } from './db.js'
import { makeServer } from './server.js'
import { deliverOne, consume } from './worker.js'

const url = process.env.TEST_DATABASE_URL
if (!url || new URL(url).pathname !== '/pg_course_test')
  throw Error('TEST_DATABASE_URL must point to pg_course_test')
const pool = makePool(url)
let server, base, customer, product, sku, scarce, other
const query = (sql, values) => pool.query(sql, values)
async function insert(sql, values) {
  return (await query(sql, values)).rows[0].id
}
async function call(path, body) {
  const res = await fetch(
    base + path,
    body === undefined
      ? {}
      : {
          method: 'POST',
          headers: { 'content-type': 'application/json' },
          body: JSON.stringify(body),
        },
  )
  return {
    status: res.status,
    data: await res.json(),
    queries: Number(res.headers.get('x-sql-count')),
  }
}
const order = (key, items = [{ sku_id: sku, quantity: 1 }]) =>
  call('/orders', { customer_id: customer, checkout_key: key, items })
const pay = (id, ref, event, status = 'succeeded', amount = '3500') =>
  call('/payments/events', {
    order_id: id,
    provider: 'local',
    provider_ref: ref,
    event_id: event,
    provider_status: status,
    amount_cents: amount,
  })
before(async () => {
  assert.equal((await query('SELECT current_database() AS db')).rows[0].db, 'pg_course_test')
  customer = await insert('INSERT INTO customers(display_name) VALUES ($1) RETURNING id', [
    'test-' + randomUUID(),
  ])
  product = await insert('INSERT INTO products(name) VALUES ($1) RETURNING id', ['fixture'])
  for (const qty of [120, 1, 5]) {
    const id = await insert(
      'INSERT INTO skus(product_id,sku_code,current_price_cents) VALUES ($1,$2,3500) RETURNING id',
      [product, randomUUID()],
    )
    await query('INSERT INTO inventory VALUES ($1,$2)', [id, qty])
    await query("INSERT INTO stock_movements(sku_id,delta,reason) VALUES ($1,$2,'opening')", [
      id,
      qty,
    ])
    if (qty === 1) scarce = id
    else if (qty === 5) other = id
    else sku = id
  }
  server = makeServer(pool)
  server.listen(0, '127.0.0.1')
  await once(server, 'listening')
  base = 'http://127.0.0.1:' + server.address().port
})
after(async () => {
  if (server) await new Promise((resolve) => server.close(resolve))
  try {
    if (!customer) return
    const ids = 'SELECT id FROM orders WHERE customer_id=$1'
    for (const tbl of ['processed_events', 'delivery_receipts']) {
      await query(
        'DELETE FROM ' +
          tbl +
          ' WHERE event_id IN (SELECT id FROM outbox_events WHERE order_id IN (' +
          ids +
          '))',
        [customer],
      )
    }
    for (const tbl of [
      'outbox_events',
      'payment_events',
      'payment_attempts',
      'stock_movements',
      'order_items',
    ]) {
      await query('DELETE FROM ' + tbl + ' WHERE order_id IN (' + ids + ')', [customer])
    }
    await query('DELETE FROM orders WHERE customer_id=$1', [customer])
    for (const tbl of ['stock_movements', 'inventory'])
      await query(
        'DELETE FROM ' + tbl + ' WHERE sku_id IN (SELECT id FROM skus WHERE product_id=$1)',
        [product],
      )
    await query('DELETE FROM skus WHERE product_id=$1', [product])
    await query('DELETE FROM products WHERE id=$1', [product])
    await query('DELETE FROM customers WHERE id=$1', [customer])
  } finally {
    await pool.end()
  }
})

test('empty page, validation, FK errors, retry after lost response', async () => {
  assert.deepEqual((await call('/orders?customer_id=' + customer)).data.orders, [])
  assert.equal((await call('/orders?customer_id=' + customer + '&sort=unknown')).status, 400)
  assert.equal(
    (
      await call('/orders', {
        customer_id: '9223372036854775807',
        checkout_key: 'bad-fk',
        items: [{ sku_id: sku, quantity: 1 }],
      })
    ).status,
    422,
  )
  const [a, b] = await Promise.all([order('retry'), order('retry')])
  assert.deepEqual([a.status, b.status].sort(), [200, 201])
  assert.equal(a.data.id, b.data.id)
  assert.equal((await order('retry', [{ sku_id: sku, quantity: 2 }])).status, 409)
  assert.equal((await call('/orders/' + a.data.id)).data.total_cents, '3500')
})
test('rollback across items and 20 checkouts for last unit', async () => {
  const stock = () =>
    query('SELECT available_qty FROM inventory WHERE sku_id=$1', [sku]).then(
      (r) => r.rows[0].available_qty,
    )
  const initial = await stock()
  assert.equal(
    (
      await order('short', [
        { sku_id: sku, quantity: 1 },
        { sku_id: scarce, quantity: 2 },
      ])
    ).status,
    409,
  )
  assert.equal(await stock(), initial)
  const all = await Promise.all(
    Array.from({ length: 20 }, (_, i) => order('last' + i, [{ sku_id: scarce, quantity: 1 }])),
  )
  assert.equal(all.filter((r) => r.status === 201).length, 1)
  assert.equal(all.filter((r) => r.status === 409).length, 19)
  assert.deepEqual(
    (
      await query(
        "SELECT available_qty,(SELECT count(*)::int FROM stock_movements WHERE sku_id=$1 AND reason='reserve') AS reserves FROM inventory WHERE sku_id=$1",
        [scarce],
      )
    ).rows[0],
    { available_qty: 0, reserves: 1 },
  )
  assert.equal(
    (await query("SELECT id FROM orders WHERE customer_id=$1 AND checkout_key='short'", [customer]))
      .rowCount,
    0,
  )
  assert.equal(pool.totalCount, pool.idleCount)
})
test('same payment, duplicate charge, late failure and consumer crash', async () => {
  const {
    data: { id },
  } = await order('events')
  const ref = randomUUID(),
    event = randomUUID()
  for (let i = 0; i < 3; i++) assert.equal((await pay(id, ref, event)).status, 200)
  await pay(id, ref, randomUUID())
  await pay(id, ref, randomUUID(), 'failed')
  await pay(id, randomUUID(), randomUUID())
  const { rows } = await query(
    'SELECT provider_status, applied_at IS NOT NULL AS applied FROM payment_attempts WHERE order_id=$1 ORDER BY id',
    [id],
  )
  assert.deepEqual(rows, [
    { provider_status: 'succeeded', applied: true },
    { provider_status: 'succeeded', applied: false },
  ])
  assert.equal(
    (await query('SELECT event_id FROM payment_events WHERE order_id=$1', [id])).rowCount,
    4,
  )
  assert.equal((await pay(id, ref, event, 'pending')).status, 409)
  await assert.rejects(
    deliverOne(pool, {
      orderId: id,
      afterConsume: () => {
        throw Error('simulated crash')
      },
    }),
    /simulated crash/,
  )
  assert.equal(await deliverOne(pool, { orderId: id }), false)
  await query("UPDATE outbox_events SET lease_until=now()-interval '1 second' WHERE order_id=$1", [
    id,
  ])
  assert.equal(await deliverOne(pool, { orderId: id }), true)
  const out = (await query('SELECT * FROM outbox_events WHERE order_id=$1', [id])).rows
  assert.equal(out.length, 1)
  assert.equal(out[0].attempts, 2)
  assert.ok(out[0].sent_at)
  assert.equal(
    (await query('SELECT * FROM delivery_receipts WHERE event_id=$1', [out[0].id])).rowCount,
    1,
  )
  assert.equal(await consume(pool, out[0], 'audit'), true)
})
// Each order in this scenario receives exactly one successful provider event.
async function assertUnappliedCharge(id, ref, event, amount) {
  const charge = {
    provider: 'local',
    provider_ref: ref,
    provider_status: 'succeeded',
    amount_cents: amount,
  }
  const events = await query(
    'SELECT provider, provider_ref, provider_status, amount_cents, event_id FROM payment_events WHERE order_id=$1',
    [id],
  )
  assert.deepEqual(events.rows, [{ ...charge, event_id: event }])
  const attempts = await query(
    'SELECT provider, provider_ref, provider_status, amount_cents, applied_at FROM payment_attempts WHERE order_id=$1',
    [id],
  )
  assert.deepEqual(attempts.rows, [{ ...charge, applied_at: null }])
  const notices = await query(
    "SELECT id FROM outbox_events WHERE order_id=$1 AND kind='order.paid'",
    [id],
  )
  assert.equal(notices.rowCount, 0)
}

test('payment competing with cancel, both sequential outcomes and mismatched amount', async () => {
  for (const mode of ['race', 'cancel-first', 'pay-first']) {
    const {
      data: { id },
    } = await order(mode)
    const cancel = () => call('/orders/' + id + '/cancel', {})
    const ref = randomUUID()
    const event = randomUUID()
    const payment = () => pay(id, ref, event)
    let response
    if (mode === 'race') {
      const [, paymentResult] = await Promise.all([cancel(), payment()])
      response = paymentResult
    } else if (mode === 'cancel-first') {
      await cancel()
      response = await payment()
    } else {
      response = await payment()
      await cancel()
    }
    await cancel()
    const { data } = await call('/orders/' + id)
    const paid = data.status === 'paid'
    assert.ok(paid || data.status === 'cancelled')
    if (mode !== 'race') assert.equal(paid, mode === 'pay-first')
    const { rows } = await query(
      "SELECT (SELECT count(*)::int FROM stock_movements WHERE order_id=$1 AND reason='release' AND delta=1) AS releases, (SELECT count(*)::int FROM payment_attempts WHERE order_id=$1 AND applied_at IS NOT NULL) AS applied",
      [id],
    )
    assert.deepEqual(rows[0], { releases: paid ? 0 : 1, applied: paid ? 1 : 0 })
    assert.equal(response.status, 200)
    assert.equal(response.data.result, paid ? 'applied' : 'requires_reconciliation')
    if (!paid) await assertUnappliedCharge(id, ref, event, '3500')
  }
  const {
    data: { id },
  } = await order('amount')
  const ref = randomUUID()
  const event = randomUUID()
  const response = await pay(id, ref, event, 'succeeded', '3499')
  assert.equal(response.status, 200)
  assert.equal(response.data.result, 'requires_reconciliation')
  assert.equal((await call('/orders/' + id)).data.status, 'pending_payment')
  await assertUnappliedCharge(id, ref, event, '3499')
})
test('timestamp ties and page size preserve boundaries and bounded query counts', async () => {
  const ids = []
  for (let i = 0; i < 52; i++) ids.push((await order('page' + i)).data.id)
  await query(
    "UPDATE orders SET created_at='2088-01-02 03:04:05.123451+00' WHERE id=ANY($1::bigint[])",
    [ids],
  )
  await query("UPDATE orders SET created_at='2088-01-02 03:04:05.123452+00' WHERE id=$1", [ids[0]])
  const path = '/orders?customer_id=' + customer
  const a = await call(path + '&limit=5'),
    b = await call(path + '&limit=50')
  assert.equal(a.queries, 4)
  assert.equal(a.queries, b.queries)
  assert.equal(b.data.orders.length, 50)
  assert.equal(b.data.orders[0].id, ids[0])
  const c = await call(path + '&limit=5&cursor=' + encodeURIComponent(b.data.next_cursor))
  assert.deepEqual(
    [...b.data.orders, ...c.data.orders.slice(0, 2)].map((o) => o.id),
    [ids[0], ...ids.slice(1).reverse()],
  )
  assert.equal((await call(path + '&sort=oldest&cursor=' + b.data.next_cursor)).status, 400)
})

test('two sessions: snapshots, write skew and serializable retry signal', async () => {
  const a = await pool.connect(),
    b = await pool.connect()
  const table = 'duty_' + randomUUID().replaceAll('-', '')
  try {
    await a.query('CREATE TABLE ' + table + ' (id integer PRIMARY KEY,on_call boolean NOT NULL)')
    await a.query('INSERT INTO ' + table + ' VALUES (1,true),(2,true)')
    const read = 'SELECT count(*)::int AS n FROM ' + table + ' WHERE on_call'
    for (const isolation of ['READ COMMITTED', 'REPEATABLE READ']) {
      await a.query('BEGIN ISOLATION LEVEL ' + isolation)
      assert.equal((await a.query(read)).rows[0].n, 2)
      await b.query('UPDATE ' + table + ' SET on_call=false WHERE id=2')
      assert.equal((await a.query(read)).rows[0].n, isolation === 'READ COMMITTED' ? 1 : 2)
      await a.query('COMMIT')
      await b.query('UPDATE ' + table + ' SET on_call=true')
    }
    for (const isolation of ['REPEATABLE READ', 'SERIALIZABLE']) {
      for (const conn of [a, b]) {
        await conn.query('BEGIN ISOLATION LEVEL ' + isolation)
        assert.equal((await conn.query(read)).rows[0].n, 2)
      }
      await a.query('UPDATE ' + table + ' SET on_call=false WHERE id=1')
      await b.query('UPDATE ' + table + ' SET on_call=false WHERE id=2')
      await a.query('COMMIT')
      if (isolation === 'SERIALIZABLE') await assert.rejects(b.query('COMMIT'), { code: '40001' })
      else await b.query('COMMIT')
      assert.equal((await a.query(read)).rows[0].n, isolation === 'SERIALIZABLE' ? 1 : 0)
      await a.query('UPDATE ' + table + ' SET on_call=true')
    }
  } finally {
    try {
      await a.query('ROLLBACK')
      await b.query('ROLLBACK')
      await a.query('DROP TABLE IF EXISTS ' + table)
    } finally {
      a.release()
      b.release()
    }
  }
})
test('pool wait and reverse row locks yield distinct signals', async () => {
  const small = makePool(url, { max: 1 })
  const held = await small.connect()
  const waiting = small.connect()
  assert.equal(small.waitingCount, 1)
  held.release()
  ;(await waiting).release()
  await small.end()

  const a = await pool.connect(),
    b = await pool.connect()
  const lock = (c, id) => c.query('SELECT sku_id FROM inventory WHERE sku_id=$1 FOR UPDATE', [id])
  try {
    for (const c of [a, b]) await c.query('BEGIN')
    await lock(a, sku)
    await lock(b, scarce)
    const outcome = await Promise.allSettled([lock(a, scarce), lock(b, sku)])
    assert.equal(outcome.filter((x) => x.status === 'fulfilled').length, 1)
    assert.equal(outcome.find((x) => x.status === 'rejected').reason.code, '40P01')
  } finally {
    try {
      await a.query('ROLLBACK')
      await b.query('ROLLBACK')
    } finally {
      a.release()
      b.release()
    }
  }
})
test('int8 and numeric survive JSON round trip', async () => {
  const {
    rows: [r],
  } = await query('SELECT 9007199254740993::bigint AS id, 9007199254740993.01::numeric AS amount')
  assert.deepEqual(JSON.parse(JSON.stringify(r)), {
    id: '9007199254740993',
    amount: '9007199254740993.01',
  })
})

test('keyset cursor carries a full-width int8 ID across a timestamp tie', async () => {
  // Derive two neighboring high IDs from a fixture key so independent runs can coexist.
  const lower = (9007199254740993n + 2n * BigInt(customer)).toString()
  const higher = (BigInt(lower) + 1n).toString()
  await transaction(pool, async (run) => {
    for (const id of [lower, higher]) {
      await run(
        "INSERT INTO orders(id,customer_id,checkout_key,request_hash,total_cents,created_at) VALUES ($1::bigint,$2,$1::bigint::text,'fixture',3500,'2099-03-01T10:00:00.123456Z')",
        [id, customer],
      )
      await run('INSERT INTO order_items VALUES ($1,$2,1,3500)', [id, sku])
      await run('UPDATE inventory SET available_qty=available_qty-1 WHERE sku_id=$1', [sku])
      await run(
        "INSERT INTO stock_movements(order_id,sku_id,reason,delta) VALUES($1,$2,'reserve',-1)",
        [id, sku],
      )
    }
  })
  const path = '/orders?customer_id=' + customer + '&limit=1'
  const first = await call(path)
  assert.equal(first.data.orders[0].id, higher)
  const second = await call(path + '&cursor=' + first.data.next_cursor)
  assert.equal(second.data.orders[0].id, lower)
})

test('split and merged SKU quantities share one checkout and honor int4 bounds', async () => {
  const split = [
    { sku_id: other, quantity: 2 },
    { sku_id: sku, quantity: 1 },
    { sku_id: sku, quantity: 2 },
  ]
  const merged = [
    { sku_id: sku, quantity: 3 },
    { sku_id: other, quantity: 2 },
  ]
  const stock = async () => (await query(
    'SELECT available_qty FROM inventory WHERE sku_id=ANY($1::bigint[]) ORDER BY sku_id', [[sku, other]],
  )).rows.map(row => row.available_qty)
  const before = await stock()
  const first = await order('split', split)
  assert.equal(first.status, 201)
  const replay = await order('split', merged)
  assert.equal(replay.status, 200)
  assert.deepEqual(replay.data, first.data)
  assert.deepEqual(await stock(), [before[0]-3, before[1]-2])
  const concurrent = await Promise.all([order('split-race', split), order('split-race', merged)])
  assert.deepEqual(concurrent.map(result => result.status).sort(), [200, 201])
  assert.equal(concurrent[0].data.id, concurrent[1].data.id)
  const { data } = await call('/orders/' + first.data.id)
  assert.equal(data.total_cents, '17500')
  assert.deepEqual(data.items.map(item => [item.sku_id, item.quantity]), [[sku, 3], [other, 2]])
  const { rows } = await query(
    "SELECT sku_id, delta FROM stock_movements WHERE order_id=$1 AND reason='reserve' ORDER BY sku_id",
    [data.id],
  )
  assert.deepEqual(rows, [{sku_id:sku,delta:-3}, {sku_id:other,delta:-2}])
  assert.equal((await order('split', [...merged, {sku_id:sku,quantity:1}])).status, 409)
  const max = 2147483647
  assert.equal((await order('max', [{sku_id:sku,quantity:max-1}, {sku_id:sku,quantity:1}])).status, 409)
  const overflow = await order('overflow', [{sku_id:sku,quantity:max}, {sku_id:sku,quantity:1}])
  assert.equal(overflow.status, 400)
  assert.equal((await query("SELECT 1 FROM orders WHERE customer_id=$1 AND checkout_key IN ('max','overflow')",[customer])).rowCount, 0)
})
