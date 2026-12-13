#!/usr/bin/env bash
source "$(dirname "$0")/reliability-env.sh"
target=$((PGPORT+2))
cat >> "$work/primary/postgresql.conf" <<CONF
archive_mode = on
archive_command = 'test ! -f "$work/archive/%f" && cp "%p" "$work/archive/%f.tmp" && mv "$work/archive/%f.tmp" "$work/archive/%f"'
CONF
start_node "$work/primary"
seed
pg_basebackup -D "$work/base" -X stream -c fast
pg_verifybackup "$work/base"
# Make recovery to the marker distinguishable from just starting the base copy.
q -c "UPDATE customers SET display_name='林舟（已核对）' WHERE id=1"
marker_clock=$(q -Atc "SELECT clock_timestamp()")
q -c "SELECT pg_create_restore_point('before_price_error') AS target_lsn"
q -c 'UPDATE orders SET total_cents=1 WHERE id=1001'
q -f "$repo/labs/31-checkout.sql"
state="SELECT (SELECT total_cents FROM orders WHERE id=1001) AS order_1001_cents,
 (SELECT count(*) FROM orders WHERE checkout_key='lab-filter-1') AS later_orders,
 (SELECT available_qty FROM inventory WHERE sku_id=102) AS sku_102,
 (SELECT count(*) FROM stock_movements WHERE sku_id=102) AS ledger_rows"
echo "damaged source"; q -c "$state"
echo "freeze writes; approximate interval from before marker to freeze (s)"
q -c "SELECT round(extract(epoch FROM clock_timestamp() - '$marker_clock'::timestamptz)::numeric, 3) AS window_seconds"
SECONDS=0
segment=$(q -Atc 'SELECT pg_walfile_name(pg_current_wal_insert_lsn())')
q -Atc 'SELECT pg_switch_wal()' >/dev/null
for ((i=0; i<150; i++)); do
    [ -s "$work/archive/$segment" ] && break
    sleep 0.2
done
test -s "$work/archive/$segment"
cp -R "$work/base" "$work/recovered"
cat >> "$work/recovered/postgresql.conf" <<CONF
port = $target
archive_mode = off
restore_command = 'cp "$work/archive/%f" "%p"'
recovery_target_name = 'before_price_error'
recovery_target_action = 'promote'
CONF
touch "$work/recovered/recovery.signal"
start_node "$work/recovered"
wait_value "$target" 'SELECT pg_is_in_recovery()' f
echo "restored at before_price_error"; q -p "$target" -c "$state"
test "$(q -p "$target" -Atc "$state")" = '10000|0|4|4'
test "$(q -p "$target" -Atc 'SELECT display_name FROM customers WHERE id=1')" = '林舟（已核对）'
# Reapply the verified, single saved request on the isolated candidate.
q -p "$target" -f "$repo/labs/31-checkout.sql"
echo "verified later request reapplied"; q -p "$target" -c "$state"
test "$(q -p "$target" -Atc "$state")" = '10000|1|3|5'
differences=$(q -p "$target" -Atf "$repo/sql/04-audit.sql")
if [ -n "$differences" ]; then echo "$differences" >&2; exit 1; fi
echo "amount, inventory, reservation/release differences: 0 rows in each check"
echo "write freeze through business checks: ${SECONDS}s (local drill)"
