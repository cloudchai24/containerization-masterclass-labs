# Module 8 lab sheet: Docker networking

**The story.** Meera's new ordering app cannot find its database, and the office across the street wants forty cups at twelve. You have three jobs: find the database, open the front door, and put a lock on it.

Time: about 45 minutes. **New to Docker? Do jobs 1 to 3 and "Your turn", then stop.** You are ready for module 9. Everything after the line "More useful things" is extra.

## Before you start
- Docker works: `docker version` shows a Client and a Server.
- Get the Chai Counter folder at tag `m08`, and open a terminal in it. Run every command from there.
- Copy the `Caddyfile` from this folder into that one. Its text is also in job 3.
- Ports 8080, 8443 and 9090 must be free.
- The lab uses the container names `api`, `web`, `db`, `cache`, `proxy`, `api2` and `web2`. Check with `docker ps -a` that you have nothing important under those names.

## Job 1: find the database
**Goal: see the exact error, find which half is broken, and repair it without touching the database.**

Build our two images, and start the shop the way Meera has it:

```bash
docker build -t chai-api api
docker build -t chai-web web

docker run -d --name db \
  -e POSTGRES_USER=chai -e POSTGRES_PASSWORD=chai -e POSTGRES_DB=chai \
  -v "$PWD/db/init.sql:/docker-entrypoint-initdb.d/init.sql:ro" \
  postgres:17-alpine

docker run -d --name cache redis:8-alpine

docker run -d --name api \
  -e DATABASE_URL=postgresql://chai:chai@db:5432/chai \
  -e REDIS_URL=redis://cache:6379/0 \
  chai-api
```

Wait 35 seconds, then read the logs:

```bash
docker logs api
```

You see `Name or service not known`, and the app stops after 30 seconds.

**Is it the wire, or the name?** Test one at a time. Use the address that the first command prints:

```bash
docker inspect db --format '{{.NetworkSettings.Networks.bridge.IPAddress}}'
docker run --rm alpine:3.22 ping -c 1 172.17.0.2
docker run --rm alpine:3.22 ping -c 1 db
```

The address answers. The name gives `bad address 'db'`. On the default bridge, containers have numbers but no phone book.

**Why not use the number?** Restart both, and look again:

```bash
docker stop db cache
docker start cache db
docker inspect db cache --format '{{.Name}} {{.NetworkSettings.Networks.bridge.IPAddress}}'
```

The numbers can change, because Docker gives them out as containers start.

**The cure: a network of your own.** It comes with a phone book (Docker's DNS server):

```bash
docker network create chai-net
docker network connect chai-net db
docker network connect chai-net cache
docker network connect chai-net api
docker run --rm --network chai-net alpine:3.22 nslookup db
```

The answer comes from `127.0.0.11`. Now wake the app, wait a few seconds, and ask if it is healthy:

```bash
docker start api
docker run --rm --network chai-net alpine:3.22 wget -qO- http://api:8000/health
```

You should see `{"status":"ok"}`. If the connection is refused, wait and ask again.

## Job 2: open the front door
**Goal: a customer places a real order.**

```bash
docker run -d --name web --network chai-net -p 8080:80 chai-web
```

`-p 8080:80` means: door 8080 on your computer, to port 80 inside the container. Open http://localhost:8080, order two masala chai, and look:

```bash
curl localhost:8080/api/orders
```

**The door the guard cannot see (Linux servers).** `ufw` does not protect a published container port. Try this only on a throwaway Ubuntu server, never on one that people use. Before you turn `ufw` on over SSH, run `sudo ufw allow OpenSSH`, or you can lock yourself out.

```bash
# on the server
docker run -d --name test -p 8080:80 nginx:1.29-alpine
sudo ufw enable
sudo ufw deny 8080
sudo ufw status

# from another machine
curl -I http://server:8080
```

It still answers `200 OK`. Two habits keep you safe:
1. If nobody outside needs a port, do not publish it.
2. If only the server itself needs it, put `127.0.0.1` in front:

```bash
docker rm -f test
docker run -d --name test -p 127.0.0.1:8080:80 nginx:1.29-alpine
```

On Docker Engine older than 28.0.0, machines on the same local network could still reach a port published on `127.0.0.1`. Update Docker.

## Job 3: put a lock on it
**Goal: one door, with HTTPS, for the page and the API.** The `Caddyfile`:

```text
localhost {
	handle_path /api/* {
		reverse_proxy api:8000
	}
	handle {
		reverse_proxy web:80
	}
}
```

Start the proxy. One thing is missing on purpose:

```bash
docker run -d --name proxy -p 8443:443 \
  -v "$PWD/Caddyfile:/etc/caddy/Caddyfile:ro" caddy:2-alpine
```

On localhost, Caddy signs its own certificate. Copy its root certificate, and tell `curl` to trust it for this test. This is better than `curl -k`, which stops checking the lock at all.

```bash
docker cp proxy:/data/caddy/pki/authorities/local/root.crt .
curl -i --cacert root.crt https://localhost:8443/api/menu
```

`502`: the proxy answers, but it cannot find `api`. It is not on `chai-net`. Plug it in, wait five seconds, and try again:

```bash
docker network connect chai-net proxy
curl --cacert root.crt https://localhost:8443/api/menu
```

Now close the old door, so that everybody uses the lock:

```bash
docker rm -f web
docker run -d --name web --network chai-net chai-web
docker ps --format 'table {{.Names}}\t{{.Ports}}'
```

Only `proxy` has an arrow (`->`) in the last column. Your browser will still warn you about https://localhost:8443, because it does not know this certificate. That is normal in a lab.

## Your turn: the cousin's shop
Start two broken containers:

```bash
docker run -d --name api2 --network chai-net \
  -e DATABASE_URL=postgresql://chai:chai@db:5432/chai \
  -e REDIS_URL=redis://redis:6379/0 \
  chai-api
docker run -d --name web2 -p 9090:8080 nginx:1.29-alpine
```

Look at how they fail:

```bash
docker run --rm --network chai-net alpine:3.22 wget -qO- http://api2:8000/health
curl localhost:9090
```

Ask three questions, in this order: **is the name right, are they on the same network, is it the right port?** Find and repair both before you read on.

<details>
<summary>Answer 1: api2</summary>

`docker logs api2` looks healthy, because this app only calls the cache when it needs it. Ask what it was told, and who it is looking for:

```bash
docker exec api2 env | grep URL
docker run --rm --network chai-net alpine:3.22 nslookup redis
```

`NXDOMAIN`: nobody is called `redis`. The container is called `cache`.

```bash
docker rm -f api2
docker run -d --name api2 --network chai-net \
  -e DATABASE_URL=postgresql://chai:chai@db:5432/chai \
  -e REDIS_URL=redis://cache:6379/0 \
  chai-api
docker run --rm --network chai-net alpine:3.22 wget -qO- http://api2:8000/health
```
</details>

<details>
<summary>Answer 2: web2</summary>

```bash
docker port web2
```

The door leads to port 8080 inside, but nginx listens on 80.

```bash
docker rm -f web2
docker run -d --name web2 -p 9090:80 nginx:1.29-alpine
curl -I localhost:9090
```
</details>

## Clean up
This removes the lab's containers and the test orders:

```bash
docker rm -fv proxy web api db cache api2 web2
docker network rm chai-net
rm root.crt
```

---

# More useful things (not in the video)

## A second name for a container
The phone book knows the container's name, exactly. To give it one more: `--network-alias`, for example `docker run -d --name orders-db --network chai-net --network-alias db ...`.

## Who is on this network?
```bash
docker network ls
docker network inspect chai-net --format '{{range .Containers}}{{.Name}} {{.IPv4Address}}{{println}}{{end}}'
```

## Other network modes
| Mode | How | What you get |
|---|---|---|
| none | `--network none` | Only `lo`. No network at all |
| host | `--network host` | The server's own network. No `-p`, no isolation. On Docker Desktop, "host" is its hidden Linux machine |
| internal | `docker network create --internal private-net` | Containers talk to each other. No road to the internet |
| macvlan, ipvlan | `docker network create -d macvlan ...` | An address on your real network. Read Docker's docs first: https://docs.docker.com/engine/network/drivers/macvlan/ |

## Watch the packets with tcpdump
On a Linux server, watch the traffic of one network. Docker names the bridge `br-` plus the first 12 characters of the network's ID:

```bash
sudo tcpdump -n -i "br-$(docker network inspect chai-net --format '{{slice .Id 0 12}}')" port 5432
```

Then place an order. You see the app and the database talking.

## Your own firewall rules for containers (Linux servers)
Practise only on a server you can afford to lose. Change `eth0` to your server's external interface, and `192.0.2.2` to the one address that may enter. This closes all published ports to everybody else.

**Docker with iptables (the default in Engine 29).** Docker keeps a chain called `DOCKER-USER` for your rules:

```bash
sudo iptables -I DOCKER-USER -i eth0 ! -s 192.0.2.2 -j DROP
```

**Docker with nftables (experimental, turned on with `"firewall-backend": "nftables"`).** There is no `DOCKER-USER` chain here. Make a table of your own:

```text
table ip my-table {
	chain my-filter-forward {
		type filter hook forward priority filter; policy accept;
		iifname "eth0" ip saddr != 192.0.2.2 counter drop
	}
}
```

Which one do you have? `docker info --format '{{.FirewallBackend.Driver}}'`

---

## Check yourself
- Why could the app reach the database by address, but not by name?
- Who answers at `127.0.0.11`?
- Why does `ufw deny 8080` not close a published container port?
- What is the difference between `-p 8080:80` and `-p 127.0.0.1:8080:80`?
- The proxy answers 502. What do you check first?
- What are the three questions, and why in that order?

## If something goes wrong
- `Name or service not known`, `bad address`, `NXDOMAIN`: the name is wrong, or the two containers are not on the same network.
- `Connection reset` on a published port: the door is open, but nothing listens on the inside port. Look at `docker port`.
- `502` from the proxy: it cannot reach the container behind it. If you have just connected it, wait five seconds.
- `host not found in upstream "api"` in the logs of `web`: start `api` on the same network first, then `web`.
- `port is already allocated`: another container uses that door. Find it with `docker ps`.

## What was tested, and what was not
- Tested on 2026-12-31 on Docker Desktop 4.85 (Engine 29.6.2, Apple silicon): jobs 1 to 3 and "Your turn", in this order.
- The `ufw` part was tested on a throwaway Ubuntu 24.04 server with Docker Engine 29.10.2 and iptables, from another container on the same network. The `DOCKER-USER` example blocked the visitor there.
- Not tested: a public cloud server, a real domain, macvlan and ipvlan, `tcpdump`, and the nftables example, which follows Docker's documentation.
- Sources: https://docs.docker.com/engine/network/packet-filtering-firewalls/ , https://docs.docker.com/engine/network/port-publishing/ , https://docs.docker.com/engine/network/firewall-iptables/ , https://docs.docker.com/engine/network/firewall-nftables/ , https://docs.docker.com/engine/network/drivers/
