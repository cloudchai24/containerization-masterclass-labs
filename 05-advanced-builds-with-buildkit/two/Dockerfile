FROM alpine:3.22 AS milk
RUN sleep 5 && echo milk > /milk

FROM alpine:3.22 AS tea
RUN sleep 5 && echo tea > /tea

FROM alpine:3.22
COPY --from=milk /milk /milk
COPY --from=tea /tea /tea
CMD ["cat", "/milk", "/tea"]
