#!/usr/bin/env bash
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
if (( $# < 1 )); then
    printf 'Usage: %s <GXSE8P.rvz> [frontend options]\n' "$0" >&2
    exit 2
fi
disc="$1"; shift
[[ -f "$disc" ]] || { printf 'Disc image not found: %s\n' "$disc" >&2; exit 2; }
binary="${SONIC_BIN:-$root/build/arm64/sonic-dx}"
[[ -x "$binary" ]] || { printf 'Build sonic-dx first: %s\n' "$binary" >&2; exit 2; }
data="${SONIC_DATA_DIR:-$root/local-data}"
mkdir -p -- "$data/saves" "$data/shader-cache"
exec "$binary" "$disc" "$data/saves" "$data/shader-cache" "$@"
