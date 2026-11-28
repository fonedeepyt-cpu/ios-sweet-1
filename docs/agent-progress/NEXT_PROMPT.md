# Next: fix the visible faults (user, 2026-11-28: ignore fps/smoothness unless it gets worse)

Closed 0188b (TEST_LOG): "seen" scales with the display period (7.6 ms @60 Hz, 13.9 ms @30 Hz) = display-check
latency, not GPU time. Baseline for everything below: 0188a config (kernel 0174, `SWEET_SCALE=2`, `SWEETFB_HZ=60`,
0188a extra args in TEST_LOG). Boots may be short (user: ~5 min, `sweetgpu_reboot=300`, wait 380).
Build note: GNU awk first on PATH (`ln -s /usr/local/bin/gawk <dir>/awk`), always check `RAMDISK MATCH`.

User's list, ordered by what is already known (one change per build; flag-gated, default off):
1. Brightness. Cause found (0187x log, `SWEET BL:` lines): 16.7 backboardd calls `setProperties` once with
   `brightness-nits` 0, `DisplayBrightness` (dict), `DisplayBrightnessSliderPosition` 0, `brightness-nits-cap` 65536
   (16.16 = 1.0); 0173 `AppleARMBacklight::setProperties` only accepts `brightness`/`BrightnessMilliNits` ->
   Unsupported, no DCS 0x51 write. Likely why nits = 0: CoreBrightness reads `user-accessible-max-nits` and
   `digital-dimming-min-nits` (strings in CoreBrightness, dsc 20H392) and we publish neither. Fix (kernel, opus-impl,
   flag `sweetbacklight=1`): publish both (e.g. 500 and 2 nits, 16.16; check a real iPhone X ADT `backlight` node
   first: needs a download, ask), accept `brightness-nits` (16.16 nits -> DCS level). Test: move the slider, expect
   more `setProperties` lines and `SWEET BL: DCS 0x51 level ...`, visible change (user).
2. Wallpaper. Cause pinned (static, dsc 20H392): QuartzCore `layer_private_check_pixel_format` (0x1883712d0, called
   from `-[CAMetalLayer setPixelFormat:]`) raises `CAMetalLayerInvalid` "unsupported extended range format" when the
   format is XR10 and `[device supportsExtendedXR10Formats]` is NO (inherited `_MTLDevice` selector; profile 1 =
   Apple2). Fix (metal userland, `~/Developer/ios-sweet-work/metal/donor/userland/src/redwoodmetal.m`, new patch
   0025, flag-gated): answer YES and map BGR10_XR/BGRA10_XR to a 10-bit UNORM format (colours may be off, no crash).
   Root flash needed (standing approval). Expect AegirPoster to stop crashing, wallpaper drawn.
3. rdar bar. Gone only with the 828 XR canvas, whose general scaled copy costs 29.9 ms (0187x). Needs a fast copy
   path (or no scaling) first; never ship the general copy again.
4. Missing icons/glyph rows: Dana NOTES.md:2268 (LA08 glyph IOSurface row length) - port, default off.
5. Lines: cause unknown; compare `tools/sweet-shot.py` PNGs before any change.
6. Storage. (a) Capacity: root HFS was 16 GiB on a 109643 MiB `userdata`; 0188g flashed a 100 GiB grown copy
   (`tools/hfsgrow.c`, TEST_LOG 0188g); user checks Settings > General > iPhone Storage. (b) Files app: spec
   `SPEC_SANDBOX_EXT-2026-11-28.md` (sandbox extension issue/consume return ENOENT; LocalStorageFileProvider never
   runs). Build it next: one kernel patch, `sweetsbext=1`.
7. Sound, haptics: Dana batch 2 ports (see git show c4b298b).
Stop after each item's boot; TEST_LOG row; rewrite this file.
Side task (user, 2026-11-28): Reddit blocks Claude; try OpenCode with a generic prompt to find ios-sweet / Redmi Note 10 Pro iOS port repos on Reddit (see REDDIT_SURVEY-2026-11-28.md); not started.
