#!/bin/sh
# Start Meera's shop, and let the evening happen: the kitchen screen at six, many orders, and the fault at eight.
# Usage, from the root of chai-counter at tag m12:  sh PATH/TO/m13/evening.sh
# Needs the free ports 8443 and 8090. It replaces compose.yaml with the one that has limits. Remove all with morning.sh
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
order() { curl -s -o /dev/null --cacert root.crt https://localhost:8443/api/orders --json "{\"tea\":\"$1\",\"cups\":$2}"; }

cp "$HERE/before/compose.yaml" compose.yaml
[ -f secrets/db_password.txt ] || { mkdir -p secrets; printf masala-7391 > secrets/db_password.txt; }
docker compose --progress quiet up -d --build --wait
sleep 3
docker compose cp proxy:/data/caddy/pki/authorities/local/root.crt . >/dev/null 2>&1

# Six o'clock: the cousin starts the kitchen screen
docker build -q -t kitchen-screen "$HERE/kitchen" >/dev/null
docker run -d --name kitchen-screen --network chai-counter_default -p 8090:8000 kitchen-screen >/dev/null

# The evening: orders come in, until something breaks
n=0
while [ "$(docker inspect -f '{{.State.Running}}' chai-counter-cache-1)" = true ] && [ $n -lt 400 ]; do
  order masala 1; order ginger 2; order plain 1; n=$((n + 3)); sleep 0.3
done
# Two customers see an error, and press again
sleep 2
order cardamom 2; order cardamom 2; order masala 3; order masala 3
# The health check of the api asks the cache too. Wait until Docker has noticed, 90 seconds at most
for _ in $(seq 45); do [ "$(docker inspect -f '{{.State.Health.Status}}' chai-counter-api-1)" = unhealthy ] && break; sleep 2; done
echo "It is eight o'clock. Meera is calling."
