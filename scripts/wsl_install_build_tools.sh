#!/usr/bin/env bash
set -euo pipefail

if ! command -v apt-get >/dev/null 2>&1; then
  echo "This script is intended for Ubuntu/Debian (WSL)." >&2
  exit 1
fi

sudo apt-get update
sudo apt-get install -y build-essential cmake ninja-build

echo "Installed: build-essential, cmake, ninja-build"

