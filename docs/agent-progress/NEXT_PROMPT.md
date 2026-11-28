# Next: test the display-tick hypothesis for the 0171 "seen" latency (one flag, one boot)

0188a (TEST_LOG): 750 on kernel 0174 is back to present 4.0 ms, metaltest 24/24, 0 freezes. 0171 seen = ~7 ms mean
(0187x's 16 ms was inflated by the 30 ms copy). App polls (metal 0017, `usleep(200)`) see their fences in ~20 polls,
so late fences are likely only checked by the display's per-frame `topaz_surface_drawn` (`RedwoodGPU.cpp` ~466).
7 ms ~= half of 16.7 ms = random phase vs a 60 Hz check.

Build note: put GNU awk first on PATH (`ln -s /usr/local/bin/gawk <dir>/awk`); with BSD awk `shim/build.sh:21` fails
silently and `sweet-gpu-image.sh` copies the previous `shim-boot.img`. Always check `RAMDISK MATCH`.

1. Boot 0188b = 0188a with `SWEETFB_HZ=30` only (rung reversible, RAM). Prediction: seen ~16 ms. If seen stays ~7 ms,
   the hypothesis is wrong: then spec a per-caller tag in `note_done` (waitFence / surface_drawn / reap / freeBuffer).
2. If confirmed: seen is display latency (up to one frame), not lost GPU time; not a throughput lever. Smoothness work
   moves to swaps/s (31.9 active, max 58) and frame pacing: decide with the user whether latency (check fences on the
   GPU IRQ / at flip) or throughput is next.
3. rdar later, only with a cheap copy (fast path or no scaling); never ship the general copy again.
4. Optional: restore `com.apple.backboardd.plist` original on the next root flash (CA prefs did nothing for the lines).
Batch 2 (Dana ports) only after 1-2.
