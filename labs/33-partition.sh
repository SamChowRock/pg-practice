#!/usr/bin/env bash
source "$(dirname "$0")/reliability-env.sh"
start_node "$work/primary"
seed
q -f "$repo/labs/33-partition.sql"
pg_dump -Fc -t ledger_202602 -f "$work/feb.dump"
createdb archive_check
pg_restore -e -d archive_check "$work/feb.dump"
echo 'archived February copy'
q -d archive_check -c 'SELECT sku_id, sum(delta) FROM ledger_202602 GROUP BY sku_id ORDER BY sku_id'
test "$(q -d archive_check -Atc 'SELECT count(*), sum(delta) FROM ledger_202602')" = '3|16'

# Bring the restored archive's opening quantities into a temporary live-side table.
q -d archive_check -c 'COPY (SELECT sku_id,sum(delta) FROM ledger_202602 GROUP BY sku_id ORDER BY sku_id) TO STDOUT WITH (FORMAT csv)' > "$work/opening.csv"
balances=$({
    printf '%s\n' 'CREATE TEMP TABLE opening(sku_id bigint PRIMARY KEY, qty bigint NOT NULL);'
    printf '%s\n' 'COPY opening FROM STDIN WITH (FORMAT csv);'
    cat "$work/opening.csv"
    printf '%s\n' '\.'
    cat <<'SQL'
WITH movement AS (
    SELECT sku_id,sum(delta) AS net FROM ledger_by_month GROUP BY sku_id
), keys AS (
    SELECT sku_id FROM opening UNION SELECT sku_id FROM movement UNION SELECT sku_id FROM inventory
)
SELECT k.sku_id,coalesce(o.qty,0),coalesce(m.net,0),
       coalesce(o.qty,0)+coalesce(m.net,0),b.available_qty
FROM keys k LEFT JOIN opening o USING(sku_id)
LEFT JOIN movement m USING(sku_id) LEFT JOIN inventory b USING(sku_id)
ORDER BY k.sku_id;
SQL
} | q -At)
echo 'sku | archived opening | online change | reconstructed balance | live balance'
echo "$balances"
test "$balances" = $'101|10|-3|7|7\n102|5|-1|4|4\n103|1|0|1|1'
