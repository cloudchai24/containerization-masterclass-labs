# Chai Counter

The tea shop ordering app used in the CloudChai Containerization Masterclass. Four services: a web page (nginx), an API (Python, FastAPI), PostgreSQL and Redis.

    docker compose up -d --build     # then open http://localhost:8080
    docker compose down              # stop; the orders stay in the dbdata volume
    docker compose down -v           # stop and delete the orders too

| Service | Image | Job |
|---|---|---|
| web | nginx, built from `web/` | serves the page, proxies `/api/` to the API |
| api | Python 3.13 slim, built from `api/` | `/menu`, `/orders`, `/stats`, `/health`; runs as user 10001 |
| db | postgres:17-alpine | stores orders (`db/init.sql` runs on first start) |
| cache | redis:8-alpine | counts cups sold today |

Tags: one per module (`m01` to `m13`), added as each module's labs are tested. Tested on Docker Desktop 4.85 (Engine 29.6.2, Compose 5.3.1, Apple silicon).
