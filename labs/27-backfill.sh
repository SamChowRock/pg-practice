#!/usr/bin/env bash
# Run from repository root after sourcing scripts/env.sh.
set -euo pipefail
while true; do
  more=$(psql -XAt -v ON_ERROR_STOP=1 -c "SELECT done_id < stop_id FROM course_release.progress WHERE task='number'")
  case "$more" in
    f) break ;;
    t) ;;
    *) echo "Cannot find the expected progress row" >&2; exit 1 ;;
  esac
  psql -X -f labs/27-batch.sql
  sleep 0.2
done
