#!/usr/bin/env bash
set -euo pipefail

# Pass any extra args to docker compose down (e.g., -v)
docker compose down "$@"

