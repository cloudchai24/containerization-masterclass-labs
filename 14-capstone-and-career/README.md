# Module 14 lab sheet: The capstone

**The story.** Rain has destroyed the notebook of a small library. Nobody knows who has which book. It is Friday morning, your folder is empty, and on Saturday at ten, thirty children come. You have three jobs: build it, ship it, and break it and bring it back.

Time: about 60 minutes for the library. **Then build your own project. That takes some hours, and it is the real capstone.** Everything after the line "More useful things" is extra.

## Before you start
- Docker is running, and about 2 GB of its memory is free. Ports 9443 and 25000 must be free.
- You need Git with your name and e-mail set, and `curl` 7.82 or newer (for `--json`).
- Make your work folder beside the folder `containerization-masterclass-labs`, not inside it.
- **laptop** means a terminal on your computer. **server** means a terminal on the practice server. The practice server is one container with its own Docker. It is for your own computer only.

## Job 1: build it
**Goal: an app that can prove it is finished.**

Begin with the checks, and nothing else:

```bash
mkdir book-desk && cd book-desk
cp ../containerization-masterclass-labs/14-capstone-and-career/book-desk/check.sh .
sh check.sh                               # 0 of 5
```

| Check | Leela's wish | How the script finds out |
|---|---|---|
| 1 | Nobody may listen on the way | It opens the page with HTTPS |
| 2 | It must not forget | It lends a book, throws all containers away, starts new ones, and looks for the book |
| 3 | Strangers stay outside | It counts the containers with an open port. Only the proxy may have one |
| 4 | Nobody can change the app | It asks Docker: not root, read-only, no capabilities |
| 5 | A backup must work | It loads a backup into an empty, spare database, and counts |

Now the project, in the order of the video. **Try each file yourself first**, then compare it with mine:

1. `app/main.py` and `app/page.html`: take these two from `../containerization-masterclass-labs/14-capstone-and-career/book-desk/app`. This is a Docker course.
2. `Dockerfile`, `requirements.txt` and `.dockerignore`: module 4.
3. `compose.yaml` with `proxy`, `app` and `db`: modules 8, 9 and 10. `Caddyfile`: module 8.
4. `.gitignore` with `secrets/`, `*.sql` and `root.crt`.

Or take everything at once, with the mistake from the video:

```bash
cp -R ../containerization-masterclass-labs/14-capstone-and-career/book-desk/. .
cp ../containerization-masterclass-labs/14-capstone-and-career/steps/1-compose.yaml compose.yaml
mkdir -p secrets && openssl rand -hex 16 > secrets/db_password.txt
docker compose up -d --build --wait
sh check.sh                               # 4 of 5, because backup.sh is here already. Number 2 says no
```

**Number 2 says no.** The database keeps its data in its own container. Give it a volume, in two places of `compose.yaml`:

```yaml
  db:
    volumes:
      - loans:/var/lib/postgresql/data
```

```yaml
volumes:
  loans:
  certs:
```

```bash
docker compose up -d --wait
sh check.sh                               # 5 of 5
```

Open https://localhost:9443 and lend a book. Your browser warns you, because Caddy made the certificate itself. That is normal in this lab.

**Look at this line:** `db: { condition: service_healthy, restart: true }`. When Compose replaces the database, it also restarts the app. Without `restart: true`, the app kept running beside the new, empty database, and never made its table. This happened in the first test of this lab.

## Job 2: ship it
**Goal: the same image on a server, with the code of its commit as the name.**

```bash
sh ../containerization-masterclass-labs/14-capstone-and-career/server/start.sh                 # laptop: the practice server, and a shelf on port 25000
git init -b main
sh ship.sh                                # STOP: first make a commit
git add .
git status --short                        # look: no secrets, no .sql, no root.crt
git commit -m "Book Desk, first version"
sh ship.sh                                # build, test, scan, publish. The first scan loads a list, this takes longer
git rev-parse --short HEAD                # your VERSION. It is different from the video
```

Give the server what it needs. It does not need your code:

```bash
tar -cf - compose.yaml Caddyfile deploy.sh backup.sh restore.sh | docker exec -i m14-host tar -xf - -C /desk
docker exec -it m14-host sh               # now this window is the server
```

```bash
mkdir -p secrets && head -c 16 /dev/urandom | od -An -tx1 | tr -d ' \n' > secrets/db_password.txt      # server: its own password
sh deploy.sh VERSION
curl --cacert root.crt https://localhost:9443/loans --json '{"book":"The Jungle Book","reader":"Anu"}'
curl --cacert root.crt https://localhost:9443/loans --json '{"book":"Panchatantra","reader":"Ravi"}'
curl --cacert root.crt https://localhost:9443/loans
```

**On a real server** you change three things: in the `Caddyfile`, your domain name instead of `localhost`; in `compose.yaml`, the ports `80:80` and `443:443`; and you copy the files with `scp`. Then Caddy gets a public certificate by itself. The app has **no login**, so do not put it on the open internet like this.

## Job 3: break it, and bring it back
**Goal: see two accidents today, and not on the worst day.**

**Accident 1: a new program meets an old table.**

```bash
cp ../containerization-masterclass-labs/14-capstone-and-career/steps/2-date/main.py ../containerization-masterclass-labs/14-capstone-and-career/steps/2-date/page.html app/         # laptop: a loan gets a date
git commit -am "Show when a book comes back"
sh ship.sh                                # all green
```

```bash
sh deploy.sh VERSION2                     # server: NOT HEALTHY, and BACK TO the first version
```

- The test starts with an empty database, and there the program makes a new table with the new column. On the server, the table is already there. `CREATE TABLE IF NOT EXISTS` does nothing then, so the column is missing.
- The health check finds it, because `/health` really reads the loans. A health check that only says "I am running" would say yes.
- The page was away for about 15 to 20 seconds, until the health check gave up.

```bash
diff app/main.py ../containerization-masterclass-labs/14-capstone-and-career/steps/3-old-table/main.py                        # laptop: one new line that changes the table
cp ../containerization-masterclass-labs/14-capstone-and-career/steps/3-old-table/main.py app/
git commit -am "Add the new column to the old table"
sh ship.sh
```

Then `sh deploy.sh VERSION3` on the server. **Only add, take nothing away:** the old version still works with the new table, so the way back stays open. Try it: deploy VERSION again, lend a book, and go forward to VERSION3.

**Accident 2: the wrong window.**

```bash
sh backup.sh                              # server
curl --cacert root.crt https://localhost:9443/loans --json '{"book":"The Blue Umbrella","reader":"Noor","back_on":"2027-01-15"}'
docker compose down -v                    # on the server! All loans are gone
sh deploy.sh VERSION3                     # 1. start it, empty
curl --cacert root.crt https://localhost:9443/loans
sh restore.sh                             # 2. bring the backup back
curl --cacert root.crt https://localhost:9443/loans
```

Noor is missing, because the loan is younger than the backup. **How much may we lose?** Ask the client this question before the accident. For "one hour", let the server make a backup every hour. `crontab -e` on a Linux server, then:

```text
5 * * * *  cd /desk && sh backup.sh "backup-$(date +\%H).sql"
```

This keeps 24 files, one for each hour of the day. Copy them to another machine, for example with `scp`: a backup on the same disk is lost together with the disk.

**Write the runbook now.** Close `RUNBOOK.md`, write your own from memory, and then compare. Let a friend follow it while you say nothing. Where they stop, the runbook is not clear.

## Your turn: would you let it go live?
Read `../containerization-masterclass-labs/14-capstone-and-career/review/compose.yaml`, and do not start it. Find five big problems. Four are in the file. The fifth is not there.

<details><summary>The answer</summary>

1. `latest`, in both images: nobody can say which version is live, and it can change by itself.
2. `privileged: true`: this takes away the walls between the container and the server.
3. The password is in the file, so it is in Git too. Use a secret, and change this password, because it is known now.
4. `5432:5432`: the database has an open door to the outside. The web container does not need it.
5. The database has no volume. After `down`, the data is gone.

Smaller ones: no health checks, no `depends_on`, no memory limits, no `restart`, and port 443 without HTTPS behind it.
</details>

## Now yours: the real capstone
**The brief.** Choose something from your life that somebody writes on paper today: a football club, a repair shop, the recipes of your family. It must:
- keep its data in a database, and never forget,
- open with HTTPS, and with only one open door,
- get a new version with a test, and go back if it is bad,
- survive `docker compose down -v`.

**The order.** Write the wishes, then the checks, then one drawing. Then the app, the image, the compose file, the pipeline, the backup, the runbook. Make a commit after every step that works.

**The points.** `MARKING.md` beside this sheet has 20 lines. You get a point only when you can prove a line with a command or a link. 14 or more: show it to somebody.

## Clean up
On the **laptop**, in your `book-desk` folder. Read the title of the window first. This deletes the loans of the lab on both machines:

```bash
docker compose down -v
sh ../containerization-masterclass-labs/14-capstone-and-career/server/stop.sh
docker image ls | grep book-desk          # remove the ones you do not need with: docker image rm NAME:TAG
```

---

# More useful things (not in the video)

## Show it to somebody
- **The repository** needs a drawing, one command to start it, the checks, the runbook, and what is missing. `book-desk/README.md` is an example.
- **Before you make it public,** look for secrets in the whole history, not only in the files of today: `git log -p | grep -i -E "password|secret|token"`. A password that was public once must be changed. Deleting the line is not enough.
- **Lines for your CV.** Say what you did, and only what you did.

| Weak | Strong |
|---|---|
| Worked with Docker | Built and ran a web app with a database in containers (link) |
| Knows CI/CD | Every version is tested with a real database and named after its commit. A bad version goes back by itself |
| Good at troubleshooting | Brought lost data back from a backup, and wrote the runbook for it |

## Questions you may hear in an interview
| Question | A short, honest answer | Video |
|---|---|---|
| What is the difference between an image and a container? | The image is the package, it does not change. The container is a running process made from it, with its own view of the system | 1, 2 |
| Is a container as safe as a virtual machine? | No, containers share the kernel of the server. So we add locks: not root, read-only, no capabilities | 2, 10 |
| A container stops again and again. What do you do? | State, logs, inspect, and only then inside. I read the exit code before I restart anything | 13 |
| A container cannot reach the database | Are both in the same network? Is the name right? Is the database healthy? Does it listen on the right address? | 8, 13 |
| How do you keep data safe? | A volume, a backup on another machine, and a restore that I have really done | 7, 14 |
| How do you release without fear? | The tag is the commit, a test before publish, a health check after the start, and a way back | 12, 14 |
| You do not know the answer | "I do not know. I would look here, and try it in a throwaway container" | |

## Exams
No course can promise that you pass. Two exams that come close: the **Docker Certified Associate**, with topics that this course does not teach (for example Swarm in depth and Docker's enterprise products), and Red Hat's **EX188**, a practical exam with Podman instead of Docker. Read the official list of topics before you pay.

## Switch the robot on
`.github/workflows/release.yml` runs the same `ship.sh` after every push to `main`, and puts the image on GitHub's own registry (`ghcr.io`).
1. Make an empty repository on GitHub, and push your folder.
2. The name of your account must be lower case in `SHELF`. If it has capital letters, write it by hand.
3. Look at the tab "Actions". The image is private at first. On the server: `docker login ghcr.io`, then `SHELF=ghcr.io/YOUR-NAME sh deploy.sh VERSION`.

## Logs of a server that runs for months
`compose.yaml` has no limit for logs. On a real server, set it once for all containers in `/etc/docker/daemon.json` (module 11).

## When something goes wrong
| You see | Reason | Repair |
|---|---|---|
| `port is already allocated` | Another program uses 9443 or 25000 | Stop it, or change the number in `compose.yaml` and `check.sh` |
| `STOP: first make a commit` | A file is not in Git | `git status --short`, then commit it, or add it to `.gitignore` |
| `password authentication failed` | An old volume still has the old password | Use the old password again. Only in the lab, and only if you do not need the loans: `docker compose down -v` |
| `curl: (60)` or `(77)`, certificate problem | `root.crt` is missing or old. After `down -v`, Caddy makes a new certificate authority | `docker compose cp proxy:/data/caddy/pki/authorities/local/root.crt .` |
| Scan stops with a critical problem | The world has changed since this lab was tested | Take a newer base image. Do not switch the scan off |
| `http: server gave HTTP response to HTTPS client` | The shelf has no HTTPS. Docker allows that only for `localhost` | Use `localhost:25000`, as in the lab |

## Tested, and not tested
- **Tested on 2027-01-01** with Docker Desktop on a Mac (Engine 29.6.2, Compose 5.3.1, Apple silicon). The "server" was a container with its own Docker 29. Every command of the video, both accidents, the restore, and the old version with the new table.
- **Checked, but not run:** the GitHub workflow (with actionlint only).
- **Not tested:** a real server, a real domain with a public certificate, `cron` on a server, an Intel or AMD computer, Windows.

## Sources
- Compose, `depends_on` with `condition` and `restart`: https://docs.docker.com/reference/compose-file/services/
- `docker compose up --wait`: https://docs.docker.com/reference/cli/docker/compose/up/
- `docker compose down --volumes`: https://docs.docker.com/reference/cli/docker/compose/down/
- Compose secrets: https://docs.docker.com/compose/how-tos/use-secrets/
- `pg_dump`: https://www.postgresql.org/docs/17/app-pgdump.html
- `ALTER TABLE`: https://www.postgresql.org/docs/17/sql-altertable.html
- Caddy and HTTPS: https://caddyserver.com/docs/automatic-https
- EX188: https://www.redhat.com/en/services/training/ex188-red-hat-certified-specialist-containers-exam
