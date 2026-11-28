# Next: fix the visible faults (user, 2026-11-28: ignore fps/smoothness unless it gets worse)

Closed 0188b (TEST_LOG): "seen" scales with the display period (7.6 ms @60 Hz, 13.9 ms @30 Hz) = display-check
latency, not GPU time. Baseline for everything below: 0188a config (kernel 0174, `SWEET_SCALE=2`, `SWEETFB_HZ=60`,
0188a extra args in TEST_LOG). Boots may be short (user: ~5 min, `sweetgpu_reboot=300`, wait 380).
Build note: GNU awk first on PATH (`ln -s /usr/local/bin/gawk <dir>/awk`), always check `RAMDISK MATCH`.

User's list, ordered by what is already known (one change per build; flag-gated, default off):
1. Brightness. Cause found (0187x log, `SWEET BL:` lines): 16.7 backboardd calls `setProperties` with
   `brightness-nits`, `DisplayBrightness` (OSDictionary), `DisplayBrightnessSliderPosition`, `brightness-nits-cap`
   (65536); patch 0172/0173 `AppleARMBacklight::setProperties` only accepts `brightness`/`BrightnessMilliNits`
   -> returns Unsupported, no DCS 0x51 write. Fix (kernel 0175, opus-impl): log the nested `DisplayBrightness` keys
   and map `DisplayBrightnessSliderPosition` (likely 16.16 fixed, 0..65536) to the DCS level. Test: boot with
   `sweetbacklight=1`, move the slider, expect `SWEET BL: DCS 0x51 level ...` and a visible change (user).
2. Wallpaper. Cause known (0186r): AegirPoster `CAMetalLayerInvalid`, "unsupported extended range format"; our Metal
   device refuses the wide-colour/XR pixel format. Find where the format is refused in the metal patch tree.
3. rdar bar. Gone only with the 828 XR canvas, whose general scaled copy costs 29.9 ms (0187x). Needs a fast copy
   path (or no scaling) first; never ship the general copy again.
4. Missing icons/glyph rows: Dana NOTES.md:2268 (LA08 glyph IOSurface row length) - port, default off.
5. Lines: cause unknown; compare `tools/sweet-shot.py` PNGs before any change.
6. Full storage: not investigated. First step read-only: what the root reports (df / statfs in the log).
7. Sound, haptics: Dana batch 2 ports (see git show c4b298b).
Stop after each item's boot; TEST_LOG row; rewrite this file.
