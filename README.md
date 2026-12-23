# Sonic Adventure DX Recomp

Experimental native AArch64 port of the GameCube version of **Sonic Adventure DX: Director's Cut** for muOS / Anbernic RG40XX H.

**This is an early preview, not a finished game or an official PortMaster release.** You need your own USA revision 0 GameCube disc image (GXSE8P). No game ROM, game assets, BIOS, saves or recompiled game code are distributed here.

## Status

- R10 was tested on a physical RG40XX H running muOS: the game reached the title screen, the Chaos 0 battle and the hotel/pool area.
- R11 author preview changes the local adaptation credit to Deokma while retaining upstream credits. It builds successfully as an AArch64 ELF (glibc 2.35), but has not yet been tested on the handheld.
- Known issues: subtitles are missing and the pause menu is not visible in the hotel/pool area. Compatibility beyond the tested scenes, performance, audio and long-term stability are not established.
- The separate UI diagnostic build is experimental; it is not the standard release or a verified fix for these issues.

## Installation

1. Download the R11 author preview package, `sonicdx-muos-r11-author-preview.zip`, from [Releases](https://github.com/Deokma/SonicDXRecomp/releases).
2. Extract the archive on your SD card. For muOS Andromeda, place both scripts in ROMS/Ports and the sonicdx folder in ports/ at the card root. Colocated installation (the scripts and sonicdx folder alongside each other in the directory used by PortMaster) also works:

   ```text
   ports/
   ├── Sonic Adventure DX.sh
   ├── Sonic Adventure DX Debug.sh
   └── sonicdx/
       ├── sonic-dx.aarch64
       ├── data/
       │   └── GXSE8P.rvz  (your own disc image)
       ├── gc-system/
       └── licenses/
   ```

3. Supply your own GameCube disc image named `GXSE8P.rvz` in `sonicdx/data/`. Alternatively use `GXSE8P.iso` or `GXSE8P.gcm`; keep only one image there. Other regions/revisions are unsupported.
4. Launch Sonic Adventure DX from the muOS Ports catalogue. The first launch compiles code locally from your own disc and creates a cache. Scene transitions may initially take longer.
5. Preserve `sonicdx/saves/` when updating. Back up your saves before trying experimental builds.

The package includes the pinned free Dolphin DSP and font replacements; a GameCube BIOS is not needed. Dolphin and RetroArch do not run as standalone applications on the handheld. The runtime translates PPC guest code to native ARM64 and implements console services; it is not a source-level remake of the original game.

### Controls and diagnostics

- Left stick: movement. Bottom face button: GameCube A / jump; press it again in the air to attack. Left face button: GameCube B. Start: pause (known rendering issue in the hotel/pool).
- The experimental AX audio model is enabled by default. To try the slower DSP interpreter, create an empty file `sonicdx/conf/use-lle`; remove it to revert.
- The launcher writes `sonicdx/log.txt`, preserving the previous log as `log.previous.txt`. The Debug launcher adds guest thread traces and `stats.csv` (CPU use, memory, temperature and CPU frequency). Debug logging has overhead.

For reports, include firmware version, hardware model, release version, the scene and steps to reproduce, and a reviewed log with any private information removed. Do not attach a disc image or copyrighted game files.

## Building

This repository contains the adaptation, patch series and build scripts. The runtime is pinned to [gekko-recomp d9e63cca2619129923ce924ae2c09bbf01cb3bf2](https://github.com/Producdevity/gekko-recomp/tree/d9e63cca2619129923ce924ae2c09bbf01cb3bf2), with recursive submodules.

For a native Linux AArch64 development build, install Git, CMake 3.20+, Ninja, C/C++ toolchain, SDL2, EGL and OpenGL ES 3.1 development libraries, and fmt. Use Bash:

```sh
bash scripts/build.sh
bash scripts/run.sh /path/to/your/GXSE8P.rvz --windowed
```

A cross-build for muOS requires a Linux ARM64 toolchain and compatible sysroot. The R11 preview uses Ubuntu 22.04 (Jammy) GCC 11, a Cortex-A53 target, SDL2/EGL/GLES development files, fmt 11.2.0, DSP LLE enabled, and Dolphin at commit `44f6a703cbf2c49cbb31264126afc28a0debd827`. The applied runtime patches are 0001–0019. The UI diagnostic patches are not part of this release.

```sh
git clone --recursive https://github.com/Producdevity/gekko-recomp.git upstream/gekko-recomp
git -C upstream/gekko-recomp checkout d9e63cca2619129923ce924ae2c09bbf01cb3bf2
git -C upstream/gekko-recomp submodule update --init --recursive
export GEKKO_RECOMP_DIR="$PWD/upstream/gekko-recomp"
bash scripts/apply-patches.sh "$GEKKO_RECOMP_DIR"
# Set SONIC_MUOS_SDK, SONIC_GRAPHICS_ROOT, SONIC_TOOLCHAIN_DIR,
# SONIC_DOLPHIN_SOURCE and SONIC_BUILD_DIR to your prepared directories.
bash scripts/build-muos.sh -DSONIC_DSP_IPO=ON -DSONIC_TESTS=ON
cmake --build "$SONIC_BUILD_DIR" --target test-sonic-tasks test-sacomp
# Run these tests on AArch64 (or configure CMAKE_CROSSCOMPILING_EMULATOR).
ctest --test-dir "$SONIC_BUILD_DIR" --output-on-failure
mkdir -p build/muos
python3 scripts/package-muos.py "$SONIC_BUILD_DIR/sonic-dx" \
    build/muos/sonicdx-muos-r11-author-preview.zip \
    --dolphin-source "$SONIC_DOLPHIN_SOURCE"
```

See the release's corresponding-source bundle for the exact patched runtime, dependency sources, build inputs and notices. No game files are required to compile the runtime or run the synthetic regression tests. QEMU is used only for ARM64 testing on a desktop computer.

## Credits and licensing

- RG40XX H adaptation: **Deokma**.
- Runtime: [Producdevity / gekko-recomp](https://github.com/Producdevity/gekko-recomp) (GPL-3.0).
- Graphics: [Producdevity / Starlet](https://github.com/Producdevity/starlet) (GPL-3.0).
- Overlay: [Producdevity / sbc-port-overlay](https://github.com/Producdevity/sbc-port-overlay) (MIT), with Spleen (BSD-2-Clause).
- DSP implementation and free system replacements: [Dolphin](https://github.com/dolphin-emu/dolphin), and its third-party contributors. See the pinned source and the bundled license/notice files.
- Other dependency notices are included with the corresponding source.

The adaptation and modifications are provided under [GNU GPL v3](LICENSE). Third-party components retain their own licenses and copyright notices. Sonic Adventure DX and related trademarks/artwork belong to their respective owners; this unofficial project is not affiliated with or endorsed by SEGA or Sonic Team.

## По-русски

Экспериментальный порт GameCube-версии Sonic Adventure DX для muOS на Anbernic RG40XX H. Скачай обычный R11 author preview из Releases, на muOS Andromeda положи оба .sh в ROMS/Ports, папку sonicdx — в ports/ в корне карты, и положи свой образ USA rev. 0 (GXSE8P) в `sonicdx/data/`. Запускай игру из Ports. R10 проверен на самой приставке до боя с Chaos 0 и отеля; R11 пока проверен только сборкой. Субтитры и меню паузы в районе бассейна остаются известными проблемами. Сохраняй папку saves при обновлениях.
