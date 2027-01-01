#!/bin/sh
# "Your turn": the cousin starts the kitchen screen again, and forgets one thing.
# Usage:  sh PATH/TO/m13/lost-name.sh
docker rm -f kitchen-screen >/dev/null
docker run -d --name kitchen-screen -p 8090:8000 kitchen-screen >/dev/null
echo "Twenty to ten. The kitchen screen runs, but it shows no orders. Why?"
