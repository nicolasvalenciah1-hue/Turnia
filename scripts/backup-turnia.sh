#!/usr/bin/env bash
# One logical application backup. Use a libpq service and a protected age identity file.
set -euo pipefail
umask 077
: "${PGSERVICE:?Configure a libpq service for the source database}"
: "${TURNIA_BACKUP_DIR:?Choose an existing private directory outside the repository}"
: "${TURNIA_AGE_IDENTITY:?Set the path to a protected age identity file stored separately}"
dest=$(realpath -e "$TURNIA_BACKUP_DIR")
secret=$(realpath -e "$TURNIA_AGE_IDENTITY")
repo=$(realpath "$(dirname "$0")/..")
[[ -d "$dest" && -O "$dest" && -f "$secret" && -O "$secret" && -s "$secret" ]]
[[ "$dest/" != "$repo/"* && "$secret" != "$dest/"* && "$secret" != "$repo/"* ]]
for item in "$dest" "$secret"; do
  if (( 8#$(stat -c %a "$item") & 077 )); then echo "Only the owner may access the backup folder and age identity file" >&2;exit 1;fi
done
export PGCONNECT_TIMEOUT=10
tmp=$(mktemp -d "$dest/.turnia-XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
target="$dest/turnia-$(date -u +%Y%m%dT%H%M%SZ).dump.age"
recipient=$(age-keygen -y "$secret")
pg_dump -w -Fc --no-owner --lock-wait-timeout=10s --schema=public --schema=propina_private --schema=turnia_reservations_public --schema='turnia_*' --schema=supabase_migrations |
 age -r "$recipient" -o "$tmp/archive.age"
age -d -i "$secret" "$tmp/archive.age" | pg_restore --list > "$tmp/contents"
for relation in turnia_booking_rooms turnia_booking_tables turnia_booking_requests;do
 grep -q "TABLE DATA propina_private $relation " "$tmp/contents"
done
ln "$tmp/archive.age" "$target"
printf 'Verified archive index: %s\n' "$target"
