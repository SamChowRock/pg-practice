import { createServer } from 'node:http'
import { pathToFileURL } from 'node:url'
import { makePool, transaction, HttpError } from './db.js'
import { integer, create, list, detail, cancel, payment } from './orders.js'

async function body(req) {
  const chunks = []
  let size = 0
  for await (const chunk of req.iterator({ destroyOnReturn: false })) {
    size += chunk.length
    if (size > 65536) {
      req.resume()
      throw new HttpError(413, 'body exceeds 64 KiB')
    }
    chunks.push(chunk)
  }
  try {
    const value = JSON.parse(Buffer.concat(chunks).toString())
    if (!value || typeof value !== 'object' || Array.isArray(value)) throw Error()
    return value
  } catch {
    throw new HttpError(400, 'expected JSON object')
  }
}
export function makeServer(pool) {
  return createServer(async (req, res) => {
    const metrics = { count: 0, acquireMs: 0, sqlMs: 0 }
    const tx = (fn, readOnly = false) => transaction(pool, fn, { readOnly, metrics })
    let status = 200,
      data
    try {
      const url = new URL(req.url, 'http://localhost')
      const m = url.pathname.match(/^\/orders\/(\d+)(\/cancel)?$/)
      if (req.method === 'POST' && url.pathname === '/orders') {
        const input = await body(req)
        ;({ status, data } = await tx((run) => create(run, input)))
      } else if (req.method === 'GET' && url.pathname === '/orders')
        data = await tx((run) => list(run, url.searchParams), true)
      else if (req.method === 'GET' && m && !m[2])
        data = await tx((run) => detail(run, integer(m[1])), true)
      else if (req.method === 'POST' && m?.[2]) data = await tx((run) => cancel(run, integer(m[1])))
      else if (req.method === 'POST' && url.pathname === '/payments/events') {
        const input = await body(req)
        data = await tx((run) => payment(run, input))
      } else throw new HttpError(404, 'route missing')
    } catch (e) {
      status =
        e.status ??
        {
          23503: 422,
          23505: 409,
          23514: 422,
          22008: 400,
          22003: 422,
          40001: 503,
          '40P01': 503,
          '55P03': 503,
          57014: 503,
        }[e.code] ??
        500
      if (status === 500) console.error(e)
      data = {
        error: e.status
          ? e.message
          : status === 500
            ? 'internal error'
            : 'database rejected operation',
        sqlstate: e.code,
      }
    }
    res.writeHead(status, {
      'content-type': 'application/json; charset=utf-8',
      'x-sql-count': metrics.count,
      'server-timing': `pool;dur=${metrics.acquireMs.toFixed(2)}, sql;dur=${metrics.sqlMs.toFixed(2)}`,
    })
    res.end(JSON.stringify(data))
  })
}
if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const pool = makePool(),
    server = makeServer(pool),
    port = Number(process.env.PORT ?? 3000)
  server.listen(port, '127.0.0.1', () => console.log('http://127.0.0.1:' + port))
  for (const sig of ['SIGTERM', 'SIGINT']) process.once(sig, () => server.close(() => pool.end()))
}
