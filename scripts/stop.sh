#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/env.sh
[[ -f "$PGCOURSE_HOME/course-cluster" ]] || { echo '未找到课程实例标记' >&2; exit 1; }
if pg_ctl -D "$PGCOURSE_HOME/data" status >/dev/null; then
  pg_ctl -D "$PGCOURSE_HOME/data" -m fast -w stop
fi
