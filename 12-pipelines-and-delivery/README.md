# Module 12 lab sheet: Pipelines and delivery

**The story.** Friday, six in the evening. Meera's shop takes thirty one rupees for a masala chai, and the price is thirty. A wrong version is live, and nobody knows which one. The rush starts at eight. You have three jobs: name every version, let a robot check, and deploy with a way back.

Time: about 45 minutes. **Do jobs 1 to 3 and "Your turn", then stop.** You are ready for module 13. Everything after the line "More useful things" is extra.

**Nothing in the lab leaves your computer.** You need no GitHub account. The "server" is a throwaway container with its own Docker inside, and it also holds the registry.

## Before you start
- Docker is running, and about 1 GB of its memory is free. Ports 25000 and 20443 must be free.
- `git --version` works, and Git knows your name (`git config user.name` prints something).
- Get the Chai Counter folder at tag `m12`, beside the folder `containerization-masterclass-labs`. Open a terminal in the Chai Counter folder.
- The practice server is a **privileged** container. That is fine on your own computer for a lab, and never for a real service.

Make the wrong version, as the cousin did. In `api/app/main.py`, change `"masala": 30` to `31`, save, and then:

```bash
git switch -c friday                      # your own branch, so main stays clean
git commit -am "Try a new masala price"
sh ../containerization-masterclass-labs/12-pipelines-and-delivery/server/start.sh                 # a minute or two: builds by hand, and copies to the server
```

Open a second terminal. This one is **the server**:

```bash
docker exec -it m12-host sh
```

Below, a comment says `laptop` or `server`, so you know which terminal to use. **Your commit codes are different from the ones here.** Where you see `93ab0d6`, use your own.

## Friday, six o'clock: what is live?
```bash
# server
curl --cacert root.crt https://localhost:8443/api/menu
docker compose ps --format "table {{.Service}}\t{{.Image}}"
```

You see `"masala":31`, and `local/chai-api:latest`. Latest of what? The name does not say.

## Job 1: name every version
**Goal: an image whose label is a commit.** First make the mistake from the video. In `api/app/main.py`, change 31 back to 30 and **save, but do not commit**.

```bash
# laptop
git log --oneline
git rev-parse --short HEAD                                         # the code of the newest commit
docker build -q -t localhost:25000/chai-api:74979c9 api            # use your code
git show 74979c9:api/app/main.py | grep masala                     # the commit says 31
docker run --rm localhost:25000/chai-api:74979c9 grep masala app/main.py   # the image says 30
git status --short                                                 # M: changed, not committed
```

**The label is wrong.** Docker builds the folder, not the commit. Throw the image away, commit first, and ask again:

```bash
# laptop
docker image rm localhost:25000/chai-api:74979c9
git commit -am "Masala is 30 again"
git rev-parse --short HEAD
```

## Job 2: let a robot check
**Goal: do the robot's list once by hand.** The order matters: everything that can say no comes before publish.

```bash
# laptop
git clone -q . ../robot                                            # 1. a clean copy: only commits
cd ../robot
docker build -q -t localhost:25000/chai-api:93ab0d6 api            # 2. build, with your new code
docker build -q -t localhost:25000/chai-web:93ab0d6 web
sh test.sh local/chai-api:latest                                   # 3. test: the wrong version fails, 62
sh test.sh localhost:25000/chai-api:93ab0d6                        #    the new one passes
sh scan.sh localhost:25000/chai-api:93ab0d6 HIGH,CRITICAL          # 4. scan, strict
sh scan.sh localhost:25000/chai-api:93ab0d6 CRITICAL               #    scan, only critical
docker push -q localhost:25000/chai-api:93ab0d6                    # 5. publish
docker push -q localhost:25000/chai-web:93ab0d6
curl localhost:25000/v2/chai-api/tags/list                         # what is on the shelf?
```

- `test.sh` starts a real, throwaway PostgreSQL and Redis, and runs `tests/test_orders.py` inside your image. It removes both at the end, also after a failure. It tests the api only, not the web page.
- `scan.sh` uses Trivy. The first scan downloads the list of known problems. On 2027-01-01 it found 5 high problems, all inside pip, the same five as in module 10. **Your numbers will be different from the video**, because new problems are found every day.
- `echo $?` right after a script prints its exit code. 0 means go on. Anything else stops a pipeline.

Now open `.github/workflows/release.yml`, and find the same steps:

| By hand | In `release.yml` |
|---|---|
| a new, empty machine | `runs-on: ubuntu-latest` |
| `git clone` | `uses: actions/checkout` |
| `git rev-parse --short HEAD` | the step "Name the version" |
| build, test, scan | `run:` with the same commands |
| (the lab's shelf has no password) | `uses: docker/login-action` |
| `docker push` | the step "Publish" |
| `sh deploy.sh` on the server | the job `deploy`, over SSH |

The long code after `@` is the exact commit of an action. Its author can move a tag like `v7`. They cannot move a commit.

## Job 3: deploy with a way back
**Goal: a deploy that repairs itself.** `deploy.sh` does four things: remember the live version, fetch the new one, start it and wait until it is healthy, and go back if it is not.

```bash
# server
sh deploy.sh nosuch1            # a typing mistake: it stops, and the shop is not touched
sh deploy.sh 93ab0d6            # your code
docker compose ps --format "table {{.Service}}\t{{.Image}}"
curl --cacert root.crt https://localhost:8443/api/menu
curl --cacert root.crt https://localhost:8443/api/orders --json '{"tea":"masala","cups":2}'
```

Masala is 30, two cups cost 60, and the image name tells you the commit.

**What is new?** In `compose.yaml` the image is `${SHELF:-local}/chai-api:${VERSION:-latest}`, and `deploy.sh` fills in both. `--wait` lets `up` come back only when everything is running or healthy. The web page and the proxy have no health check, so for them "running" is enough.

**There is a short gap.** The old container stops before the new one is ready. In the tests, one to three requests got a `502`, when we asked twice a second.

## Your turn: the cousin's new version
The cousin made a real commit this time. The shop can now show its phone number.

```bash
# laptop, in the chai-counter folder (cd back from ../robot first)
python3 ../containerization-masterclass-labs/12-pipelines-and-delivery/cousin.py
git commit -am "Show the phone number of the shop"
```

Be the robot, without help: get the new commit in `../robot` with `git pull`, then build, test, scan, publish, and deploy. Then answer: **which version is live, and why?**

<details>
<summary>Answer</summary>

```bash
# laptop
cd ../robot
git pull -q
git rev-parse --short HEAD                                         # for example f2f5d27
docker build -q -t localhost:25000/chai-api:f2f5d27 api
docker build -q -t localhost:25000/chai-web:f2f5d27 web
sh test.sh localhost:25000/chai-api:f2f5d27
sh scan.sh localhost:25000/chai-api:f2f5d27 CRITICAL
docker push -q localhost:25000/chai-api:f2f5d27
docker push -q localhost:25000/chai-web:f2f5d27

# server
sh deploy.sh f2f5d27
```

```text
4. NOT HEALTHY. Its last words:
api-1  | KeyError: 'SHOP_PHONE'
BACK TO: localhost:25000/chai-api:93ab0d6
```

The **old** version is live. The new code needs a setting named `SHOP_PHONE`. The cousin added it to `test.sh`, but nobody added it on the server. The orders are still there.

**Repair it.** On the server, in `compose.yaml`, add one line under the api's `REDIS_URL`, with the same spaces in front, and deploy again:

```yaml
      REDIS_URL: redis://cache:6379/0
      SHOP_PHONE: "12345"
```

`sh deploy.sh f2f5d27` now says `LIVE`. And to go back by hand at any time, deploy the old code: `sh deploy.sh 93ab0d6`. (On a real project, make this change in Git too, so the next copy of the file has it.)
</details>

**This road back is for the code, not for the data.** If a new version changes a table, the old version may not understand it. First make a change that both versions can read. Remove the old part in a later release.

## Clean up
This removes the practice server, its orders, its registry, and the list of the scanner:

```bash
# laptop, in the chai-counter folder
sh ../containerization-masterclass-labs/12-pipelines-and-delivery/server/stop.sh
docker image ls "localhost:25000/*"       # then: docker image rm NAME:TAG  for each one you made
rm -rf ../robot
git switch main                           # your lab commits stay on the branch friday
```

---

# More useful things (not in the video)

## Switch the robot on, in your own GitHub account
**We checked this file and ran its commands on a laptop, but we did not run it on GitHub.** So watch your first run closely.

1. Make your own repository, and push Chai Counter to its `main` branch, with `.github/`, `test.sh`, `scan.sh`, `deploy.sh` and `tests/`.
2. Your account name must be in lower case in the image name. If it has capital letters, write the name by hand in `SHELF`, in both jobs.
3. Open the Actions tab. The job `image` runs. Without a server, the job `deploy` is skipped.
4. To see it say no: on a new branch, change the masala price to 31, and open a pull request. The test should turn red, and nothing is published. A pull request never publishes with this file.

**Only if you have a server** that GitHub can reach over SSH, with the shop in `/shop`, started once by hand:
- Under Settings, "Secrets and variables", "Actions", add the variables `SERVER` (for example `deploy@shop.example.com`) and `KNOWN_HOSTS` (the server's public host key), and the secret `DEPLOY_KEY` (a private key made only for this).
- Images on ghcr.io are private at first. Then the server must log in once with `docker login ghcr.io`, with a token that may only read packages.
- Whoever has `DEPLOY_KEY` can use Docker on your server, and that is as strong as root. Never put it in a file in Git.

## Lint: read the code without running it
A linter finds mistakes before a test does. Block on real errors, and only warn about style.

```bash
docker run --rm -v "$PWD/api:/src:ro" python:3.13-slim \
  sh -c "pip install -q --root-user-action=ignore ruff && ruff check --no-cache --select E9,F /src"
```

`E9` and `F` are the serious ones: broken code, unknown names, unused imports. In the pipeline, it goes before the build. For the workflow file itself: `docker run --rm -v "$PWD:/repo:ro" -w /repo rhysd/actionlint:1.7.12`

## Testcontainers: the same throwaway database, from Python
`test.sh` is made of Docker commands. The library Testcontainers does the same from your test code, and waits until the database is ready. See `extras/test_containers.py`:

```python
with PostgresContainer("postgres:17-alpine", driver=None) as db:
    with psycopg.connect(db.get_connection_url()) as conn:
        ...
```

## Two processors, a build cache, and a signature
`extras/more.yml` is a second workflow that you start by hand. **Checked with actionlint, not run on GitHub.**
- `platforms: linux/amd64,linux/arm64` makes one image name for both kinds of processor (module 5).
- `cache-from` and `cache-to` with `type=gha` keep the build layers between runs, because every machine starts empty.
- `cosign sign` signs the **digest**, because a tag can move. `id-token: write` lets GitHub vouch for the job, so there is no key to lose. The signature goes into a public log, with the name of your repository.

## No gap at all
With one api container there is always a short gap. To remove it, you run two versions beside each other and move the customers when the new one is healthy. People call this blue green. An orchestrator does it for you (module 15).

## When something goes wrong
| You see | Usually it means |
|---|---|
| `port is already allocated` in `start.sh` | 25000 or 20443 is in use. Free it, run `stop.sh`, and start again |
| `the container name "/m12-host" is already in use` | an old practice server: run `stop.sh` first |
| `connection refused` at `docker push` | the practice server is not running |
| `not found` in step 2 of `deploy.sh` | wrong code, or you forgot to push **both** images |
| the test passes, but the price on the server is old | you deployed another code: look at `docker compose ps` |
| the label and the content are different | you built before the commit (job 1) |
| `nothing to commit` | you did not save the file |
| on GitHub: `denied` at the push | the job needs `packages: write` |
| on GitHub: `repository name must be lowercase` | capital letters in the account name |

## Tested, and not tested
Tested on 2027-01-01, with the app of module 11 and its four locks, on a Mac with Docker Desktop: every command in jobs 1 to 3, "Your turn" and its repair, the lint command, and the Testcontainers example (4.16.0). `release.yml`: checked with actionlint, and each of its `run:` steps was run locally; with the wrong price it stops at the test, and nothing is published. Its deploy step was run over SSH to the practice server.

**Not tested: the workflow was not run on GitHub itself.** That includes the triggers, checkout, login, the push to ghcr.io, the settings pages, and all of `extras/more.yml`. Also not tested: a real server, and a release that changes the database.

## Sources
- Workflow syntax: https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax
- Secure use of actions: https://docs.github.com/en/actions/reference/security/secure-use
- GitHub's container registry: https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-container-registry
- Compose `up --wait`: https://docs.docker.com/reference/cli/docker/compose/up/
- Trivy: https://trivy.dev/docs/latest/configuration/others/
- Cosign in a pipeline: https://docs.sigstore.dev/quickstart/quickstart-ci/
- Testcontainers for Python: https://testcontainers-python.readthedocs.io/
