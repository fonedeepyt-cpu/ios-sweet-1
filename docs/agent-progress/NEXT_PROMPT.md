# Next: batch-1 "final boss" boot (all fixes, one boot, bisect by flags)

State 2026-11-28: commit on `gpu` has xnu 0170-0174; CI run 46157816126 builds the batch kernel.
Root (`work1.raw`, flashed) now has CA prefs `CAEnableDeepFramebuffer/FramebufferCompression/IOSurfaceCompression = NO`
in `/var/mobile/Library/Preferences/com.apple.backboardd.plist` (orig copy in scratchpad; rollback = restore + reflash).
Boot 0186r (kernel 0170, CA prefs only, AegirPoster in sweetnull, shots) ran: read `logs/xnu-0186r.txt`, add TEST_LOG row,
decode shots `python3 -I tools/sweet-shot.py logs/xnu-0186r.txt --out DIR --scale 2` (blur/lines better?).

1. `gh run download 46157816126 -R limonetexd/ios-sweet -D ~/Developer/ios-sweet-work/kernel-0174`; flatten `xnu-kernel/*`, drop `xnu-buildtree`, `shasum -c`.
2. Build (PATH += ~/Developer/ios-sweet-work/bin):
   `SWEET_SCALE=xr SWEET_CPUMAX=1 SWEETFB_HZ=60 bash tools/sweet-gpu-image.sh ~/Developer/ios-sweet-work/kernel-0174 0187x "sweetgpu_reboot=600 sweetmetal=1 metal_profile=1 sweetmetal_procs=* sweetnull=backboardd,SpringBoard,metaltest sweetmetal_passlog=1 gpu_pagelist=1 sweet_surfclear_ms=0 gpu_slack=1 sweetmetal_async=1 gpu_ts=1 sweetfb_filter=1 sweetmetal_fc_undef=1 sweetgpu_swipe=90 sweetfbflip=1 sweetbacklight=1 sweetddr=1 sweetshot=45 sweetshot_max=8"`
3. RAM boot: `bash tools/sweet-boot-test.sh shim/out/shim-boot-0187x.img 0187x 680` (rung: reversible).
4. Check: rdar bar gone (shots); `SWEET FB: ... 828x1792`; `SWEET BL:` published + level writes; `SWEET DDR: ... MC0 0, SH0 0, ACV 0`;
   flips 0 timeouts; `RedwoodGPU: latency (0171)` line (queue vs seen = where the 8 ms go); metaltest 24/24; one SpringBoard; fps vs 0185b2.
5. On failure bisect by image: drop `sweetbacklight`, then `sweetddr`, then `SWEET_SCALE=xrx` (828 with X artwork), then `SWEET_SCALE=2`, then no CPUMAX.

Rules: TEST_LOG row per boot; state the rung; stop after the batch verdict and rewrite this file.
Batch 2 = ports from Dana (`dana/main` fa8c53a; README: speaker audio, haptics, blur, "no visual bugs", ~37 fps), each default off: haptics 0157/0159/0160/0198 (+ HAL); speaker 0215 coreaudio-pcm-ring + speaker-amp-probe/-control + 0196 virtualaudio HAL + their ADSP daemon (`userspace/wifi/patches`, `wifi.yml`); glyph/widget rows (Dana NOTES.md:2268, LA08 glyph IOSurface row length; their keep-caller-surface-rows / iosurface-plane-row-abi patches); wallpaper = AegirPoster "unsupported extended range format" (0186r). First check each targets the iOS 16 userland, not their iOS 26 line. Also L3 clock (Dana 0247).
