#!/usr/bin/env bash
# Later patches edit context introduced by earlier ones. Check the series
# backwards on a disposable copy so a repeated build can recognize them.
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
src="$(cd -- "${1:?Pass the gekko-recomp source directory}" && pwd)"
series=("$root"/patches/[0-9][0-9][0-9][0-9]-*.patch)
scratch="$(mktemp -d)"
trap 'rm -rf -- "$scratch"' EXIT

while IFS= read -r path; do
    [[ -e "$src/$path" ]] || continue
    mkdir -p -- "$scratch/${path%/*}"
    cp -- "$src/$path" "$scratch/$path"
done < <(awk '/^\+\+\+ b\// { print substr($2,3) }' "${series[@]}" | sort -u)

count=${#series[@]}
while (( count > 0 )); do
    if git -C "$scratch" apply --reverse --check "${series[count-1]}" 2>/dev/null; then
        break
    fi
    (( --count )) || break
done
for ((i=count-1; i>=0; --i)); do
    git -C "$scratch" apply --reverse "${series[i]}" || {
        printf 'Cannot verify the patch series at %s. The source was left unchanged.\n' "${series[i]##*/}" >&2
        exit 1
    }
done
# Validate the entire series before modifying any real source file.
for patch in "${series[@]}"; do git -C "$scratch" apply "$patch"; done
for patch in "${series[@]:count}"; do git -C "$src" apply "$patch"; done
printf 'Verified %d patches (%d already applied).\n' "${#series[@]}" "$count"
