// Run after installing the course app dependencies.
import http from 'node:http';
import { createRequire } from 'node:module';
import { performance } from 'node:perf_hooks';
const { Pool } = createRequire(new URL('../app/package.json', import.meta.url))('pg');
const pool = new Pool({ max: 4, application_name: 'course_list_probe' });
const sql = `SELECT id,created_at,total_cents FROM course_perf.orders
 WHERE customer_id=$1 ORDER BY created_at DESC,id DESC LIMIT 20`;
const server = http.createServer(async (req, res) => {
  const start = performance.now();
  let conn;
  try {
    conn = await pool.connect();
    const acquired = performance.now();
    const rows = (await conn.query(sql, [req.url === '/hot' ? 1 : 42])).rows;
    const returned = performance.now();
    const body = JSON.stringify(rows);
    res.setHeader('x-wait', (acquired-start).toFixed(3));
    res.setHeader('x-query', (returned-acquired).toFixed(3));
    res.setHeader('x-encode', (performance.now()-returned).toFixed(3));
    res.end(body);
  } catch (e) {
    res.statusCode = 500;
    res.end(e.message);
  } finally {
    conn?.release();
  }
});
await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
const url = 'http://127.0.0.1:' + server.address().port;
const samples = [];
let errors = 0;
async function worker(i, count, measure) {
  for (let j=0; j<count; j++) {
    const start = performance.now();
    const r = await fetch(url + ((i+j)%2 ? '/hot' : '/regular'));
    const body = await r.text();
    if (!r.ok) throw new Error(body);
    if (measure) samples.push({ http: performance.now()-start, wait: +r.headers.get('x-wait'),
      query: +r.headers.get('x-query'), encode: +r.headers.get('x-encode') });
  }
}
try {
  await Promise.all(Array.from({ length: 8 }, (_, i) => worker(i, 2, false)));
  const start = performance.now();
  await Promise.all(Array.from({ length: 8 }, async (_, i) => {
    for (let j=0; j<30; j++) {
      try { await worker(i+j, 1, true); }
      catch (e) { errors++; if (errors===1) console.error(e.message); }
    }
  }));
  console.log({ requests: 240, errors, successful_requests_per_s:
    +(samples.length*1000/(performance.now()-start)).toFixed(1), sql_per_success: 1 });
  for (const key of ['http','wait','query','encode']) {
    const ms = samples.map(s => s[key]).sort((a,b) => a-b);
    if (ms.length) console.log(key, 'p95/p99 ms', ...[.95,.99].map(
      p => ms[Math.ceil(ms.length*p)-1].toFixed(2)));
  }
  if (errors) process.exitCode=1;
} finally {
  await new Promise(resolve => server.close(resolve));
  await pool.end();
}
