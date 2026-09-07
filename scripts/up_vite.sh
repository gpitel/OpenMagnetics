#!/usr/bin/env bash
# om-dev-vite -- the frontend you actually develop against (http://localhost:5173).
#
# Not a Compose service. It stands in for the Compose `frontend` service, which is left
# down; if you do start that one it serves :4273, so both can run at once.
#
# Mount layout matters: WebSharedComponents and MagneticBuilderApp go INSIDE /app (not at
# the filesystem root as the Compose frontend does), because vite must resolve them
# through WebFrontend's own node_modules.
#
# Paths are /mnt/c/... because Rancher Desktop does no Windows->Linux path translation
# (Docker Desktop did, which is why the old form read /c/Users/...). MSYS_NO_PATHCONV
# stops Git Bash rewriting -w and -v arguments into C:/Program Files/Git/... .
set -euo pipefail
export MSYS_NO_PATHCONV=1

OM=/mnt/c/Users/gpitel/workspace/openmagnetics

docker rm -f om-dev-vite >/dev/null 2>&1 || true
docker run -d --name om-dev-vite \
  -w /app \
  -e CHOKIDAR_USEPOLLING=true \
  -p 5173:5173 \
  -v "$OM/WebFrontend:/app" \
  -v "$OM/WebSharedComponents:/app/WebSharedComponents" \
  -v "$OM/MagneticBuilderApp:/app/MagneticBuilder" \
  node:22-bookworm-slim sh -lc 'npm run dev -- --host --port 5173'

echo "om-dev-vite starting; follow it with: docker logs -f om-dev-vite"
echo "app: http://localhost:5173   engine: http://localhost:5173/wasm/libMKF.wasm.js"
