#!/usr/bin/env python3
"""Build a manual muOS test ZIP; admit only a compatible, clean runtime ELF."""
import argparse
import hashlib
from pathlib import Path
import re
import subprocess
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[1]
# From PortMaster's RG40XX H / muOS device record. Deployment still needs real hardware testing.
GLIBC_MAX = (2, 38)
ALLOWED_LIBS = {
    "libc.so.6", "libm.so.6", "libdl.so.2", "libpthread.so.0",
    "librt.so.1", "ld-linux-aarch64.so.1",
    "libSDL2-2.0.so.0", "libEGL.so.1", "libGLESv2.so.2",
}
TEMPLATE = ROOT / "packaging" / "muos"
# Dolphin source commit 44f6a703cbf2c49cbb31264126afc28a0debd827.
# Verify the exact replacements, never include a BIOS or arbitrary ROM files.
REPLACEMENTS = {
    "Data/Sys/GC/dsp_rom.bin": "4ea1fea6c649bcf9f627007bc9403d5437896c681d3e089b083263a7646cd3ae",
    "Data/Sys/GC/dsp_coef.bin": "d7741279c2e8ec5c5fb318f8fbdd6de6bf583520d288e836a5383233a4238179",
    "Data/Sys/GC/font_western.bin": "4ad991be2b0aa305f09b90a79fc50f57833b30b008890b5ef1336cc3d9d0bae0",
    "Data/Sys/GC/font_japanese.bin": "38f9f59d505bc4e2d86b0196706195f33ad72b7fe9d029cf263072cde19d044f",
    "Data/Sys/GC/font-licenses.txt": "5cf813ce581cbd1e8dc7d024f7190754842900d66300488bca6f1531fc1be86e",
    "COPYING": "695114256e306a5e1ca407bc6e2a11877b112328dbe990253b52f59726e01b4b",
}


def replacements(source):
    result = {}
    if source:
        for path, digest in REPLACEMENTS.items():
            raw = (source / path).read_bytes()
            if hashlib.sha256(raw).hexdigest() != digest:
                raise ValueError(f"{path}: not the pinned Dolphin replacement/source notice")
            dest = "sonicdx/gc-system/" + Path(path).name
            result[dest] = raw
    return result


def readelf(binary, opt):
    return subprocess.check_output(
        ["readelf", "--wide", opt, str(binary)], text=True, errors="replace"
    )


def validate(binary):
    h = readelf(binary, "--file-header")
    if not re.search(r"Machine:\s+AArch64", h) or not re.search(r"Class:\s+ELF64", h):
        raise ValueError("expected an ELF64 AArch64 executable")
    prog = readelf(binary, "--program-headers")
    if "Requesting program interpreter: /lib/ld-linux-aarch64.so.1]" not in prog:
        raise ValueError("expected the standard AArch64 glibc loader")
    dyn = readelf(binary, "--dynamic")
    if "(RPATH)" in dyn or "(RUNPATH)" in dyn:
        raise ValueError("RPATH/RUNPATH is not allowed in a muOS test build")
    names = set(re.findall(r"\(NEEDED\).*?\[([^]]+)\]", dyn))
    ver = readelf(binary, "--version-info")
    if "GLIBC_PRIVATE" in ver:
        raise ValueError("binary requires a private glibc symbol")
    abi = [tuple(map(int, x.split("."))) for x in re.findall(r"\bGLIBC_([0-9.]+)", ver)]
    newest = max(abi, default=(0, 0))
    if newest > GLIBC_MAX:
        raise ValueError(f"requires glibc {'.'.join(map(str, newest))}; target is 2.38")
    extra = names - ALLOWED_LIBS
    if extra:
        raise ValueError("unexpected dependencies (link libstdc++/libgcc statically): " + ", ".join(sorted(extra)))
    return newest


def member(z, name, data, mode=0o644):
    item = zipfile.ZipInfo(name, (2026, 12, 21, 0, 0, 0))
    item.create_system = 3
    item.external_attr = (0o100000 | mode) << 16
    z.writestr(item, data, compress_type=zipfile.ZIP_DEFLATED)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("binary", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--dolphin-source", type=Path, help="optionally include exact free replacements")
    args = parser.parse_args()
    newest = validate(args.binary)
    resources = replacements(args.dolphin_source)
    with zipfile.ZipFile(args.output, mode="x") as archive:
        launch = "Sonic Adventure DX.sh"
        member(archive, launch, (TEMPLATE / launch).read_bytes(), 0o755)
        debug_launch = "Sonic Adventure DX Debug.sh"
        member(archive, debug_launch, (TEMPLATE / debug_launch).read_bytes(), 0o755)
        member(archive, "sonicdx/diagnostics.sh", (TEMPLATE / "sonicdx/diagnostics.sh").read_bytes(), 0o644)
        member(archive, "sonicdx/README.txt", (TEMPLATE / "sonicdx/README.txt").read_bytes())
        for name in ("cover.png", "cover-source.txt"):
            member(archive, "sonicdx/" + name, (TEMPLATE / "sonicdx" / name).read_bytes())
        for license_name in ("gekko-recomp-GPL-3.0.txt", "sbc-port-overlay-MIT.txt", "starlet.txt", "spleen-BSD-2-Clause.txt", "fmt-LICENSE.txt", "zstd-LICENSE.txt", "zstd-COPYING.txt", "dolphin-GPL-2.0-or-later.txt", "dolphin-MIT.txt", "dolphin-BSD-3-Clause.txt", "dolphin-CC0-1.0.txt"):
            member(archive, "sonicdx/licenses/" + license_name, (TEMPLATE / "sonicdx/licenses" / license_name).read_bytes())
        member(archive, "sonicdx/sonic-dx.aarch64", args.binary.read_bytes(), 0o755)
        member(archive, "sonicdx/data/PLACE_DISC_HERE.txt", b"Use your own GXSE8P.rvz, GXSE8P.iso or GXSE8P.gcm.\n")
        if resources:
            for dest, raw in sorted(resources.items()):
                member(archive, dest, raw)
        else:
            member(archive, "sonicdx/gc-system/PLACE_FILES_HERE.txt", b"Use the pinned Dolphin replacements listed in README.txt.\n")
    print(f"{args.output}: native AArch64, glibc {'.'.join(map(str, newest))}; hardware unverified")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.CalledProcessError) as err:
        print(f"Packaging refused: {err}", file=sys.stderr)
        sys.exit(2)
