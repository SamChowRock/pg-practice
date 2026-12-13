# 从项目根目录使用 source scripts/env.sh
if [ -d /Applications/Postgres.app/Contents/Versions/18/bin ]; then
  export PATH="/Applications/Postgres.app/Contents/Versions/18/bin:$PATH"
fi
export PGCOURSE_HOME="${PGCOURSE_HOME:-$PWD/.lab}"
export PGHOST=127.0.0.1 PGUSER=course PGDATABASE=pg_course
export PGPORT="${PGCOURSE_PORT:-55432}"
if [ ! -r "$PGCOURSE_HOME/password" ]; then
  echo '请先在项目根目录运行 bash scripts/start.sh' >&2
  return 1 2>/dev/null || exit 1
fi
PGPASSWORD="$(cat "$PGCOURSE_HOME/password")"
export PGPASSWORD
export DATABASE_URL="postgresql://$PGUSER:$PGPASSWORD@$PGHOST:$PGPORT/$PGDATABASE"
export TEST_DATABASE_URL="postgresql://$PGUSER:$PGPASSWORD@$PGHOST:$PGPORT/pg_course_test"
