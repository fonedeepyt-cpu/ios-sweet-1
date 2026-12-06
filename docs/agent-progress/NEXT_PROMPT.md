# Next: finish batch 0199 (sweetx), flash, boot — user typed "si, flashea" 2026-12-06 18:4x (re-confirm in a new session)

State 2026-12-06 18:45 (spec `SPEC_BATCH_0199-2026-12-06.md`, one boot-arg `sweetx=0x3f`, drop `sweetoslog=chronod`):
- metaltest items 26 (A8 unaligned rows), 27 (ASTC void-extent, encoding checked by the lead), 28 (buffer texture)
  written in `userland/metaltest/metaltest.m`; `bash tools/metal-build.sh test` builds. Uncommitted.
- xnu 0184 written (`xnu/patches/0184-sweet-fb-late-wait.patch`, SweetFramebuffer.cpp only; check-patch ok; NOT compiled,
  NOT reviewed; wait runs on the 0145 presenter thread, log `SWEET FTRACE:`). cxnu-b2 has 0182-0184 uncommitted.
- metal 0031 (sweetx reader + ASTC), 0032 (buffer textures; adds a Mesa patch `freedreno-alias.patch`, not found in tools/ or metal-build depth 3: check 0032 / metal-build.sh before payload), 0033 (shape log),
  0034 (exception log) written in `userland/metal/`; `metal-build.sh driver` + `ios` build; host drawable_test 45/45.
  NOT reviewed. The `driver` stage wipes `obj/`: rerun `bash tools/metal-build.sh test` before `payload`.
- Next session order: review 0184 + 0031-0034 diffs (lead), push for kernel CI, `test` + `payload`, image with
  `sweetx=0x3f` minus `sweetoslog=chronod`, re-confirm flash, `tools/metal-flash-test.sh b2-0189.raw ...`, user check.
- 0198a never booted: USB wedged after the 2026-12-05 flash (5 of 5); phone back in fastboot 18:44.
- If the kernel CI is not ready, a metal-only boot works: kernel 0183 image + `sweetx=0x3c` (kernel ignores it).
- User 2026-12-06: no more agent armies (usage limits); lead-only, 1-2 cheap spawns max.


State 2026-12-06:
- Phone: `userdata` flashed 2026-12-05 with `b2-0189.raw` + metal 0029 (`sweetmetal_layout=1`) + 0030
  (`sweetmetal_devupload=1`); kernel 0183 (rows of 1/2/4-byte surfaces -> 64). Images `shim/out/shim-boot-0198a.img`
  (user check) and `-0198w.img` (metaltest). NOT booted yet. USB wedges after every userdata flash (5 of 5).
- Research (no device), 8 agents, findings in `docs/agent-progress/RESEARCH_*-2026-12-06.md`. Lead spot-checked the
  key log lines (0197a:4615, :2956, :1531, :1685, :5107; ASTC 83 lines; viewport 911) and the upstream branches.
  Everything below is a lead, not a result.

## Step 1: 0198a, user at the phone (reversible, RAM boot)
Check: wallpaper (Collections), thumbnails, widgets; open Files -> Browse (for the Files log); CC glyphs/battery.
Then a second 0198a boot with `SWEET_SCALE=xr` decides whether Collections depends on the canvas (0191s black at
scale 2 vs 0192x drawn at XR).

## Step 2: one batch build, each fix behind its own default-off flag (bisect by boot-args)
Ranked by value / cost. The boot line is ~603/607: drop `sweetoslog=...` to make room.
1. Stutters (kernel, SweetFramebuffer): `sweetfb_late=6` (the 60 Hz tick waits up to 6 ms for the newest frame
   instead of skipping it: 0197a shows seconds of 60 swaps / 0 presents, "60 waited for the GPU"), plus
   `sweetfb_ftrace=1` per-frame lateness/drop trace. Alternative `sweetfb_prev=1`. `RESEARCH_STUTTERS`.
2. AegirPoster + ASTC asset images (metal): `sweetmetal_astc=1`, map ASTC 4x4..12x12 LDR (A618 samples ASTC
   natively, Mesa fd6_format_table.c:324-352), block-row copies, 256-byte rows. `RESEARCH_WALLPAPER`.
3. Widget images (metal): `sweetmetal_buftex=1`, texture over a buffer sharing the buffer's memory (RenderBox
   rewrites it; no copy). With 0030 this should make chronod's widgets draw. `RESEARCH_WIDGETS`.
4. Glyphs diagnosis (metal 0031): `sweetmetal_shapelog=1` (A8 / R32Float / memoryless textures, A8 replaceRegion
   rows, `_Ialp`/`path_*` pipelines) + metaltest A8 item at an unaligned row (host first). `RESEARCH_GLYPHS`.
5. Exception text for AegirPoster and mediaserverd: `CFLOG_FORCE_STDERR=1` in the 0178 environment injection.
Not in this batch: thumbnails (`sweetmetal_shadow=1` for SpringBoard 525x1137 RGhA client memory), viewport
sub-rect in blur passes (`sweetmetal_viewport=1`, correctness only).

## Separate phases (each its own session)
- Haptics: port the AW8624 vibrator (I2C 0x5a, SE9) from `gpu-dana` (`sweethaptic`), license recorded first
  (GPL register sequences; DC28088 has no license file). Then silent audio sink: `/product/audio` + `/product/haptics`
  in `tools/mkadt.py`, VirtualAudio back (`sweetvaudio`). Speaker (AW882xx via ADSP/APR/AFE) = large, needs-recovery-path.
  `RESEARCH_AUDIO_HAPTICS_IOS`, `RESEARCH_AUDIO_HAPTICS_HW`.
- Files "On My iPhone": provider is discovered and registered; the break is Files <-> fileproviderd. Next evidence =
  the phone's own system log (`/private/var/db/diagnostics`, readable with `log show --archive`) after a boot where
  Files is opened. `RESEARCH_FILES`.
- Wi-Fi + internet (user, 2026-12-05).
Unexplained crashes to keep in view: MapKit SnapshotService sig 11 (symbolize), driverkitd sig 9. `RESEARCH_CRASH_CENSUS`.

Stop after each boot; TEST_LOG row; rewrite this file.
