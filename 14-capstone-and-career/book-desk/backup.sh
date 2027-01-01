#!/bin/sh
# Write all loans into one file.  Usage:  sh backup.sh [FILE]
set -eu
FILE=${1:-backup.sql}
docker compose exec -T db pg_dump --clean --if-exists -U desk desk > "$FILE.new"
mv "$FILE.new" "$FILE"          # the old backup stays until the new one is complete
echo "saved: $FILE"
