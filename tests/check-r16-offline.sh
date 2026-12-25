#!/usr/bin/env bash
# Run only deterministic native synthetic regressions on an already patched source tree.
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/.." && pwd)
src=$(cd -- "${1:?Pass patched gekko-recomp directory}" && pwd)
work=$(mktemp -d)
cleanup(){
  # Remove only the specific temporary synthetic outputs owned by this test.
  for n in events drain aram profile rel.o rel rel.bin; do rm -f -- "$work/$n"; done
  rmdir "$work"
}
trap cleanup EXIT
cxx=${CXX:-g++}
rt=(-I"$src/runtime/include" -I"$src/third_party/starlet/include")
"$cxx" -std=c++20 -O2 -pthread "${rt[@]}" "$src/runtime/src/events.cpp" "$root/tests/event-timer-idle.cpp" -o "$work/events"
"$work/events"
"$cxx" -std=c++20 -O2 -pthread "${rt[@]}" "$src/runtime/src/events.cpp" "$root/tests/event-drain.cpp" -o "$work/drain"
"$work/drain"
"$cxx" -std=c++20 -O2 -Wall -Wextra -Werror -I"$src/runtime/src" "$root/tests/aram-dma-bulk.cpp" -o "$work/aram"
"$work/aram"
"$cxx" -std=c++20 -O2 -Wall -Wextra -Werror -I"$src/frontend/include" "$root/tests/render-profile.cpp" -o "$work/profile"
"$work/profile"
"$cxx" -std=c++20 -O2 -ffunction-sections -fdata-sections "${rt[@]}" -I"$src/backend/include" -I"$src/recompiler" -c "$src/backend/modules.cpp" -o "$work/rel.o"
"$cxx" -std=c++20 -O2 -Wl,--gc-sections -I"$src/backend/include" "$root/tests/rel-equivalence.cpp" "$work/rel.o" -o "$work/rel"
"$work/rel" > "$work/rel.bin"
actual=$(sha256sum "$work/rel.bin" | cut -d' ' -f1)
[[ "$actual" == 15e3f718f5d4c66842645f2879f8ff79e28b0428a3b0a5c525c23007443f5c1b ]]
printf 'REL hash and DOL byte equivalence: PASS\n'
bash "$root/tests/check-performance-monitor.sh"
printf 'R16 synthetic offline suite: PASS\n'
