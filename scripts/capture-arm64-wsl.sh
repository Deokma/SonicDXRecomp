#!/usr/bin/env bash
# Local display test on x86-64 WSL. This is not a loader for the handheld.
set -euo pipefail

if (( $# < 2 )); then
    echo "Usage: $0 DISC.rvz NEW_OUTPUT_DIR [frontend options]" >&2
    exit 2
fi
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
disc="$1"; output="$2"; shift 2
cache_root="${XDG_CACHE_HOME:-$HOME/.cache}"
sdl="${SONIC_OFFSCREEN_SDL:-$cache_root/sonic-sdl2-offscreen/build}"
sdl_aux="$sdl/../auxroot/usr/lib/aarch64-linux-gnu"
jammy="${SONIC_GRAPHICS_ROOT:-$cache_root/sonic-arm64-jammy/sysroot}"
mesa="${SONIC_MESA_ROOT:-$cache_root/sonic-arm64-mesa/root}"
toolchain="${SONIC_QEMU_SYSROOT:-/usr/aarch64-linux-gnu}"
dolphin="${SONIC_DOLPHIN_GC:-$HOME/sonic-dx-toolchain/dolphin-pinned/Data/Sys/GC}"
binary="${SONIC_BIN:-$root/build/arm64/sonic-dx-lle-vtime}"
drivers="$mesa/usr/lib/aarch64-linux-gnu/dri"
vendor="$jammy/usr/share/glvnd/egl_vendor.d/50_mesa.json"

for f in "$disc" "$binary" "$sdl/libSDL2-2.0.so.0" "$drivers/swrast_dri.so" "$vendor" \
         "$dolphin/dsp_rom.bin" "$dolphin/dsp_coef.bin" "$dolphin/font_western.bin" "$dolphin/font_japanese.bin"; do
    [[ -f "$f" ]] || { printf 'Missing: %s\n' "$f" >&2; exit 2; }
done
# Only copy an explicitly selected previous run. Never write into a source tree.
case "${SONIC_DSP:-lle}" in
    ax) unset GCRT_DSP_LLE ;;
    lle) export GCRT_DSP_LLE="$dolphin" ;;
    *) printf 'SONIC_DSP must be ax or lle.\n' >&2; exit 2 ;;
esac
seed=""
if [[ -n "${SONIC_SEED_CACHE:-}" ]]; then
    [[ -d "$SONIC_SEED_CACHE" && "${SONIC_SEED_CACHE%/}" == */cache ]] ||
        { printf 'SONIC_SEED_CACHE must point to a previous run’s cache directory.\n' >&2; exit 2; }
    seed="$(cd -- "$SONIC_SEED_CACHE" && pwd -P)"
    output_path="$(realpath -m -- "$output")"
    case "$output_path/" in "$seed/"*)
        printf 'Output must not be inside the seed cache.\n' >&2; exit 2;;
    esac
    links="$(find "$seed" -type l -print -quit)"
    [[ -z "$links" ]] || { printf 'Seed cache must not contain symbolic links.\n' >&2; exit 2; }
fi
save_seed=""
if [[ -n "${SONIC_SEED_SAVES:-}" ]]; then
    [[ -d "$SONIC_SEED_SAVES" && "${SONIC_SEED_SAVES%/}" == */saves ]] ||
        { printf 'SONIC_SEED_SAVES must point to a previous saves directory.\n' >&2; exit 2; }
    save_seed="$(cd -- "$SONIC_SEED_SAVES" && pwd -P)"
    case "$(realpath -m -- "$output")/" in "$save_seed/"*)
        printf 'Output must not be inside the source saves.\n' >&2; exit 2;;
    esac
    links="$(find "$save_seed" ! -type f ! -type d -print -quit)"
    [[ -z "$links" ]] || { printf 'Only regular save files are supported.\n' >&2; exit 2; }
fi
mkdir -- "$output"
mkdir -- "$output"/{saves,cache,frames}
if [[ -n "$seed" ]]; then
    cp -R -- "$seed/." "$output/cache/"
fi
if [[ -n "$save_seed" ]]; then
    cp -R -- "$save_seed/." "$output/saves/"
fi

unset DISPLAY WAYLAND_DISPLAY
export SDL_VIDEODRIVER=offscreen SDL_AUDIODRIVER=dummy EGL_PLATFORM=surfaceless SDL_EGL_PLATFORM=0x31DD
export LIBGL_ALWAYS_SOFTWARE=1 GALLIUM_DRIVER=llvmpipe LP_NUM_THREADS=2
export __EGL_VENDOR_LIBRARY_FILENAMES="$vendor" LIBGL_DRIVERS_PATH="$drivers"
export GCRT_IPL_FONTS="$dolphin"
if [[ "${SONIC_CLOCK:-virtual}" == virtual ]]; then
    export GCRT_VIRTUAL_TIME=1
else
    unset GCRT_VIRTUAL_TIME
fi
l=usr/lib/aarch64-linux-gnu
libpath="$toolchain/lib:$sdl:$sdl_aux:$jammy/$l:$jammy/$l/pulseaudio:$mesa/$l:$jammy/lib/aarch64-linux-gnu:$mesa/lib/aarch64-linux-gnu"
timeout -k 6s "${SONIC_TIMEOUT:-130s}" qemu-aarch64 -L "$toolchain" -E "LD_LIBRARY_PATH=$libpath" \
    "$binary" "$disc" "$output/saves" "$output/cache" --windowed --seconds 4 \
    --capture "$output/frames" --capture-every 6 "$@" 2>&1 | tee "$output/run.log"
