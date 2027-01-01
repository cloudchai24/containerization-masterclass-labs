#!/bin/sh
# Put one version live. If it does not become healthy, go back to the old one.
# Usage, on the server, in the folder of compose.yaml:  sh deploy.sh VERSION
set -eu
NEW=${SHELF:-localhost:25000}/chai-api:${1:?usage: sh deploy.sh VERSION}

# From an image name like localhost:25000/chai-api:abc1234, give Compose the shelf and the version.
shop() {
  image=$1; shift
  SHELF=${image%/chai-api:*} VERSION=${image##*:} docker compose --progress quiet "$@"
}

# 1. Remember the version that is live now.
OLD=$(docker inspect --format '{{.Config.Image}}' chai-counter-api-1)
echo "1. live now:  $OLD"

# 2. Fetch the new one. If it is not on the shelf, stop here. The shop is not touched.
echo "2. fetching:  $NEW"
shop "$NEW" pull api web

# 3. Start it, and wait until it is healthy.
echo "3. starting it, and waiting until it is healthy"
if shop "$NEW" up -d --no-build --wait --wait-timeout 60; then
  echo "LIVE: $NEW"
  exit 0
fi

# 4. It is not healthy. Show why, and go back.
echo "4. NOT HEALTHY. Its last words:"
shop "$NEW" logs --tail 1 api
if shop "$OLD" up -d --no-build --wait --wait-timeout 60; then
  echo "BACK TO: $OLD"
else
  echo "THE OLD VERSION DID NOT START EITHER. The shop is down, look at it now."
fi
exit 1
