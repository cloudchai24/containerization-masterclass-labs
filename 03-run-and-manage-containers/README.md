# Module 3 lab sheet: Run and manage containers

Goal: run a container that stays inside its limits, comes back after a crash, and tells you how it is.
Time: about 25 minutes for the main part. The bonus takes about 5 more, and it is optional.

**New to Docker? Do parts 1 to 6 and "Your turn", then stop.** You are ready for module 4. Everything after the line "Bonus" is extra.

Chai Counter: we use only its database, PostgreSQL. No files from the repo are needed.

## Before you start
- Docker works. Check: `docker version` shows a Client and a Server.
- Docker Hub: this lab pulls `alpine:3.22` and `postgres:17-alpine`. The second one is bigger, so pull it first: `docker pull postgres:17-alpine`.
- Every container here has a name that starts with `m03-`. Remove only those.
- Your IDs, times and memory numbers will differ from the video. Real `docker ps` output also has the columns COMMAND and PORTS. The video leaves them out to keep the text large.

## Part 1: The life of a container
```bash
docker create --name m03-life alpine:3.22 sleep 300
docker ps -a
docker start m03-life
docker ps
docker stop m03-life
docker inspect -f '{{.State.ExitCode}}' m03-life
docker run --name m03-typo alpine:3.22 nosuchcmd
docker rm m03-life m03-typo
```
You should see the status `Created`, then `Up`. The stop takes ten seconds, because `sleep` does not listen to the polite signal. The exit code is `137`. The last run ends with `executable file not found in $PATH`.

| Exit code | Meaning |
|---|---|
| 0 | Finished well |
| 1, 2, 3 ... | The program's own error. Read its logs |
| 127 | Command not found in the image |
| 137 | Ended by force (128 + signal 9) |

## Part 2: Look inside
```bash
docker run -d --name m03-talk -e GREETING=hello alpine:3.22 sh -c 'while true; do echo $GREETING; sleep 1; done'
docker logs --tail 3 m03-talk
docker logs -f m03-talk
docker exec -it m03-talk sh
docker rm -f m03-talk
```
Stop the live logs with Control + C. Inside the shell, try `hostname` and `echo $GREETING`, then type `exit`. The container keeps running until you remove it.

## Part 3: Limits
```bash
docker run -d --name m03-lim --memory 64m --cpus 0.5 --pids-limit 100 alpine:3.22 sleep 300
docker stats --no-stream m03-lim
docker run --name m03-oom --memory 20m alpine:3.22 tail /dev/zero
docker inspect -f '{{.State.OOMKilled}} {{.State.ExitCode}}' m03-oom
docker rm -f m03-lim m03-oom
```
`docker stats` shows a limit of `64MiB`. Inspect prints `true 137`: out of memory. `false 137` means something else used force, such as `docker kill`.

## Part 4: Restart and health
```bash
docker run -d --name m03-up --restart unless-stopped alpine:3.22 sh -c 'sleep 5; exit 1'
```
Wait 15 seconds, then:
```bash
docker ps
docker inspect -f '{{.RestartCount}}' m03-up
docker stop m03-up
docker ps -a
docker rm m03-up
```
The program crashes every five seconds, and Docker starts it again. After `docker stop` it stays down.

```bash
docker run -d --name m03-hc --health-cmd 'test -f /tmp/ok' --health-interval 2s --health-retries 2 alpine:3.22 sh -c 'touch /tmp/ok; sleep 300'
docker ps
docker exec m03-hc rm /tmp/ok
```
Wait five seconds, then:
```bash
docker ps
docker rm -f m03-hc
```
First `(healthy)`, then `(unhealthy)`, and still `Up`. A health check only reports. It does not restart anything.

## Part 5: Clean up safely
```bash
docker system df
```
| Command | What it removes |
|---|---|
| `docker container prune` | All stopped containers |
| `docker image prune` | Images with no name (dangling) |
| `docker image prune -a` | Every image that no container uses |
| `docker volume prune` | Unused volumes with no name. With `-a`, all unused volumes, also named ones. **This deletes data** |
| `docker system prune` | Stopped containers, unused networks, dangling images and unused build cache. Not volumes, unless you add `--volumes` |

Each one asks before it deletes. Read the list first. On a shared machine, remove your own things by name instead.

## Part 6: Guided lab, a healthy database
```bash
docker run -d --name m03-db \
  --memory 256m --cpus 1 \
  --restart unless-stopped \
  -e POSTGRES_USER=chai -e POSTGRES_PASSWORD=chai \
  --health-cmd 'pg_isready -U chai' --health-interval 5s \
  --health-retries 5 --health-start-period 10s postgres:17-alpine
docker ps
docker exec m03-db psql -U chai -c 'select 1 as ok'
docker stats --no-stream m03-db
```
The status goes from `(health: starting)` to `(healthy)` in about ten seconds. If `psql` says the database is starting up, wait a few seconds and try again. `chai` is only a lab password.

## Your turn: why did it stop?
```bash
docker run -d --name m03-db2 -e POSTGRES_USER=chai postgres:17-alpine
```
Find the reason before you read on. Use one command for the status, and one for what the program said.

**Answer.** `docker ps -a` shows `Exited (1)`. `docker logs m03-db2` says that the superuser password is not specified. The fix is `-e POSTGRES_PASSWORD=...`.

Clean up. `-v` also removes the unnamed volume that Postgres made for its data:
```bash
docker rm -f -v m03-db m03-db2
```

**Your plan when something stops:** 1. `docker ps -a`, did it stop? 2. `docker logs`, what did it say? 3. `docker inspect`, how did it end?

---

# Bonus (optional)

## The strange crash
```bash
docker run -d --name m03-db3 -e POSTGRES_PASSWORD=chai --memory 8m postgres:17-alpine
docker ps -a
docker logs --tail 6 m03-db3
docker inspect -f '{{.State.OOMKilled}} {{.State.ExitCode}}' m03-db3
docker rm -f -v m03-db3
```
Inspect prints `true 1`. It ran out of memory, but the exit code is not 137. The kernel ended a helper process, not the main program. The main program saw that, gave up, and ended by itself with code 1. So always read `OOMKilled` together with the exit code.

## More useful commands (not in the video)
Start one container to try these on: `docker run -d --name m03-x alpine:3.22 sleep 600`. When you finish: `docker rm -f m03-x`.

**Pause and unpause.** Freezes the program and keeps its memory. The status says `(Paused)`.
```bash
docker pause m03-x
docker unpause m03-x
```
**Replace the program that starts.** Useful when an image does not start and you want a shell.
```bash
docker run --rm --entrypoint /bin/sh alpine:3.22 -c 'echo entry'
```
**Open files.** Since Engine 29, the default limit on a Linux server is 1,024 open files, where it used to be over a million. Some databases need more:
```bash
docker run --rm --ulimit nofile=4096:4096 alpine:3.22 sh -c 'ulimit -n'
```
**Restart only after an error, at most three times:**
```bash
docker run -d --name m03-fail --restart on-failure:3 alpine:3.22 sh -c 'exit 1'
docker inspect -f '{{.State.Status}} {{.RestartCount}}' m03-fail
docker rm m03-fail
```
After a few seconds it prints `exited 3`.

**Copy a file in or out:**
```bash
echo hi > note.txt
docker cp note.txt m03-x:/tmp/
docker cp m03-x:/tmp/note.txt .
```
**See what happened to a container:**
```bash
docker events --since 10m --until 0s --filter container=m03-x
```
**More than one value from inspect:**
```bash
docker inspect -f '{{.Name}} {{.State.Status}} {{.HostConfig.RestartPolicy.Name}}' m03-x
```
**Newer logs only:** `docker logs --since 5m m03-x`

**Other exit codes:** 139 means the program crashed on a memory error (128 + 11). 143 means it ended on SIGTERM (128 + 15).

**Health check defaults:** every 30 seconds, 30 seconds to answer, 3 failures in a row.

## Check yourself
- When does a container end?
- What is the difference between `docker stop` and `docker kill`?
- A container shows `Up 2 hours (unhealthy)`. Did Docker restart it?
- Which three commands do you run when a container has stopped?
- Bonus: why can a memory kill give exit code 1?

## If something goes wrong
- `The container name "/m03-..." is already in use`: remove the old one with `docker rm -f` and its name.
- `docker exec`: `container ... is not running`: it has stopped. Read `docker logs`.
- `docker exec -it`: `cannot attach stdin to a TTY-enabled container`: you are not in a real terminal. Use a normal terminal window.
- `docker rm`: `container is running`: stop it first, or use `docker rm -f`.

## What was tested, and what was not
- Tested on Docker Desktop 4.85, Engine 29.6.2, Apple silicon, 2026-12-27 and 28: parts 1 to 6, "Your turn", the strange crash, pause, entrypoint, ulimit, `on-failure:3`, copying a file in and out, events, inspect with three values, `logs --since`.
- Not tested: `docker logs -f` in a live terminal, the prune commands (only their `--help` was read), a reboot with `unless-stopped`, the 1,024 open-file default on a Linux server, Windows, Intel machines.
- Sources: docs.docker.com/engine/containers/start-containers-automatically, docs.docker.com/reference/cli/docker/container/stop, docs.docker.com/reference/cli/docker/system/prune, docs.docker.com/reference/dockerfile (health check), docs.docker.com/engine/release-notes/29.
