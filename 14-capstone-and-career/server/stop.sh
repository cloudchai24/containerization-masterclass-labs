#!/bin/sh
# Remove what the lab of module 14 made for the practice server, by name.
docker rm -f m14-host
docker volume rm m14-host-docker desk-trivy
docker image rm m14-server
