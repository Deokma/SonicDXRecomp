#!/usr/bin/env bash
set -euo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
upstream="${GEKKO_RECOMP_DIR:?Set GEKKO_RECOMP_DIR to the local gekko-recomp checkout}"
sysroot="${SONIC_GRAPHICS_ROOT:?Set SONIC_GRAPHICS_ROOT to the ARM64 SDL2/EGL/GLES sysroot}"
build="${SONIC_BUILD_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/sonic-dx-frontend}"
multi="$sysroot/usr/include/aarch64-linux-gnu"
lib="$sysroot/usr/lib/aarch64-linux-gnu"

for item in "$upstream/CMakeLists.txt" "$sysroot/usr/include/SDL2/SDL.h" "$lib/libSDL2.so" "$lib/libEGL.so" "$lib/libGLESv2.so"; do
    [[ -e "$item" ]] || { printf 'Missing: %s\n' "$item" >&2; exit 2; }
done
cmake -S "$root" -B "$build" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_SYSTEM_NAME=Linux -DCMAKE_SYSTEM_PROCESSOR=aarch64 \
    -DCMAKE_C_COMPILER=aarch64-linux-gnu-gcc -DCMAKE_CXX_COMPILER=aarch64-linux-gnu-g++ \
    -DCMAKE_ASM_COMPILER=aarch64-linux-gnu-gcc -DCMAKE_SKIP_RPATH=ON \
    -DCMAKE_C_FLAGS="-mcpu=cortex-a53 -I$multi" \
    -DCMAKE_CXX_FLAGS="-mcpu=cortex-a53 -I$multi" -DCMAKE_ASM_FLAGS="-mcpu=cortex-a53" \
    -DSDL2_INCLUDE_DIR="$sysroot/usr/include/SDL2" -DSDL2_LIBRARY="$lib/libSDL2.so" \
    -DCMAKE_INCLUDE_PATH="$sysroot/usr/include;$multi" -DCMAKE_LIBRARY_PATH="$lib" \
    -DCMAKE_EXE_LINKER_FLAGS="-Wl,-rpath-link,$lib -Wl,-rpath-link,$lib/pulseaudio -Wl,-rpath-link,$sysroot/lib/aarch64-linux-gnu" \
    -DGEKKO_RECOMP_DIR="$upstream" "$@"
cmake --build "$build" --target sonic-dx --parallel "${SONIC_JOBS:-4}"
readelf -h "$build/sonic-dx" | grep -E 'Class:|Machine:'
readelf -d "$build/sonic-dx" | grep -E 'NEEDED|RPATH|RUNPATH'
printf 'Binary: %s\n' "$build/sonic-dx"
