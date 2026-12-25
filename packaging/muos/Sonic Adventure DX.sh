#!/bin/bash
# Manual muOS launcher, supporting colocated and split muOS Andromeda layouts.
set -o pipefail
HERE="$(cd -- "$(dirname -- "$0")" && pwd)" || exit 1
GAMEDIR=
for candidate in "$HERE/sonicdx" "$HERE/../../ports/sonicdx" "$HERE/../../Ports/sonicdx" "/mnt/mmc/ports/sonicdx" "/mnt/sdcard/ports/sonicdx"; do
    if [[ -d "$candidate" ]]; then GAMEDIR="$(cd -- "$candidate" && pwd)" || exit 2; break; fi
done
[[ -n "$GAMEDIR" ]] || { printf '%s\n' "Missing sonicdx port data next to launcher or under SD-card ports/." >&2; exit 2; }
cd -- "$GAMEDIR" || exit 2
# Preserve the previous run, including failed starts. No saves or caches are touched.
if [[ -f "$GAMEDIR/log.txt" ]]; then
    mv -f -- "$GAMEDIR/log.txt" "$GAMEDIR/log.previous.txt" || exit 2
fi
exec >"$GAMEDIR/log.txt" 2>&1
printf '[%s] Sonic Adventure DX start\n' "$(date -u +%FT%TZ)"
# Install the bundled portrait cover on first launch, without replacing custom artwork.
if [[ -f "$GAMEDIR/cover.png" ]]; then
    for catalog in "/run/muos/storage/info/catalogue/External - Ports" "/mnt/mmc/MUOS/info/catalogue/External - Ports" "/mnt/sdcard/MUOS/info/catalogue/External - Ports"; do
        [[ -d "$catalog/box" ]] || continue
        for type in box grid; do
            [[ -d "$catalog/$type" ]] || continue
            target="$catalog/$type/Sonic Adventure DX.png"
            if [[ ! -e "$target" ]]; then cp -n -- "$GAMEDIR/cover.png" "$target" || printf 'Artwork copy failed: %s\n' "$target"; fi
        done
        break
    done
fi
printf 'kernel: %s\n' "$(uname -smr)"
printf 'firmware: %s\n' "${CFW_NAME:-unknown}"
getconf GNU_LIBC_VERSION 2>/dev/null || true
df -Pk "$GAMEDIR" 2>/dev/null || true
fail() { printf '%s\n' "$*" >&2; exit 2; }

[[ "$(uname -m)" == aarch64 ]] || fail "This test port requires 64-bit ARM Linux."
BINARY="$GAMEDIR/sonic-dx.aarch64"
[[ -x "$BINARY" ]] || fail "Missing executable: $BINARY"
DISC=
for extension in rvz iso gcm; do
    candidate="$GAMEDIR/data/GXSE8P.$extension"
    [[ -f "$candidate" ]] || continue
    [[ -z "$DISC" ]] || fail "Keep only one GXSE8P.rvz, GXSE8P.iso or GXSE8P.gcm in sonicdx/data."
    DISC="$candidate"
done
[[ -n "$DISC" ]] || fail "Place your GameCube USA revision 0 disc image in sonicdx/data/GXSE8P.rvz (or .iso/.gcm)."

RESOURCES="$GAMEDIR/gc-system"
for name in dsp_rom.bin dsp_coef.bin font_western.bin font_japanese.bin; do
    [[ -f "$RESOURCES/$name" ]] || fail "Missing $name in sonicdx/gc-system. Use the replacements from the pinned Dolphin source."
done

controlfolder=
for candidate in "$HERE/../../MUOS/PortMaster" "$GAMEDIR/../../MUOS/PortMaster" "/mnt/mmc/MUOS/PortMaster" "/mnt/sdcard/MUOS/PortMaster" "/opt/system/Tools/PortMaster" "/opt/tools/PortMaster" "${XDG_DATA_HOME:-${HOME:-/tmp}/.local/share}/PortMaster" "$HERE/PortMaster" "/roms/ports/PortMaster"; do
    if [[ -r "$candidate/control.txt" ]]; then
        controlfolder="$candidate"
        break
    fi
done
[[ -n "$controlfolder" ]] || fail "PortMaster is needed for platform and controller setup."
unset SDL_VIDEODRIVER SDL_AUDIODRIVER
source "$controlfolder/control.txt" || fail "Could not load PortMaster control.txt."
if [[ -n "${CFW_NAME:-}" && -f "$controlfolder/mod_${CFW_NAME}.txt" ]]; then
    source "$controlfolder/mod_${CFW_NAME}.txt" || fail "Could not load PortMaster firmware setup."
fi

declare -F get_controls >/dev/null && get_controls
declare -F pm_finish >/dev/null && trap 'rc=$?; pm_finish; exit "$rc"' EXIT
[[ -z "${sdl_controllerconfig:-}" ]] || export SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig"
mkdir -p "$GAMEDIR"/{conf,saves,shader-cache} || fail "Cannot write to the port directory."
export XDG_DATA_HOME="$GAMEDIR/conf" XDG_CONFIG_HOME="$GAMEDIR/conf"
export GCRT_IPL_FONTS="$RESOURCES"
if [[ -f "$GAMEDIR/conf/use-lle" ]]; then
    export GCRT_DSP_LLE="$RESOURCES"
else
    unset GCRT_DSP_LLE
fi
unset GCRT_VIRTUAL_TIME
SHADER_CACHE="$GAMEDIR/shader-cache"
if [[ "${SONIC_LOW_POWER:-0}" == 1 || -f "$GAMEDIR/conf/low-power" ]]; then
    export GCRT_RENDER_DIVISOR=2
    SHADER_CACHE="$GAMEDIR/shader-cache-low-power"
    mkdir -p -- "$SHADER_CACHE" || fail "Cannot write low-power shader cache"
    printf '%s\n' 'Graphics: low-power (half-resolution EFB; native guest timing)'
else
    unset GCRT_RENDER_DIVISOR
fi
# Leave the firmware's GLES driver in place. Optional packaged libraries are port-specific.
if [[ -d "$GAMEDIR/libs.aarch64" ]]; then
    export LD_LIBRARY_PATH="$GAMEDIR/libs.aarch64${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
fi
# GPTOKEYB is PortMaster's command; no keyboard remapping is needed by the SDL app.
if [[ -n "${GPTOKEYB:-}" ]]; then
    # shellcheck disable=SC2086
    $GPTOKEYB "${BINARY##*/}" &
fi
declare -F pm_platform_helper >/dev/null && pm_platform_helper "$BINARY"
printf 'firmware after PortMaster: %s; DSP: %s; SDL controller mapping: %s\n' "${CFW_NAME:-unknown}" "$([[ -n "${GCRT_DSP_LLE:-}" ]] && echo LLE || echo AX)" "$([[ -n "${SDL_GAMECONTROLLERCONFIG:-}" ]] && echo supplied || echo default)"
printf 'disc: %s; bytes: %s\n' "${DISC##*/}" "$(stat -c %s -- "$DISC" 2>/dev/null || echo unknown)"
if [[ "${SONIC_DEBUG:-0}" == 1 || -f "$GAMEDIR/conf/debug" ]]; then
    source "$GAMEDIR/diagnostics.sh" || fail "Debug helper missing"
    SONIC_DIAGNOSTICS_TRACE=1 sonic_debug_run "$BINARY" "$DISC" "$GAMEDIR/saves" "$SHADER_CACHE"
    rc=$?
elif [[ "${SONIC_PERF:-0}" == 1 || -f "$GAMEDIR/conf/performance" ]]; then
    source "$GAMEDIR/diagnostics.sh" || fail "Performance helper missing"
    SONIC_DIAGNOSTICS_TRACE=0 sonic_debug_run "$BINARY" "$DISC" "$GAMEDIR/saves" "$SHADER_CACHE"
    rc=$?
else
    "$BINARY" "$DISC" "$GAMEDIR/saves" "$SHADER_CACHE"
    rc=$?
fi
printf '[%s] game exit status=%d\n' "$(date -u +%FT%TZ)" "$rc"
exit "$rc"
