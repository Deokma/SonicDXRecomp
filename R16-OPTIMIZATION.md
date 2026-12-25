# Sonic Adventure DX: R16 optimization preview

R15 is the reference for final integration. The cloud validation checkout is pinned gekko-recomp `d9e63cca2619129923ce924ae2c09bbf01cb3bf2` plus the 19 currently public port patches. The local R15 texture invalidation and near-plane fixes (0020–0022) must be retained; this document is not a replacement game or public release.

## Profiles

- Default: existing native 640×480 EFB, no change to gameplay timing, shading or input.
- Optional low power: create an empty `sonicdx/conf/low-power` or launch with `SONIC_LOW_POWER=1`. Uses the existing fast render path with `render_divisor=2` (320×240 internal EFB, quarter of the native target pixel area); output remains 640×480. Guest field rate, audio and input scheduling are unchanged. Readback-sensitive effects and thin text still require real-device validation. Remove the flag to return to native quality. Uses a separate `shader-cache-low-power` directory and the same saves; first run may compile shaders.
- Optional performance monitor: create `sonicdx/conf/performance` or launch with `SONIC_PERF=1`. `stats.csv` records the game process every 5 s without guest-thread tracing. Debug mode remains separate and takes precedence if both flags are set.

## Comparison protocol

Compare warmed shader caches in the same scene from equivalent saves, same brightness and firmware settings, after both runs cool to comparable starting temperatures. Record wall time, guest fields/s, FPS, per-frame guest/GX/GL and process CPU time, RSS, and temperature slope. For a first hardware check, use a short 60-second run; stop early if the device gets unusually hot or approaches the prior 80–87°C range. No clock or governor writes. Compare text dialogs and pause menu before accepting a lower-resolution profile. RSS includes aliased memory; it is not the same as physical PSS. Do not equate an isolated microbenchmark or 75% fewer render-target pixels with a 75% power reduction.

The saved R14 performance log has 117 reports: native visible scene samples ≥15 FPS have median 43.2 FPS, guest 21.0 ms, GX 10.41 ms, GL 9.11 ms and process 43.52 ms/frame. The old R10 device CSV reached 87.38°C and up to 254.8% of one CPU core; it is not a controlled R15/R16 temperature baseline. Final temperature and game performance have not yet been measured.

## Offline candidate results (cloud, x86-64)

- 0024: timer no longer retries a due-but-unacknowledged deadline every 500 µs. Synthetic: 44 attention signals in 25 ms before, 1 after; ten repetitions passed, plus existing event-drain regression. No guest time or physical-device measurements.
- 0025: bulk contiguous ARAM DMA copies, legacy bytewise loop for recording. 464 complete-buffer comparisons passed across modes, directions, address boundaries and wrap aliases. Isolated 32×4 MiB transfer ran 212.34 → 12.28 ms (agent); independent rerun 250.01 → 13.16 ms (cloud host), not whole-game FPS.
- 0026: hash executable REL regions without allocating a temporary section; reserve and normalize directly in DOL. 1,500 synthetic modules plus one multi-MiB fixture match baseline keys and complete DOL bytes, SHA-256 `15e3f718f5d4c66842645f2879f8ff79e28b0428a3b0a5c525c23007443f5c1b`. Former 5 MiB key allocates 5 MiB; new performs zero allocations. Former 7 MiB DOL total allocation ~20 MiB in four allocations, new ~7 MiB in one. Loading/sync improvement only.
- 0027: default/native, invalid options and opt-in half-resolution selection validated with compile-time assertions; launcher's stats-only monitor exercised with synthetic shell children (exit status, header, rotation, trace separation).
- 0023: scan only enabled texture-map bits, skip zero-byte streamed VBO/IBO allocations for all-resident geometry. Pinned public Starlet fake GLES renderer test suite passed including new streamed/resident upload checks. Texture invalidation, projection, shader colour, render ordering and text paths are not changed.
- Combined application of five new patches over the public 19-patch series was verified, including repeat `scripts/apply-patches.sh` (24 total). The actual local 22-patch R15 series is not yet rebuilt or tested on ARM; do not treat this kit as a runnable port release.

## Local R15 integration, 25 December 2026

- Exact R15 source copied; all 27 patches applied and repeated successfully (0020–0022 retained). R16 offline CPU, ARAM (464 cases), REL hash/DOL byte comparisons and render profile/monitor passed on local WSL.
- Five rebuilt native GX suites passed: core, texture, transform, resident copy and GLES dispatch. Targeted texture-invalidation and TLUT reload passed. Launcher mock verifies native default, low-power, shared saves and separate shader cache. These are logic/dispatch tests, not visual confirmation on the handheld.
- Fresh ARM64 ELF compiled (GLIBC 2.35); QEMU `test-sonic-tasks` and `test-sacomp` passed. ELF SHA256 `3b35fec25c147c18f0cebd18a7a4289382d3d400e869cf967e83b84322e6e371`.
- Local preview: `build/muos/sonicdx-muos-r16-optimized-preview.zip`, 2,674,067 bytes, SHA256 `1ce04c4005577018c898f171b449f6e2328a6f6f80d55312f8409952f96f035d`. All 25 entries and binary hash verified; no game ROM payload. Published on AnberHub Pages and installed on RG40XX H. On 26 December the device owner reported that the port works. This is not a controlled temperature/FPS comparison or full-game validation.
