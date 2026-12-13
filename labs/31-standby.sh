#!/usr/bin/env bash
source "$(dirname "$0")/reliability-env.sh"
replica=$((PGPORT+1))
start_node "$work/primary"
seed
pg_basebackup -D "$work/standby" -X stream -c fast -R
# libpq uses the private passfile when the WAL receiver reconnects.
echo "port = $replica" >> "$work/standby/postgresql.conf"
start_node "$work/standby"
wait_value "$PGPORT" "SELECT count(*) FROM pg_stat_replication WHERE state='streaming'" 1
q -p "$replica" -Atc 'SELECT pg_wal_replay_pause()' >/dev/null
wait_value "$replica" "SELECT pg_get_wal_replay_pause_state()" paused
q -f "$repo/labs/31-checkout.sql"
commit_bound=$(q -Atc 'SELECT pg_current_wal_flush_lsn()')
wait_value "$replica" "SELECT pg_last_wal_receive_lsn() >= '$commit_bound'::pg_lsn" t
lookup="SELECT count(*) FROM orders WHERE customer_id=3 AND checkout_key='lab-filter-1'"
echo "primary sees $(q -Atc "$lookup") order, paused standby sees $(q -p "$replica" -Atc "$lookup")"
q -p "$replica" -c "SELECT pg_last_wal_receive_lsn() AS received, pg_last_wal_replay_lsn() AS replayed, pg_get_wal_replay_pause_state() AS state"
q -p "$replica" -c "SELECT pg_wal_lsn_diff(pg_last_wal_receive_lsn(),pg_last_wal_replay_lsn()) AS received_not_replayed_bytes"
q -p "$replica" -Atc 'SELECT pg_wal_replay_resume()' >/dev/null
wait_value "$replica" "$lookup" 1
echo 'fresh standby read after resuming replay'
q -p "$replica" -c "SELECT pg_is_in_recovery() AS still_standby, count(*) AS matched_orders FROM orders WHERE customer_id=3 AND checkout_key='lab-filter-1'"
# No supervisor restarts this private primary. Stop it before promoting.
pg_ctl -D "$work/primary" -w -m fast stop >/dev/null
pg_ctl -D "$work/standby" -w promote >/dev/null
wait_value "$replica" 'SELECT pg_is_in_recovery()' f
echo "old primary stopped; client reconnected to promoted standby"
q -p "$replica" -c "SELECT id, checkout_key, request_hash, total_cents FROM orders WHERE customer_id=3 AND checkout_key='lab-filter-1'"
