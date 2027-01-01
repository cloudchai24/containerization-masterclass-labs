# Book Desk

Who has which book? A small web app for the desk of a library.

```text
browser --HTTPS--> proxy (Caddy) ---> app (Python) ---> db (PostgreSQL) ---> volume "loans"
           9443    the only door      locked           no door             stays when containers go
```

## Start it
```bash
mkdir -p secrets && openssl rand -hex 16 > secrets/db_password.txt
docker compose up -d --build --wait
```
Open https://localhost:9443. Your browser warns you, because Caddy made the certificate itself.

## Does it do what it says?
`sh check.sh` answers with five times yes or no. Run it on your own computer only: it throws all the containers away and starts new ones.

## When something breaks
See [RUNBOOK.md](RUNBOOK.md).

## What I decided, and why
- **No cache.** Nobody asked for one, and every box can break.
- **Healthy means "I can read the loans"**, not only "I am running". So a version that does not understand the table cannot stay live.
- **Changes to the table only add something.** So the old version still works, and the way back stays open.

## What is missing
No login: everybody who can open the page can change the list. Do not put it on the internet like this. One server: when it is off, the desk is closed.
