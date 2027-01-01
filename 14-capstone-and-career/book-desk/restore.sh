#!/bin/sh
# Put a backup back. It replaces the loans that are there now.  Usage:  sh restore.sh [FILE]
set -eu
docker compose exec -T db psql -q -v ON_ERROR_STOP=1 --single-transaction -U desk desk < "${1:-backup.sql}" > /dev/null
echo "restored: ${1:-backup.sql}"
