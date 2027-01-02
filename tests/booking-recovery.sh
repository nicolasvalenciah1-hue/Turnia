#!/usr/bin/env bash
# Run from the repository root as a non-root user with PostgreSQL 17 tools and pg for Node.
set -euo pipefail
umask 077
tmp=$(mktemp -d)
unset PGHOSTADDR PGSERVICE PGSERVICEFILE PGOPTIONS PGDATABASE PGSSLMODE
export PGUSER=turnia_test PGHOST=127.0.0.1 PGPORT=$((20000 + RANDOM)) TURNIA_TEMP_CLUSTER=yes
export PGPASSWORD="$(openssl rand -hex 24)"
printf '%s\n' "$PGPASSWORD" > "$tmp/pass"
cleanup(){
 if [[ -f "$tmp/data/postmaster.pid" ]]; then pg_ctl -D "$tmp/data" -m fast stop || return 1; fi
 rm -rf "$tmp"
}
trap cleanup EXIT
initdb -D "$tmp/data" -U "$PGUSER" --no-locale -E UTF8 --auth-local=reject --auth-host=scram-sha-256 --pwfile="$tmp/pass" >/dev/null
pg_ctl -D "$tmp/data" -l "$tmp/server.log" -o "-c unix_socket_directories='' -h 127.0.0.1 -p $PGPORT" start
createdb turnia_lab
PGDATABASE=turnia_lab node tests/booking-concurrency.cjs
pg_dump -Fc -f "$tmp/demo.dump" turnia_lab
createdb turnia_restore
pg_restore --exit-on-error --single-transaction --dbname=turnia_restore "$tmp/demo.dump"
for db in turnia_lab turnia_restore; do
 psql -XAt -v ON_ERROR_STOP=1 -d "$db" > "$tmp/$db" <<'SQL'
select id,name,capacity,floor_slot,plan_shape from propina_private.turnia_booking_tables order by id;
select floor_plan from propina_private.turnia_booking_rooms order by id;
select request_id,web_table_id,party_size,local_start,status from propina_private.turnia_booking_requests order by request_id;
select count(*),sum(party_size) from propina_private.turnia_booking_requests where status='pending';
SQL
done
diff -u "$tmp/turnia_lab" "$tmp/turnia_restore"
grep -Fxq '19|72' "$tmp/turnia_restore"
echo 'PASS recovered room, table assignments, times, pending requests and capacity'
