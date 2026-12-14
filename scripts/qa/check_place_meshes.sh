#!/usr/bin/env bash
# Inspect a saved local RBXL. Default: city/SamaraCity.rbxl. Does not start Studio.
set -euo pipefail
repo="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
if (( $# > 1 )); then
    echo 'Usage: bash scripts/qa/check_place_meshes.sh [path/to/place.rbxl]' >&2
    exit 2
fi
place="${1:-$repo/city/SamaraCity.rbxl}"
before="$(shasum -a 256 "$place")"
echo "$before"
cargo run --quiet --locked --manifest-path "$repo/scripts/qa/place_meshes/Cargo.toml" \
    --target-dir "$repo/build/place-mesh-audit" -- "$place"
if [[ "$(shasum -a 256 "$place")" != "$before" ]]; then
    echo 'The place changed during the audit. Rerun after the save finishes.' >&2
    exit 2
fi
