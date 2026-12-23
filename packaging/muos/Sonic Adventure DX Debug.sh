#!/bin/bash
# Alternate launcher for a single detailed diagnostic session.
HERE="$(cd -- "$(dirname -- "$0")" && pwd)" || exit 1
export SONIC_DEBUG=1
exec bash "$HERE/Sonic Adventure DX.sh" "$@"
