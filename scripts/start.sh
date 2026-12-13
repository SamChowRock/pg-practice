#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077
export PGCOURSE_HOME="${PGCOURSE_HOME:-$PWD/.lab}"
case "$PGCOURSE_HOME" in /*) ;; *) echo 'PGCOURSE_HOME 请使用绝对路径' >&2; exit 1;; esac
mkdir -p "$PGCOURSE_HOME"
if [[ ! -s "$PGCOURSE_HOME/password" ]]; then
  openssl rand -hex 24 > "$PGCOURSE_HOME/password"
fi
source scripts/env.sh
for binary in initdb pg_ctl psql createdb; do
  command -v "$binary" >/dev/null || { echo "没有找到 $binary，请安装 PostgreSQL 18 客户端和服务端工具" >&2; exit 1; }
done
data="$PGCOURSE_HOME/data"
if [[ ! -f "$data/PG_VERSION" ]]; then
  initdb -D "$data" -U "$PGUSER" --pwfile="$PGCOURSE_HOME/password" \
    --auth=scram-sha-256 --encoding=UTF8 --locale=C > "$PGCOURSE_HOME/init.log"
  cat >> "$data/postgresql.conf" <<'PGCONFIG'
listen_addresses = '127.0.0.1'
unix_socket_directories = ''
timezone = 'Asia/Shanghai'
shared_preload_libraries = 'pg_stat_statements'
track_io_timing = on
PGCONFIG
  touch "$PGCOURSE_HOME/course-cluster"
fi
if [[ ! -f "$PGCOURSE_HOME/course-cluster" ]]; then
  echo '所选目录中的 PostgreSQL 实例没有课程标记，请选择一个新的练习目录' >&2
  exit 1
fi
if ! pg_ctl -D "$data" status >/dev/null; then
  pg_ctl -D "$data" -l "$PGCOURSE_HOME/server.log" -o "-p $PGPORT" -w start
fi
actual_dir="$(psql -XAtqd postgres -c 'SHOW data_directory')"
if [[ ! "$actual_dir" -ef "$data" ]]; then
  echo '端口与练习目录中的实例不一致' >&2
  exit 1
fi
for db in pg_course pg_course_test; do
  if [[ "$(psql -XAtqd postgres -c "SELECT count(*) FROM pg_database WHERE datname = '$db'")" = 0 ]]; then
    createdb "$db"
  fi
  if [[ "$(psql -XAtqd "$db" -c "SELECT to_regclass('public.customers') IS NULL")" = t ]]; then
    psql -Xq -v ON_ERROR_STOP=1 -d "$db" --single-transaction -f sql/01-schema.sql -f sql/02-seed.sql
  fi
  if [[ "$(psql -XAtqd "$db" -c "SELECT to_regclass('public.payment_events') IS NULL")" = t ]]; then
    psql -Xq -v ON_ERROR_STOP=1 -d "$db" --single-transaction -f sql/03-events.sql
  fi
done
echo "练习库 ${PGDATABASE} 就绪，地址 ${PGHOST}，端口 ${PGPORT}。请在当前终端运行 source scripts/env.sh"
