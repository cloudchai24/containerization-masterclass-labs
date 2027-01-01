# Module 6 lab sheet: Registries and image distribution

Goal: run your own registry, push and pull images, see a tag move, and pin an image by its digest.
Time: about 30 minutes for the main part. The bonus takes about 5 more, and it is optional.

**New to Docker? Do parts 1 to 5 and "Your turn", then stop.** You are ready for module 7. Everything after the line "Bonus" is extra.

## Before you start
- Docker works. Check: `docker version` shows a Client and a Server.
- Files: the folder `tea`, and the Chai Counter repository. For part 5 you need the Dockerfile that you wrote in module 4.
- This lab pulls `registry:3`, `alpine:3.22` and `python:3.13-slim`. You need no account.
- Every image here has a name that starts with `localhost:5001/`. Remove only those.
- **Your digests will differ from the video.** Docker adds a record with the build time to each image, so even the same Dockerfile gives a new digest. Copy the digest from your own screen.
- Real output has more lines and columns. The video leaves some out to keep the text large.

## Part 1: Your own registry
```bash
docker run -d --name registry -p 127.0.0.1:5001:5000 registry:3
```
| Part | What it means |
|---|---|
| `-d` | Run in the background |
| `--name registry` | The name of the container |
| `-p` | Open a door (a port) into the container |
| `127.0.0.1` | Only this computer can use the door |
| `5001` | The port on your computer |
| `5000` | The port inside the container |

Read `-p` from right to left. Do not leave out `127.0.0.1`: this registry has no lock, and without the address other computers in your network can reach it.

Why 5001 and not 5000? On a Mac, port 5000 is often used by AirPlay.

## Part 2: Push and pull
In the folder `tea`:
```bash
docker build -t localhost:5001/tea:1.0 .
docker push localhost:5001/tea:1.0
```
The last line of the push shows the digest: `1.0: digest: sha256:...`. Write down the first six characters after `sha256:`.

Now play the server. Remove your copy, and run the image:
```bash
docker image rm localhost:5001/tea:1.0
docker run --rm localhost:5001/tea:1.0
```
You should see `Unable to find image ... locally`, then a pull, and then `tea, recipe 1`.

**The full name:** `localhost:5001/tea:1.0` is registry, image and tag. Without a registry, Docker takes Docker Hub. Without a tag, Docker takes `latest`.

## Part 3: A tag can move
```bash
docker tag localhost:5001/tea:1.0 localhost:5001/tea:stable
docker push localhost:5001/tea:stable
docker run --rm localhost:5001/tea:stable
```
You should see `tea, recipe 1`. Now open the `Dockerfile` and change `recipe 1` to `recipe 2`. Then:
```bash
docker build -t localhost:5001/tea:2.0 .
docker push localhost:5001/tea:2.0
docker tag localhost:5001/tea:2.0 localhost:5001/tea:stable
docker push localhost:5001/tea:stable
docker run --rm localhost:5001/tea:stable
```
You should see `tea, recipe 2`. The name is the same, but the image is different.

**When does Docker ask the registry?** Only when the image is missing on this computer, or when you say so with `docker pull` or `--pull always`. A restart of a container never changes its image.

## Part 4: A digest cannot move
```bash
docker images --digests localhost:5001/tea
```
The tags `2.0` and `stable` have the same digest. `1.0` has another one. Run recipe 1 by its digest (use your own):
```bash
docker run --rm localhost:5001/tea@sha256:YOUR-DIGEST
```
You should see `tea, recipe 1`, although `stable` has moved. This is called pinning.

| | Tag | Digest |
|---|---|---|
| Looks like | `tea:stable` | `tea@sha256:e71f...` |
| Can it point to another image later? | Yes | No |
| Good for | People | Servers that must all have the same image |
| Updates | Come with the next pull | Only when you change the digest |

## Part 5: Guided lab, the Chai Counter image
```bash
cd chai-counter/api
docker build -t localhost:5001/chai-api:1.0 .
docker push localhost:5001/chai-api:1.0
curl localhost:5001/v2/chai-api/tags/list
```
You should see `{"name":"chai-api","tags":["1.0"]}`. Play the server again:
```bash
docker image rm localhost:5001/chai-api:1.0
docker run --rm localhost:5001/chai-api:1.0 id
```
The last line shows the user: `uid=10001(chai) ...`, not root. Then run it by its digest:
```bash
docker images --digests localhost:5001/chai-api
docker run --rm localhost:5001/chai-api@sha256:YOUR-DIGEST id
```

## Your turn: bring recipe 1 back
Recipe 2 tastes terrible, and all new servers use the tag `stable`. Make `stable` recipe 1 again. Do not build anything. Two commands are enough. Try it before you read on.

<details><summary>Solution</summary>

```bash
docker tag localhost:5001/tea:1.0 localhost:5001/tea:stable
docker push localhost:5001/tea:stable
```
Check it. `--pull always` tells Docker to ask the registry first:
```bash
docker run --rm --pull always localhost:5001/tea:stable
```
You should see `tea, recipe 1`. If Docker says that `tea:1.0` does not exist, get it back with `docker pull localhost:5001/tea:1.0`.

This works only because version 1.0 still had its own tag. Keep your old versions.
</details>

## Clean up
```bash
docker images "localhost:5001/*"
docker image rm localhost:5001/tea:1.0 localhost:5001/tea:2.0 localhost:5001/tea:stable localhost:5001/chai-api:1.0
```
Some images may also be listed with the tag `<none>`: that is what you pulled by digest. Remove them with their image ID.

This command removes the registry **and every image in it**. Before you run it, think about the question from the video: where were these images?
```bash
docker rm -f registry
```

---

# Bonus (optional): a server without internet
In the folder `tea`:
```bash
docker save -o tea.tar localhost:5001/tea:1.0
docker load -i tea.tar
docker images --digests localhost:5001/tea
```
Copy `tea.tar` to another computer with a USB stick or `scp`, and run `docker load` there. The digest stays the same.

**`save` is not `export`.** `docker save` keeps the whole image: layers, tags, and settings like `CMD`. `docker export` writes only the files of one container. When you import that file again, you get one layer and no `CMD`. For moving an image, use `save`.

# More useful things (not in the video)

**Log in to a public registry.** Make an access token on the website, and give Docker the token, not your password:
```bash
docker login -u YOUR-NAME
docker tag localhost:5001/tea:1.0 YOUR-NAME/tea:1.0
docker push YOUR-NAME/tea:1.0
docker logout
```
- **Docker Hub:** Account settings, Personal access tokens. Choose only the rights you need. A new repository can be public: check it before the push.
- **GitHub:** `docker login ghcr.io -u YOUR-NAME`, with a classic token that has `write:packages`. Names look like `ghcr.io/your-name/tea:1.0`. The first time, the package is private.
- **Amazon ECR:** `aws ecr get-login-password | docker login --username AWS --password-stdin ACCOUNT.dkr.ecr.REGION.amazonaws.com`. This login is good for 12 hours.

In a script, never write a token into the command. Send it in: `docker login -u YOUR-NAME --password-stdin < token.txt`. And keep `token.txt` out of Git.

**Pull limits on Docker Hub** (December 2026): 100 pulls in 6 hours without a login, for each internet address, and 200 with a free account. The error is `toomanyrequests`. Log in, or keep a copy of the image in your own registry.

**Look at an image without pulling it.**
```bash
docker buildx imagetools inspect alpine:3.22
```
It shows the digest, and one entry for each chip.

**Pin the base image in a Dockerfile.** Keep the tag for people, and add the digest for Docker:
```dockerfile
FROM alpine:3.22@sha256:49340b346798875b5592e5d420241f2f9cfba5f47e62ebb1446a1b34734e898f
```
Every build now starts from the same base. But you must change the digest yourself to get security updates. Tools like Dependabot and Renovate can do that for you.

**A registry with a login.** Use a test password, and only on this computer:
```bash
mkdir auth
docker run --rm httpd:2.4-alpine htpasswd -Bbn chai tea-time-42 > auth/htpasswd
docker run -d --name locked -p 127.0.0.1:5002:5000 -v "$PWD/auth":/auth:ro \
  -e REGISTRY_AUTH=htpasswd -e REGISTRY_AUTH_HTPASSWD_REALM=chai \
  -e REGISTRY_AUTH_HTPASSWD_PATH=/auth/htpasswd \
  -e REGISTRY_STORAGE_DELETE_ENABLED=true registry:3
docker login localhost:5002 -u chai
docker tag localhost:5001/tea:1.0 localhost:5002/tea:1.0
docker push localhost:5002/tea:1.0
```
Without the login, the push says `no basic auth credentials`.

**A registry for a team needs HTTPS.** Docker allows plain HTTP only for `localhost`. For every other address it wants a certificate. Do not solve this with the setting `insecure-registries`: then the password travels as readable text. For most teams, a hosted registry is less work.

**Free space in a registry.** A deleted image still uses disk space until the registry cleans up. Use the digest from your screen:
```bash
curl -u chai -X DELETE localhost:5002/v2/tea/manifests/sha256:YOUR-DIGEST
docker exec locked registry garbage-collect --delete-untagged /etc/distribution/config.yml
docker restart locked
```
Without `--delete-untagged`, our test freed no space, because BuildKit images have one more level. Do not push while the clean-up runs. In a real registry, back up first: `--delete-untagged` removes every image that has no tag, also those that a server uses by digest.

Remove the test registry:
```bash
docker logout localhost:5002
docker rm -f locked
docker image rm localhost:5002/tea:1.0 httpd:2.4-alpine
rm auth/htpasswd && rmdir auth
```

**A registry can also be a copy of Docker Hub** (a pull-through cache). It keeps every image that your team pulls, so you hit the limit later. See `REGISTRY_PROXY_REMOTEURL` in the registry documentation.

## Check yourself
- What are the three parts of `localhost:5001/tea:1.0`?
- What does `latest` really mean?
- A server restarts a container with the tag `stable`. Does it get the new image?
- Why does a digest always give you the same image?
- Why use an access token and not your password?
- Bonus: when do you need `docker save`?

## If something goes wrong
- `port is already allocated`: another program uses 5001. Use another number, for example 5011, in every command.
- `connection refused`: the registry is not running. Check `docker ps`, then `docker start registry`.
- `not found` when you pull: the name or the tag is wrong. Look at `curl localhost:5001/v2/tea/tags/list`.
- `denied` or `authorization failed`: you are not logged in, or the first part of the name is wrong. Without a registry in the name, Docker tries Docker Hub.

## What was tested, and what was not
- Tested on Docker Desktop 4.85, Engine 29.6.2, Apple silicon, 2026-12-29: parts 1 to 5, "Your turn", the bonus, `docker export`, `imagetools inspect`, `FROM` with a digest, the registry with a login, and the clean-up with and without `--delete-untagged`.
- Not tested: Docker Hub, GitHub and Amazon logins and pushes (they need an account), HTTPS with a real certificate, the pull-through cache, a second real server, Windows.
- Sources: docs.docker.com/docker-hub/usage/pulls, docs.docker.com/security/access-tokens, docs.docker.com/build/building/best-practices, distribution.github.io/distribution, docs.github.com (container registry), docs.aws.amazon.com/AmazonECR.
