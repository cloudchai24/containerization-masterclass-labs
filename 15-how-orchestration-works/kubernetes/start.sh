#!/bin/sh
# Make a small practice Kubernetes (k3s) from three containers: kube1 is the control plane, all three run pods.
# It needs about 2 GB of memory. For your own computer only.  Remove everything with stop.sh
set -eu
HERE=$(cd "$(dirname "$0")" && pwd); IMAGE=rancher/k3s:v1.37.4-k3s1
docker network create m15-kube-net >/dev/null
docker run -d --name m15-kube-shelf --network m15-kube-net --network-alias shelf -p 127.0.0.1:25016:5000 registry:3 >/dev/null
docker build -q -t localhost:25016/book-desk:1 "$HERE/../book-desk" >/dev/null
docker push -q localhost:25016/book-desk:1 >/dev/null
node() { # name, k3s command
  N=$1; shift
  docker run -d --privileged --name "$N" --hostname "$N" --network m15-kube-net --tmpfs /run --tmpfs /var/run \
    -v "m15-$N:/var/lib/rancher/k3s" -v "$HERE/registries.yaml:/etc/rancher/k3s/registries.yaml:ro" \
    -e K3S_TOKEN=practice-only ${PORT:-} "$IMAGE" "$@" >/dev/null
}
PORT="-p 127.0.0.1:30080:30080" node kube1 server --disable traefik --disable metrics-server
for n in 2 3; do PORT="" node "kube$n" agent --server https://kube1:6443; done
for _ in $(seq 90); do [ "$(docker exec kube1 kubectl get nodes 2>/dev/null | grep -c ' Ready')" = 3 ] && break; sleep 1; done
docker exec -i kube1 sh -c 'cat > /desk.yaml' < "$HERE/desk.yaml"
echo "Kubernetes is ready. Open a terminal on it with:  docker exec -it kube1 sh"
