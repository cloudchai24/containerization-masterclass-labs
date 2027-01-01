#!/bin/sh
# Scan one image for known security problems that already have a fix. Exit code 1 means: found some, stop.
# Usage, from the root of chai-counter:  sh scan.sh IMAGE LEVELS     (LEVELS is CRITICAL, or HIGH,CRITICAL)
set -eu
IMAGE=${1:?usage: sh scan.sh IMAGE LEVELS}
LEVELS=${2:-CRITICAL}

trap 'rm -f scan-me.tar' EXIT
docker save -o scan-me.tar "$IMAGE"
# m12-trivy keeps the list of known problems, so the second scan is fast.
docker run --rm -v "$PWD:/work:ro" -v m12-trivy:/root/.cache/trivy aquasec/trivy:0.77.0 image --quiet \
  --input /work/scan-me.tar --scanners vuln --ignore-unfixed --table-mode detailed --severity "$LEVELS" --exit-code 1
echo "SCAN OK: nothing at level $LEVELS that has a fix"
