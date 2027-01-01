# Module 2 lab sheet: Containers from the inside

Goal: see the four walls of a container, and name the wall when something fails.
Time: about 15 minutes for the main part. The bonus lab takes about 20 more, and it is optional.

**New to Docker? Do parts 1 to 4 and "Your turn", then stop.** You are ready for module 3. Everything after the line "Bonus" is harder, and nothing later in the course needs it.

Chai Counter: not used in this module.

## Before you start
- Docker works (module 1). Check: `docker version` shows a Client and a Server.
- Docker Hub: this lab pulls `alpine:3.22`. The bonus lab also pulls `ubuntu:24.04`.
- Use a lab machine, never one that matters. The bonus lab uses `--privileged`, which is close to root on the host.
- IDs, dates and process numbers on your screen will differ from the video.

| Wall | Question | Linux feature |
|---|---|---|
| See | What can the process see? | Namespaces |
| Use | How much can it use? | cgroups |
| Files | Where do its files come from? | Layers (overlayfs) |
| Do | What may it do, even as root? | Capabilities and seccomp |

## Part 1: Namespaces (see)
```bash
docker run --rm --name m02-a alpine:3.22 ps -o pid,args
docker run --rm --name m02-b alpine:3.22 sh -c 'hostname; ip addr | grep inet'
docker run --rm alpine:3.22 uname -r
```
You should see:
1. Only one process, `ps` itself, as PID 1.
2. The container's own hostname, made from its ID, and its own address, such as `172.17.0.2`. The `127.0.0.1` line is the address a machine uses to talk to itself.
3. The host's kernel version. There is no second kernel. On Docker Desktop it is the kernel of the hidden Linux virtual machine.

## Part 2: cgroups (use)
```bash
docker run --rm --memory 64m --cpus 0.5 alpine:3.22 sh -c 'cat /sys/fs/cgroup/memory.max /sys/fs/cgroup/cpu.max'
docker run --name m02-oom --memory 32m alpine:3.22 sh -c 'tail /dev/zero'
echo $?
docker inspect -f '{{.State.OOMKilled}} {{.State.ExitCode}}' m02-oom
docker rm m02-oom
```
You should see `67108864` (64 MB in bytes), then `50000 100000` (50 of every 100 milliseconds). The second container prints nothing and stops. The exit code is `137`, which is 128 plus signal 9. Inspect prints `true 137`.

## Part 3: Layers (files)
```bash
printf 'FROM alpine:3.22\nRUN dd if=/dev/zero of=/big bs=1M count=50\nRUN rm /big\n' | docker build -q -t m02-big -
docker history m02-big
docker rmi m02-big
```
Look at the SIZE column. The step that made the file is 52.4 MB. The step that deleted it is 4.1 kB, and the 52.4 MB is still there. To keep an image small, create and delete in the same step.

## Part 4: Capabilities and seccomp (do)
```bash
docker run --rm alpine:3.22 sh -c 'mount --bind /tmp /mnt; echo mount $?; date -s "2020-01-01"; id'
```
The mount and the clock change are refused, although `id` says `uid=0(root)`. The date line that `date` prints is only the date you asked for. The clock did not change. Root in a container gets only a few of root's powers.

## Your turn: which wall is it?
Name the wall before you read the answers: see, use, or do?
```bash
docker run -d --name m02-target alpine:3.22 sleep 300
docker run --rm alpine:3.22 sh -c 'pgrep sleep; echo exit $?'
docker run --rm alpine:3.22 hostname tea-shop
docker run --rm --memory 16m alpine:3.22 tail /dev/zero
echo $?
```
**Answers**
1. `exit 1`: **see**. The process exists, but not in this PID namespace.
2. `Operation not permitted`: **do**. The container has its own hostname, but root has lost the `SYS_ADMIN` capability. As proof, `docker run --rm --cap-add SYS_ADMIN alpine:3.22 hostname tea-shop` works. Do not add that capability to a real app: it allows much more than a hostname.
3. `137`: **use**. It asked for more than 16 MB.

Clean up: `docker rm -f m02-target`.

---

# Bonus (optional)

## Bonus lab: build a container by hand
On Docker Desktop, or on any Docker machine, start the lab machine:
```bash
docker run -d --name m02-lab --privileged --cgroupns=host ubuntu:24.04 sleep infinity
docker exec -it m02-lab bash
apt-get update -qq && apt-get install -y -qq util-linux procps busybox-static
```
On your own Ubuntu lab server you can skip the first two lines. Open a root shell with `sudo -i`, then run the `apt-get` line.

**Step 1. Windows.**
```bash
unshare --fork --pid --mount-proc --uts sh -c 'hostname chai-box; hostname; ps -o pid,args'
hostname
```
Inside, the name is `chai-box` and the shell is PID 1. Outside, the hostname did not change.

**Step 2. Files.**
```bash
mkdir /lab && mount -t tmpfs tmpfs /lab
mkdir /lab/lower /lab/upper /lab/work /lab/merged
mkdir /lab/lower/bin /lab/lower/dev /lab/lower/proc
cp /bin/busybox /lab/lower/bin/
/lab/lower/bin/busybox --install /lab/lower/bin
mknod /lab/lower/dev/zero c 1 5
echo "hello from the image" > /lab/lower/message.txt
mount -t overlay overlay -o lowerdir=/lab/lower,upperdir=/lab/upper,workdir=/lab/work /lab/merged
echo changed > /lab/merged/message.txt
cat /lab/lower/message.txt /lab/upper/message.txt
rm /lab/merged/message.txt
ls -l /lab/upper
ls /lab/lower
```
After the edit, lower still says `hello from the image` and upper says `changed`. That is copy on write. After the delete, upper shows a file whose line starts with `c`. That is the whiteout. The real file is still in lower.

**Step 3. Limit.**
```bash
mkdir /sys/fs/cgroup/m02lab
echo +memory > /sys/fs/cgroup/cgroup.subtree_control
echo 33554432 > /sys/fs/cgroup/m02lab/memory.max
echo 0 > /sys/fs/cgroup/m02lab/memory.swap.max
```

**Step 4. Join them.**
```bash
sh -c 'echo $$ > /sys/fs/cgroup/m02lab/cgroup.procs; exec unshare --fork --pid --mount-proc --uts --root=/lab/merged /bin/sh'
```
The prompt changes to `/ #`. You are inside your own container. Run these one at a time:
```bash
hostname chai-box
ps -o pid,args
ls /
tail /dev/zero
exit
```
Your shell is PID 1. The folders are `bin`, `dev` and `proc`. `tail` prints `Killed`, and your shell is still alive. In the `ps` list, busybox shows itself as `{ps} /bin/sh`. That is normal.

**Step 5. Evidence and clean-up.**
```bash
cat /sys/fs/cgroup/m02lab/memory.events
rmdir /sys/fs/cgroup/m02lab
umount /lab/merged /lab
exit
docker rm -f m02-lab
```
Look for `oom_kill 1`. The last two lines are only for the `m02-lab` container. On your own server, `rmdir /lab` removes the empty folder.

## Bonus: more detail on the four walls (not in the video)
**All the namespaces.** The video shows three. This lists all of them for one process:
```bash
docker run --rm alpine:3.22 ls /proc/self/ns
```
| Namespace | What it separates |
|---|---|
| `pid` | The process list |
| `uts` | The hostname |
| `net` | Network interfaces and addresses |
| `mnt` | The file tree |
| `ipc` | Shared memory and message queues |
| `cgroup` | The view of the cgroup tree |
| `time` | Some of the system clocks |
| `user` | The list of users. By default, Docker shares this one with the host. More in module 10 |

**The powers of root, as a number.**
```bash
docker run --rm alpine:3.22 sh -c 'grep CapEff /proc/self/status'
```
`00000000a80425fb` stands for 14 capabilities: chown, dac_override, fowner, fsetid, kill, setgid, setuid, setpcap, net_bind_service, net_raw, sys_chroot, mknod, audit_write and setfcap. Mounting needs `sys_admin` and setting the clock needs `sys_time`. Both are missing. To decode the number yourself on Ubuntu: `sudo apt install libcap2-bin`, then `capsh --decode=00000000a80425fb`.

**The seccomp filter.**
```bash
docker run --rm alpine:3.22 sh -c 'grep Seccomp: /proc/self/status; unshare -r true; echo unshare $?'
```
`Seccomp: 2` means a filter is active. `unshare` is refused, which is why the bonus lab needs a special container. Docker's docs say the default profile blocks around 44 system calls out of more than 300.

## Extra 1: Enter a container with `nsenter` (not in the video)
`docker exec` is the normal way in. `nsenter` is the tool underneath the idea: it starts a program inside the namespaces of another process. It helps when you want only one window, for example the container's network with the host's tools.

First, start a container and find its process ID on the host.
```bash
docker run -d --name m02-target alpine:3.22 sleep 300
P=$(docker inspect -f '{{.State.Pid}}' m02-target); echo $P
```

**On a Linux server:**
```bash
sudo nsenter -t $P -m -u -i -n -p sh
sudo nsenter -t $P -n ip addr
```
The first line enters all five windows: mount (`-m`), hostname (`-u`), IPC (`-i`), network (`-n`) and PID (`-p`). The second enters only the network, and uses the host's own `ip` command. This works even when the image has no `ip` inside.

**On Docker Desktop** the process is inside the hidden virtual machine, so use a helper container:
```bash
docker run --rm --privileged --pid=host alpine:3.22 nsenter -t $P -m -u -i -n -p sh -c 'hostname; ps -o pid,args'
docker run --rm --privileged --pid=host alpine:3.22 nsenter -t $P -n sh -c 'hostname; ip addr | grep inet'
```
The first shows the container's hostname and its `sleep 300` as PID 1. The second shows the container's address, but the helper's hostname, because you opened only the network window.

**Be careful.** A shell opened this way is stronger than `docker exec`. In our test, the shell from `docker exec` had the normal 14 capabilities and the seccomp filter. The shell from `nsenter` had every capability and no filter. You are in the container's windows, but the "do" wall is gone.

Clean up: `docker rm -f m02-target`.

## Extra 2: AppArmor and SELinux (not in the video)
These are one more "do" wall. Capabilities limit what root can do. Seccomp limits system calls. AppArmor and SELinux are rules in the kernel about which files and actions a program may use. A Linux system normally uses one of them.

| | AppArmor | SELinux |
|---|---|---|
| Common on | Ubuntu, Debian | Rocky, RHEL, Fedora |
| How it works | A profile for each program, with rules on paths | A label on every process and file |
| With Docker | Docker loads a profile named `docker-default` for containers | Needs the `selinux-enabled` option of the Docker daemon |
| Check the host | `sudo aa-status` | `getenforce` |

**AppArmor on Ubuntu**
```bash
docker info --format '{{.SecurityOptions}}'
docker inspect -f '{{.AppArmorProfile}}' <container>
```
The first line should list `name=apparmor`. The second should print `docker-default`. On Docker Desktop, AppArmor is not listed and the second line is empty. That is expected.

You can choose another profile with `--security-opt apparmor=<profile>`. A `--privileged` container without its own profile runs as `unconfined`, which means no AppArmor rules.

**SELinux on Rocky**
The common problem is a folder from the host that gives "Permission denied" inside the container, although the normal permissions are correct. The label is wrong. When you mount a folder with `-v`, you can ask Docker to change its label:
- `:z` means several containers share the folder.
- `:Z` means only this container uses it.

**Warning from Docker's docs:** never use `:Z` on a system folder such as `/home` or `/usr`. It changes the labels on the host itself and can make the machine unusable. Modules 7 and 10 come back to this.

## Check yourself
- Name the four questions, and the Linux feature behind each one.
- Why does an image not get smaller when a later step deletes a file?
- What does exit code 137 mean, and which wall does it point to?
- Why can root in a container not change the clock?
- Bonus: what does `nsenter` skip that `docker exec` keeps?

## If something goes wrong
- `mkdir: cannot create directory '/sys/fs/cgroup/m02lab': File exists`: an earlier try left it. Run `rmdir /sys/fs/cgroup/m02lab`, then try again.
- `rmdir: ... Device or resource busy`: a process is still in the group. Leave your hand-made container with `exit` first.
- The overlay mount fails: `/lab` is probably not on the tmpfs. Run the first line of step 2 again.
- `Permission denied` when you write into `/sys/fs/cgroup` on your own server: you used `sudo` on one command. Open a root shell with `sudo -i`.
- `The container name "/m02-lab" is already in use`: run `docker rm -f m02-lab`, then start again.
- Step 1 works but `unshare` is refused in another container: that container was started without `--privileged`. That is Docker's "do" wall doing its job.

## In this lab sheet only (not in the video)
The full list of namespaces, the capability number, the seccomp test, entering a container with `nsenter`, and the AppArmor and SELinux details.

## What was tested, and what was not
- Tested on Docker Desktop 4.85, Engine 29.6.2, Apple silicon, 2026-12-27: parts 1 to 4, "Your turn", the bonus lab, the "more detail" commands, and the Docker Desktop commands in Extra 1.
- Not tested: the lab directly on an Ubuntu 24.04 server, the `nsenter` lines for a Linux server, `capsh`, everything in Extra 2 except the empty result on Docker Desktop, Rocky Linux, Windows, and Intel machines. `apt-get` and `busybox-static` are for Ubuntu and Debian, so the bonus lab needs changes on Rocky unless you use the `m02-lab` container.
- Sources: docs.docker.com/engine/security/seccomp, docs.docker.com/engine/security/apparmor, docs.docker.com/engine/storage/bind-mounts, docs.docker.com/reference/cli/dockerd, docs.docker.com/engine/containers/run.
