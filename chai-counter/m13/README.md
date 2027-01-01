# Chai Counter

The tea shop ordering app used in the CloudChai Containerization Masterclass. Five services: a proxy with HTTPS (Caddy), a web page (nginx), an API (Python, FastAPI), PostgreSQL and Redis.

    mkdir secrets && printf 'choose-a-password' > secrets/db_password.txt   # once; Git ignores this folder
    docker compose up -d --build     # then open https://localhost:8443 (a local certificate, so the browser warns)
    docker compose down              # stop; the orders stay in the dbdata volume
    docker compose down -v           # stop and delete the orders too

| Service | Image | Job |
|---|---|---|
| proxy | caddy:2-alpine | the only open port, 8443; sends `/api/` to the API and the rest to web |
| web | nginx, built from `web/` | serves the page |
| api | Python 3.13 slim, built from `api/` | `/menu`, `/orders`, `/stats`, `/health`; runs as user 10001 |
| db | postgres:17-alpine | stores orders (`db/init.sql` runs on first start) |
| cache | redis:8-alpine | counts cups sold today |

The folder `watch/` has a second Compose file with cAdvisor and Prometheus, one alert for a disk that is almost full, and an example of Docker's own settings file with a limit for every log.

`test.sh` checks a built api image with a real, throwaway database. `scan.sh` looks for known problems with Trivy. `deploy.sh` runs on the server: it starts one version, waits until it is healthy, and goes back to the old one if it is not. `.github/workflows/release.yml` runs the same steps on GitHub for every new commit on `main` (checked with actionlint and rehearsed locally, not run on GitHub).

Every container has a limit for memory and processor time. The cache removes the oldest temporary things when it is full, and the API still takes orders when the cache is down: it writes "saved, but not counted" in its log.

Tags: one per module (`m01` to `m13`), added as each module's labs are tested. Tested on Docker Desktop 4.85 (Engine 29.6.2, Compose 5.3.1, Apple silicon).
