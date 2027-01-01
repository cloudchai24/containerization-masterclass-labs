# Runbook: Book Desk
Read this when you are nervous. All commands run on the server, in the folder `/desk`. Look at the title of your window first.

## Start it, or change the version
    sh deploy.sh VERSION            # VERSION is the commit, for example from: git log --oneline
If the new version is not healthy, the script goes back to the old one by itself.

## Check it
    docker compose ps               # app and db are healthy, proxy is up
    curl --cacert root.crt https://localhost:9443/loans

## Make a backup (every hour, and before every change)
    sh backup.sh
Copy the file to another machine.

## The data is gone
    sh deploy.sh VERSION            # start it, empty
    sh restore.sh backup.sql        # replaces what is there now
    curl --cacert root.crt https://localhost:9443/loans
Loans that are younger than the backup are missing. Ask Leela, and enter them again.

## Never on the server
    docker compose down -v          # -v deletes the loans
