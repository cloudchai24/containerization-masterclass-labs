#!/bin/sh
# Make the practice server of module 12, and put Meera's shop on it, built by hand like before.
# Usage, from the root of chai-counter:  sh PATH/TO/server/start.sh
# Needs a free port 25000 (the registry) and 20443 (the shop). Remove it again with server/stop.sh
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
on_server() { docker exec -i m12-host "$@"; }

docker build -q -t m12-server "$HERE" >/dev/null
docker run -d --privileged --name m12-host --hostname server -v m12-host-docker:/var/lib/docker \
  -p 127.0.0.1:25000:25000 -p 127.0.0.1:20443:8443 m12-server >/dev/null
for _ in $(seq 60); do on_server docker info >/dev/null 2>&1 && break; sleep 1; done
on_server docker info >/dev/null

# The registry, on the server
on_server docker run -d --name registry -p 25000:5000 registry:3

# The shop, copied over by hand
docker compose build --quiet
docker save local/chai-api:latest local/chai-web:latest | on_server docker load
tar -cf - compose.yaml Caddyfile db deploy.sh | on_server tar -xf - -C /shop
on_server sh -c 'mkdir -p secrets; printf masala-7391 > secrets/db_password.txt'
on_server docker compose up -d --no-build --quiet-pull --wait
sleep 3
on_server docker compose cp proxy:/data/caddy/pki/authorities/local/root.crt .
echo "The server is ready. Open a terminal on it with:  docker exec -it m12-host sh"
