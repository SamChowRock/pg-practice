# Shared by labs 31–33. Each process owns one new, private cluster directory.
set -euo pipefail
umask 077
repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
export PATH="/Applications/Postgres.app/Contents/Versions/18/bin:$PATH"
work=$(mktemp -d "${TMPDIR:-/tmp}/pg-reliability.XXXXXXXX")
case "$work" in *"'"*) echo 'TMPDIR must have no single quote' >&2; exit 1;; esac
export PGHOST=127.0.0.1 PGPORT="${LAB_PORT:-55542}" PGUSER="lab_$$" PGDATABASE=postgres
unset PGPASSWORD PGSERVICE PGOPTIONS
export PGPASSFILE="$work/pgpass"
openssl rand -hex 24 > "$work/password"
{ printf '127.0.0.1:*:*:%s:' "$PGUSER"; cat "$work/password"; } > "$PGPASSFILE"
cleanup() {
    status=$?
    trap - EXIT
    for dir in "$work/standby" "$work/recovered" "$work/primary"; do
        if [ -f "$dir/postmaster.pid" ]; then
            pg_ctl -D "$dir" -w -m fast stop >/dev/null || { echo "检查实例目录 $dir" >&2; return 1; }
        fi
    done
    if [ "$status" = 0 ]; then
        rm -rf -- "$work"
    else
        echo "失败现场保存在 $work（含本次临时凭据）" >&2
    fi
    exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT TERM
initdb -D "$work/primary" -U "$PGUSER" --pwfile="$work/password" -A scram-sha-256 --no-locale -E UTF8 >/dev/null
mkdir "$work/archive"
cat >> "$work/primary/postgresql.conf" <<CONF
listen_addresses = '127.0.0.1'
unix_socket_directories = ''
port = $PGPORT
CONF
start_node() {
    pg_ctl -D "$1" -l "$1/server.log" -w start >/dev/null || { tail -12 "$1/server.log" >&2; return 1; }
}
q() { psql -X -q -v ON_ERROR_STOP=1 -P pager=off "$@"; }
seed() {
    q -f "$repo/sql/01-schema.sql"
    q -f "$repo/sql/02-seed.sql"
}
wait_value() {
    local port=$1 query=$2 expected=$3 i
    for ((i=0; i<150; i++)); do
        if [ "$(q -p "$port" -Atc "$query")" = "$expected" ]; then return; fi
        sleep 0.2
    done
    echo "等候超时（端口 $port）: $query" >&2
    return 1
}
