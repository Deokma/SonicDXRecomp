#!/usr/bin/env bash
# Fake PortMaster and fake executable; no game data or device execution.
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/.." && pwd)
work=$(mktemp -d)
# The private workspace contains only files created by this synthetic test.
cleanup(){
  case "$work" in /tmp/*) rm -rf -- "$work";; *) printf '%s\n' "unexpected temp path; not removing: $work" >&2;; esac
}
trap cleanup EXIT
mkdir -p "$work/sonicdx/data" "$work/sonicdx/gc-system" "$work/PortMaster" "$work/bin"
cp -- "$root/packaging/muos/Sonic Adventure DX.sh" "$work/launcher.sh"
cp -- "$root/packaging/muos/sonicdx/diagnostics.sh" "$work/sonicdx/diagnostics.sh"
: > "$work/sonicdx/data/GXSE8P.rvz"
for f in dsp_rom.bin dsp_coef.bin font_western.bin font_japanese.bin; do : > "$work/sonicdx/gc-system/$f"; done
cat > "$work/bin/uname" <<'EOF'
#!/bin/bash
if [[ "$1" == -m ]]; then printf '%s\n' aarch64; else /usr/bin/uname "$@"; fi
EOF
cat > "$work/PortMaster/control.txt" <<'EOF'
get_controls(){ :; }
EOF
cat > "$work/sonicdx/sonic-dx.aarch64" <<'EOF'
#!/bin/bash
printf '%s\n' "${GCRT_RENDER_DIVISOR:-native}" "$2" "$3" > "$GAMEDIR_TEST/observed"
EOF
chmod +x "$work/bin/uname" "$work/sonicdx/sonic-dx.aarch64"
export PATH="$work/bin:$PATH" GAMEDIR_TEST="$work/sonicdx"
SONIC_LOW_POWER=0 SONIC_PERF=0 bash "$work/launcher.sh"
mapfile -t args < "$GAMEDIR_TEST/observed"
[[ "${args[0]}" == native && "${args[1]}" == "$GAMEDIR_TEST/saves" && "${args[2]}" == "$GAMEDIR_TEST/shader-cache" ]]
SONIC_LOW_POWER=1 SONIC_PERF=0 bash "$work/launcher.sh"
mapfile -t args < "$GAMEDIR_TEST/observed"
[[ "${args[0]}" == 2 && "${args[1]}" == "$GAMEDIR_TEST/saves" && "${args[2]}" == "$GAMEDIR_TEST/shader-cache-low-power" ]]
: > "$GAMEDIR_TEST/conf/low-power"
SONIC_PERF=1 bash "$work/launcher.sh"
mapfile -t args < "$GAMEDIR_TEST/observed"
[[ "${args[0]}" == 2 && "${args[2]}" == "$GAMEDIR_TEST/shader-cache-low-power" ]]
printf 'launcher profiles: native default, low-power, shared saves, separate shader cache PASS\n'
