FROM golang:1.25-alpine AS build
WORKDIR /src
COPY . .
RUN go build -o /chai .

FROM alpine:3.22
COPY --from=build /chai /chai
CMD ["/chai"]
