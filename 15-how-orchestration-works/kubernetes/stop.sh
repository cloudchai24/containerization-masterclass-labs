#!/bin/sh
# Remove what start.sh made, by name.
docker rm -f -v kube1 kube2 kube3 m15-kube-shelf
docker volume rm m15-kube1 m15-kube2 m15-kube3
docker network rm m15-kube-net
docker image rm localhost:25016/book-desk:1
