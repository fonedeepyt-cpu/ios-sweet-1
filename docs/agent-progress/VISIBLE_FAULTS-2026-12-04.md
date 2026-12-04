# Visible faults after 0189 (2026-12-04)

Boots: 0189 (auto), 0189u (user checks), 0189v (diagnostic args). Kernel 0176, root b2-0189 (metal 0025).
User report after 0189u: brightness works; no wallpaper; Files has no "On My iPhone"; Settings > iPhone Storage
"crashes"; same patterned lines on rounded edges and glyphs; rest OK. Auto-swipe (`sweetgpu_swipe`) unwanted.

## Brightness: verified by the user (real device, one boot)
xnu 0175 `sweetbacklight=2`: slider and Settings change the panel. Open: "SWEET BL: no non-zero brightness key"
logged 185 times in 0189u (needs a throttle).

## Wallpaper: cause candidate found (observed, not yet fixed)
- The default poster on this root is CollectionsPoster (AegirPoster does not run at boot since 0188g; the
  63 -> 0 AegirPoster change is the root, not metal 0025).
- CollectionsPoster creates surface 10, 1x1 BGRA, bpr 16. backboardd asks RedwoodGPU for it every frame:
  `SWEET GPU: backboardd surface 10 (1x1 ... bpr 16 planes 0) not shared: copied` (16-line cap hit) and
  redwoodmetal `no drawable: ... surface 10: 0xe00002c7` more than 2048 times (RW_AGAIN powers of two).
- Kernel rule 0099 (`RedwoodGPU.cpp` surfaceBuffer): only bpe 4, one plane, rows % 64 == 0 go to the GPU.
  Its comment says refused surfaces are copied by eagl; under Metal nothing copies them, so the layer is
  not drawn. The userland message "wraps memory of the process's own" is stale for this case.
- The kernel keeps caller rows (`SweetSurface.cpp` 622: `IOSurfaceBytesPerRow` verbatim), e.g. SpringBoard
  184x124 bpr 736. Glyph/mask surfaces (LA08, 32-byte-aligned rows) fall under the same rule.
- Fix direction (Dana 0182 + de18b22 equivalent): Metal imports read-only textures over unaligned surfaces
  through a GPU-owned shadow buffer with 64-byte rows, CPU-refilled when the IOSurface seed changes.
  Needs a spec and opus-impl; root flash. Also fix the stale message and log refused surfaces per id.
- AegirPoster (Astronomy) aborts with an uncaught exception in an FBSSerialQueue block
  (abort <- std::terminate <- _dispatch_client_callout), 59x in 0189v, starting ~1 min after boot (gallery
  previews, inferred). mediaserverd aborted once with the same top frames. Exception text not captured:
  extensions launched via xpcproxy print nothing through the /dev/null tee.

## iPhone Storage: a freeze, not a crash (0189u)
- Kernel SWEET SHOT during the freeze: Settings > General with "iPhone Storage" highlighted, push transition
  half drawn (lower half black). `no frame for 64 s, 366 touch reports`.
- FRZ dump: backboardd and SpringBoard main threads idle in mach_msg/CFRunLoop; GPU idle, gGPULock free.
  So the blocked process is Preferences (not dumped in 0189u).
- 0189v (`sweetfreeze_names=Preferences,SpringBoard`): no freeze in that boot. Preferences stderr shows
  General loading (softwareupdateservicesd, filecoordinationd, mount_hfs exec'd at the same time).

## Files "On My iPhone": still not working
xnu 0176 `sweetsbext=1` works (issue/consume tokens returned, consumers tccd, contactsd, cloudd ...), but
LocalStorageFileProvider is never exec'd. The sandbox-extension hypothesis was not sufficient.

## Lines on rounded edges and glyphs
Same as METAL_FINDINGS item 3 (dashed line inside rounded-rect edges, dot pattern in blur). Not attributed.
Candidate overlap with the unaligned-row rule above (glyph masks); not shown.

## Boot-args budget
Full line is ~605 of 607 usable chars (`BOOT_LINE_LENGTH` 608). New flags need others removed.
