SELECT pid,application_name,state,clock_timestamp()-xact_start AS xact_age,
       backend_xmin,wait_event_type,wait_event,pg_blocking_pids(pid) AS blockers,
       left(query,90) AS last_or_current_query
FROM pg_stat_activity WHERE datname=current_database() AND pid<>pg_backend_pid()
ORDER BY xact_start NULLS LAST;
SELECT waiter.pid AS waiter_pid,b.pid AS blocker_pid,b.state AS blocker_state,
       left(b.query,90) AS blocker_last_query
FROM pg_stat_activity waiter CROSS JOIN LATERAL unnest(pg_blocking_pids(waiter.pid)) w(pid)
JOIN pg_stat_activity b ON b.pid=w.pid WHERE waiter.datname=current_database();
SELECT pid,locktype,mode,granted,relation::regclass,transactionid
FROM pg_locks WHERE pid IN (SELECT pid FROM pg_stat_activity
 WHERE application_name IN ('course30_A','course30_B')) ORDER BY pid,granted;
SELECT n_live_tup,n_dead_tup,last_autovacuum,last_vacuum,last_autoanalyze,last_analyze
FROM pg_stat_user_tables WHERE relid='course_release.orders'::regclass;
