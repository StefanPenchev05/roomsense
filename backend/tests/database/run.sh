#!/bin/sh
# Always provision fresh local databases. Never read a project DATABASE_URL.
set -eu
cd "$(dirname "$0")/../.."
export ROOMSENSE_TEST_PASSWORD="$(openssl rand -hex 24)"
container=$(docker run --rm -d -p 127.0.0.1::5432 \
    -e POSTGRES_PASSWORD="$ROOMSENSE_TEST_PASSWORD" postgres:17)
trap 'docker stop "$container" >/dev/null' EXIT
ROOMSENSE_TEST_PORT=$(docker port "$container" 5432/tcp | cut -d: -f2)
export ROOMSENSE_TEST_PORT
for attempt in $(seq 1 60); do
    if docker exec "$container" pg_isready -h 127.0.0.1 -U postgres >/dev/null; then
        exec_ready=yes
        break
    fi
    sleep 1
done
if [ "${exec_ready:-no}" != yes ]; then
    docker logs "$container"
    exit 1
fi
cargo test --locked --test database -- --ignored
