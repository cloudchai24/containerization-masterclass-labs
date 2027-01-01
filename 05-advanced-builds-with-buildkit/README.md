# Module 5 lab sheet: Advanced builds with BuildKit

Goal: make builds faster with a cache mount, keep passwords out of images, and build one name for two chips.
Time: about 30 minutes for the main part. The bonus takes about 5 more, and it is optional.

**New to Docker? Do parts 1 to 5 and "Your turn", then stop.** You are ready for module 6. Everything after the line "Bonus" is extra.

## Before you start
- Docker works. Check: `docker version` shows a Client and a Server.
- Files: this folder, and the Chai Counter repository. For part 5 you need the Dockerfile that you wrote in module 4.
- This lab pulls `alpine:3.22`, `python:3.13-slim` and `nginx:1.29-alpine`.
- Every image here has a name that starts with `m05-`, except `chai-api`. Remove only those.
- Use only the test password from the lab files. Never use a real one.
- Your IDs and times will differ from the video. Real build output has more lines, and `docker images` has more columns. The video leaves them out to keep the text large.

## Part 1: Two things at once
In the folder `two`:
```bash
time docker build -t m05-two .
docker run --rm m05-two
```
Two stages wait five seconds each. The build takes about 5.5 seconds, not 10, because BuildKit runs them at the same time. The second command prints `milk` and `tea`.

To see it again, add `--no-cache`. In bash, `time` prints a line that starts with `real`. On a Mac, the number is before the word `total`.

## Part 2: A deleted password is not gone
In the folder `gone`, read the `Dockerfile`. One line copies a password, and the next line deletes it.
```bash
docker build -t m05-gone .
docker run --rm m05-gone cat password.txt
sh ../peek.sh m05-gone masala
```
You should see `No such file or directory`, and then:
```
found in a layer: /srv/password.txt:masala-chai-42
```
`peek.sh` saves the image, opens every layer, and searches for the word. Read it: it is a short script, and it uses only normal Linux commands. In the video it is in the same folder, so there is no `../`.

**The rule:** a password must never go into a layer, not even for one line.

## Part 3: A secret mount
In the folder `secret`:
```bash
docker build --secret id=shop_password,src=password.txt -t m05-secret .
sh ../peek.sh m05-secret masala
```
You should see `not found in any layer`.

| Part | What it means |
|---|---|
| `RUN --mount=type=secret` | Hand a secret to this one step |
| `id=shop_password` | The name of the secret |
| `/run/secrets/shop_password` | The file that the step can read |
| `--secret id=...,src=...` | Which file on your computer it is |

Two more tests:
```bash
docker run --rm m05-secret ls /run/secrets
docker build --no-cache -t m05-secret .
```
The first says `No such file or directory`: the finished image does not have it. The second build fails, because you did not hand over the secret. That is good. You notice the mistake at once.

**Keep the password file out of Git** (`.gitignore`) and out of the build (`.dockerignore`).

## Part 4: One name, two chips
In the folder `chai-counter/web`:
```bash
docker build --platform linux/amd64,linux/arm64 -t m05-web .
docker image ls --tree m05-web
docker run --rm m05-web uname -m
docker run --rm --platform linux/amd64 m05-web uname -m
```
| `uname -m` prints | Docker calls it | Where you find it |
|---|---|---|
| `aarch64` | `arm64` | New Macs, some cloud servers |
| `x86_64` | `amd64` | Intel and AMD computers, many servers |

If you have an Intel or AMD computer, your first answer is `x86_64`. Use `--platform linux/arm64` for the other one.

**On a Linux server.** Building this image for both chips needs nothing extra. To *run* the image for the other chip, the server needs QEMU, a program that plays another chip. Docker's documentation gives this command. It changes a setting of the whole machine, so use it only on a test server that is yours:
```bash
docker run --privileged --rm tonistiigi/binfmt --install all
```
If the build says that multi-platform is not supported, your Docker uses the old image store. New installations of Docker 29 use the containerd image store, which supports it.

## Part 5: Guided lab, a faster Chai Counter build
```bash
cd chai-counter/api
```
Open your Dockerfile from module 4. Change only the pip line:
```dockerfile
RUN --mount=type=cache,target=/root/.cache/pip pip install -r requirements.txt
```
Build it, add one library, and build again:
```bash
docker build -t chai-api .
echo "humanize==4.11.0" >> requirements.txt
docker build --progress=plain -t chai-api .
docker images chai-api
git checkout requirements.txt
```
In the second build, pip says `Using cached` for every library that it had before, and `Downloading` only for `humanize`.

| | Without the cache mount | With it |
|---|---|---|
| Build after one new library (3 times) | 16.2, 16.3 and 17.7 seconds | 5.4, 4.7 and 5.4 seconds |
| Size of the image | 332 MB | 296 MB |

**It downloads everything again?** Check two things: the target is `/root/.cache/pip`, and the Dockerfile has no `PIP_NO_CACHE_DIR=1`. That setting tells pip not to use the drawer.

## Your turn: fix this Dockerfile
Imagine that pip needs a password, for a private library. This file works, but it has two problems. Find them before you read on. You find it in the folder `turn`.
```dockerfile
FROM python:3.13-slim
WORKDIR /srv
COPY password.txt .
COPY requirements.txt .
RUN pip install -r requirements.txt
RUN rm password.txt
```
**Answer.** 1. Dangerous: the password stays in a layer. Remove both password lines, and use a secret mount. 2. Slow: pip has no drawer. Add a cache mount. One `RUN` line can have both:
```dockerfile
FROM python:3.13-slim
WORKDIR /srv
COPY requirements.txt .
RUN --mount=type=secret,id=shop_password \
    --mount=type=cache,target=/root/.cache/pip \
    pip install -r requirements.txt
```
Check it:
```bash
docker build -t m05-turn .
sh ../peek.sh m05-turn masala
docker build -t m05-fixed -f Dockerfile.answer --secret id=shop_password,src=password.txt .
sh ../peek.sh m05-fixed masala
```
The first image has the password. The second does not. In this test pip can read the secret, but it does not need it. With a real private library, you would mount the file that pip reads for its login, for example a `pip.conf`.

## Clean up
```bash
docker image rm m05-two m05-gone m05-secret m05-web m05-turn m05-fixed chai-api
```

---

# Bonus (optional)

## One file builds everything
Copy `docker-bake.hcl` from this folder into the main folder of Chai Counter. Go to that folder:
```bash
docker bake --print
docker bake
docker image rm m05-api:bake m05-web:bake
```
`--print` shows the plan and builds nothing. `docker bake` builds both images at the same time. Write each setting on its own line, or Bake stops with an error.

Change a setting for every target, without editing the file:
```bash
docker bake --set '*.platform=linux/amd64,linux/arm64'
```
Now both images are built for both chips. Do this before you remove the images above.

## More useful things (not in the video)
**Proof that ARG is not for passwords.** Make a Dockerfile with these lines, and build it with `--build-arg SHOP_PASSWORD=masala-chai-42 -t m05-arg`:
```dockerfile
FROM alpine:3.22
ARG SHOP_PASSWORD
RUN echo "$SHOP_PASSWORD" | wc -c
```
Then `docker history --no-trunc m05-arg` shows the password in plain text. Docker also warns you while it builds: `SecretsUsedInArgOrEnv`. Remove the image after the test: `docker image rm m05-arg`.

**A drawer for apt.** On Debian and Ubuntu images:
```dockerfile
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    apt-get update && apt-get install -y curl
```
`sharing=locked` lets only one build at a time use the drawer. apt needs that.

**Builders.** A builder is one BuildKit engine with its own cache. `docker buildx ls` lists them, and the star marks the one you use. You can make a second one:
```bash
docker buildx create --name m05-builder --driver docker-container
```

**Share the cache with another machine.** A drawer stays on one machine, but the layer cache can travel. In the folder `two`:
```bash
docker buildx build --builder m05-builder --cache-to type=local,dest=/tmp/m05-cache,mode=max --load -t m05-shared .
docker buildx build --builder m05-builder --cache-from type=local,src=/tmp/m05-cache --load -t m05-shared .
docker buildx rm m05-builder
docker image rm m05-shared
rm -r /tmp/m05-cache
```
We removed the builder between the two builds and made a new, empty one. The second build still said `CACHED` for its steps. In a team, the cache goes to a registry instead of a folder.

**Private Git repositories.** For an SSH key, use `RUN --mount=type=ssh` and build with `--ssh default`. The key stays on your computer.

## Check yourself
- When does BuildKit build two stages at the same time?
- What is in the drawer of a cache mount, and why is it not in the image?
- A line deletes a password file. Why can someone still read it?
- What is the difference between `ARG` and a secret mount?
- How can one image name work on two different chips?
- Bonus: when is Bake better than `docker build`?

## If something goes wrong
- `No such file or directory` for `/run/secrets/...`: you forgot `--secret`, or the `id` is not the same in both places.
- `exec format error`: the image is for another chip. Build it with `--platform`.
- `The requested image's platform does not match`: only a warning. The image runs, but slower.

## What was tested, and what was not
- Tested on Docker Desktop 4.85, Engine 29.6.2, Buildx 0.35.0, Apple silicon, 2026-12-28: parts 1 to 5, "Your turn", Bake (also for two chips), the ARG proof, the drawer for apt, and the shared cache with two builders.
- Not tested: a Linux server and the QEMU command (from Docker's documentation), SSH mounts, a real private library, Windows, Intel machines.
- Sources: docs.docker.com/build/buildkit, docs.docker.com/build/cache/optimize, docs.docker.com/build/building/secrets, docs.docker.com/build/building/multi-platform, docs.docker.com/build/bake.
