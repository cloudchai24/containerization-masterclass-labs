# Module 1 lab sheet: Why containers, and how Docker works

Goal: have Docker working, be logged in to Docker Hub, run a container, and find its process on the host.
Time: about 15 minutes. The video lab is 6 minutes. This sheet adds the parts the video skips.

Chai Counter tag for this module: `m01`.

## Before you start
- A free Docker Hub account (hub.docker.com). Without a login Docker Hub allows 100 pulls per 6 hours; with a free account, 200. Source: Docker Hub usage docs.
- Pick one path: **A** Docker Desktop (Windows or macOS), or **B** Docker Engine on Ubuntu Server 24.04.

## Path A: Docker Desktop (Windows or macOS)
1. Install Docker Desktop from docker.com and start it. Wait until the whale icon says it is running.
2. Open a terminal and check: `docker version`. You should see a Client and a Server section. This course was tested on Docker Desktop 4.85 (Engine 29.6.2, Compose 5.3.1).
3. Docker Desktop runs Docker inside a small Linux virtual machine. So on your Mac or Windows PC you will not see the container's process in your own process list. Step 6 shows a way to look inside that VM.
4. Licence note: Docker Desktop is free for personal use, education and small businesses. Larger companies need a paid plan. Check docker.com/pricing before using it at work.

## Path B: Docker Engine on Ubuntu Server 24.04
These are Docker's own steps (docs.docker.com/engine/install/ubuntu). They were not run on a clean Ubuntu machine for this sheet, so run them on a throwaway VM first.
```bash
sudo apt remove $(dpkg --get-selections docker.io docker-compose docker-compose-v2 docker-doc docker-buildx podman-docker containerd runc | cut -f1)
sudo apt update
sudo apt install ca-certificates curl
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc
sudo tee /etc/apt/sources.list.d/docker.sources <<EOF
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOF
sudo apt update
sudo apt install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo systemctl status docker
sudo docker run hello-world
```
The first command may say none of those packages are installed. That is fine.

**The docker group.** To run `docker` without `sudo`: `sudo usermod -aG docker $USER`, then log out and back in. Know what you are doing: anyone in the `docker` group has root-level power on that machine. Use it only on your own lab machine. Module 10 shows rootless Docker.

**Firewall warning (more in Module 8).** If you use `ufw`, ports you publish from containers skip your ufw rules.

## Lab steps (both paths)
1. Log in: `docker login`. Use a personal access token if Docker Hub offers one. Never paste a password into a script.
2. Run a first container: `docker run hello-world`. Read the message. It lists the steps Docker took.
3. Start a container that stays running, with a name and a memory limit:
   `docker run -d --name trace-demo --memory 64m alpine:3.22 sleep 300`
4. List it: `docker ps`. Note the container ID and the name.
5. See its process the way Docker sees it: `docker top trace-demo`. The PID column is the process ID on the host. You will see `sleep 300`.
6. Find the same process on the host:
   - **Linux (Path B):** `ps -ef | grep "sleep 300"`. You will see it, with a parent process `containerd-shim-runc-v2`. That parent is what keeps the container alive.
   - **Docker Desktop (Path A):** look inside the VM with a helper container that shares its process list:
     `docker run --rm --pid=host alpine:3.22 ps -o pid,ppid,args`
     Find `sleep 300` and its parent `containerd-shim-runc-v2`.
7. Compare namespaces. A container is a normal process in its own namespaces:
   `docker run --rm --pid=host alpine:3.22 sh -c 'p=$(pgrep -f "sleep 300" | head -1); ls -l /proc/$p/ns/pid /proc/self/ns/pid'`
   The two numbers in brackets differ. That difference is the isolation.
8. Clean up: `docker rm -f trace-demo`.

## Chai Counter (preview only, no setup yet)
Module 1 only introduces the app. To see it run now: make the Chai Counter folder (see [chai-counter](../chai-counter/)), `git checkout m01`, `docker compose up -d --build`, open http://localhost:8080. Stop with `docker compose down`. Delete the data too with `docker compose down -v`.

## Check yourself
- What is the parent process of a container's main process?
- Why does `docker top` show a PID that does not match the PID inside the container?
- What is the risk of putting a user in the `docker` group?

## If something goes wrong
- `Cannot connect to the Docker daemon`: Docker Desktop is not running, or on Linux the service is stopped (`sudo systemctl start docker`).
- `permission denied` on the Docker socket: you are not in the `docker` group yet, or you did not log out and in again.
- `toomanyrequests`: you hit the Docker Hub pull limit. Log in with `docker login`.
- A pull fails with a `failed commit on ref ... no such file or directory` message (seen on Docker Desktop 4.85): run the same pull again. It worked on the second try.

## In this lab sheet only (not in the video)
Docker Desktop on Windows and macOS (setup details above), licence terms, the docker group risk.

## What was tested, and what was not
- Tested on Docker Desktop 4.85, Engine 29.6.2, Apple silicon, 2026-12-27: steps 2 to 8 of the lab, with `alpine:3.22`.
- Not tested: the Ubuntu 24.04 install (copied from Docker's docs), Windows, and Intel Macs.
- Sources: docs.docker.com/engine/install/ubuntu, docs.docker.com/engine/install/linux-postinstall, docs.docker.com/docker-hub/usage/pulls.
