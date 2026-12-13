import pg from 'pg'
import { setTimeout as sleep } from 'node:timers/promises'

export function makePool(connectionString = process.env.DATABASE_URL, { max = 8 } = {}) {
  const pool = new pg.Pool({
    connectionString,
    max,
    connectionTimeoutMillis: 3000,
    application_name: 'pg-course-orders',
    statement_timeout: 8000,
    lock_timeout: 3000,
  })
  pool.on('error', (error) => console.error('idle connection', error.message))
  return pool
}
export class HttpError extends Error {
  constructor(status, message, options) {
    super(message, options)
    this.status = status
  }
}
export async function transaction(pool, work, { readOnly = false, metrics } = {}) {
  for (let attempt = 1; ; attempt++) {
    const start = performance.now()
    let client
    try {
      client = await pool.connect()
    } catch (error) {
      throw new HttpError(503, 'database connection unavailable', { cause: error })
    } finally {
      if (metrics) metrics.acquireMs += performance.now() - start
    }
    const run = async (sql, params) => {
      const tick = performance.now()
      if (metrics) metrics.count++
      try {
        return await client.query(sql, params)
      } finally {
        if (metrics) metrics.sqlMs += performance.now() - tick
      }
    }
    let broken = false
    try {
      await run(readOnly ? 'BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY' : 'BEGIN')
      const result = await work(run)
      await run('COMMIT')
      return result
    } catch (error) {
      try {
        await run('ROLLBACK')
      } catch {
        broken = true
      }
      if (attempt >= 3 || !['40001', '40P01'].includes(error.code)) throw error
    } finally {
      client.release(broken)
    }
    await sleep(10 * 2 ** attempt + Math.random() * 20)
  }
}
