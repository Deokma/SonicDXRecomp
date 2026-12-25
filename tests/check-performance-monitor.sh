#!/usr/bin/env bash
# Offline monitor regression: no game, no hardware writes, no external resources.
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/.." && pwd)
GAMEDIR=$(mktemp -d)
trap 'rm -f -- "$GAMEDIR/stats.csv" "$GAMEDIR/stats.previous.csv" "$GAMEDIR/trace"; rmdir "$GAMEDIR"' EXIT
export GAMEDIR
source "$root/packaging/muos/sonicdx/diagnostics.sh"
export GCRT_TRACE_GUEST_THREADS=1
set +e
SONIC_DIAGNOSTICS_TRACE=0 sonic_debug_run bash -c 'printf "%s\n" "${GCRT_TRACE_GUEST_THREADS:-unset}" > "$GAMEDIR/trace"; sleep 0.2; exit 7'
status=$?
set -e
[[ "$status" == 7 && "$(cat "$GAMEDIR/trace")" == unset ]]
grep -q '^utc,uptime_s,pid,cpu_ticks,cpu_pct_one_core,' "$GAMEDIR/stats.csv"
SONIC_DIAGNOSTICS_TRACE=1 sonic_debug_run bash -c 'printf "%s\n" "${GCRT_TRACE_GUEST_THREADS:-unset}" > "$GAMEDIR/trace"; sleep 0.2'
[[ "$(cat "$GAMEDIR/trace")" == 1 && -f "$GAMEDIR/stats.previous.csv" ]]
printf 'performance monitor: status, stats, rotation and trace separation PASS\n'
