# Containerization Masterclass: the labs

The labs of the CloudChai course "Containerization Masterclass: Docker from zero to production". One folder for each video, in order. Each folder has the lab sheet (`README.md`) and the files it needs.

| Module | Lab | What you do | Chai Counter tag |
|---|---|---|---|
| 1 | [Why containers, and how Docker works](01-why-containers/) | Install Docker, run a container, and find its process | m01 |
| 2 | [Containers from the inside](02-containers-from-the-inside/) | See the four walls of a container | not needed |
| 3 | [Run and manage containers](03-run-and-manage-containers/) | Limits, restarts, health checks and logs | not needed |
| 4 | [Write good Dockerfiles](04-write-good-dockerfiles/) | A small image that builds fast and is not root | m01 |
| 5 | [Advanced builds with BuildKit](05-advanced-builds-with-buildkit/) | Cache mounts, secrets, and two processors | m01 |
| 6 | [Registries and image distribution](06-registries-and-image-distribution/) | Your own registry, tags and digests | m01 |
| 7 | [Storage and data](07-storage-and-data/) | Find lost orders, use volumes, and make a backup | not needed |
| 8 | [Docker networking](08-docker-networking/) | Names, ports, and a front door with HTTPS | m08 |
| 9 | [Docker Compose](09-docker-compose/) | The whole shop in one file | m09 |
| 10 | [Container security](10-container-security/) | Play the intruder, lock every container, scan the image | m09, m10 |
| 11 | [Run a Docker server](11-run-a-docker-server/) | A full disk, log limits, an alert and an upgrade | m11 |
| 12 | [Pipelines and delivery](12-pipelines-and-delivery/) | Name, test, scan and deploy a version, with a way back | m12 |
| 13 | [Troubleshooting and performance](13-troubleshooting-and-performance/) | Three faults in one evening, from the symptom to the cause | m12, m13 |
| 14 | [Capstone and career](14-capstone-and-career/) | Build a small library app, ship it, break it, and bring it back | not needed |
| 15 | [How orchestration works](15-how-orchestration-works/) | Pull the plug of a server, and see what an orchestrator saves and what it forgets | not needed |

## Before you start
- You know basic Linux commands, and Docker works: `docker version` shows a Client and a Server.
- Many labs use **Chai Counter**, the small tea shop app of this course. All its versions are in [chai-counter](chai-counter/). Make your own working copy once, beside this folder:

```bash
git clone https://github.com/cloudchai24/containerization-masterclass-labs.git
sh containerization-masterclass-labs/chai-counter/make.sh
```

```text
my-folder/
  chai-counter/                        your copy of the app:  git checkout TAG
  containerization-masterclass-labs/   this folder
```

- Do the labs in order. Every sheet says where you can stop, and how to clean up.

## Good to know
- **Use your own computer or a practice machine.** Never run these labs on a server that matters.
- **Every password in these files is a practice password**, made up for the labs. Never use one of them for something real.
- Some files are wrong on purpose, for example `Dockerfile.bad`. You find the mistakes in the lab.
- Each sheet ends with what was tested, when, and what was not tested.
