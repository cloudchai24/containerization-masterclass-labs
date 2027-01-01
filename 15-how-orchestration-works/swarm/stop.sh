#!/bin/sh
# Remove what start.sh made, by name.
docker rm -f -v server1 server2 server3 m15-shelf
docker volume rm m15-server1 m15-server2 m15-server3
docker network rm m15-net
docker image rm localhost:25015/book-desk:1
