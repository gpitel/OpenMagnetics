#!/usr/bin/env bash
# om-upstream -- the prebuilt public build, for side-by-side comparison against the fork.
# Reference only: it contains none of your code. USE_CELERY=False runs it single-container.
# It owns host ports 4173/8000, which is why every om-dev port is offset.
#
# watchtower-om-upstream keeps it current hourly and is scoped to that ONE container.
# Renaming om-upstream means RECREATING watchtower -- the target is a command argument.
set -euo pipefail
export MSYS_NO_PATHCONV=1

docker rm -f om-upstream watchtower-om-upstream >/dev/null 2>&1 || true

docker run -d --name om-upstream --restart unless-stopped \
  -p 4173:4173 -p 8000:8000 \
  -e USE_CELERY=False \
  alfvii/openmagnetics:latest

# DOCKER_API_VERSION is required, not optional: containrrr/watchtower 1.7.1 is abandoned
# and its client announces Docker API 1.25, which docker 29.x refuses outright. Without
# it the container crash-loops every 60 s and silently never checks for an update.
docker run -d --name watchtower-om-upstream --restart unless-stopped \
  -e DOCKER_API_VERSION=1.41 \
  -v /var/run/docker.sock:/var/run/docker.sock \
  containrrr/watchtower --interval 3600 --cleanup om-upstream

echo "upstream UI: http://localhost:4173   upstream API: http://localhost:8000"
