# Module 15 lab sheet: How orchestration works

**The story.** At ten past three at night, the only server of Leela's library dies, and nobody is awake. In the evening, five libraries meet and ask about exactly this night. You have three jobs: survive a dead server, read the five names, and choose for Leela.

This module is an overview: in the video you only watch. With this sheet, you can pull the plugs yourself. Time: about 30 minutes for the swarm, 20 minutes more for Kubernetes. **The one-page comparison of all five names is in `COMPARE.md` beside this sheet.**

## Before you start
- Docker is running, and it has about 3 GB of free memory. Stop other containers first.
- The ports 8081, 8082, 8083 and 25015 must be free. For Kubernetes: 30080 and 25016.
- You need `curl` 7.82 or newer (for `--json`). Open a terminal in this folder.
- **laptop** means a terminal on your computer. **server1** means a terminal on that practice server. Every practice server is one container with its own Docker. They run in privileged mode, so use them only on your own computer.
- **Do not run `docker swarm init` on your laptop itself.** If you did it by mistake: `docker swarm leave --force`.

## Job 1: survive a dead server
**Goal: see who starts the containers again, and what is lost.**

### Three servers, one swarm
On the **laptop**. The first start takes some minutes, because it loads images:

```bash
sh swarm/start.sh
docker exec -i server1 sh -c 'mkdir -p /desk'
docker cp swarm/desk.yaml server1:/desk/
docker cp swarm/db_password.txt server1:/desk/
docker exec -it -w /desk server1 sh
```

Now you are on **server1**:

```bash
docker swarm init
docker swarm join-token manager           # prints the command for the other two
```

Open two more terminals, one with `docker exec -it server2 sh` and one with `docker exec -it server3 sh`. Run the printed `docker swarm join ...` command in both. Then, on **server1**:

```bash
docker node ls                            # three servers, one Leader, two Reachable
```

| Word | Meaning |
|---|---|
| swarm, cluster | The group of servers |
| node | One server in the group |
| manager | A server that knows the wish and may decide. Here all three are managers, and they also run containers |
| service | The wish: this image, this many copies |
| task | One copy |
| replicas | How many copies |
| stack | All services of one app |

The token is a secret: whoever has it can join. `docker swarm join-token --rotate manager` makes a new one.

### Give it the wish
Read `swarm/desk.yaml`. It is a Compose file, and `deploy: replicas: 3` is new. On **server1**:

```bash
docker stack deploy --detach=false -c desk.yaml desk
docker service ls
docker service ps desk_app
docker service ps desk_db                 # remember this server: the database lives here
```

A line with `Failed` at the beginning is no problem. The app started before the database was ready, and the swarm made a new copy.

On the **laptop**, lend two books:

```bash
curl localhost:8081/loans --json '{"book":"The Jungle Book","reader":"Anu"}'
curl localhost:8081/loans --json '{"book":"Malgudi Days","reader":"Tara"}'
```

`localhost:8081` is server1, `8082` is server2, `8083` is server3. On each server, the door is 8080.

### Plug one: a server without the database
Choose a server that is **not** the database server and **not** server1. In the video, it is server2. On the **laptop**:

```bash
docker kill server2
while sleep 1; do curl -s -m 2 -o /dev/null -w '%{http_code}\n' localhost:8081/loans; done     # stop with Ctrl+C
```

`200` is an answer, `000` is none. In our test, 1 of 26 requests had no answer. After about 20 seconds, look on **server1**:

```bash
docker service ps desk_app                # server2: Shutdown. A new copy runs on another server
docker service ls                         # for some time it shows 4/3: the lost copy is still counted
docker node ls                            # server2: Down
```

Did the database land on server2 or server1? Then use the other servers, and another port. The steps are the same.

### Any door
On the **laptop**:

```bash
docker start server2
docker exec server2 docker ps             # empty: a swarm does not move running copies back
curl localhost:8082/loans                 # and still it answers
```

This is the **routing mesh**: every server of the swarm opens the port, and sends the request to a server with a copy.

### Plug two: the server with the database
Use the server from `docker service ps desk_db`. In the video, it is server3:

```bash
docker kill server3
sleep 45; curl localhost:8081/loans       # []
```

Everything is healthy, and the list is empty. Where are the books?

```bash
docker start server3
docker exec server2 docker volume ls      # desk_loans on the new server: empty
docker exec server3 docker volume ls      # desk_loans on the old server
docker exec server3 docker run --rm -d --name look -v desk_loans:/var/lib/postgresql/data postgres:17-alpine
docker exec server3 docker exec look psql -U desk -c "SELECT book, reader FROM loans"      # wait 5 seconds first
docker exec server3 docker stop look
```

They are still on the old server. **An orchestrator moves containers. It does not move your data.** What teams do:

| Way | Good | Think about |
|---|---|---|
| Rent the database from a cloud | Somebody else keeps the copies | It costs money, and it is outside your cluster |
| Storage in the network | A new server can connect to the same data | It needs a storage system, and a driver for it |
| Tie the database to one server: `placement: constraints: [node.hostname == server3]` | It never starts empty somewhere else | When this server dies, the database is down until you come |
| A backup | You always need it, with every other way | It has an age: everything after it is lost |

### Two of three
Managers vote, and they need a majority. Kill two servers, and ask the last one:

```bash
docker kill server2 server3
docker exec server1 timeout 20 docker service ls      # no answer, or: The swarm does not have a leader
docker exec server1 docker ps                          # but its containers still run
docker start server2 server3                           # some seconds later, it works again
```

| Managers | Majority | How many may die |
|---|---|---|
| 1 | 1 | 0 |
| 2 | 2 | 0 |
| 3 | 2 | 1 |
| 4 | 3 | 1 |
| 5 | 3 | 2 |

Remove it all on the **laptop**: `sh swarm/stop.sh`. This deletes the practice servers and the books in them.

## Job 2: read the five names
**Goal: find the same guard in another uniform.**

Read `COMPARE.md` beside this sheet. Then give your wish to a small Kubernetes. It is **k3s**, a small version for practice and small servers. On the **laptop**:

```bash
sh kubernetes/start.sh
docker exec -it kube1 sh
```

Now you are on **kube1**. Read `desk.yaml`, and then:

```bash
kubectl get nodes
kubectl apply -f /desk.yaml
kubectl get pods -o wide                  # wait until all are 1/1. RESTARTS of 1 is normal: the database was not ready
kubectl get service desk
kubectl delete pod NAME                   # one of your desk- pods
kubectl get pods                          # a new name, some seconds old
```

| In Compose or Swarm | In Kubernetes |
|---|---|
| service: the wish | deployment |
| one copy (container, task) | pod |
| the name of the service as an address | service |
| `docker compose up -d`, `docker stack deploy` | `kubectl apply -f` |
| `docker compose ps` | `kubectl get pods` |
| `docker compose logs app` | `kubectl logs deployment/desk` |
| health check | readiness probe and liveness probe |

On the **laptop**, the page is at `http://localhost:30080`.

**More copies, a bad version, and the way back** (on **kube1**):

```bash
kubectl scale deployment/desk --replicas=5
kubectl scale deployment/desk --replicas=3
kubectl set image deployment/desk app=shelf:5000/book-desk:nope      # this version does not exist
kubectl get pods                                                     # ImagePullBackOff, and the three old pods still work
kubectl rollout undo deployment/desk
```

**A dead server.** On the **laptop**, `docker kill kube3`, and then look with `kubectl get pods -o wide` on kube1. The server is `NotReady` after about 50 seconds. Its pods are replaced about 5 minutes later. Then drink some chai. (If the database was on kube3, the list is empty afterwards: this practice database has no storage.)

To change the waiting time, write this under the `spec` of the pod:

```yaml
tolerations:
  - { key: node.kubernetes.io/unreachable, operator: Exists, effect: NoExecute, tolerationSeconds: 30 }
  - { key: node.kubernetes.io/not-ready, operator: Exists, effect: NoExecute, tolerationSeconds: 30 }
```

Remove it all: `sh kubernetes/stop.sh`.

## Job 3: choose
**Goal: an answer with a reason, and with the moment when it changes.**

For an app that you know, write one line for each question:
1. What does one hour without this app cost, and at what time of the day?
2. Who gets up when it dies at night?
3. Who looks after the servers today? What does the company use already?
4. Where does the data live, and how old may the backup be?
5. My choice is ..., because ... I change it when ...

Leela's answer: no orchestrator, not yet. A message when the server is down, a second machine, a backup every hour with a copy somewhere else, and a runbook that somebody else has tried. It changes when a lost hour costs more than two more servers, when one machine is too small, or when somebody needs the app at night.

---

# More useful things (not in the video)
- **Scale in a swarm:** `docker service scale desk_app=5`. **Spread the copies again** after a server came back: `docker service update --force desk_app`. It starts all copies new, one after the other.
- **A new version in a swarm:** change the image in `desk.yaml` and deploy again. `docker service rollback desk_app` goes back.
- **Work on a server without surprises:** `docker node update --availability drain server2` moves its copies away first. `--availability active` opens it again.
- **`docker stack deploy` is not `docker compose`.** It reads the older version 3 of the file format. It does not build images, so they must be on a shelf (registry) first. Secrets from a file work, as in `desk.yaml`.
- **Swarm mode is not "Classic Swarm".** The old Classic Swarm is no longer developed. Swarm mode is part of Docker Engine.
- **For learning Kubernetes next:** `kind` and `minikube` are two other ways to run it on one computer. The tutorials at https://kubernetes.io/docs/tutorials/ are free.
- **Exams:** in the Docker Certified Associate, orchestration is a large part, and this overview is not enough for it.

## Tested
2027-01-01, on Docker Desktop (Engine 29.6.2, Apple silicon), with three practice servers (Docker Engine 29.10.2 in containers) and k3s v1.37.4.

With the tolerations above, the pods of the dead server were replaced after 84 seconds instead of about 6 minutes.

**Not tested:** Amazon ECS, Azure and OpenShift (they need an account, so everything about them comes from their documentation), real servers, storage in the network, the `placement` line, joining with a new token after the rotation, and Intel or AMD computers.
