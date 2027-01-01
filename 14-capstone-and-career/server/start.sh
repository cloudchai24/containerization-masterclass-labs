#!/bin/sh
# Make the practice server of module 14: an empty server with Docker and a registry.
# Usage, from your book-desk folder:  sh PATH/TO/server/start.sh      Needs the free port 25000. Remove it with server/stop.sh
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
docker build -q -t m14-server "$HERE" >/dev/null
docker run -d --privileged --name m14-host --hostname server -v m14-host-docker:/var/lib/docker -p 127.0.0.1:25000:25000 m14-server >/dev/null
for _ in $(seq 60); do docker exec m14-host docker info >/dev/null 2>&1 && break; sleep 1; done
docker exec m14-host docker run -d -q --name registry --restart unless-stopped -p 25000:5000 registry:3 >/dev/null
echo "The server is ready. Open a terminal on it with:  docker exec -it m14-host sh"
