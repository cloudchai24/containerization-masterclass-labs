# Module 11 lab sheet: Run a Docker server

**The story.** Saturday, ten in the morning. People can read Meera's menu, but nobody can order. Nothing in the code is broken. At twelve, a wedding wants two hundred cups. You have three jobs: find the full disk, limit the logs, and get a warning early.

Time: about 60 minutes, and about 10 of them are waiting. **Do jobs 1 to 3, the upgrade and "Your turn", then stop.** You are ready for module 12. Everything after the line "More useful things" is extra.

**We fill a disk in this lab. Only a small practice disk.** The "server" is one throwaway container with Ubuntu, systemd and its own Docker. Its Docker keeps everything on a disk of 5 GB, which is only a file. **Never run this lab on a real server.**

## Before you start
- You need Docker on your computer, about 8 GB of free disk space, and 1.5 GB of memory. On Windows, run the scripts in a WSL terminal.
- Get this folder with its files, and the Chai Counter folder.
- Ports 19443 and 19081 must be free.

Make the server. This takes a few minutes:

```bash
bash make-server.sh /path/to/chai-counter
docker exec -it -w /root/chai-counter m11-host bash
```

You are now **on the server**. Every command below runs there, not on your laptop. (Here you are root, so `sudo` is not needed. On a real server it is.) Now let three weeks go by. The script fills the small disk, and it stops by itself if Docker is not on that disk:

```bash
bash ~/m11/three-weeks-later.sh
```

Wait for the line "The phone rings". This takes three to five minutes.

## Job 1: find the full disk
**Goal: from "I cannot order" to one file.** Do what a customer does, and then ask the database:

```bash
curl --cacert root.crt https://localhost:8443/api/menu
curl -i --cacert root.crt https://localhost:8443/api/orders --json '{"tea":"masala","cups":2}'
docker compose ps
docker compose logs --tail 3 db
```

The menu works, the order gives `500`, everything is `healthy`, and the database says `No space left on device`. So look at the disk:

```bash
df -h /var/lib/docker
docker system df
sudo du -h -d 1 /var/lib/docker
sudo du -h -d 1 /var/lib/docker/containers
docker ps
docker logs --tail 3 board
```

`docker system df` does **not** show the logs. That is why you measure with `du`. The long number of the biggest folder is a container ID, and `docker ps` shows its name.

Now make the mistake from the video, and then repair it:

```bash
sudo rm $(docker inspect --format '{{.LogPath}}' board)
df -h /var/lib/docker                 # still 100%
docker rm -f board
df -h /var/lib/docker                 # the space is back
curl --cacert root.crt https://localhost:8443/api/orders --json '{"tea":"masala","cups":2}'
```

`rm` removes only the name of the file. Docker still has the file open, so Linux keeps the space. When the container is removed, Docker closes the file.

## Job 2: a limit for every log
**Goal: no container can fill the disk with its log.** Make the file `/etc/docker/daemon.json`. (`daemon.json` beside this sheet.)

```json
{
  "live-restore": true,
  "log-driver": "json-file",
  "log-opts": {
    "max-size": "10m",
    "max-file": "3"
  }
}
```

| Setting | What it means |
|---|---|
| `live-restore` | containers keep running while Docker itself restarts |
| `log-driver` | who writes the logs. `json-file` is the default |
| `max-size` | how big one log file may get |
| `max-file` | how many files Docker keeps. The oldest one goes first. The number needs quotes |

First try the broken file, to see the error. Then the right one:

```bash
sudo cp ~/m11/daemon.broken.json /etc/docker/daemon.json
sudo dockerd --validate               # invalid character '"' after object key:value pair
sudo cp ~/m11/daemon.json /etc/docker/daemon.json
sudo dockerd --validate               # configuration OK
```

Switch live restore on without a restart, and then restart Docker for the log settings:

```bash
sudo systemctl reload docker
docker info --format '{{.LiveRestoreEnabled}}'
sudo systemctl restart docker
docker compose ps
```

The containers did not start again. But their published ports did not answer for about one second in our test. Old containers keep their old log rules, so make new ones:

```bash
docker inspect --format '{{json .HostConfig.LogConfig}}' chai-counter-db-1    # "Config":{}
docker compose up -d --force-recreate
docker inspect --format '{{json .HostConfig.LogConfig}}' chai-counter-db-1
```

**On Docker Desktop** you do not edit a file. The same JSON is in Settings, Docker Engine.

## Job 3: a warning early
**Goal: an alert that you have really seen.** One quick look at all containers:

```bash
docker stats --no-stream
```

| Number to watch | Why |
|---|---|
| Disk | when it is full, databases stop writing |
| Memory | at its limit, the kernel stops a container |
| Processor | a program that is always at the top makes everything slow |
| Restarts | a container that starts again and again is sick |

Now the two watchmen. Read the three files in `~/m11/watch` first. The rule is in `alerts.yml`:

```yaml
      - alert: DiskAlmostFull
        expr: >
          container_fs_usage_bytes{id="/", device=~"/dev/.*"}
          / container_fs_limit_bytes{id="/", device=~"/dev/.*"}
          > 0.8
        for: 1m
```

In words: space in use, divided by the size of the disk, is more than 0.8, for one minute. `id="/"` means the whole server, and `device` picks the real disks.

```bash
cd ~/m11/watch
docker compose up -d
```

Open **http://localhost:19081/alerts** in the browser of your laptop. `make-server.sh` made this door for the lab. On a real server you would use an SSH tunnel: `ssh -L 9090:localhost:9090 you@server`, and open http://localhost:9090.

Now the fire drill. The page shows Inactive, then Pending after about 15 seconds, and Firing one minute later:

```bash
sudo fallocate -l 2800M /var/lib/docker/drill
df -h /var/lib/docker
# wait until the page says Firing, then:
sudo rm /var/lib/docker/drill
cd ~/chai-counter
```

## After closing: a safe upgrade
**Goal: a new Docker, and the containers keep running.** Backup first, and write down the version you have:

```bash
docker compose exec -T db pg_dump -U chai chai > ~/orders.sql
docker version --format '{{.Server.Version}}'
sudo apt update
apt list --all-versions docker-ce 2>/dev/null | head
```

Then install exactly one version. If a newer one is in the list, you can use that name:

```bash
V=5:29.10.2-1~ubuntu.24.04~noble
sudo apt install docker-ce=$V docker-ce-cli=$V
docker version --format '{{.Server.Version}}'
docker ps
```

Look at the STATUS column: the containers did not start again. Live restore is made for **small** upgrades, where only the last number changes. For a bigger one, plan a break.

**The way back** is the same command with the old version, and one flag more:

```bash
V=5:29.10.1-1~ubuntu.24.04~noble
sudo apt install --allow-downgrades docker-ce=$V docker-ce-cli=$V
```

This worked for one small step back. After a bigger upgrade, read the release notes before you go back.

## Your turn: the cousin's board
Start the price board again, without help:
- in the background, with the name `board`
- image `alpine:3.22`, command `yes "checking the prices"`
- its log may use one megabyte per file, and two files. Use the flag `--log-opt`, once for each option
- then prove that the limit works

<details>
<summary>Answer</summary>

```bash
docker run -d --name board --log-opt max-size=1m --log-opt max-file=2 alpine:3.22 yes "checking the prices"
docker inspect --format '{{json .HostConfig.LogConfig}}' board
sudo du -h -d 1 /var/lib/docker/containers
```

Run the last line a few times. The folder of the board goes up and down, and stays around 2 MB or less. Then stop the noise, because this program also keeps one processor busy: `docker rm -f board`
</details>

## Clean up
Leave the server with `exit`. Then, on your laptop, in the folder with the lab files:

```bash
bash remove-server.sh
```

This removes the container `m11-host` and its volume `m11-disk`, with everything in them. Nothing else.

---

# More useful things (not in the video)

## A log is too big, and you cannot remove the container
```bash
sudo truncate -s 0 $(docker inspect --format '{{.LogPath}}' NAME)
```

This empties the file and keeps it, so the space comes back at once. Docker says that other programs should not touch these files, so use it only in an emergency, and set a limit afterwards. In our test, `docker logs` showed nothing for that container right after it.

## Other log drivers
- `--log-driver local`: keeps at most about 100 MB for each container by default, and uses its own compact files. Docker recommends it for most uses. `docker logs` still works.
- `--log-driver journald`: the lines go to the server's own journal. Read them with `sudo journalctl CONTAINER_NAME=board`.

## Logs from many servers in one place
With three servers, you do not want to log in to each one. A small program on every server (a collector, for example Fluent Bit or Grafana Alloy) reads the logs, and sends them to one place where you can search. Docker can also send logs itself, with a driver such as `syslog`, `fluentd` or `awslogs`. Keep the size limits on every server anyway.

## Manage the server from your laptop
A context is a saved name for a Docker on another machine. It uses SSH, which you know:

```bash
docker context create shop --docker "host=ssh://deploy@YOUR_SERVER"
docker --context shop ps
docker context rm shop
```

The user on the server must be in the group `docker`. **That group has the power of root**, so protect the SSH key.

**Never open Docker on a network port without protection.** Old guides use port 2375. Whoever can reach it can start a container with your whole disk inside. That is root on your server.

## Docker uses the same addresses as your office
Every Docker network gets a range of private addresses. If your office uses the same range, containers cannot reach the office. Add this to `daemon.json` (the whole file is `daemon.pools.json`), check it, and restart Docker. Choose a range that nobody else uses:

```json
  "default-address-pools": [
    { "base": "10.200.0.0/16", "size": 24 }
  ]
```

Only new networks use it. In the test, a new network got `10.200.0.0/24`, and the shop kept its old one.

## A backup of the server itself
The orders are not enough. You also need the settings and the shop's folder:

```bash
docker compose exec -T db pg_dump -U chai chai > ~/orders.sql
sudo tar -czf ~/server-backup.tar.gz -C / etc/docker/daemon.json root/chai-counter root/orders.sql
```

Copy it to another machine. **The password file is inside**, so keep it as safe as a key. On a real server, the paths are your own.

## Charts with Grafana
Grafana draws the numbers of Prometheus. It needs about 1.7 GB more on the disk:

```bash
cd ~/m11/watch
docker compose -f compose.yaml -f compose.grafana.yaml up -d
```

It listens on port 3000, for the server only. Through an SSH tunnel you open it, log in with `admin` and `admin`, choose a new password, and make a chart from the rule's first two lines.

## Make the alert ring your phone
Prometheus only shows the alert on its page. One more program, Alertmanager, sends it to chat, email or a phone. Make few alerts, and only for things that somebody must do something about.

## When something goes wrong
| You see | Usually it means |
|---|---|
| `No space left on device` | `df -h` first, then `du` |
| `df` says full, `du` finds nothing | a deleted file is still open. Remove or restart what holds it |
| Docker does not start after a change | `sudo journalctl -u docker -n 20`, repair `daemon.json`, `sudo dockerd --validate`, `sudo systemctl start docker` |
| `cannot unmarshal number ... max-file` | the number needs quotes |
| `start-limit-hit`, Docker does not start | you restarted it more than three times in a minute: `sudo systemctl reset-failed docker`, then `sudo systemctl start docker` |
| the new log limit is not used | the container is older than the setting: recreate it |
| the logs end at the moment the disk was full | the logs could not be written either |
| the alert never comes | open `/targets` on the same page: is cadvisor up? |
| `make-server.sh` stops, or the server is strange after your computer restarted | run `remove-server.sh`, and make a new one |

## Tested, and not tested
Tested on 2026-12-31, and again on 2027-01-01, on a Mac (Apple silicon, Docker Desktop 4.85), in the throwaway server that `make-server.sh` makes (Ubuntu 24.04, Docker Engine 29.10.1, then 29.10.2): every command in jobs 1 to 3, the upgrade, the way back, "Your turn", emptying a log, the `local` and `journald` drivers, address pools, the backup files, the start of Grafana and its connection to Prometheus, and a context over SSH from a second container. Tools: cAdvisor 0.62.0, Prometheus 3.17.0, Grafana 13.4.1.

**Not tested:** a real server or virtual machine, Intel and AMD computers, Windows, a restart of the whole server, a bigger upgrade (for example 28 to 29), restoring the backup files, the SSH tunnel, drawing a chart in Grafana, Alertmanager, a log collector, and the TLS port of Docker.

## Sources
- Log drivers and limits: https://docs.docker.com/engine/logging/configure/ and https://docs.docker.com/engine/logging/drivers/json-file/
- The local driver: https://docs.docker.com/engine/logging/drivers/local/
- Live restore: https://docs.docker.com/engine/daemon/live-restore/
- Docker's settings file: https://docs.docker.com/reference/cli/dockerd/
- Install one version on Ubuntu: https://docs.docker.com/engine/install/ubuntu/
- What is new in Engine 29: https://docs.docker.com/engine/release-notes/29/
- Contexts: https://docs.docker.com/engine/manage-resources/contexts/ and safe access: https://docs.docker.com/engine/security/protect-access/
- cAdvisor: https://github.com/google/cadvisor
- Alert rules: https://prometheus.io/docs/prometheus/latest/configuration/alerting_rules/
