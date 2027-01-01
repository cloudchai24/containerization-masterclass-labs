#!/bin/bash
# Makes a throwaway "server" for module 11 on your own computer: Ubuntu 24.04 with systemd and its own Docker Engine 29.10.1.
# It is one container. Its Docker uses a small disk of 5 GB, a file inside this lab's own volume, so the lab can fill it safely.
# Run it from this folder:   bash make-server.sh /path/to/chai-counter     Remove it with:   bash remove-server.sh
set -e
SHOP="${1:?Say where the Chai Counter folder is}"; HERE="$(cd "$(dirname "$0")" && pwd)"
docker run -d --name m11-host --hostname shop-server --privileged --memory 1500m --tmpfs /run --tmpfs /tmp \
  -p 127.0.0.1:19443:8443 -p 127.0.0.1:19081:9091 -v m11-disk:/disk ubuntu:24.04 \
  bash -c 'apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq systemd systemd-sysv dbus ca-certificates curl sudo jq e2fsprogs iptables iproute2 >/dev/null 2>&1; exec /sbin/init'
echo "Installing the server. This takes a few minutes."
until docker exec m11-host systemctl is-system-running 2>/dev/null | grep -Eq 'running|degraded'; do sleep 3; done
docker exec -i m11-host bash < "$HERE/server-setup.sh"
docker cp "$SHOP" m11-host:/root/chai-counter
docker cp "$HERE" m11-host:/root/m11
echo "Ready. Open a shell on the server with:  docker exec -it -w /root/chai-counter m11-host bash"
