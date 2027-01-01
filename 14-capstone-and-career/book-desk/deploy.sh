#!/bin/sh
# Put one version live, on the server. Not healthy? Then go back to the old one.  Usage:  sh deploy.sh VERSION
set -eu
NEW=${1:?usage: sh deploy.sh VERSION}
export SHELF=${SHELF:-localhost:25000}
start() { VERSION=$1 docker compose --progress quiet up -d --no-build --wait --wait-timeout 60; }

OLD=$(docker inspect -f '{{.Config.Image}}' book-desk-app-1 2>/dev/null | sed 's/.*://') || true
echo "live now: ${OLD:-nothing}"
VERSION=$NEW docker compose --progress quiet pull app
if start "$NEW" 2>/dev/null; then
  echo "LIVE: $NEW"
  # Practice only: Caddy's own certificate authority. With a real domain name, you do not need it.
  docker compose cp proxy:/data/caddy/pki/authorities/local/root.crt root.crt >/dev/null 2>&1
  exit 0
fi
echo "NOT HEALTHY. Its last words:"
VERSION=$NEW docker compose logs --no-log-prefix app | grep "not healthy" | tail -1
if [ -n "$OLD" ] && start "$OLD" 2>/dev/null; then echo "BACK TO: $OLD"; else echo "NOTHING IS LIVE. Look at it now."; fi
exit 1
