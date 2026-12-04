# Next: the dashed lines (Metal drawing fault) - user wants full Metal, no GL fallback

State 2026-12-04 (details: `VISIBLE_FAULTS-2026-12-04.md`, TEST_LOG 0191s-0194):
- Phone root = `b2-0189.raw` + AirFair/AirFair2 sync bundles moved to `/System/Library/SyncBundles-disabled-sweet/`
  (flashed 0194; rollback `grow-test.raw`). iPhone Storage works (user: 107 GB).
- Kernel 0181 (CI 47419681401, `~/Developer/ios-sweet-work/kernel-0181`): 0180 native-canvas copy fix + `gpu_cleanall` test flag.
- Working image: 0194 = scale 2 (rdar bar), Metal. User: smooth, maybe slightly less fluid on unlock (unmeasured).
- Done: brightness (0175), iPhone Storage (root, 0194). Boot-args line ~600 of 607 chars.

Base args (0194): `sweetgpu_reboot=1200 sweetmetal=1 metal_profile=1 sweetmetal_procs=* gpu_pagelist=1 sweet_surfclear_ms=0
gpu_slack=1 sweetmetal_async=1 sweetfb_filter=1 sweetmetal_fc_undef=1 sweetfbflip=1 sweetbacklight=2 sweetsbext=1
sweetmetal_xr=1 sweetgpu_share=3 sweetfreeze_names=Preferences,SpringBoard sweetshot=90 sweetshot_max=4` (`SWEET_SCALE=2 SWEETFB_HZ=60`).

Facts about the lines (dashed line inside rounded-rect edges, stray lines from corners, dot pattern in blur):
- In every system animation; also in on-phone screenshots (user, 0194): a drawing fault, not panel copy.
- Not cache coherency: `gpu_cleanall=1` (0193y) changed nothing.
- Appeared with Metal (0160vA); GL image `shim-boot-0194g.img` is built but the user prefers fixing Metal.
- Lead to test first: the rounded-rect edge/corner draws in QuartzCore (`MaskCorners`, `fill_corner_rect`, edge AA)
  through `redwoodmetal.m` / `air_metal.c` (sampler `unnormalized_coords`, wrap, texcoords, varyings precision).
  Reproduce on host (`donor/tools/air/picture_host.c`, softpipe) before any device boot.

Other open items: Collections wallpaper (draws at XR with bands, black at scale 2; SpringBoard 'RGhA' bpe 8
surfaces refused: rows not 128-aligned); native canvas needs no `sweetmetal_async` (present starvation);
Files "On My iPhone"; AegirPoster aborts; rdar bar; sound/haptics.
Stop after each boot; TEST_LOG row; rewrite this file.
