Sonic Adventure DX R16 optimization preview - experimental native AArch64 port for muOS / RG40XX H

Adaptation for RG40XX H: Deokma. Upstream runtime: Producdevity/gekko-recomp (GPL-3.0).
Overlay: Producdevity/sbc-port-overlay (MIT). Original game and third-party credits remain.

This is a manual test package, not a finished game or a PortMaster store release.
The ZIP contains no game image, in-game assets, translated game code or GameCube BIOS. It includes cover artwork only.

Extract onto the SD card. For muOS Andromeda, place both .sh launchers in ROMS/Ports and the sonicdx folder in ports/ at the SD root. Colocated launchers and sonicdx data are also supported. Use 64-bit muOS with PortMaster.
If data/ is empty, place your own USA revision 0 GameCube image (GXSE8P)
at sonicdx/data/GXSE8P.rvz (or use .iso or .gcm, only one file).

If not bundled, place the four replacement files in sonicdx/gc-system/:
dsp_rom.bin, dsp_coef.bin, font_western.bin, font_japanese.bin.
They come from Data/Sys/GC in the pinned Dolphin source:
https://github.com/dolphin-emu/dolphin/tree/44f6a703cbf2c49cbb31264126afc28a0debd827/Data/Sys/GC

Launch Sonic Adventure DX.sh from the muOS Ports catalogue. First start
builds a cache from your own disc. Keep saves/ when updating the package.
The experimental AX audio model is the default. To try the slower DSP
interpreter, create the empty file sonicdx/conf/use-lle before launching.
Remove that file to return to AX.

Select memory card A, Adventure, Sonic and Game. The left stick moves Sonic.
Use the bottom face button to jump and press it again in the air to attack.
The left face button maps to GameCube B. Start pauses the battle.

R16 has been reported working on an RG40XX H. Full-game compatibility, all dialogue and pause-menu scenes and controlled performance/temperature comparison remain unverified.
The launcher writes sonicdx/log.txt.

Diagnostics:
- Normal launcher logs every start, build/firmware, disk space, renderer,
  controller, DSP, runtime FPS/frame pacing/graphics and exit status to log.txt.
  Previous session: log.previous.txt.
- Select Sonic Adventure DX Debug from Ports for one debug run (or create
  sonicdx/conf/debug to enable it for every normal run).
  Adds guest thread traces and stats.csv, sampled every 5 seconds: process
  CPU percentage (100% per core), resident/peak memory in KiB, thread count,
  available system memory, maximum readable thermal-zone temperature
  (millidegrees C) and maximum readable CPU frequency (kHz). NA is unavailable.
  The previous diagnostic sample file is stats.previous.csv.
- For a bug report send log.txt and stats.csv, note what you were doing.
  Real gameplay FPS is reported by the runtime in the perf lines, not CPU%/VI fields.
  Debug has some overhead; use normal mode for performance comparisons.
- For R16 performance comparisons, create sonicdx/conf/performance (or set
  SONIC_PERF=1). This records stats.csv without guest thread traces. Debug
  takes precedence if both flags are present.
- Optional R16 low-power graphics: create sonicdx/conf/low-power (or set
  SONIC_LOW_POWER=1). Internal EFB is half width/height; display and guest
  timing remain native. A separate shader-cache-low-power is created; saves
  remain shared. Remove the flag to restore native graphics. Thin text,
  readback-sensitive effects and real-device temperature need validation.

ARTWORK: cover.png (300x450 portrait, original USA GameCube cover). On muOS the launcher copies it into the External - Ports box/grid catalogue if artwork is missing. Existing custom artwork is never overwritten.
