# Next: undo the 0187x regression, then chase the 16 ms "seen" latency

0187x (TEST_LOG): 828x1792 removed the rdar bar but the general scaled copy costs 29.9 ms a present (750: 4.6 ms): glitchy, less smooth.
Lines unchanged by the CA prefs on the root. 0171 says GPU queue 15 us, exec 0.4 ms, but **seen 16.2 ms** after the GPU ended.

1. Back to smooth: boot 0185b set at 750 (`SWEET_SCALE=2`) on kernel-0174 with `gpu_ts=1` only (no backlight/ddr/CPUMAX), confirm present ~4.6 ms
   and read the 0171 seen latency without the slow copy. Rung: reversible.
2. Find who detects GPU completion late (done_seen loop / IRQ / poll period in `SweetAdreno.cpp`, `RedwoodGPU.cpp`, metal 0017 async poll):
   spec, opus-impl fix behind a flag, reviewer, CI, boot A/B. This is the smoothness lever.
3. rdar later, only with a cheap copy (fast path for 806->1080 or no scaling); never ship the general copy again.
4. Optional: restore `com.apple.backboardd.plist` original (scratchpad copy) on the next root flash — prefs did nothing for the lines.
Batch 2 (Dana ports: haptics, speaker, glyph rows, wallpaper XR format) only after 1-2. Measure cost before batching a display change.
