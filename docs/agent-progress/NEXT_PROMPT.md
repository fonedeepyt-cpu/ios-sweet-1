# Next: one batch build for wallpaper thumbnails, masks/glyphs, widgets; then 0197w warm + stress

State 2026-12-05 (details: `FINDINGS_0197-2026-12-05.md`, TEST_LOG last section, RESEARCH_LEDGER last 3 rows):
- Phone root = `b2-0189.raw` + metal 0028 payload (A8/RG8 imports, `sweetmetal_smallfmt=1`) + metaltest with 04
  diagnostics + root overlay `userland/root-overlay/` (UIKit status bar Split1125: **rdar bar gone**, user 0197a).
  Kernel 0182 (CI 47559236680): `sweetgpu_share` bit 4 (8-byte rows -> 128), bit 8 (LA08 64-byte rows), failed-create
  key log. Images `shim/out/shim-boot-0197a.img` (user check, poster logs) and `-0197w.img` (metaltest in log).
- Phone in fastboot. Flash note: USB wedges after every userdata flash (4 of 4); the phone can also drop off USB
  while the script converts the image (do raw2simg before the codename check next time).

Open, by user priority (2026-12-05): missing glyphs (Control Centre, battery icon); stutters; Wi-Fi + internet
(new phase, fresh session); iOS 16 Collections wallpaper and thumbnails ("who cares" for previews).

Proposed slice (user to choose), research first, then ONE build, flag-gated, one boot:
1) REA (`reverse-engineer-anything`, static, QuartzCore only): where CA turns CompressedImage texture memory into
   a GPU texture (callers of the CompressedImage ctor / MetalContext upload). Then a texture layout object in
   redwoodmetal (linear: size, alignment, copyFromLinearBytes rows, no-op init/finalize), flag `sweetmetal_layout=1`.
2) Kernel: round rows to 64 at creation for 1/2/4-byte one-plane unwrapped surfaces (new `sweetgpu_share` bit).
3) Widgets: design note for device buffers at offsets not a multiple of 64 (chronod mask__vertex), then opus-impl.
4) 0197w warm + stress (0027 Definition of done; t04 now says whether a re-read is right).
Stop after each boot; TEST_LOG row; rewrite this file.
