import { createRequire } from 'node:module';
const { Client } = createRequire(new URL('../app/package.json', import.meta.url))('pg');
const reader=new Client({application_name:'course30_snapshot'});
const writer=new Client({application_name:'course30_maintenance'});
writer.on('notice', n=> {
  const line=n.message.split('\n').find(line => line.startsWith('tuples:'));
  if (line) console.log(line);
});
try {
  await Promise.all([reader.connect(),writer.connect()]);
  await writer.query('CREATE SCHEMA IF NOT EXISTS course_release');
  await writer.query('DROP TABLE IF EXISTS course_release.version_demo');
  await writer.query('CREATE TABLE course_release.version_demo(id int PRIMARY KEY,cents int)');
  await writer.query('INSERT INTO course_release.version_demo SELECT n,100 FROM generate_series(1,2000) n');
  await reader.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
  const total=async client=>(await client.query('SELECT sum(cents) AS sum FROM course_release.version_demo')).rows[0].sum;
  console.log('initial snapshot',await total(reader));
  await writer.query('UPDATE course_release.version_demo SET cents=101');
  console.log('latest committed',await total(writer),'old snapshot',await total(reader));
  await writer.query('VACUUM (VERBOSE, ANALYZE) course_release.version_demo');
  await reader.query('COMMIT');
  await writer.query('VACUUM (VERBOSE, ANALYZE) course_release.version_demo');
} finally {
  await reader.end();
  try { await writer.query('DROP TABLE IF EXISTS course_release.version_demo'); }
  finally { await writer.end(); }
}
