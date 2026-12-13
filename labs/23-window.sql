\set ON_ERROR_STOP on
CREATE EXTENSION IF NOT EXISTS pg_stat_statements;
CREATE TEMP VIEW course_list_stats AS
SELECT dbid,userid,queryid,toplevel,calls,total_exec_time,stats_since FROM pg_stat_statements
WHERE dbid=(SELECT oid FROM pg_database WHERE datname=current_database())
  AND userid=(SELECT oid FROM pg_roles WHERE rolname=current_user)
  AND toplevel AND query LIKE 'SELECT id,created_at,total_cents FROM course_perf.orders%'
  AND query ILIKE '%customer_id=$1%';
CREATE TEMP TABLE before_stats AS TABLE course_list_stats;
\! node labs/23-http.mjs
\if :SHELL_ERROR
  \echo 'HTTP measurement failed'
  DO $$ BEGIN RAISE EXCEPTION 'HTTP measurement failed'; END $$;
\endif
SELECT s.queryid,s.calls-coalesce(b.calls,0) AS calls_in_window,
 round((s.total_exec_time-coalesce(b.total_exec_time,0))::numeric,2) AS server_ms
FROM course_list_stats s LEFT JOIN before_stats b USING(dbid,userid,queryid,toplevel)
WHERE b.stats_since IS NULL OR b.stats_since=s.stats_since;
