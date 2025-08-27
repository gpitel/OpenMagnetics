#!/usr/bin/env bash
set -euo pipefail

docker compose build backend frontend
docker compose up

