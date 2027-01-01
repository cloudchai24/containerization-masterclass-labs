# Module 4 lab sheet: Write good Dockerfiles

Goal: write a Dockerfile that builds fast, stops at once, does not run as root, and makes a small image.
Time: about 30 minutes for the main part. The bonus takes about 5 more, and it is optional.

**New to Docker? Do parts 1 to 6 and "Your turn", then stop.** You are ready for module 5. Everything after the line "Bonus" is extra.

## Before you start
- Docker works. Check: `docker version` shows a Client and a Server.
- Files: this folder, and the Chai Counter repository at tag `m01` (`git checkout m01`).
- This lab pulls `python:3.13-slim`, `python:3.13` (1.6 GB), `alpine:3.22` and `golang:1.25-alpine`. Pull the big ones first, on a good connection.
- Every image and container here has a name that starts with `m04-`, except `chai-api`. Remove only those.
- Your IDs and times will differ from the video. Real `docker images` output has more columns, and build output has more lines. The video leaves them out to keep the text large.

## Part 1: Your first Dockerfile
In this folder, read `bye.py` and `Dockerfile`. Then:
```bash
docker build -t m04-bye .
docker run -d --name m04-first m04-bye
docker logs m04-first
docker rm -f m04-first
```
You should see `ready`.

| Instruction | What it does |
|---|---|
| `FROM` | The image you start with |
| `WORKDIR` | Picks a folder in the image, and makes it if it is missing |
| `COPY` | Copies files from your computer into the image |
| `RUN` | Runs a command while the image is built |
| `USER` | Who runs everything from this line on |
| `CMD` | The program that starts with the container |

## Part 2: Order makes it fast
Copy `Dockerfile.bad` from this folder into the folder `chai-counter/api`. Go to that folder. Build both once, so the cache is full:
```bash
docker build -t m04-bad -f Dockerfile.bad .
docker build -t m04-good .
```
Now make one small edit, and build both again:
```bash
echo "# small edit" >> app/main.py
docker build -t m04-bad -f Dockerfile.bad .
docker build -t m04-good .
git checkout app/main.py
```
In the first build, `pip install` runs again. In the second, it says `CACHED`. Our times after the edit: 19 to 22 seconds, and 0.4 seconds.

**The rule:** what changes rarely goes first, what changes often goes last.

## Part 3: Stop at once
In this folder:
```bash
docker build -t m04-shell -f Dockerfile.shell .
docker build -t m04-exec -f Dockerfile.exec .
docker run -d --name m04-shell m04-shell
docker run -d --name m04-exec m04-exec
docker top m04-shell
docker top m04-exec
time docker stop m04-shell
time docker stop m04-exec
docker logs m04-exec
docker inspect -f '{{.State.ExitCode}}' m04-shell
docker inspect -f '{{.State.ExitCode}}' m04-exec
docker rm m04-shell m04-exec
```
| | `CMD python bye.py` | `CMD ["python", "bye.py"]` |
|---|---|---|
| First process | `/bin/sh -c python bye.py` | `python bye.py` |
| Stop takes | about 10 seconds | less than 1 second |
| Exit code | 137 | 0 |
| Last words | none | `got SIGTERM, bye` |

`time` looks different in each shell. On a Mac, zsh prints one line that ends with `total`. In bash you see `real`, as in the video. Windows PowerShell has no `time`: use `Measure-Command { docker stop m04-shell }`.

## Part 4: Small images
In the folder `go`:
```bash
docker build -t m04-one -f Dockerfile.one .
docker build -t m04-two .
docker images m04-one
docker images m04-two
docker run --rm m04-two
```
We got 369 MB and 16.9 MB. The program prints `chai is ready`.

| Base image | Size on our Mac | Use it when |
|---|---|---|
| `python:3.13` | 1.63 GB | You need its compilers, usually only in a build stage |
| `python:3.13-slim` | 204 MB | Start here |
| `python:3.13-alpine` | 74.6 MB | You know that all your libraries work on it |

## Part 5: Guided lab, the Chai Counter image
```bash
cd chai-counter/api
mv Dockerfile Dockerfile.answer
```
Write a new file called `Dockerfile`:
```dockerfile
FROM python:3.13-slim
WORKDIR /srv
COPY requirements.txt .
RUN pip install -r requirements.txt
COPY app app
RUN useradd --system --uid 10001 chai
USER chai
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
```
Build it and check it:
```bash
docker build -t chai-api .
docker images chai-api
docker run --rm chai-api id
docker run --rm chai-api touch /srv/x
```
You should see 332 MB, then `uid=10001(chai)`, then `Permission denied`. The last one is good news: someone who breaks in cannot change the app.

The full app starts in module 9, because it needs its database.

## Part 6: The ignore file
The file `api/.dockerignore` lists what Docker must leave out. A good start:
```
.git/
.venv/
__pycache__/
*.pyc
.env
```
We put a 300 MB file in a folder and built it. Without the ignore file, Docker sent 314.65 MB to the builder. With it, 124 bytes.

## Your turn: fix this Dockerfile
It works, but it has four mistakes. Find them before you read on.
```dockerfile
FROM python:3.13
WORKDIR /srv
COPY . .
RUN pip install -r requirements.txt
CMD uvicorn app.main:app --host 0.0.0.0 --port 8000
```
**Answer.** 1. The full base: use `python:3.13-slim`. 2. The order: copy `requirements.txt`, install, then copy the code. 3. `CMD` is plain text: use square brackets. 4. No `USER`, so it runs as root. The fixed file is the one from part 5, and the image goes from 1.74 GB to 332 MB.

## Clean up
Put the repository file back, and remove the lab images:
```bash
mv Dockerfile.answer Dockerfile
rm Dockerfile.bad
docker image rm m04-bye m04-shell m04-exec m04-bad m04-good m04-one m04-two chai-api
```

---

# Bonus (optional)

## A container that works like a command
In the folder `tea`:
```bash
docker build -t m04-tea .
docker run --rm m04-tea
docker run --rm m04-tea ginger
docker image rm m04-tea
```
You should see `tea: masala`, then `tea: ginger`. `ENTRYPOINT` always runs. `CMD` gives the words you get if you write none.

## More useful things (not in the video)
**Why is the repository file smaller, 295 MB?** It sets `PIP_NO_CACHE_DIR=1`, so pip does not keep its download files in the image. You can also write `RUN pip install --no-cache-dir -r requirements.txt`.

**Which line made my image big?**
```bash
docker history m04-good
```
One row for each layer, with its size. On our Mac, `pip install` is 71.1 MB.

**Two more instructions.** `ENV PYTHONUNBUFFERED=1` sets a variable, and here it makes Python show its log lines at once. `EXPOSE 8000` is only a note about the port. It does not open the port: `-p` does that.

**Build one stage only:** `docker build --target build -t m04-kitchen .`, in the `go` folder.

**A start script.** If `CMD` runs a script, end it with `exec`, for example `exec uvicorn app.main:app`. Then your app takes the place of the shell and hears the stop signal.

**Why can alpine give trouble?** It uses another basic C library, musl, where most Linux systems use glibc. Some Python packages have no ready-made file for musl, so pip must build them, which is slow or fails.

**Even smaller bases.** Distroless images and Docker Hardened Images have no shell or very few tools. That leaves less for an attacker, but it is harder to look inside.

## Check yourself
- What is the difference between `RUN` and `CMD`?
- You change one line of code. Why must `pip install` not run again?
- Why does a plain-text `CMD` take ten seconds to stop?
- What stays behind in a multi-stage build?
- Bonus: when do you need `ENTRYPOINT`?

## If something goes wrong
- `'docker buildx build' requires 1 argument`: you forgot the dot at the end.
- `failed to compute cache key` or `not found` at a `COPY` line: the file is not in this folder, or `.dockerignore` leaves it out.
- `failed to read dockerfile`: the file must be called `Dockerfile`, with no `.txt`. Or use `-f`.
- A warning from pip about the root user: harmless in an image build.

## What was tested, and what was not
- Tested on Docker Desktop 4.85, Engine 29.6.2, Apple silicon, 2026-12-28: the builds, sizes, times and outputs in parts 1 to 6, "Your turn", the tea image, `docker history`, `docker top`, `touch /srv/x`, `--target`, `--no-cache-dir`, a start script with `exec`, the first three error messages, the clean-up of the images.
- Not tested: distroless and Docker Hardened Images, the PowerShell command, a Linux server, Windows, Intel machines.
- Sources: docs.docker.com/build/building/best-practices, docs.docker.com/build/cache, docs.docker.com/build/building/multi-stage, docs.docker.com/reference/dockerfile.
