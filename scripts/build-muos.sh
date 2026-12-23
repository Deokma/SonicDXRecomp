#!/usr/bin/env bash
# Build an RG40XX H test binary against an older glibc rather than the WSL host libc.
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
sdk="${SONIC_MUOS_SDK:-$HOME/.cache/sonic-muos-sdk}"
gfx="${SONIC_GRAPHICS_ROOT:-$HOME/.cache/sonic-arm64-jammy/sysroot}"
tools="${SONIC_TOOLCHAIN_DIR:-$HOME/sonic-dx-toolchain}"
src="${GEKKO_RECOMP_DIR:-$tools/src-lle}"
dolphin="${SONIC_DOLPHIN_SOURCE:-$tools/dolphin-pinned}"
build="${SONIC_BUILD_DIR:-$HOME/.cache/sonic-muos-release}"
lib="$gfx/usr/lib/aarch64-linux-gnu"
for f in "$sdk/root/usr/bin/aarch64-linux-gnu-g++-11" "$src/CMakeLists.txt" \
         "$gfx/usr/include/GLES3/gl31.h" "$dolphin/COPYING" "$lib/libSDL2.so"; do
    [[ -e "$f" ]] || { printf 'Missing SDK input: %s\n' "$f" >&2; exit 2; }
done
export LD_LIBRARY_PATH="$sdk/hostlib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
cmake -S "$root" -B "$build" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_SYSTEM_NAME=Linux -DCMAKE_SYSTEM_PROCESSOR=aarch64 \
    -DCMAKE_C_COMPILER="$sdk/root/usr/bin/aarch64-linux-gnu-gcc-11" \
    -DCMAKE_CXX_COMPILER="$sdk/root/usr/bin/aarch64-linux-gnu-g++-11" \
    -DCMAKE_ASM_COMPILER="$sdk/root/usr/bin/aarch64-linux-gnu-gcc-11" \
    -DCMAKE_SYSROOT="$sdk/root" -DCMAKE_SKIP_RPATH=ON \
    -DCMAKE_C_FLAGS="-mcpu=cortex-a53 -I$gfx/usr/include/aarch64-linux-gnu" \
    -DCMAKE_CXX_FLAGS="-mcpu=cortex-a53 -I$gfx/usr/include/aarch64-linux-gnu" \
    -DSDL2_INCLUDE_DIR="$gfx/usr/include/SDL2" -DSDL2_LIBRARY="$lib/libSDL2.so" \
    -DCMAKE_INCLUDE_PATH="$gfx/usr/include;$gfx/usr/include/aarch64-linux-gnu" -DCMAKE_LIBRARY_PATH="$lib" \
    -DCMAKE_EXE_LINKER_FLAGS="-static-libstdc++ -static-libgcc -Wl,-rpath-link,$lib -Wl,-rpath-link,$lib/pulseaudio -Wl,-rpath-link,$gfx/lib/aarch64-linux-gnu" \
    -DGEKKO_RECOMP_DIR="$src" -DGC_DSP_LLE=ON -DDOLPHIN_DIR="$dolphin" \
    -DCMAKE_PREFIX_PATH="$tools/fmt-prefix" "$@"
cmake --build "$build" --target sonic-dx --parallel "${SONIC_JOBS:-4}"
printf 'Binary: %s\n' "$build/sonic-dx"
