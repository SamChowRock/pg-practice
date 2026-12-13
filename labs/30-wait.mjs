// Three independent PostgreSQL sessions, one lock, no time-based guess about order.
import { createRequire } from 'node:module';
const { Client } = createRequire(new URL('../app/package.json', import.meta.url))('pg');
const [a,b,observer] = ['A','B','observer'].map(name => new Client({application_name:'course30_'+name}));
try {
  await Promise.all([a.connect(),b.connect(),observer.connect()]);
  await a.query('BEGIN');
  await a.query('SELECT id FROM course_release.orders WHERE id=1 FOR UPDATE');
  await b.query('BEGIN');
  await b.query("SET LOCAL lock_timeout='8s'");
  const waiter = b.query('UPDATE course_release.orders SET total_cents=total_cents+1 WHERE id=1')
    .then(r=>({rows:r.rowCount}), e=>({failure:e.message}));
  let seen = false;
  for (let i=0; i<200; i++) {
    const { rows } = await observer.query(`SELECT application_name,state,wait_event_type,wait_event,
      pg_blocking_pids(pid) AS blockers FROM pg_stat_activity WHERE pid=$1`,[b.processID]);
    if (rows[0]?.blockers.includes(a.processID)) {
      console.log('owner PID',a.processID,rows[0]);
      seen=true;
      break;
    }
    await new Promise(resolve=>setTimeout(resolve,20));
  }
  await a.query('ROLLBACK');
  const result=await waiter;
  if (!seen || result.rows!==1) throw new Error('Unexpected wait or update: '+JSON.stringify(result));
  console.log('after release', result);
  await b.query('ROLLBACK');
} finally {
  await Promise.allSettled([a.end(),b.end(),observer.end()]);
}
