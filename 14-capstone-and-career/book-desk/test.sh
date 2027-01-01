#!/bin/sh
# Test one image with a real, empty, throwaway database.  Usage:  sh test.sh IMAGE
set -eu
IMAGE=${1:?usage: sh test.sh IMAGE}
clean() { docker rm -f desk-test-db >/dev/null 2>&1 || true; docker network rm desk-test >/dev/null 2>&1 || true; }
trap clean EXIT
clean
docker network create desk-test >/dev/null
docker run -d --name desk-test-db --network desk-test --tmpfs /var/lib/postgresql/data \
  -e POSTGRES_USER=desk -e POSTGRES_PASSWORD=test postgres:17-alpine >/dev/null
for _ in $(seq 30); do docker exec desk-test-db pg_isready -q -h 127.0.0.1 -U desk && break; sleep 1; done
docker run --rm --network desk-test -v "$PWD/tests:/tests:ro" -e PYTHONPATH=/srv -e DB_PASSWORD_FILE=/tmp/pw \
  -e DATABASE_URL=postgresql://desk@desk-test-db:5432/desk "$IMAGE" sh -c 'printf test > /tmp/pw; python /tests/test_desk.py'
