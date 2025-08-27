#!/usr/bin/env bash
set -euo pipefail

root_dir=$(cd "$(dirname "$0")/.." && pwd)
projects=(MAS MKF)

for proj in "${projects[@]}"; do
  src="$root_dir/$proj"
  bld="$src/build"
  if [ -d "$src" ]; then
    echo "==> Building $proj"
    cmake -S "$src" -B "$bld" -G Ninja
    cmake --build "$bld" -j
    if command -v ctest >/dev/null 2>&1; then
      echo "==> Running tests for $proj"
      ctest --test-dir "$bld" --output-on-failure || true
    fi
  else
    echo "Skipping $proj (directory not found)"
  fi
done

echo "C++ build(s) completed."

