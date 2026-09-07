#!/usr/bin/env bash
# Sync each OpenMagnetics component fork with its upstream (the original
# OpenMagnetics repos). Each component dir (MAS, WebBackend, ...) is its own
# git repo with origin=github.com/gpitel/<x> and upstream=github.com/OpenMagnetics/<x>.
#
# Safe by design: FAST-FORWARD ONLY. It never discards your local commits and
# never overwrites uncommitted changes -- any repo that can't be cleanly
# fast-forwarded is skipped with a note explaining why.
#
# Usage:
#   bash scripts/sync_forks.sh            # fetch + fast-forward where safe
#   bash scripts/sync_forks.sh --check    # report ahead/behind only, no changes
#
# After syncing the docker-used components (*), rebuild to pick up dependency
# and Dockerfile changes:   bash scripts/rebuild_web.sh
#
# NOTE: the OpenMagnetics superproject (this top dir) is intentionally NOT
# synced here -- it has no 'upstream' remote, isn't a GitHub fork, and holds
# your customized docker-compose.yml. Sync it by hand if you want upstream glue.
set -uo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
ROOT="$(pwd)"

COMPONENTS=(MAS MKF MKFNet MVB PyMKF WebBackend WebFrontend WebSharedComponents MagneticBuilderApp Lab cci_coords)
# Components docker-compose builds from / bind-mounts (marked with * below):
DOCKER_USED=" WebBackend WebFrontend WebSharedComponents MagneticBuilderApp cci_coords "

CHECK_ONLY=0
[[ "${1:-}" == "--check" ]] && CHECK_ONLY=1

printf '%-22s %-6s %-7s %-6s %s\n' COMPONENT AHEAD BEHIND STATE RESULT
printf '%s\n' "----------------------------------------------------------------------------"

synced=0; uptodate=0; skipped=0
for c in "${COMPONENTS[@]}"; do
  d="$ROOT/$c"
  name="$c"; [[ "$DOCKER_USED" == *" $c "* ]] && name="$c*"

  if [[ ! -d "$d/.git" ]]; then
    printf '%-22s %s\n' "$name" "(not a git repo - skipped)"; skipped=$((skipped+1)); continue
  fi

  branch="$(git -C "$d" rev-parse --abbrev-ref HEAD 2>/dev/null)"

  if ! git -C "$d" fetch upstream --quiet 2>/dev/null; then
    printf '%-22s %s\n' "$name" "(fetch upstream failed - check network/access)"; skipped=$((skipped+1)); continue
  fi

  counts="$(git -C "$d" rev-list --left-right --count "${branch}...upstream/main" 2>/dev/null || true)"
  ahead="${counts%%[[:space:]]*}"; behind="${counts##*[[:space:]]}"
  if [[ -z "$counts" || -z "$ahead" || -z "$behind" ]]; then
    printf '%-22s %s\n' "$name" "(could not compare to upstream/main)"; skipped=$((skipped+1)); continue
  fi

  if [[ -n "$(git -C "$d" status --porcelain)" ]]; then state="DIRTY"; else state="clean"; fi

  if [[ "$CHECK_ONLY" == 1 ]]; then
    printf '%-22s %-6s %-7s %-6s\n' "$name" "$ahead" "$behind" "$state"; continue
  fi

  if [[ "$behind" == 0 ]]; then
    printf '%-22s %-6s %-7s %-6s %s\n' "$name" "$ahead" "$behind" "$state" "up to date"; uptodate=$((uptodate+1)); continue
  fi
  if [[ "$ahead" != 0 ]]; then
    printf '%-22s %-6s %-7s %-6s %s\n' "$name" "$ahead" "$behind" "$state" "SKIP: diverged (local commits) - 'git pull --rebase' by hand"; skipped=$((skipped+1)); continue
  fi
  if git -C "$d" merge --ff-only "upstream/main" >/dev/null 2>&1; then
    printf '%-22s %-6s %-7s %-6s %s\n' "$name" "$ahead" "$behind" "$state" "fast-forwarded to upstream/main"; synced=$((synced+1))
  else
    printf '%-22s %-6s %-7s %-6s %s\n' "$name" "$ahead" "$behind" "$state" "SKIP: uncommitted changes block ff - stash/commit then re-run"; skipped=$((skipped+1))
  fi
done

printf '%s\n' "----------------------------------------------------------------------------"
echo "* = used by docker-compose (build context / bind mount)"
if [[ "$CHECK_ONLY" == 1 ]]; then
  echo "Check only - no changes made. Run without --check to fast-forward."
else
  echo "fast-forwarded=$synced  up-to-date=$uptodate  skipped=$skipped"
  echo "Next: rebuild Docker to pick up dependency/Dockerfile changes ->  bash scripts/rebuild_web.sh"
fi
