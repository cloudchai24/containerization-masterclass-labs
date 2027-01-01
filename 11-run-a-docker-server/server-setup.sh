# Runs inside the throwaway server (make-server.sh starts it). Never run it on a real server.
set -e
# A small disk for Docker: one file, used as a disk.
truncate -s 5G /disk/docker.img
mkfs.ext4 -q -m 0 /disk/docker.img
for i in $(seq 0 15); do [ -e /dev/loop$i ] || mknod /dev/loop$i b 7 $i; done
mkdir -p /srv/dockerdisk /var/lib/docker /var/lib/containerd
mount -o loop /disk/docker.img /srv/dockerdisk
mkdir -p /srv/dockerdisk/docker /srv/dockerdisk/containerd
mount --bind /srv/dockerdisk/docker /var/lib/docker
mount --bind /srv/dockerdisk/containerd /var/lib/containerd
# Docker Engine from Docker's own packages, one release behind on purpose.
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu noble stable" > /etc/apt/sources.list.d/docker.list
apt-get update -qq
rm -f /usr/sbin/policy-rc.d      # the ubuntu image uses this file to stop services from starting
V=5:29.10.1-1~ubuntu.24.04~noble
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq docker-ce=$V docker-ce-cli=$V containerd.io docker-buildx-plugin docker-compose-plugin >/dev/null 2>&1
# Your browser reaches the Prometheus page through this small helper. On a real server, use an SSH tunnel.
printf '[Socket]\nListenStream=9091\n[Install]\nWantedBy=sockets.target\n' > /etc/systemd/system/page.socket
printf '[Unit]\nRequires=page.socket\n[Service]\nExecStart=/usr/lib/systemd/systemd-socket-proxyd 127.0.0.1:9090\n' > /etc/systemd/system/page.service
systemctl daemon-reload; systemctl enable -q --now page.socket
systemctl is-active docker; docker version --format 'Docker Engine {{.Server.Version}}'; df -h /var/lib/docker
