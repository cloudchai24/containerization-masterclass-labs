FROM alpine:3.22
WORKDIR /srv
RUN --mount=type=secret,id=shop_password wc -c /run/secrets/shop_password
