#!/usr/bin/env bash
source "$(dirname "$0")/reliability-env.sh"
start_node "$work/primary"
seed
q -f "$repo/sql/03-events.sql"
# Restore one relation into a DB which already has the prerequisites.
pg_dump -Fc -f "$work/store.dump"
createdb restore_check
pg_restore -e --schema-only --section=pre-data -d restore_check "$work/store.dump"
pg_restore -e --data-only -t orders -d restore_check "$work/store.dump"
echo "logical restore: $(q -d restore_check -Atc 'SELECT count(*) FROM orders') order rows"
test "$(q -d restore_check -Atc 'SELECT count(*) FROM orders')" = 3

# A selected table can serve investigation. Now restore the whole service model.
createdb restore_complete
pg_restore -e --single-transaction -d restore_complete "$work/store.dump"
tables=$(q -d restore_complete -Atc "SELECT count(*) FROM information_schema.tables WHERE table_schema='public' AND table_type='BASE TABLE'")
test "$tables" = 12
differences=$(q -d restore_complete -Atf "$repo/sql/04-audit.sql")
test -z "$differences"
q -d restore_complete -f "$repo/labs/31-checkout.sql"
probe=$(q -d restore_complete -Atc "SELECT o.id,o.total_cents,i.quantity,i.unit_price_cents,b.available_qty FROM orders o JOIN order_items i ON i.order_id=o.id JOIN inventory b USING(sku_id) WHERE o.customer_id=3 AND o.checkout_key='lab-filter-1'")
test "$probe" = '1004|4000|1|4000|3'
differences=$(q -d restore_complete -Atf "$repo/sql/04-audit.sql")
test -z "$differences"
echo "full restore: $tables tables; first checkout id | cents | units | unit price | remaining"
echo "$probe"
