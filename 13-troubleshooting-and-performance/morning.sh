#!/bin/sh
# Remove everything evening.sh made, by name. The orders of this lab are deleted too.
# Usage, from the root of chai-counter:  sh PATH/TO/m13/morning.sh
docker rm -f kitchen-screen
docker compose down -v
docker image rm kitchen-screen local/chai-api:latest local/chai-web:latest
