import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import { setTimeout as delay } from 'node:timers/promises';

const { Client } = createRequire(new URL('../app/package.json', import.meta.url))('pg');
const [early, ddl, late, observer] = ['early', 'ddl', 'late', 'observer'].map(
  name => new Client({ application_name: 'course27_' + name })
);
const clients = [early, ddl, late, observer];

// Wait until PostgreSQL reports the expected edge before starting the next command.
async function waitForBlocker(waiter, blocker) {
  for (let poll = 0; poll < 100; poll++) {
    const { rows } = await observer.query(
      'SELECT $2::int = ANY(pg_blocking_pids($1::int)) AS waiting',
      [waiter.processID, blocker.processID]
    );
    if (rows[0].waiting) return;
    await delay(20);
  }
  throw new Error('The expected lock queue did not form');
}

try {
  await Promise.all(clients.map(client => client.connect()));
  await early.query('BEGIN');
  await early.query('SELECT id FROM course_release.orders WHERE id=1');

  await ddl.query('BEGIN');
  await ddl.query("SET LOCAL lock_timeout='6s'");
  const ddlResult = ddl.query('ALTER TABLE course_release.orders ADD COLUMN queue_demo_note text')
    .then(() => 'completed', error => error.code);
  await waitForBlocker(ddl, early);

  await late.query("SET statement_timeout='12s'");
  const lateResult = late.query('SELECT id FROM course_release.orders WHERE id=1')
    .then(result => result.rowCount, error => error.code);
  await waitForBlocker(late, ddl);
  const { rows } = await observer.query(`
    SELECT a.application_name, l.mode, l.granted
    FROM pg_locks l JOIN pg_stat_activity a USING (pid)
    WHERE l.relation='course_release.orders'::regclass AND l.pid=ANY($1::int[])
    ORDER BY a.application_name`, [[early.processID, ddl.processID, late.processID]]);
  console.table(rows);
  const state = await ddlResult;
  assert.equal(state, '55P03');
  await ddl.query('ROLLBACK');
  const count = await lateResult;
  assert.equal(count, 1);
  console.log('DDL SQLSTATE', state, 'late reader rows', count, 'early transaction still open');
  await early.query('ROLLBACK');
} finally {
  await Promise.allSettled(clients.map(client => client.end()));
}
