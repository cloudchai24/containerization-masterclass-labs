#!/bin/bash
# Removes exactly what make-server.sh made: one container and one volume.
docker rm -f m11-host
docker volume rm m11-disk
