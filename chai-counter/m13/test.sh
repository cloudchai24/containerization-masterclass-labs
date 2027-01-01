#!/bin/sh
# Test one API image against a real, throwaway database and cache.
# Usage, from the root of chai-counter:  sh test.sh IMAGE
set -eu
IMAGE=${1:?usage: sh test.sh IMAGE}

clean() {
  docker rm -f m12-test-db m12-test-cache >/dev/null 2>&1 || true
  docker network rm m12-test >/dev/null 2>&1 || true
}
trap clean EXIT     # clean up at the end, also when a check fails
clean

docker network create m12-test >/dev/null
docker run -d --name m12-test-db --network m12-test --tmpfs /var/lib/postgresql/data \
  -e POSTGRES_USER=chai -e POSTGRES_PASSWORD=test -e POSTGRES_DB=chai \
  -v "$PWD/db/init.sql:/docker-entrypoint-initdb.d/init.sql:ro" \
  postgres:17-alpine >/dev/null
docker run -d --name m12-test-cache --network m12-test redis:8-alpine >/dev/null

# Started is not ready: wait for the database, 30 seconds at most.
for _ in $(seq 30); do docker exec m12-test-db pg_isready -q -h 127.0.0.1 -U chai && break; sleep 1; done

docker run --rm --network m12-test \
  -e DATABASE_URL=postgresql://chai:test@m12-test-db:5432/chai \
  -e REDIS_URL=redis://m12-test-cache:6379/0 \
  -e PYTHONPATH=/srv \
  -v "$PWD/tests:/tests:ro" \
  "$IMAGE" python /tests/test_orders.py
