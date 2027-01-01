# Module 13 lab sheet: Troubleshooting and performance

**The story.** Eight in the evening. Every order fails in Meera's shop, and nobody has deployed anything. At ten, the film in the cinema next door ends, and the whole street wants chai. You have three jobs: find the cause, open the silent box, and make the shop fast again.

Time: about 45 minutes. **Do jobs 1 to 3 and "Your turn", then stop.** You are ready for module 14. Everything after the line "More useful things" is extra.

## Before you start
- Docker is running, and about 1 GB of its memory is free. Ports 8443 and 8090 must be free.
- Get the Chai Counter folder at tag `m12`, beside the folder `containerization-masterclass-labs`. Open a terminal in the Chai Counter folder.
- **Did you run Chai Counter before?** `docker volume ls -f name=chai-counter` shows its old volumes. This lab adds orders to them, and the clean up at the end deletes them. Remove them first only if you do not need the orders. An old volume can also have another password: see the table at the end.

Let the evening happen. This takes two or three minutes:

```bash
git switch -c evening                     # your own branch, so main stays clean
cp -R ../containerization-masterclass-labs/13-troubleshooting-and-performance/kitchen kitchen              # the cousin's program, for your repairs
sh ../containerization-masterclass-labs/13-troubleshooting-and-performance/evening.sh
```

The script gives every container a limit (look at `mem_limit` and `cpus` in `compose.yaml`), starts the shop and the cousin's kitchen screen, and sends orders until something breaks. Try not to read how it breaks.

## The ladder
Always from the bottom, and one step at a time.

| Step | Question | Command |
|---|---|---|
| 1 State | Is it running? | `docker compose ps -a`, `docker ps -a` |
| 2 Logs | What did it say? | `docker compose logs --tail 20 NAME` |
| 3 Inspect | What does Docker know? | `docker inspect NAME` |
| 4 Inside | What does it look like from inside? | `docker exec`, or a helper container |

**Do not restart first.** A restart can wash away the clues, and the cause is still there.

## Job 1: find the cause
**Goal: a proven cause, not a lucky restart.**

```bash
docker compose ps --format "table {{.Service}}\t{{.Status}}"        # four lines. The shop has five parts
docker compose ps -a --format "table {{.Service}}\t{{.Status}}"     # -a also shows what has stopped
docker compose logs --tail 3 cache
docker inspect -f '{{.State.OOMKilled}} {{.State.ExitCode}}' chai-counter-cache-1
curl --cacert root.crt "https://localhost:8443/api/orders?limit=4"
```

- `api` says `unhealthy`, because its health check also asks the cache. The one who complains is not always the one who is ill.
- `true 137`: the cache wanted more than its 32 MB, and the kernel killed it. 137 is 128 + 9, and signal 9 is kill.
- The kitchen screen kept a photo of every order in the cache, without an end time.
- The failed orders are in the database, and some are there twice. The api saved the order first, and then failed at the counter.

**Repair 1: the cache.** In `compose.yaml`, under `cache`, change the limit, and add one line:

```yaml
    mem_limit: 64m
    command: redis-server --maxmemory 16mb --maxmemory-policy volatile-lru --save ""
```

- `--maxmemory 16mb` is the cache's own limit for data. Keep it well below the limit of the container, because Redis needs memory for itself too.
- `volatile-lru`: when the cache is full, the things **with an end time** that nobody used for the longest time leave first. `allkeys-lru` could also throw away the cup counter.
- `--save ""`: do not write the data to disk. This cache lives in memory only, so a copy would only use more memory.

In `kitchen/kitchen.py`, give every photo an end time: `KEEP = 3600`.

**Repair 2: the api.** In `api/app/main.py`, a lost count must not stop an order:

```python
    try:
        cache.incrby("cups_today", order.cups)
    except redis.RedisError:
        print(f"order {row[0]}: saved, but not counted", flush=True)
```

Do the same in `stats()` (return `{"cups_today": None}`), and take `cache.ping()` out of `health()`, because the shop can now sell without the cache. Too much typing? The finished files are in `../containerization-masterclass-labs/13-troubleshooting-and-performance/repaired`, and at tag `m13` of Chai Counter. (The finished `compose.yaml` also has the repair of job 3.)

```bash
docker compose up -d --build --wait
sh test.sh local/chai-api:latest                                    # the test from module 12
docker build -q -t kitchen-screen kitchen
docker rm -f kitchen-screen
docker run -d --name kitchen-screen --network chai-counter_default -p 8090:8000 kitchen-screen
```

**Prove it.** Make the same fault again, on purpose:

```bash
docker compose stop cache
curl --cacert root.crt https://localhost:8443/api/orders --json '{"tea":"masala","cups":1}'
docker compose logs api | grep counted                              # saved, but not counted
docker compose start cache
```

The counter begins again at zero, because this cache forgets everything when it stops. The orders are in the database, so the real number can always be counted again.

## Job 2: open the silent box
**Goal: look inside a container that has no shell.**

```bash
curl localhost:8090                                                 # connection reset
docker logs kitchen-screen                                          # empty
docker exec kitchen-screen sh                                       # "sh": executable file not found
docker run --rm --network container:kitchen-screen alpine:3.22 wget -qO- http://127.0.0.1:8000
docker run --rm --network container:kitchen-screen alpine:3.22 netstat -ltn
```

`--network container:NAME` puts a helper into the network of another container. The helper brings the tools, and the silent box is not changed.

`127.0.0.1:8000` means that the program listens only to itself. A published port comes from outside, so nobody answers. (The second line, `127.0.0.11`, is Docker's own phone book.)

**Repair:** in `kitchen/kitchen.py`, write `LISTEN = "0.0.0.0"`. Then build it, remove the old container, and start it again with the last three commands of repair 2. `curl localhost:8090` shows the page.

## Job 3: make it fast again
**Goal: measure, change one thing, measure again.**

```bash
sh ../containerization-masterclass-labs/13-troubleshooting-and-performance/rush.sh                                                   # sixty customers at the same moment
sh ../containerization-masterclass-labs/13-troubleshooting-and-performance/rush.sh 20                                                # the same, twenty times. In a second terminal:
docker stats --no-stream --format "table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.BlockIO}}"
docker compose exec api grep throttled /sys/fs/cgroup/cpu.stat      # ask two times
```

The api stands at about 10 percent, because `cpus: 0.1` is all it may have. It works for 10 milliseconds, and then it waits for 90. `nr_throttled` counts how often it had to stop, and `throttled_usec` how long, in millionths of a second.

**Repair:** in `compose.yaml`, under `api`, write `cpus: 1`. Nothing else. Then:

```bash
docker compose up -d --wait
sh ../containerization-masterclass-labs/13-troubleshooting-and-performance/rush.sh
docker compose exec api grep throttled /sys/fs/cgroup/cpu.stat
```

Our numbers, on one laptop. Yours will be different, but the jump should be as clear:

| | Average wait | Longest wait | `nr_throttled` |
|---|---|---|---|
| one tenth of a processor, one rush | 0.36 s | 0.89 s | |
| the same, again and again | 0.6 to 1.9 s | up to 3.1 s | 430, and growing |
| one whole processor | 0.04 to 0.12 s | up to 0.16 s | 4 |

## Your turn: the lost name
```bash
sh ../containerization-masterclass-labs/13-troubleshooting-and-performance/lost-name.sh
curl localhost:8090
docker logs --tail 2 kitchen-screen
```

The page opens, but there are no orders, and the log says `api: Name or service not known`. Climb the ladder. Write down the **cause** and the **repair** before you open the answer.

<details>
<summary>Answer</summary>

```bash
docker inspect -f '{{json .NetworkSettings.Networks}}' kitchen-screen
docker network connect chai-counter_default kitchen-screen
curl localhost:8090
```

**Cause:** the container is in the network `bridge`, the default one. It has no phone book, so nobody there knows the name `api`. The flag `--network chai-counter_default` was forgotten. **Repair:** connect it to the network of the shop. It works without a restart. Next time, put the kitchen screen into `compose.yaml`, so nobody can forget the flag.
</details>

## Clean up
This deletes the shop, the kitchen screen, and **all orders in the volume**:

```bash
sh ../containerization-masterclass-labs/13-troubleshooting-and-performance/morning.sh
git stash -u                              # puts your changes aside
git switch main
```

---

# More useful things (not in the video)

## The incident note
Write it the same evening, in four lines. It is not about who did it.

```text
What happened:   20:00 to 20:30, every order failed, and some were saved twice.
Cause:           the cache was full of photos without an end time, and the kernel killed it (137, OOMKilled).
Repair:          a limit for the cache, an end time for photos, and the api sells without the cache.
Next time:       an alert when a container has stopped. New programs go into compose.yaml.
```

## What the exit code tells you
| Code | Meaning | Look at |
|---|---|---|
| 0 | it finished, without an error | should it have stopped at all? |
| 1, 2 ... | the program itself reported an error | the log |
| 125 | Docker could not start the container | your `docker run` command, for example a port in use |
| 126 | the command was found, but may not run | `chmod +x`, the right file |
| 127 | the command was not found | a typing mistake, or the image does not have it |
| 137 | 128 + 9, killed | `OOMKilled`. `false` means that somebody else sent it, often `docker stop` after its 10 seconds |
| 139 | 128 + 11, a crash inside the program | the program, or the wrong processor type |
| 143 | 128 + 15, asked to stop, and it stopped | nothing, this is normal |

An out of memory kill can also give another code, when the main program survives (module 3). So always check `OOMKilled` too.

## Four more faults to practice
Make each one, climb the ladder, and then repair it. Every name starts with `m13-`.

**1. It restarts again and again.**
```bash
docker run -d --name m13-loop --restart on-failure alpine:3.22 sh -c "echo no config found; exit 1"
docker ps -a --filter name=m13-loop
docker inspect -f '{{.RestartCount}} {{.State.ExitCode}}' m13-loop
docker logs --tail 3 m13-loop
docker update --restart no m13-loop       # stop the loop first, then you can read in peace
```

**2. The port is taken.**
```bash
docker run -d --name m13-one -p 8099:80 nginx:1.29-alpine
docker run -d --name m13-two -p 8099:80 nginx:1.29-alpine
```
`port is already allocated`. `docker ps --filter publish=8099` shows who has it. `m13-two` exists, but it never started: its state is `Created`. Remove it, and choose another port.

**3. Permission denied in a volume.**
```bash
docker run --rm --user 10001 -v m13-data:/data alpine:3.22 touch /data/orders.txt
docker run --rm -v m13-data:/data alpine:3.22 ls -ldn /data
```
The folder belongs to user 0, and the program runs as 10001. Give the folder to that user. Do not run the program as root.
```bash
docker run --rm -v m13-data:/data alpine:3.22 chown 10001 /data
```

**4. Somebody writes all the time.**
```bash
docker run -d --name m13-writer -v m13-data:/data alpine:3.22 \
  sh -c "while true; do dd if=/dev/zero of=/data/big bs=1M count=100 conv=fsync 2>/dev/null; sleep 1; done"
docker stats --no-stream --format "table {{.Name}}\t{{.CPUPerc}}\t{{.BlockIO}}"
```
Ask two times, ten seconds apart. The second number of `BLOCK I/O` is what was written, and for `m13-writer` it grows by hundreds of megabytes. The processor is almost quiet.

Clean up:
```bash
docker rm -f m13-loop m13-one m13-two m13-writer
docker volume rm m13-data
```

## More ways into a silent box
```bash
docker run --rm --pid container:kitchen-screen alpine:3.22 ps                   # its list of processes
docker run --rm --pid container:kitchen-screen --cap-add SYS_PTRACE \
  alpine:3.22 head -6 /proc/1/root/kitchen.py                                   # its files
```

On a Linux server, `nsenter` needs no helper image. It uses the tools of the server inside the network of the container:

```bash
sudo nsenter -t "$(docker inspect -f '{{.State.Pid}}' kitchen-screen)" -n ss -ltn
```

Docker Desktop also has `docker debug NAME`. We did not use it here.

## When memory is almost full
`docker compose exec cache cat /sys/fs/cgroup/memory.events` shows two useful lines. `max` counts how often the container touched its limit, and `oom_kill` how often the kernel killed something. If `max` grows, the container is already slow, because the kernel must search for free memory. That is your early warning.

## When something goes wrong
| You see | Usually it means |
|---|---|
| `port is already allocated` in `evening.sh` | 8443 or 8090 is in use. Free it, run `morning.sh`, and start again |
| the container name `/kitchen-screen` is already in use | an old one is still there: `docker rm -f kitchen-screen` |
| the api never gets healthy, and its log says `password authentication failed` | an old `dbdata` volume with another password. If you do not need its orders: `docker compose down -v` |
| your repair changes nothing | you did not build again, or you started the old container |
| `curl` does not know `--json` | curl is older than 7.82. Use `-H 'Content-Type: application/json' -d '...'` |

## Tested, and not tested
**Tested on 2027-01-01:** Docker Desktop 29.6.2 on a Mac with Apple silicon, Compose 5.3.1, Chai Counter at tag `m12` with the lab files of this module. All commands of jobs 1 to 3, "Your turn", the exit codes 0, 1, 125, 126, 127, 137 and 143, and the four extra faults were run. The real output is in the course's recordings.

**Not tested:** a real Linux server, so the `nsenter` command was run from a helper container and not with `sudo`. Exit code 139, `docker debug`, and an older curl were not tried. The repairs were tested with the finished files. Nobody has timed the lab with a learner.

## Sources
- Compose `ps`: https://docs.docker.com/reference/cli/docker/compose/ps/
- Exit codes of `docker run`: https://docs.docker.com/engine/containers/run/#exit-status
- Limits for memory and processor: https://docs.docker.com/engine/containers/resource_constraints/
- `--network container:`: https://docs.docker.com/engine/network/#container-networks
- Names in the default network: https://docs.docker.com/engine/network/drivers/bridge/
- `cpu.stat` and `memory.events`: https://docs.kernel.org/admin-guide/cgroup-v2.html
- What Redis removes when it is full: https://redis.io/docs/latest/develop/reference/eviction/
- Distroless images: https://github.com/GoogleContainerTools/distroless
