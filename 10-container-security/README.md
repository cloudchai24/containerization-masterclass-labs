# Module 10 lab sheet: Container security

**The story.** Eight in the evening. Tomorrow at seven, a newspaper prints the address of Meera's shop, and the whole city will visit. Not everybody will come for tea. You have three jobs: play the intruder, lock every container, and check the image.

Time: about 60 minutes. **New to Docker? Do jobs 1 to 3 and "Your turn", then stop.** You are ready for module 11. Everything after the line "More useful things" is extra.

## Before you start
- **Use your own practice machine only.** Never the real shop, never a computer at work, never somebody else's. The best place is an Ubuntu virtual machine with Docker, like the one from the Linux course. When you are finished, you can throw it away.
- No virtual machine? Read job 1, and do job 2, job 3 and "Your turn" with Docker Desktop.
- `docker version` shows a Client and a Server, and `docker compose version` prints a version.
- Get the Chai Counter folder at tag `m09`, and open a terminal in it. Run every command from there. Port 8443 must be free.
- Did you run Chai Counter with Compose before? `docker volume ls -f name=chai-counter` shows its old volumes. Remove them only if you do not need the orders in them.

Start the shop, and copy its certificate:

```bash
mkdir secrets
printf 'masala-7391' > secrets/db_password.txt
docker compose up -d --build
docker compose cp proxy:/data/caddy/pki/authorities/local/root.crt .
```

If you already have the folder `secrets` from module 9, leave out the first two lines.

## Job 1: play the intruder
**Goal: find out how far somebody gets who is inside one container.**

Give the server a treasure that only root may read:

```bash
echo "the keys of the server" | sudo tee /safe.txt
sudo chmod 600 /safe.txt
cat /safe.txt                                        # Permission denied
```

Now you are inside the api:

```bash
docker compose exec api id                           # user chai, not root
docker compose exec api cat /safe.txt                # No such file: the wall holds
docker compose exec api cat /run/secrets/db_password # the password is readable here
```

A secret is not magic. The api needs the password, so an intruder in the api has it too. This is why only two containers get it.

Now the cousin's dashboard. The official Docker image plays that part, because it has the `docker` command inside:

```bash
docker run -d --name board --privileged \
  -v /var/run/docker.sock:/var/run/docker.sock \
  -e DB_PASSWORD=masala-7391 \
  docker:29-cli sleep infinity

docker exec board cat /safe.txt                      # still no such file
docker exec board docker run --rm -v /:/server alpine:3.22 cat /server/safe.txt
```

The last command prints the keys of the server. The intruder did not break a wall. He asked the Docker daemon, and the daemon is root.

| What the cousin wrote | Why it is dangerous | What to do |
|---|---|---|
| `-v /var/run/docker.sock:...` | whoever can write to this file can ask the daemon, which is root, for anything | do not give it to a container |
| `--privileged` | the container gets all capabilities and sees the server's devices | find the one thing the program needs, and allow only that |
| `-e DB_PASSWORD=...` | `docker inspect` shows it | use a secret (module 9) |

See the other two for yourself, and then remove the helper:

```bash
docker compose exec api ls /dev | wc -l              # 15
docker exec board ls /dev | wc -l                    # many more (168 and 183 in our tests)
docker inspect board --format '{{.Config.Env}}'
docker rm -f board
```

**Three things to remember**
- Adding `:ro` to the socket does not help. The file cannot be changed, but the bell still rings. We tested it, and the safe opened again.
- A user in the group `docker` can do the same as root. Docker's own documentation says so. Put only people there who may be root.
- A password that was seen must be changed. Module 9, job 3, shows how.

## Job 2: lock every container
**Goal: an intruder who is inside one room cannot change it, and cannot climb.**

First the harm, without locks. The web container runs as root, so its page can be changed:

```bash
docker compose exec web id
docker compose exec web sh -c 'echo "Tea is free today" > /usr/share/nginx/html/index.html'
curl --cacert root.crt https://localhost:8443        # Tea is free today
```

| Lock | Question | In the Compose file | In `docker run` |
|---|---|---|---|
| 1 | who runs it? | `user: nginx`, or `USER` in the Dockerfile | `--user` |
| 2 | which powers? | `cap_drop: [ALL]` | `--cap-drop=ALL` |
| 3 | where can it write? | `read_only: true` and `tmpfs:` | `--read-only --tmpfs` |
| 4 | can it climb? | `security_opt: ["no-new-privileges:true"]` | `--security-opt no-new-privileges` |

Put these three lines under `api`, and the same three under `web`. (The whole file is `1-locks.yaml`.)

```yaml
    read_only: true
    cap_drop: [ALL]
    security_opt: ["no-new-privileges:true"]
```

```bash
docker compose up -d
curl --cacert root.crt https://localhost:8443/api/menu     # the api works
curl -i --cacert root.crt https://localhost:8443           # 502: the page is dead
docker compose logs web
```

The log says: `mkdir() "/var/cache/nginx/client_temp" failed (30: Read-only file system)`. Do not take the locks off. Give it the two places it needs. (`2-tmpfs.yaml`)

```yaml
    tmpfs: [/var/cache/nginx, /run]
```

`docker compose up -d`, and read the logs again: `chown("/var/cache/nginx/client_temp", 101) failed (1: Operation not permitted)`. It starts as root, and wants to give the folder to user 101. That is a power we took away. So do not start as root at all, and let the folders belong to 101 from the beginning. (`3-user.yaml`)

```yaml
  web:
    build: ./web
    user: nginx
    read_only: true
    cap_drop: [ALL]
    security_opt: ["no-new-privileges:true"]
    tmpfs:
      - /var/cache/nginx:uid=101,gid=101
      - /run:uid=101,gid=101
    depends_on:
      api:
        condition: service_healthy
```

```bash
docker compose up -d
curl -I --cacert root.crt https://localhost:8443           # 200
docker compose exec web sh -c 'echo "Tea is free today" > /usr/share/nginx/html/index.html'
```

The last command now says `Read-only file system`.

**The method:** add a lock, start, test, read the log, open one small place. If you add everything at once, you do not know which lock broke it.

## Job 3: check the image
**Goal: find the one known hole that matters, and repair it.**

We use Trivy, a free scanner. Many guides give it the Docker socket. You know why we give it a file:

```bash
docker save chai-counter-api -o api.tar

docker run --rm \
  -v trivy-cache:/root/.cache \
  -v ./api.tar:/api.tar:ro \
  aquasec/trivy:0.77.0 image --quiet \
  --severity HIGH,CRITICAL --input /api.tar | grep Total
```

On 2026-12-31 we got 54 in the Linux part and 8 in the Python part. **Your numbers will be different,** because the public list changes every day.

Three questions:
1. **Is there a fix?** Add `--ignore-unfixed` before `--input`, and leave out `| grep Total`. We had 8 left, all in Python.
2. **Do we use it?** `msgpack`, `setuptools` and `urllib3` are parts of `pip`, the tool that installs packages. The shop does not run `pip` while it serves tea. See for yourself:
   `docker compose exec api grep -E "msgpack|setuptools|urllib3" /usr/local/lib/python3.13/site-packages/pip/_vendor/vendor.txt`
3. **Can a visitor reach it?** `starlette` came with FastAPI, and every order goes through it. The three holes are about file downloads, a Windows file path, and web forms. Our api uses none of them, so today probably not. But it is our front door, and the repair is one line.

In `api/requirements.txt`, change `fastapi==0.115.6` to `fastapi==0.167.0`. Then build, test the shop, and scan again:

```bash
docker compose up -d --build
curl --cacert root.crt https://localhost:8443/api/orders --json '{"tea":"masala","cups":2}'
docker save chai-counter-api -o api.tar
```

Run the scan again, with `--ignore-unfixed`. The three are gone, and 5 are left.

**Why is the version of the scanner written out?** In March 2026, attackers published harmful Trivy versions (0.69.4, 0.69.5 and 0.69.6). For some hours, people who used the tag `latest` got one of them. A tool that checks your security is also a program from somebody else. Write the exact version, and read the news before you change it.

## Your turn: lock the cache
Lock the service `cache` without help:
- its normal user is called `redis`
- the same three lines as before
- it needs one place to write, `/data`, that belongs to that user. `docker compose exec cache id redis` tells you the numbers
- **test it with** `docker compose exec cache redis-cli save`. The answer must be `OK`

<details>
<summary>Answer</summary>

```yaml
  cache:
    image: redis:8-alpine
    user: redis
    read_only: true
    cap_drop: [ALL]
    security_opt: ["no-new-privileges:true"]
    tmpfs: ["/data:uid=999,gid=1000"]
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 3s
      retries: 10
```

(The whole file is `4-cache.yaml`.)

**Why this test?** Without the place to write, everything is green and the first orders work. But Redis tries to save its data after an hour. When that fails, it refuses new work, and the api answers `Internal Server Error`. In our test the order was even written in the database, and the customer still saw an error. So test what a program does, not only if it is running.

The cache was not wide open before: the official image already starts Redis as a normal user. Our lines add the read-only file system, and they also count for a command that somebody runs with `docker compose exec`.
</details>

## The finished file: the database and the proxy
`5-all.yaml` has the locks for all five services. The same file, with the newer FastAPI, is tag `m10` of Chai Counter. These are the two that the video does not show:

```yaml
  proxy:
    image: caddy:2-alpine
    read_only: true
    cap_drop: [ALL]
    cap_add: [NET_BIND_SERVICE]
    security_opt: ["no-new-privileges:true"]
    tmpfs: [/config, /tmp]

  db:
    image: postgres:17-alpine
    user: postgres
    read_only: true
    cap_drop: [ALL]
    security_opt: ["no-new-privileges:true"]
    tmpfs:
      - /run/postgresql:uid=70,gid=70
      - /tmp
```

The proxy is still root inside its container, but with one single power: to open a port below 1024. The orders are in a volume, and a volume stays writable when the rest is read-only.

## Clean up
This removes the lab's containers **and the test orders**:

```bash
docker compose down -v
docker volume rm trivy-cache
docker image rm aquasec/trivy:0.77.0 docker:29-cli
rm root.crt api.tar
sudo rm /safe.txt
```

---

# More useful things (not in the video)

## Even fewer findings: an image without pip
In `api/Dockerfile`, let the install line remove the installer at the end:

```dockerfile
RUN pip install --root-user-action=ignore -r requirements.txt && pip uninstall -y pip
```

In our test the shop still worked, and the scan with `--ignore-unfixed` found nothing. Also build with `docker compose build --pull` from time to time. It fetches the newest version of the base image, and that brings the repairs of the Linux part.

## The ingredient list (SBOM)
SBOM means software bill of materials: a list of every package in your image. Save it, and you can check it again next month without the image:

```bash
docker run --rm -v trivy-cache:/root/.cache -v ./api.tar:/api.tar:ro \
  aquasec/trivy:0.77.0 image --quiet --format cyclonedx --input /api.tar > ingredients.json

docker run --rm -v trivy-cache:/root/.cache -v ./ingredients.json:/i.json:ro \
  aquasec/trivy:0.77.0 sbom --quiet --severity HIGH,CRITICAL /i.json | grep Total
```

Docker can also build the list into the image, together with a note about how it was built. These are build attestations. The image must go to a registry:

```bash
docker buildx build --sbom=true --provenance=mode=max -t REGISTRY/chai/api:2 --push api
docker buildx imagetools inspect REGISTRY/chai/api:2 --format '{{ json .SBOM }}'
```

## Sign an image with Cosign
A signature answers one question: is this really our image, unchanged? Docker's older tool for this, Content Trust, was removed from the `docker` command in version 29. Cosign is a free tool that is used today.

This lab uses its own small registry, and a network without internet. That is on purpose: normally Cosign also writes a record in a **public log** that everybody can read, and that nobody can delete. A lab does not belong there.

```bash
docker network create --internal lab-sign
docker network create lab-push
docker run -d --name lab-registry --network lab-push -p 127.0.0.1:5001:5000 registry:3
docker network connect lab-sign lab-registry

docker tag chai-counter-api localhost:5001/chai/api:1
docker push localhost:5001/chai/api:1
DIGEST=$(docker buildx imagetools inspect localhost:5001/chai/api:1 --format '{{.Manifest.Digest}}')

mkdir keys && chmod 777 keys
cosign() { docker run --rm --network lab-sign -e COSIGN_PASSWORD=only-for-the-lab \
  -v ./keys:/keys -w /keys ghcr.io/sigstore/cosign/cosign:v3.1.7 "$@"; }

cosign generate-key-pair
cosign sign --key cosign.key --allow-http-registry \
  --use-signing-config=false --tlog-upload=false lab-registry:5000/chai/api@$DIGEST
cosign verify --key cosign.pub --allow-http-registry \
  --insecure-ignore-tlog=true lab-registry:5000/chai/api@$DIGEST
```

- `cosign.key` signs. It is secret: never in Git, never in an image. `cosign.pub` checks. You can give it to everybody.
- Sign the digest, not the tag. A tag can point to another image tomorrow.
- Verify an image that you did not sign, and you get an error. That is the point.
- `--allow-http-registry`, `--tlog-upload=false` and `--insecure-ignore-tlog` are for this closed lab only. Cosign already calls the last two old, so a later version can need other flags.

Clean up: `docker rm -f lab-registry`, `docker network rm lab-sign lab-push`, `rm -r keys`. If `rm` says permission denied, use `sudo rm -r keys`, because the container made those files.

## Rootless Docker: the wall behind the locks
The daemon and the containers run as a normal user. Best on a fresh server. From Docker's documentation, for Ubuntu with Docker from the official packages:

```bash
sudo apt-get install -y uidmap docker-ce-rootless-extras
sudo systemctl disable --now docker.service docker.socket
sudo rm /var/run/docker.sock
dockerd-rootless-setuptool.sh install        # as your normal user, not with sudo
docker info                                  # look for "rootless" under Security Options
sudo loginctl enable-linger $(whoami)        # keep it running when you log out
```

Then try the intruder's trick again:

```bash
docker run --rm -v /:/server alpine:3.22 cat /server/safe.txt    # Permission denied
docker run -d --name test alpine:3.22 sleep 555
docker exec test id                          # root, inside
ps -C sleep -o user,args                     # your own name, outside
docker rm -f test
```

- Your images and volumes from normal Docker are not visible in rootless Docker, and the other way round.
- Ports below 1024 need one more setting, and limits for memory need systemd and cgroup v2. See the links below.
- An intruder who gets the rootless socket is not root, but he has everything that belongs to **your** user. The locks are still needed.

## userns-remap: a step in between
The daemon stays root, but root in a container becomes a high, powerless number on the server. In `/etc/docker/daemon.json`, then restart Docker:

```json
{ "userns-remap": "default" }
```

- Docker then hides your present images and containers until you switch it off. Use it on a new server.
- It is not a protection for the socket. Whoever can talk to the daemon can add `--userns=host`, and is root again. We tested this: with that flag, the safe opened.

## When something goes wrong
| You see | Usually it means |
|---|---|
| `Read-only file system` | the program needs a place to write: add a `tmpfs` for exactly that folder, or a volume |
| `Permission denied` in a `tmpfs` folder | the folder belongs to root: add `:uid=...,gid=...` |
| `Operation not permitted` | a capability is missing. First ask: can it run as a normal user? If not, add back one with `cap_add` |
| `502`, but `up` said `Started` | the container stopped again: `docker compose ps -a`, then `docker compose logs web` |
| `MISCONF Redis is configured to save RDB snapshots` | the cache cannot write to `/data` |
| Trivy: `failed to download vulnerability DB` | the network. Try again; the volume `trivy-cache` keeps the list for next time |

## Tested, and not tested
Tested on 2026-12-31, and again on 2027-01-01, on a throwaway Ubuntu 24.04 server with Docker Engine 29.10.2 and Compose 5.8.1: every command of jobs 1 to 3 and "Your turn", the finished file with old and with empty volumes, the image without pip, the ingredient list, build attestations, signing and checking with Cosign 3.1.7, and userns-remap. The server was a privileged container on a Mac (Apple silicon), not a real virtual machine.

Rootless Docker ran on the same server, started by hand with `dockerd-rootless.sh`, because that server has no systemd. **Not tested:** the install lines with `dockerd-rootless-setuptool.sh` and `systemctl`, SELinux systems (there, bind mounts can need `:z`), an Intel or AMD computer, and Cosign with the public log.

## Sources
- Docker security, the daemon and capabilities: https://docs.docker.com/engine/security/
- The group `docker` is like root: https://docs.docker.com/engine/install/linux-postinstall/
- `cap_drop`, `read_only`, `tmpfs`, `security_opt`, `user`: https://docs.docker.com/reference/compose-file/container-spec/
- `--privileged` and capabilities: https://docs.docker.com/reference/cli/docker/container/run/
- Rootless: https://docs.docker.com/engine/security/rootless/ (limits and ports: the pages Troubleshooting and Tips)
- userns-remap: https://docs.docker.com/engine/security/userns-remap/
- Trivy: https://trivy.dev/ and the March 2026 attack: https://github.com/aquasecurity/trivy/security/advisories/GHSA-69fq-xp46-6x23
- The three holes in Starlette: https://osv.dev/vulnerability/CVE-2025-62727, https://osv.dev/vulnerability/CVE-2026-48818, https://osv.dev/vulnerability/CVE-2026-54283
- Cosign: https://docs.sigstore.dev/cosign/signing/signing_with_containers/
- Content Trust was removed: https://docs.docker.com/engine/release-notes/29/
- Build attestations: https://docs.docker.com/build/metadata/attestations/
