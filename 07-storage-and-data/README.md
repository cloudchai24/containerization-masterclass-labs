# Module 7 lab sheet: Storage and data

**The story.** Meera owns the tea shop. An update emptied her order list, and she opens at nine. You have three jobs: find the orders, give them a safe home, and get ready for the worst day.
Time: about 35 minutes. The bonus takes about 10 more, and it is optional.

**New to Docker? Do jobs 1 to 3, then stop.** You are ready for module 8. Everything after the line "Bonus" is extra.

## Before you start
- Docker works. Check: `docker version` shows a Client and a Server.
- This lab pulls `postgres:17-alpine` and `alpine:3.22`. For the bonus, also `postgres:18-alpine`.
- Your containers and named volumes here start with `m07-`. Part 1 also makes volumes with random names: write those names down.
- Run every command from the same new, empty folder, so `orders.sql` is easy to find.
- After each `docker run` of Postgres, wait a few seconds before the next command.

## Job 1: Find the orders
**Goal: see where Postgres really writes.** Start the database with no `-v`, like last night, and add three orders:
```bash
docker run -d --name m07-db -e POSTGRES_USER=chai -e POSTGRES_PASSWORD=chai -e POSTGRES_DB=chai \
  postgres:17-alpine
```
```bash
docker exec m07-db psql -U chai -d chai -c "CREATE TABLE orders (id SERIAL PRIMARY KEY, tea TEXT, cups INT, total INT);"
docker exec m07-db psql -U chai -d chai -c "INSERT INTO orders (tea, cups, total) VALUES ('masala',2,60), ('ginger',1,25), ('cardamom',3,105);"
docker inspect m07-db --format '{{json .Mounts}}'
```
`Destination` is the folder inside the container. `Source` is the real folder outside it (on a Mac, inside Docker Desktop's hidden virtual machine). `Name` is long and random: an **anonymous volume**. **Copy that name now.** You need it in a minute.

**Make the mistake.** Do last night's update:
```bash
docker stop m07-db && docker rm m07-db
docker run -d --name m07-db -e POSTGRES_USER=chai -e POSTGRES_PASSWORD=chai -e POSTGRES_DB=chai \
  postgres:17-alpine
```
```bash
docker exec m07-db psql -U chai -d chai -c "SELECT id, tea, cups, total FROM orders;"
docker volume ls
```
`relation "orders" does not exist`. But the old volume is still in the list, next to a new, empty one. (Your list may show other volumes too.)

**Do not run `docker volume prune` now.** It deletes every anonymous volume that no container uses, and that is where the orders are.

**Rescue the orders.** Put your copied name in place of `OLD_NAME`:
```bash
docker rm -f m07-db
docker run -d --name m07-db -v OLD_NAME:/var/lib/postgresql/data postgres:17-alpine
```
```bash
docker exec m07-db psql -U chai -d chai -c "SELECT id, tea, cups, total FROM orders;"
```
All three are back. The three `-e` settings are not needed: Postgres reads them only when the volume is empty.

Lost the name? `docker volume inspect -f '{{.CreatedAt}}' NAME` shows when a volume was made. You can also look inside one: `docker run --rm -v NAME:/d:ro alpine:3.22 ls -la /d`.

## Job 2: Give them a safe home
**Goal: run the same update again, and lose nothing.** Copy first, then move:
```bash
docker exec m07-db pg_dump -U chai -d chai > orders.sql
grep -A 3 COPY orders.sql
```
```bash
docker volume create m07-data
docker rm -f m07-db
docker run -d --name m07-db -e POSTGRES_USER=chai -e POSTGRES_PASSWORD=chai -e POSTGRES_DB=chai \
  -v m07-data:/var/lib/postgresql/data postgres:17-alpine
```
```bash
docker exec -i m07-db psql -U chai -d chai < orders.sql
```
Now the update that emptied the list:
```bash
docker stop m07-db && docker rm m07-db
docker run -d --name m07-db -e POSTGRES_USER=chai -e POSTGRES_PASSWORD=chai -e POSTGRES_DB=chai \
  -v m07-data:/var/lib/postgresql/data postgres:17-alpine
```
```bash
docker exec m07-db psql -U chai -d chai -c "SELECT id, tea, cups, total FROM orders;"
```

| Part | What it means |
|---|---|
| `-v` | Mount a volume or a bind mount |
| `m07-data` | The source: a plain name means a volume |
| `/var/lib/postgresql/data` | The folder inside the container (Postgres 17 and older) |
| `-e` | Send a setting into the container |
| `-i` | Keep the input open, so a file can flow in with `<` |

## Meera changes a price: a bind mount
**Goal: let a person edit a file that a container uses.**
```bash
mkdir menu && echo "masala 30" > menu/prices.txt
docker run --rm -v "$PWD/menu:/menu:ro" alpine:3.22 cat /menu/prices.txt
echo "masala 35" > menu/prices.txt
docker run --rm -v "$PWD/menu:/menu:ro" alpine:3.22 cat /menu/prices.txt
```
`ro` means read only. See it refuse:
```bash
docker run --rm -v "$PWD/menu:/menu:ro" alpine:3.22 sh -c 'echo x > /menu/prices.txt'
```
`Read-only file system`. The rule: a person edits the files, use a bind mount. A program owns them, use a volume.

## The report that would not save: permission denied
**Goal: save the report without opening the folder to everyone.**
```bash
docker run --rm --user 1000:1000 -v m07-reports:/data alpine:3.22 touch /data/report.txt
docker run --rm -v m07-reports:/data alpine:3.22 ls -ld /data
```
The folder belongs to root (0), and we are 1000. Change the owner, never `chmod 777`:
```bash
docker run --rm -v m07-reports:/data alpine:3.22 chown 1000:1000 /data
docker run --rm --user 1000:1000 -v m07-reports:/data alpine:3.22 sh -c "touch /data/report.txt && ls -ln /data"
```
Postgres never complains, because its image starts as root, sets the owner, then switches to its own user (`docker exec m07-db id postgres`: number 70 on Alpine).

## Job 3: The worst day (your turn)
The server is gone: the container, and the volume. Bring every order back from `orders.sql`. Try it before you read on.

<details><summary>Solution</summary>

```bash
docker rm -f m07-db
docker volume rm m07-data
docker volume create m07-data
docker run -d --name m07-db -e POSTGRES_USER=chai -e POSTGRES_PASSWORD=chai -e POSTGRES_DB=chai \
  -v m07-data:/var/lib/postgresql/data postgres:17-alpine
```
```bash
docker exec -i m07-db psql -U chai -d chai < orders.sql
docker exec m07-db psql -U chai -d chai -c "SELECT id, tea, cups, total FROM orders;"
```
Three orders, back from one small file. A backup you have never tested is only a hope.
</details>

---

# Bonus (optional): the update that refuses
```bash
docker stop m07-db && docker rm m07-db
docker run --name m07-18 -e POSTGRES_PASSWORD=chai -v m07-data:/var/lib/postgresql/data postgres:18-alpine
```
Postgres 18 refuses to start on files from 17. It did not touch your orders. Start 17 again and look:
```bash
docker rm m07-18
docker run -d --name m07-db -v m07-data:/var/lib/postgresql/data postgres:17-alpine
```
```bash
docker exec m07-db psql -U chai -d chai -c "SELECT id, tea, cups, total FROM orders;"
```
The way forward is job 3 with a new number: dump from 17, start 18 on an **empty** volume, load the file. **In Postgres 18 the image uses a new folder: mount the volume at `/var/lib/postgresql`, without `/data`.**
```bash
docker exec m07-db pg_dump -U chai -d chai > orders.sql
docker rm -f m07-db
docker run -d --name m07-18 -e POSTGRES_USER=chai -e POSTGRES_PASSWORD=chai -e POSTGRES_DB=chai \
  -v m07-data18:/var/lib/postgresql postgres:18-alpine
```
```bash
docker exec -i m07-18 psql -U chai -d chai < orders.sql
docker exec m07-18 psql -U chai -d chai -c "SELECT id, tea, cups, total FROM orders;"
```

**`pg_upgrade`** is a faster path for big databases. It needs both versions at once, which is more setup than fits here. See issue 37 of `docker-library/postgres` on GitHub before using it on real data.

Minor versions (`17.1` to `17.2`) use the same files. Only the first number is a major version.

## Clean up
Remove only what this lab made. An error for something you did not create is fine.
```bash
docker rm -f m07-db m07-18
docker volume rm m07-data m07-data18 m07-reports
```
Then remove the two volumes with random names from job 1, by name: `docker volume rm NAME`. Check the names first with `docker volume ls`.

# More useful things (not in the video)

**The `--mount` flag.** Does the same job as `-v`, with named parts instead of a colon-separated string:
```bash
docker run --rm --mount type=volume,source=m07-data,target=/var/lib/postgresql/data postgres:17-alpine echo ok
```
One real difference: if a **bind mount**'s source folder does not exist, `--mount` refuses with an error (`bind source path does not exist`). `-v` quietly creates it, owned by root — on Docker Desktop at least; test this on your own Linux server before relying on it, since the two can differ.

**tmpfs**, for scratch files or a secret you never want written to disk:
```bash
docker run --rm --tmpfs /scratch:size=16m alpine:3.22 df -h /scratch
```
Shows `tmpfs`, `16.0M`. These files live in the host's memory and vanish the moment the container stops.

**SELinux labels.** On Fedora, RHEL and other SELinux-enabled distributions, a bind mount can be blocked even when the user numbers match, because every file carries a security label. Add `:z` to a mount to let every container share the folder, or `:Z` to give it to one container only:
```bash
docker run --rm -v /some/host/path:/data:z alpine:3.22 ls /data
```
Ubuntu does not enable SELinux by default, and Docker Desktop hides this entirely, so you may never meet this error. Not tested here (no SELinux on this machine) — this is from Docker's own documentation.

**NFS volumes.** A volume can also live on a network file server, shared by several Docker hosts:
```bash
docker volume create --driver local \
  --opt type=nfs --opt o=addr=NFS_SERVER_IP,rw --opt device=:/exported/path m07-nfs
```
Useful for a small cluster without a full orchestrator. The network becomes part of your database's reliability, so test failure modes (a slow or unreachable NFS server) before trusting it with production data.

**Moving a volume to another server.** Docker has no built-in "copy this volume to that machine" command. The usual way is a throwaway container plus `tar`:
```bash
docker run --rm -v m07-data:/from alpine:3.22 tar -C /from -czf - . > m07-data.tar.gz
# on the other server
docker volume create m07-data
docker run --rm -v m07-data:/to -i alpine:3.22 tar -C /to -xzf - < m07-data.tar.gz
```
For a running database, stop it first (or use `pg_dump`/`pg_restore` instead, which is safer and does not need the database to be offline for as long).

## Check yourself
- Why was Meera's list empty after the update, when nothing was deleted?
- Why is `docker volume prune` dangerous at that moment?
- What is the difference between a volume and a bind mount?
- A container fails with `Permission denied`. What are the two numbers that must match?
- Why is `chmod 777` the wrong fix?
- What makes a database backup trustworthy?
- Bonus: why does Postgres refuse to start on a volume from an older major version?

## If something goes wrong
- `volume is in use`: a container still uses it. `docker rm -f` the container first.
- The database never answers `psql`: give it a few more seconds after `docker run`; the first start is slower than a restart.
- `relation "orders" does not exist` on restore: the dump did not actually run, or you restored into the wrong database name. Check with `docker exec m07-db psql -U chai -d chai -c "\dt"`.

## What was tested, and what was not
- Tested on Docker Desktop, Engine 29.6.2, Apple silicon, 2026-12-29: every command in jobs 1 to 3, the price, the report and the bonus (17 to 18.7 with dump and load), `--mount`, and tmpfs.
- Not tested: what `docker volume prune` deletes (from the Docker docs), a real Linux server (`-v` creating a missing bind-mount folder as root, and whether that matches Docker Desktop), SELinux `:z`/`:Z` (no SELinux on this machine), `pg_upgrade`, NFS volumes, and moving a volume between two real servers.
- Sources: docs.docker.com/engine/storage, docs.docker.com/engine/storage/volumes, docs.docker.com/engine/storage/bind-mounts, docs.docker.com/engine/storage/tmpfs, hub.docker.com/_/postgres, github.com/docker-library/postgres (issue 37, on `pg_upgrade`).
