#!/bin/sh
# Make three practice servers, each with its own Docker, and a shelf (registry) with the library app on it.
# Every server is one container on this computer. For your own computer only.  Remove everything with stop.sh
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
docker network create --subnet 172.30.15.0/24 m15-net >/dev/null
docker run -d --name m15-shelf --network m15-net --network-alias shelf -p 127.0.0.1:25015:5000 registry:3 >/dev/null
docker build -q -t localhost:25015/book-desk:1 "$HERE/../book-desk" >/dev/null
docker push -q localhost:25015/book-desk:1 >/dev/null
for n in 1 2 3; do
  docker run -d --privileged --name "server$n" --hostname "server$n" --network m15-net --ip "172.30.15.1$n" \
    -v "m15-server$n:/var/lib/docker" -p "127.0.0.1:808$n:8080" docker:29-dind --insecure-registry=shelf:5000 >/dev/null
done
for n in 1 2 3; do
  for _ in $(seq 60); do docker exec "server$n" docker info >/dev/null 2>&1 && break; sleep 1; done
done
for n in 1 2 3; do docker exec "server$n" docker pull -q postgres:17-alpine >/dev/null & done; wait      # so that no wait in the lab is a download
echo "Three servers are ready. Open a terminal on the first one with:  docker exec -it server1 sh"
