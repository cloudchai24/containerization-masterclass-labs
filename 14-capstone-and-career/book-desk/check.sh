#!/bin/sh
# Leela's five wishes, as five checks. Usage:  sh check.sh
# For your own computer only: check 2 throws all the containers away, and starts new ones.
URL=https://localhost:9443
GOOD=0
say() { if [ "$1" = 0 ]; then GOOD=$((GOOD + 1)); echo "yes  $2"; else echo "no   $2"; fi; }
ask() { curl -fsS --cacert root.crt "$@" 2>/dev/null; }
lend() { ask "$URL/loans" --json '{"book":"Check","reader":"check.sh"}' | sed 's/.*"id":\([0-9]*\).*/\1/'; }
count() { docker compose exec -T db psql -U desk -d "$1" -tAc 'SELECT count(*) FROM loans' 2>/dev/null; }

page() {
  docker compose cp proxy:/data/caddy/pki/authorities/local/root.crt root.crt >/dev/null 2>&1
  ask "$URL/" | grep -q "Book Desk"
}
survives() {
  ID=$(lend); [ -n "$ID" ] || return 1
  docker compose down >/dev/null 2>&1
  docker compose up -d --no-build --wait >/dev/null 2>&1 || return 1
  docker compose cp proxy:/data/caddy/pki/authorities/local/root.crt root.crt >/dev/null 2>&1
  ask "$URL/loans" | grep -q '"check.sh"' || return 1
  ask -X DELETE "$URL/loans/$ID" >/dev/null
}
one_door() {
  [ "$(docker ps --filter label=com.docker.compose.project=book-desk --format '{{.Names}} {{.Ports}}' | grep -- '->' | cut -d' ' -f1)" = book-desk-proxy-1 ]
}
locked() {
  [ "$(docker inspect -f '{{.Config.User}} {{.HostConfig.ReadonlyRootfs}} {{.HostConfig.CapDrop}}' book-desk-app-1 2>/dev/null)" = "desk true [ALL]" ]
}
backup() {      # a real rehearsal: load the backup into an empty, spare database, and count
  [ -f backup.sh ] || return 1
  ID=$(lend); [ -n "$ID" ] || return 1          # at least one loan, or we would compare nothing with nothing
  sh backup.sh check.sql >/dev/null 2>&1
  docker compose exec -T db createdb -U desk rehearsal >/dev/null 2>&1
  docker compose exec -T db psql -q -v ON_ERROR_STOP=1 -U desk -d rehearsal < check.sql >/dev/null 2>&1
  A=$(count desk); B=$(count rehearsal)
  docker compose exec -T db dropdb -U desk rehearsal >/dev/null 2>&1; rm -f check.sql
  ask -X DELETE "$URL/loans/$ID" >/dev/null
  [ "${A:-0}" -gt 0 ] && [ "$A" = "$B" ]
}

page;     say $? "1. the page opens, with HTTPS"
survives; say $? "2. a loan survives new containers"
one_door; say $? "3. only one door is open"
locked;   say $? "4. the app is locked"
backup;   say $? "5. a backup really comes back"
echo "$GOOD of 5"
[ "$GOOD" = 5 ]
