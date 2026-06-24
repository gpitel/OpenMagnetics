#!/usr/bin/env bash
set -euo pipefail

# Build the shared image first. Both `backend` and `worker` run from
# openmagnetics-backend:dev.
docker compose build

# Start the backend BEFORE the worker.
#
# `backend` and `worker` share the same image. When Compose starts them
# concurrently, the published host port (8001->8000) can be bound to the
# worker instead of the backend. The worker runs only a Celery process
# (no HTTP server), so the frontend's POSTs to http://localhost:8001 then
# fail with ERR_CONNECTION_REFUSED / empty replies (see the mounted() hook
# in WebFrontend ControlPanel.vue). Bringing the backend up first makes it
# claim 8001 deterministically; the worker then starts with no host port.
docker compose up -d backend

# Bring up everything else (worker, frontend, infra). frontend already
# waits for the backend healthcheck via depends_on.
docker compose up -d

# Sanity check: confirm the host port landed on the backend, not the worker.
backendId="$(docker compose ps -q backend)"
if [ -n "$backendId" ] \
    && docker inspect "$backendId" --format '{{json .NetworkSettings.Ports}}' \
        | grep -q '"HostPort":"8001"'; then
    echo "OK: backend published on http://localhost:8001"
else
    echo "WARNING: backend is NOT publishing 8001 (the worker may have grabbed it)." >&2
    echo "         Fix with: docker compose up -d --force-recreate backend worker" >&2
fi

docker compose ps
echo
echo "Tip: follow logs with  docker compose logs -f backend worker"
