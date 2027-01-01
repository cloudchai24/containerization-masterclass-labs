#!/bin/bash
# Run this ON the practice server made by make-server.sh, in the Chai Counter folder. It plays three weeks in about two minutes:
# it starts the shop, sells some tea, starts the cousin's price board, and waits until the small disk is full.
case "$(findmnt -n -o SOURCE -T /var/lib/docker)" in /dev/loop*) ;; *) echo "Stop: Docker is not on the small practice disk here. This script would fill a real disk."; exit 1;; esac
[ -f secrets/db_password.txt ] || { mkdir -p secrets; printf 'masala-7391' > secrets/db_password.txt; }
order() { curl -s -o /dev/null -w '%{http_code}' --cacert root.crt https://localhost:8443/api/orders --json '{"tea":"masala","cups":2}'; }
echo "Starting the shop ..."; docker compose up -d --build --wait >/tmp/shop.log 2>&1 || { tail -20 /tmp/shop.log; exit 1; }
sleep 5; docker compose cp proxy:/data/caddy/pki/authorities/local/root.crt . 2>/dev/null
for i in 1 2 3 4 5; do order >/dev/null; done
echo "The cousin starts the price board. Three weeks go by ..."
docker run -d --name board alpine:3.22 yes "checking the prices" >/dev/null 2>&1
until [ "$(df --output=avail /var/lib/docker | tail -1)" -lt 100 ]; do sleep 2; done
for i in $(seq 1 1000); do [ "$(order)" = 201 ] || break; done
echo "It is Saturday, ten o'clock. The phone rings."
