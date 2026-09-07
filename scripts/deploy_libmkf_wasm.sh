#!/usr/bin/env bash
#
# Install a freshly built libMKF wasm into the dev frontend, refusing to install
# an artifact that looks broken.
#
# Why the gate exists: a previous deploy replaced a working 34 MB artifact with a
# local build that had almost no embind surface, the app silently lost most of its
# engine, and the only way back was a hand-kept .pre-corepieceui copy. Byte size
# alone did not catch it and neither does the raw wasm export count -- an embind
# build legitimately exports only a handful of raw functions (the live artifact
# exports 7) while its real API lives in embind name strings inside the binary.
# So the gate measures the embind names.
#
# Run inside WSL (the build lives there):
#   wsl -d Ubuntu -- bash /mnt/c/Users/gpitel/workspace/openmagnetics/scripts/deploy_libmkf_wasm.sh --dry-run
#
set -euo pipefail

OM_ROOT="${OM_ROOT:-/mnt/c/Users/gpitel/workspace/openmagnetics}"
BUILD_DIR="${BUILD_DIR:-$HOME/wlm-build}"

# The ONLY directory the dev server actually serves libMKF from.
#
# Measured, not assumed: WebFrontend/vite.config.js registers viteStaticCopy
# { src: 'src/assets/js/libMKF.wasm.*', dest: 'wasm' }, main.js fetches
# ${BASE_URL}wasm/libMKF.wasm.js, and a network capture of the running app shows
# /wasm/libMKF.wasm.wasm returning exactly the bytes of the file below.
# WebFrontend/public/libMKF.wasm.* is NOT served -- requesting /libMKF.wasm.wasm
# returns the SPA index.html fallback -- so writing there deploys nothing.
LIVE_DIR="$OM_ROOT/WebFrontend/src/assets/js"

# Vendored copies. Nothing was observed fetching these, but they are kept in step
# with --all so a later code path cannot pick up a stale engine.
VENDORED_DIRS=(
    "$OM_ROOT/MagneticBuilderApp/src/assets/js"
    "$OM_ROOT/WebFrontend/MagneticBuilder/src/assets/js"
)

DRY_RUN=0
FORCE=0
SYNC_ALL=0
SIZE_FLOOR_PCT="${SIZE_FLOOR_PCT:-90}"

usage() {
    sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'
    cat <<'EOF'

Options:
  --build-dir DIR   where libMKF.wasm.{js,wasm} were built (default ~/wlm-build)
  --dry-run         measure and run the gate, install nothing
  --all             also refresh the vendored copies, not just the served one
  --force           install even if the gate fails (records the override)
  --floor PCT       minimum candidate size as a % of the incumbent (default 90)
  -h, --help
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --build-dir) BUILD_DIR="$2"; shift 2 ;;
        --dry-run)   DRY_RUN=1; shift ;;
        --all)       SYNC_ALL=1; shift ;;
        --force)     FORCE=1; shift ;;
        --floor)     SIZE_FLOOR_PCT="$2"; shift 2 ;;
        -h|--help)   usage; exit 0 ;;
        *) echo "unknown argument: $1" >&2; usage >&2; exit 2 ;;
    esac
done

SRC_JS="$BUILD_DIR/libMKF.wasm.js"
SRC_WASM="$BUILD_DIR/libMKF.wasm.wasm"
LIVE_JS="$LIVE_DIR/libMKF.wasm.js"
LIVE_WASM="$LIVE_DIR/libMKF.wasm.wasm"

for f in "$SRC_JS" "$SRC_WASM"; do
    [ -f "$f" ] || { echo "FAIL: build artifact missing: $f" >&2; exit 1; }
done
[ -f "$LIVE_WASM" ] || { echo "FAIL: no incumbent at $LIVE_WASM -- nothing to compare against" >&2; exit 1; }

# --- measurements -----------------------------------------------------------
# embind registers each exported name as a plain string in the wasm data section,
# so counting those names measures the API surface the browser will actually see.
#
# Two traps, both hit while calibrating this against the live artifact:
#   * `grep -c '^simulate_'` returns 0 even on the known-good build -- the embind
#     names are not line-anchored the way the old build notes assumed, so that
#     criterion silently failed everything. Count unanchored instead.
#   * never use `grep -q` in these pipelines: it exits on first match, SIGPIPEs
#     `strings`, and with `set -o pipefail` the whole measurement reports failure.
#     Every helper below therefore counts and ends with `|| true`.
count_embind()   { strings -a "$1" | grep -cE '^(calculate_|get_|process_|wind|simulate|check_)' || true; }
count_calculate() { strings -a "$1" | grep -c '^calculate_' || true; }
# UI-family capability. The marker is the mangled RTTI name of
# OpenMagnetics::CorePieceUi (`N13OpenMagnetics11CorePieceUiE`), so this must be a
# SUBSTRING match -- the bare class name never appears on a line of its own.
# Verified to discriminate: present in the UI-capable build, absent from
# libMKF.wasm.wasm.pre-corepieceui.
count_ui()       { strings -a "$1" | grep -c 'CorePieceUi' || true; }
bytes()          { stat -c%s "$1"; }
yesno()          { [ "$1" -gt 0 ] && echo yes || echo no; }

CAND_BYTES=$(bytes "$SRC_WASM");         LIVE_BYTES=$(bytes "$LIVE_WASM")
CAND_EMB=$(count_embind "$SRC_WASM");    LIVE_EMB=$(count_embind "$LIVE_WASM")
CAND_CALC=$(count_calculate "$SRC_WASM"); LIVE_CALC=$(count_calculate "$LIVE_WASM")
CAND_UI_N=$(count_ui "$SRC_WASM");       LIVE_UI_N=$(count_ui "$LIVE_WASM")
CAND_JS_BYTES=$(bytes "$SRC_JS");        LIVE_JS_BYTES=$(bytes "$LIVE_JS" 2>/dev/null || echo 0)

printf '%-24s %14s %14s\n' "metric" "candidate" "incumbent"
printf '%-24s %14s %14s\n' "wasm bytes"       "$CAND_BYTES"    "$LIVE_BYTES"
printf '%-24s %14s %14s\n' "js bytes"         "$CAND_JS_BYTES" "$LIVE_JS_BYTES"
printf '%-24s %14s %14s\n' "embind names"     "$CAND_EMB"      "$LIVE_EMB"
printf '%-24s %14s %14s\n' "calculate_ names" "$CAND_CALC"     "$LIVE_CALC"
printf '%-24s %14s %14s\n' "CorePieceUi refs" "$CAND_UI_N ($(yesno "$CAND_UI_N"))" \
                                              "$LIVE_UI_N ($(yesno "$LIVE_UI_N"))"
echo

# --- the gate ---------------------------------------------------------------
FAILURES=()
MIN_BYTES=$(( LIVE_BYTES * SIZE_FLOOR_PCT / 100 ))
[ "$CAND_BYTES" -ge "$MIN_BYTES" ] \
    || FAILURES+=("wasm is $CAND_BYTES bytes, under the ${SIZE_FLOOR_PCT}% floor of $MIN_BYTES")
[ "$CAND_EMB" -ge "$LIVE_EMB" ] \
    || FAILURES+=("embind names regressed: $CAND_EMB < $LIVE_EMB")
[ "$CAND_CALC" -ge "$LIVE_CALC" ] \
    || FAILURES+=("calculate_ names regressed: $CAND_CALC < $LIVE_CALC")
[ "$CAND_JS_BYTES" -ge 50000 ] \
    || FAILURES+=("loader js is only $CAND_JS_BYTES bytes -- too small to be a real emscripten module")
# A rebuild whose purpose is UI-family support must not silently ship without it,
# and must never regress a UI-capable incumbent back to a build that lacks it.
if [ "$CAND_UI_N" -eq 0 ]; then
    FAILURES+=("candidate has no CorePieceUi symbol -- no UI core family support")
fi
# Production wasm has no dynamic linking; a MAIN_MODULE/side-module build is the
# signature of the -fPIC wrong turn documented in the build notes.
if grep -q 'loadDynamicLibrary\|loadDylibs' "$SRC_JS"; then
    FAILURES+=("loader js references dynamic library loading -- built as a side module, not static")
fi

if [ ${#FAILURES[@]} -gt 0 ]; then
    echo "GATE FAILED:"
    for f in "${FAILURES[@]}"; do echo "  - $f"; done
    if [ "$FORCE" -ne 1 ]; then
        echo
        echo "Refusing to install. Re-run with --force only if you are certain." >&2
        exit 1
    fi
    echo "  (--force given: installing anyway)"
else
    echo "GATE PASSED"
fi

[ "$DRY_RUN" -eq 1 ] && { echo "--dry-run: nothing installed."; exit 0; }

# --- backup + install -------------------------------------------------------
STAMP=$(date +%Y%m%d-%H%M%S)
install_pair() {
    local dir="$1"
    [ -d "$dir" ] || { echo "  skip (absent): $dir"; return; }
    for name in libMKF.wasm.js libMKF.wasm.wasm; do
        if [ -f "$dir/$name" ]; then
            cp -p "$dir/$name" "$dir/$name.bak-$STAMP"
            echo "  backed up $dir/$name -> $name.bak-$STAMP ($(bytes "$dir/$name") bytes)"
        fi
    done
    cp "$SRC_JS"   "$dir/libMKF.wasm.js"
    cp "$SRC_WASM" "$dir/libMKF.wasm.wasm"
    echo "  installed into $dir"
}

echo "installing (stamp $STAMP):"
install_pair "$LIVE_DIR"
if [ "$SYNC_ALL" -eq 1 ]; then
    for d in "${VENDORED_DIRS[@]}"; do install_pair "$d"; done
fi

cat <<EOF

Done. Two follow-ups that are easy to forget:

  1. The wasm URL is cache-busted by STORE_VERSION_DATE in
     WebFrontend/src/stores/storeVersioning.js, NOT by file mtime. Browsers that
     already fetched ?v=<current> will keep serving the OLD wasm from cache.
     Bump that constant when the engine changes.

  2. docker restart om-dev-vite

Rollback: cp <file>.bak-$STAMP back over the installed name.
EOF
