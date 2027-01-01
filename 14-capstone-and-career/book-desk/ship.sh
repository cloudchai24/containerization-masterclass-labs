#!/bin/sh
# From a commit to the shelf: build, test, scan, publish. Stops at the first "no".  Usage:  sh ship.sh
set -eu
SHELF=${SHELF:-localhost:25000}
if [ -n "$(git status --porcelain)" ]; then echo "STOP: first make a commit. The name must fit the code."; exit 1; fi
VERSION=$(git rev-parse --short HEAD)
IMAGE=$SHELF/book-desk:$VERSION
echo "1. build    $VERSION"; docker build -q -t "$IMAGE" . >/dev/null
echo "2. test";              sh test.sh "$IMAGE"
echo "3. scan"
trap 'rm -f scan-me.tar' EXIT
docker save -o scan-me.tar "$IMAGE"
docker run --rm -v "$PWD:/work:ro" -v desk-trivy:/root/.cache/trivy aquasec/trivy:0.77.0 image --quiet \
  --input /work/scan-me.tar --scanners vuln --ignore-unfixed --severity CRITICAL --exit-code 1 >/dev/null \
  || { echo "STOP: a critical problem that has a fix, or the scan did not run"; exit 1; }
echo "ok   nothing critical that has a fix"
echo "4. publish"; docker push -q "$IMAGE" >/dev/null
echo "ON THE SHELF: $VERSION"
