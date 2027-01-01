# A practice server for module 12: its own Docker, curl, and SSH for the deploy step. For your own computer only.
FROM docker:29-dind
RUN apk add --no-cache curl openssh-server && ssh-keygen -A && mkdir -p /root/.ssh /shop && chmod 700 /root/.ssh
WORKDIR /shop
