#!/usr/bin/env bash
set -euo pipefail

docker compose build backend frontend

# Start the backend before the worker to avoid the shared-image port race
# (both run openmagnetics-backend:dev; see up.sh for the full explanation).
docker compose up -d backend
docker compose up -d

docker compose ps
