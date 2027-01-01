#!/bin/sh
# Remove what server/start.sh and the scan made on this computer, by name.
docker rm -f m12-host
docker volume rm m12-host-docker m12-trivy
docker image rm m12-server local/chai-api:latest local/chai-web:latest
