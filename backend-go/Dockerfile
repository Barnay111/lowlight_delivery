FROM golang:1.27-alpine AS build
WORKDIR /src
COPY go.mod go.sum ./
RUN --mount=type=cache,target=/go/pkg/mod go mod download
COPY . .
RUN --mount=type=cache,target=/go/pkg/mod --mount=type=cache,target=/root/.cache/go-build \
    CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /out/server ./cmd/server

FROM alpine:3.22
# cwebp encodes the dish photo renditions (see internal/integrations/imaging).
RUN apk add --no-cache libwebp-tools ca-certificates \
    && adduser -D -u 10001 app && mkdir -p /app/uploads && chown app /app/uploads
WORKDIR /app
COPY --from=build /out/server /app/server
USER app
EXPOSE 8081
ENTRYPOINT ["/app/server"]
