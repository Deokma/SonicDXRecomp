# Sonic Adventure DX Recomp

Experimental native AArch64 port of the GameCube version of **Sonic Adventure DX: Director's Cut** for muOS / Anbernic RG40XX H.

**This is an early preview, not a finished game or an official PortMaster release.** You need your own USA revision 0 GameCube disc image (GXSE8P). No game ROM, in-game assets, BIOS, saves or recompiled game code are distributed here. The package includes cover artwork.

## Status

- **R16 optimization preview** is now available and was reported working on a physical RG40XX H running muOS. Full-game compatibility, subtitle/pause-menu coverage, long sessions and controlled thermal improvements remain unverified.

- R10 was tested on a physical RG40XX H running muOS: the game reached the title screen, the Chaos 0 battle and the hotel/pool area.
- R11 author preview changes the local adaptation credit to Deokma while retaining upstream credits. It builds successfully as an AArch64 ELF (glibc 2.35), but has not yet been tested on the handheld.
- Earlier builds had missing subtitles and an invisible pause menu in the hotel/pool area. R14–R15 address the text projection defect; coverage in all scenes remains unverified.
- The separate UI diagnostic build is experimental; it is not the standard release or a verified fix for these issues.
- R12 UI-cache candidate corrects two reproduced GX texture-cache defects (explicit texture invalidation and same-frame TLUT reload). Renderer regression tests pass; visibility of Sonic subtitles and the hotel menu after the first stage is not yet verified on the handheld. Use a separate save copy for testing.

## Installation

1. Download the [R16 optimization preview ZIP](https://deokma.github.io/AnberHub/download/ports/sonicdx-muos-r16-optimized-preview.zip). The [corresponding source archive](https://deokma.github.io/AnberHub/download/ports/sonicdx-muos-r16-optimized-source.tar.gz) contains the exact patched runtime, build inputs and notices.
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

A cross-build for muOS requires a Linux ARM64 toolchain and compatible sysroot. The R11 preview uses Ubuntu 22.04 (Jammy) GCC 11, a Cortex-A53 target, SDL2/EGL/GLES development files, fmt 11.2.0, DSP LLE enabled, and Dolphin at commit `44f6a703cbf2c49cbb31264126afc28a0debd827`. R16 applies runtime patches 0001–0027 in order; the separate orthographic-culling diagnostic is not included.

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

### UI-cache regression tests (R12 candidate)

With the patched runtime, on a Linux development machine with GLES development headers:

```sh
cmake -S "$GEKKO_RECOMP_DIR/third_party/starlet" -B build/starlet-tests \
  -DSTARLET_GLES=ON -DSTARLET_TESTS=ON
cmake --build build/starlet-tests --target starlet_gx_gles_renderer_tests
build/starlet-tests/tests/gx/starlet_gx_gles_renderer_tests --texture-invalidation
build/starlet-tests/tests/gx/starlet_gx_gles_renderer_tests --tlut-reload
ctest --test-dir build/starlet-tests -R '^starlet_gx_gles_renderer$' --output-on-failure
```

Both targeted cases fail on the R11 renderer and pass with patch 0020. They cover explicit invalidation of an unchanged texture address/generation and a TLUT reload between compatible batched draws. The full recording-GLES suite and the GX core, texture and resident-copy tests pass. These tests verify dispatch and cache behavior, not actual pixels on the RG40XX H. On PC, the R12 ARM64 build loaded a copy of the save after Chaos 0, displayed the recap text, and entered the hotel pool area.

## Credits and licensing

- RG40XX H adaptation: **Deokma**.
- Runtime: [Producdevity / gekko-recomp](https://github.com/Producdevity/gekko-recomp) (GPL-3.0).
- Graphics: [Producdevity / Starlet](https://github.com/Producdevity/starlet) (GPL-3.0).
- Overlay: [Producdevity / sbc-port-overlay](https://github.com/Producdevity/sbc-port-overlay) (MIT), with Spleen (BSD-2-Clause).
- DSP implementation and free system replacements: [Dolphin](https://github.com/dolphin-emu/dolphin), and its third-party contributors. See the pinned source and the bundled license/notice files.
- Other dependency notices are included with the corresponding source.

The adaptation and modifications are provided under [GNU GPL v3](LICENSE). Third-party components retain their own licenses and copyright notices. Sonic Adventure DX and related trademarks/artwork belong to their respective owners; this unofficial project is not affiliated with or endorsed by SEGA or Sonic Team.

## По-русски

Экспериментальный порт GameCube-версии Sonic Adventure DX для muOS на Anbernic RG40XX H. Скачай [R16 optimization preview](https://deokma.github.io/AnberHub/download/ports/sonicdx-muos-r16-optimized-preview.zip), на muOS Andromeda положи оба .sh в ROMS/Ports, папку sonicdx — в ports/ в корне карты, и положи свой образ USA rev. 0 (GXSE8P) в `sonicdx/data/`. Запускай игру из Ports. R16 проверен пользователем на RG40XX H; полная проходимость, субтитры во всех сценах и снижение температуры ещё требуют отдельных испытаний. Сохраняй папку saves при обновлениях.

## R14 — near-plane text fix

A captured RG40XX H frame contained both dialogue glyph textures and their draw commands. Single-precision projection rounding placed the perspective text vertices just outside the GLES near plane. The correction snaps only positive-W vertices whose overshoot is at most 1e-6 relative to W. On replay, the dialogue text returned; all changed pixels were confined to the subtitle region. Source unit tests passed. Hardware confirmation of R14 is pending.

## R15 — cheaper text projection

Restores the pre-R14 vertex shader and corrects one-ULP nominal near=1 projection rounding at uniform upload. Hardware-captured GX replay produces the same frame hash as R14, and all four GX regression tests pass. Actual handheld FPS comparison is pending.

## R16 — optimization preview

The five source patches optimize host event wakeups, ARAM DMA, REL cache-key / DOL allocation and GLES streaming uploads. R15 subtitle projection fixes remain in the patch series. Default graphics stay native. Create `sonicdx/conf/low-power` for the optional half-resolution fast EFB profile; remove it to restore native resolution. Create `sonicdx/conf/performance` for lightweight CPU, memory and thermal logs without guest-thread traces. Separate shader caches do not affect saves. See [R16-OPTIMIZATION.md](R16-OPTIMIZATION.md) for controlled comparison instructions, synthetic results and current verification limits.
