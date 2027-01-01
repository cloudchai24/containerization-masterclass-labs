# Module 9 lab sheet: Docker Compose

**The story.** Two in the morning. The server that ran Meera's shop is dead, and she opens at seven. You have three jobs: write the shop down, teach it to wait, and hide the password.

Time: about 45 minutes. **New to Docker? Do jobs 1 to 3 and "Your turn", then stop.** You are ready for module 10. Everything after the line "More useful things" is extra.

## Before you start
- `docker compose version` prints a version. Compose is part of Docker Desktop. On a Linux server it is the package `docker-compose-plugin`.
- Get the Chai Counter folder at tag `m09`, and open a terminal in it. Run every command from there.
- The finished file is already in that folder. Put it aside, so you can write your own: `mv compose.yaml finished.yaml`
- Ports 8443 and 8081 must be free.
- **Did you already run Chai Counter with Compose?** Then an old volume may still exist, with an old password. `docker volume ls -f name=chai-counter` shows it. Remove it only if you do not need the orders in it.

## Job 1: write the shop down
**Goal: one file, one command, the whole shop.** Make a new file named `compose.yaml`. Use spaces, never tabs. (It is `1-first.yaml` beside this sheet.)

```yaml
name: chai-counter

services:
  proxy:
    image: caddy:2-alpine
    ports:
      - "8443:443"
    volumes:
      - ./Caddyfile:/etc/caddy/Caddyfile:ro
      - caddydata:/data

  web:
    build: ./web
    depends_on:
      - api

  api:
    build: ./api
    environment:
      DATABASE_URL: postgresql://chai:chai@db:5432/chai
      REDIS_URL: redis://cache:6379/0

  db:
    image: postgres:17-alpine
    environment:
      POSTGRES_USER: chai
      POSTGRES_PASSWORD: chai
      POSTGRES_DB: chai
    volumes:
      - dbdata:/var/lib/postgresql/data
      - ./db/init.sql:/docker-entrypoint-initdb.d/init.sql:ro

  cache:
    image: redis:8-alpine

volumes:
  dbdata:
  caddydata:
```

| In `docker run` | In the Compose file |
|---|---|
| `--name db` | the name of the service, `db:` |
| the image at the end | `image:` (or `build:` for your own code) |
| `-e` | `environment:` |
| `-v` | `volumes:` |
| `-p` | `ports:` |
| `--network` | not needed: Compose makes one network for the project |
| `-d` | `docker compose up -d` |

Check the file, start the shop, and look:

```bash
docker compose config --quiet      # no output means the file is valid
docker compose up -d --build
docker compose ps
```

Copy the proxy's certificate, wait a few seconds, and place an order:

```bash
docker compose cp proxy:/data/caddy/pki/authorities/local/root.crt .
curl --cacert root.crt https://localhost:8443/api/orders --json '{"tea":"masala","cups":2}'
```

`--json` needs curl 7.82 or newer. With an older one, use `-H 'Content-Type: application/json' -d '...'`.

## Job 2: teach it to wait
**Goal: no customer meets a shop that is only half open.** Take it down, see what stays, and play the accident:

```bash
docker compose down
docker volume ls -f name=chai-counter
docker compose up -d && curl -i --cacert root.crt https://localhost:8443/api/menu
```

You should get `502`. A few seconds later, the same `curl` gives you the menu. **Started is not ready.** (On a very fast or slow computer you can see something else, for example a connection error. Run both lines again.)

| Command | Containers | Network | Volumes (the orders) |
|---|---|---|---|
| `docker compose stop` | stopped, kept | kept | kept |
| `docker compose down` | removed | removed | **kept** |
| `docker compose down -v` | removed | removed | **deleted** |

Now add the health checks, and the order to wait. (The whole file is `2-healthy.yaml`.)

```yaml
  web:
    build: ./web
    depends_on:
      api:
        condition: service_healthy

  api:
    build: ./api
    environment:
      DATABASE_URL: postgresql://chai:chai@db:5432/chai
      REDIS_URL: redis://cache:6379/0
    depends_on:
      db:
        condition: service_healthy
      cache:
        condition: service_healthy
    healthcheck:
      test: ["CMD", "python", "-c", "import urllib.request as u; u.urlopen('http://localhost:8000/health')"]
      interval: 3s
      retries: 10

  db:
    # ... image, environment and volumes stay the same
    healthcheck:
      test: ["CMD", "pg_isready", "-U", "chai"]
      interval: 3s
      retries: 10

  cache:
    image: redis:8-alpine
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 3s
      retries: 10
```

Play the same accident again. This time you get `200` and the menu:

```bash
docker compose down
docker compose up -d && curl -i --cacert root.crt https://localhost:8443/api/menu
docker compose ps
```

## A new price before breakfast
In `api/app/main.py`, change `"cardamom": 35` to `40`, and save. Then:

```bash
docker compose up -d --build
curl --cacert root.crt https://localhost:8443/api/menu
```

Database, cache and proxy say `Running`: Compose left them alone. It replaced `api`, because it changed, and `web`, because it depends on `api`.

## Job 3: hide the password
**Goal: a file you can share.** Put a new password in a file of its own. The folder `secrets/` is in `.gitignore`, so Git never takes it.

```bash
mkdir secrets
printf 'masala-7391' > secrets/db_password.txt
```

This password is for the lab only. Then change the Compose file. (The whole file is `3-secret.yaml`.)

```yaml
  api:
    environment:
      DATABASE_URL: postgresql://chai@db:5432/chai        # no password here any more
      DB_PASSWORD_FILE: /run/secrets/db_password
      REDIS_URL: redis://cache:6379/0
    secrets:
      - db_password

  db:
    environment:
      POSTGRES_USER: chai
      POSTGRES_PASSWORD_FILE: /run/secrets/db_password
      POSTGRES_DB: chai
    secrets:
      - db_password

# at the very bottom, at the left edge
secrets:
  db_password:
    file: ./secrets/db_password.txt
```

```bash
docker compose up -d
docker compose logs api
```

After about 35 seconds: `password authentication failed for user "chai"`. Postgres sets its password only once, on the first start, when its volume is empty. Your volume still has the old one. Change the lock from the inside, and nothing is lost:

```bash
docker compose exec db psql -U chai -c "ALTER USER chai PASSWORD 'masala-7391'"
docker compose up -d
curl --cacert root.crt https://localhost:8443/api/orders
```

Your first order is still there. You may read "just run `docker compose down -v`" on the internet. That also works, because it deletes the database.

**How safe is this?** The password is no longer in the Compose file, in Git, or in `docker inspect`. But anyone who can read your server's files, or who may use Docker on it, can still read it. The `ALTER USER` line also stays in your shell's history.

## Your turn: a window for the cousin
Add one more service, without help:
- image `adminer:5`, a small web page that opens a database
- it listens on port 8080 inside; use 8081 outside, and only for this machine
- it waits until the database is healthy
- write it in a second file, `compose.override.yaml`. Compose reads both files by itself

<details>
<summary>Answer</summary>

```yaml
services:
  adminer:
    image: adminer:5
    ports:
      - "127.0.0.1:8081:8080"
    depends_on:
      db:
        condition: service_healthy
```

```bash
docker compose up -d
docker compose ps --format "table {{.Service}}\t{{.Status}}\t{{.Ports}}"
```

Open http://localhost:8081. System: PostgreSQL. Server: `db`. Username and database: `chai`. Password: the one in your secrets file.

If it does not open, ask the three questions from module 8: is the name right, is it on the same network, is it the right port?
</details>

## Clean up
This removes the lab's containers **and the test orders**:

```bash
docker compose down -v
rm root.crt compose.override.yaml
```

---

# More useful things (not in the video)

## Commands for every day
```bash
docker compose logs -f api             # follow one service, Control C to stop
docker compose exec api sh             # a shell inside a running service
docker compose run --rm --no-deps api python -c "print('hello')"   # a new container for one job
docker compose restart api
docker compose up -d --wait            # come back only when everything is healthy
```

## Watch: edit code and see it at once
Add this under `api`, at the same level as `build`:

```yaml
    develop:
      watch:
        - action: sync+restart
          path: ./api/app
          target: /srv/app
        - action: rebuild
          path: ./api/requirements.txt
```

Run `docker compose watch`, **wait for the line `Watch enabled`**, and then change a price. In the test it was live after two seconds.

## Two networks: hide the database from the web page
```yaml
  proxy:
    networks: [front]
  web:
    networks: [front]
  api:
    networks: [front, back]
  db:
    networks: [back]
  cache:
    networks: [back]

networks:
  front:
  back:
```

`docker compose exec web getent hosts db` now prints nothing: web cannot even find the database. The api still can.

## Settings from a `.env` file
In the Compose file: `- "${SHOP_PORT:-8443}:443"`. In a file named `.env` beside it: `SHOP_PORT=9443`. Without the file, the value is 8443. `docker compose config` prints the file with all values filled in, so do not paste its output anywhere if it holds a password. `.env` is for settings; use a secret for passwords.

## Different files for laptop and server
Compose reads `compose.yaml`, then `compose.override.yaml` on top. On a server, name the files yourself, and the override is left out: `docker compose -f compose.yaml -f compose.prod.yaml up -d`. The later file wins.

## Two more words you may read
- **profiles:** `profiles: [tools]` under a service means it starts only with `docker compose --profile tools up -d`.
- **include:** `include: [other.yaml]` at the top adds another Compose file.

## When something goes wrong
| You see | Usually it means |
|---|---|
| `yaml: ... did not find expected key` or `mapping values are not allowed` | wrong spaces, or a tab |
| `dependency failed to start` | read the logs of the service it names |
| `password authentication failed` | the volume still has the old password (job 3) |
| `502` right after `up` | started, not ready: add the health checks |
| `port is already allocated` | another container has that door |
| your code change is not there | you forgot `--build` |

## Tested, and not tested
Tested on 2026-12-31 with Docker Desktop 4.85 (Engine 29.6.2, Compose 5.3.1) on a Mac: every command in jobs 1 to 3 and "Your turn", watch, the two networks, `.env`, and `run`. **Not tested:** a Linux server, a production file with `-f`, profiles, include, and SELinux systems (there, bind mounts can need `:z`).

## Sources
- Start order: https://docs.docker.com/compose/how-tos/startup-order/
- Secrets: https://docs.docker.com/compose/how-tos/use-secrets/
- Watch: https://docs.docker.com/compose/how-tos/file-watch/
- Several files: https://docs.docker.com/compose/how-tos/multiple-compose-files/merge/
- The Postgres image (password only on the first start): https://hub.docker.com/_/postgres
