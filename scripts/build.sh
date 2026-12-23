#!/usr/bin/env bash
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
upstream="$root/upstream/gekko-recomp"
pin=d9e63cca2619129923ce924ae2c09bbf01cb3bf2
if [[ ! -d "$upstream/.git" ]]; then
    git clone --no-checkout https://github.com/Producdevity/gekko-recomp "$upstream"
fi
if [[ "$(git -C "$upstream" rev-parse HEAD)" != "$pin" ]] ||
   [[ ! -f "$upstream/CMakeLists.txt" ]]; then
    git -C "$upstream" checkout --detach "$pin"
fi
git -C "$upstream" submodule update --init --recursive
bash "$root/scripts/apply-patches.sh" "$upstream"
build_dir="${SONIC_BUILD_DIR:-$root/build/arm64}"
cmake -S "$root" -B "$build_dir" -G Ninja -DCMAKE_BUILD_TYPE=Release "$@"
cmake --build "$build_dir" --target sonic-dx
file "$build_dir/sonic-dx"
readelf -h "$build_dir/sonic-dx"
