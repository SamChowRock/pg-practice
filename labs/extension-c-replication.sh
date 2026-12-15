#!/usr/bin/env bash
# Independent, disposable publisher and subscriber on localhost, both PostgreSQL 18.
source "$(dirname "$0")/reliability-env.sh"
subscriber=$((PGPORT+1))
echo "wal_level = logical" >> "$work/primary/postgresql.conf"
initdb -D "$work/standby" -U "$PGUSER" --pwfile="$work/password" \
    -A scram-sha-256 --no-locale -E UTF8 >/dev/null
cat >> "$work/standby/postgresql.conf" <<CONF
listen_addresses = '127.0.0.1'
unix_socket_directories = ''
port = $subscriber
CONF
start_node "$work/primary"
start_node "$work/standby"
schema="CREATE TABLE cash_changes (
    event_id bigint GENERATED ALWAYS AS IDENTITY (START WITH 41) PRIMARY KEY,
    occurred_at timestamptz NOT NULL, delta_cents bigint NOT NULL)"
q -c "$schema"
q -p "$subscriber" -c "$schema"
q -c "INSERT INTO cash_changes(occurred_at,delta_cents) VALUES ('2026-03-01 23:59+08',10000),('2026-03-02 00:01+08',4000)"
q -c 'CREATE PUBLICATION course_cash_pub FOR TABLE cash_changes'
# The role is private to this exercise. Its password stays in the temporary passfile.
conninfo="host=127.0.0.1 port=$PGPORT dbname=postgres user=$PGUSER"
# The subscriber was started with the exercise's PGPASSFILE in its environment.
q -p "$subscriber" -v "publisher=$conninfo" <<'SQL'
CREATE SUBSCRIPTION course_cash_sub CONNECTION :'publisher' PUBLICATION course_cash_pub;
SQL
wait_value "$subscriber" "SELECT count(*) FROM pg_subscription_rel WHERE srsubstate='r'" 1
wait_value "$subscriber" 'SELECT count(*) FROM cash_changes' 2
totals="SELECT (occurred_at AT TIME ZONE 'Asia/Shanghai')::date,sum(delta_cents) FROM cash_changes GROUP BY 1 ORDER BY 1"
echo 'initial subscriber totals'
q -p "$subscriber" -Atc "$totals"
q -p "$subscriber" -c 'ALTER SUBSCRIPTION course_cash_sub DISABLE'
wait_value "$subscriber" "SELECT count(*) FROM pg_stat_subscription WHERE subname='course_cash_sub' AND pid IS NOT NULL" 0
q -c "INSERT INTO cash_changes(occurred_at,delta_cents) VALUES ('2026-03-01 23:59:30+08',-500)"
echo 'paused: publisher and subscriber event counts'
counts="$(q -Atc 'SELECT count(*) FROM cash_changes')|$(q -p "$subscriber" -Atc 'SELECT count(*) FROM cash_changes')"
echo "$counts"
test "$counts" = '3|2'
q -p "$subscriber" -c 'ALTER SUBSCRIPTION course_cash_sub ENABLE'
wait_value "$subscriber" 'SELECT count(*) FROM cash_changes' 3
final=$(q -p "$subscriber" -Atc "$totals")
echo 'caught up: subscriber totals'
echo "$final"
test "$final" = $'2026-03-01|9500\n2026-03-02|4000'
signature="SELECT event_id,occurred_at AT TIME ZONE 'UTC',delta_cents FROM cash_changes ORDER BY event_id"
source_rows=$(q -Atc "$signature")
target_rows=$(q -p "$subscriber" -Atc "$signature")
echo 'publisher: event_id | time in UTC | cents'
echo "$source_rows"
echo 'subscriber: event_id | time in UTC | cents'
echo "$target_rows"
test "$source_rows" = "$target_rows"
echo 'source then target: identity sequence last value and is_called'
q -Atc 'SELECT last_value,is_called FROM cash_changes_event_id_seq'
q -p "$subscriber" -Atc 'SELECT last_value,is_called FROM cash_changes_event_id_seq'
test "$(q -p "$subscriber" -Atc 'SELECT last_value,is_called FROM cash_changes_event_id_seq')" = '41|f'
