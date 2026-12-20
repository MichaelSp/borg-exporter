# Stage 1: Build the Go binary
FROM golang:1.27-alpine AS builder

# Set the working directory inside the container
WORKDIR /app

# Copy go.mod and go.sum files
COPY go.mod go.sum ./

# Download dependencies
RUN go mod download

# Copy the source code
COPY cmd/ cmd/
COPY pkg/ pkg/

# Build the Go binary
ENV GOCACHE=/root/.cache/go-build
RUN --mount=type=cache,target="/root/.cache/go-build" go build -o borg-exporter ./cmd/main.go

# Stage 2: Create the final image
FROM ghcr.io/borgmatic-collective/borgmatic:2.1.7

# Alpine 3.25 provides clients 17 through 19. Keep the 3.23 repository
# for client 16, which is also used for PostgreSQL 15 servers.
RUN sed -i -E 's/v3\.[0-9]+/v3.25/g' /etc/apk/repositories \
    && apk upgrade --no-cache \
    && apk add --no-cache \
        --repository=https://dl-cdn.alpinelinux.org/alpine/v3.23/main \
        --repository=https://dl-cdn.alpinelinux.org/alpine/v3.23/community \
        postgresql16-client postgresql17-client postgresql18-client postgresql19-client

# Copy the Go binary from the builder stage
COPY --from=builder /app/borg-exporter /usr/local/bin/borg-exporter
COPY --chmod=0755 scripts/pg_dumpall-for-server /usr/local/bin/pg_dumpall-for-server

ENTRYPOINT ["/usr/local/bin/borg-exporter"]
