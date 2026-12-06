# Research: Control Centre glyphs and status-bar battery (2026-12-06)

Fidelity: host only. Static reading of the 20H392 dyld cache (`ipsw dyld` disassembly of QuartzCore, Metal,
UIKitCore symbols), the read-only root (`.ca` packages, `assetutil --info` on `.car`), the driver source
(`~/Developer/ios-sweet-work/metal-build/donor`), and greps of `logs/xnu-0197a.txt`, `xnu-0196a.txt`, `xnu-0194.txt`.
Nothing ran on the phone. Scratch: `/private/tmp/claude-501/s/693555101166/scratchpad/glyphs/`.

## Symptoms (observed)
- 0197a user report: CC glyphs and battery icon missing; text and most app icons drawn (`FINDINGS_0197-2026-12-05.md`).
- Photos 2026-11-12 (`METAL_FINDINGS.md` sec. 10 item 3): in CC the text, Focus icons, brightness sun and speaker
  render; the four connectivity glyphs and every single-button glyph are missing, two show only a diagonal
  stroke. Battery: solid green rectangle, no outline (the outline stayed missing with and without 0010).

## The common factor: CAShapeLayer (observed on the root, `System/Library/ControlCenter/Bundles/*/*.ca/main.caml`)
| package | CAShapeLayer | compositingFilter | user sees |
| --- | --- | --- | --- |
| DisplayModule `Brightness.ca` | 0 (CAReplicatorLayer + CALayer backgroundColor) | 0 | drawn |
| ConnectivityModule `WiFi.ca` | 11 | 7 x plusD | missing; `slash` is a CALayer with backgroundColor+cornerRadius |
| ConnectivityModule `Bluetooth.ca` | 4 | 0 | missing |
| OrientationLock `OrientationLock.ca` | 3 | 0 | missing |
| MuteModule `Mute.ca` | 4 | 1 x destOut | missing; `strike` is a CALayer with backgroundColor (the "diagonal stroke") |
| also Timer, LowPower, Shazam, ReplayKit, SpatialAudio, AnnounceNotifications, HearingAids | 1-20 each | mixed | - |

- `_UIBatteryView` (UIKitCore symbols): `bodyShapeLayer`, `pinShapeLayer`, `boltShapeLayer`, `boltMaskShapeLayer`,
  `percentFillShapeLayer` are CAShapeLayers; `fillLayer` is a plain layer (`_fillLayerFrame:cornerRadius:`).
  The drawn green rectangle = `fillLayer`; the missing outline and nub = shape layers. No vibrancy in the status bar.
- So everything missing is CAShapeLayer content; plain layers (background colour, corner radius), images and text draw.
  Vibrancy is not required for the fault (Bluetooth, OrientationLock, battery have none).

## How CA draws a CAShapeLayer in 20H392 (static, QuartzCore)
- `render_subclass` visitor for ShapeLayer (0x1882f8718) calls `CA::OGL::render_shape` (0x188305468) twice: fill with
  last arg `false` (0x1882f87d4 `mov w6,#0`), stroke (`stroke_path` turns it into an outline) with `w6 = (d4 < 0)`.
- `render_shape`: arg false -> `Shape::fill_path<RenderPathIterator>` (0x1883260a4) -> CPU `ScanConverter::Path` ->
  `Shape::fill_sc_path` (0x188325468) -> `Shape::render_path` (0x188310604). Arg true -> `Shape::render_path` directly.
- `Shape::render_path`: when `ctx+0x100 -> +0x10` is set and bounds <= 3072 px, rasterises coverage on the CPU into
  `aligned_malloc` memory, `Render::Image::new_image(format 9, ...)` (format 9 = 1 byte/pixel, table 0x18855eff0),
  then `Context::bind_image` -> `MetalContext::update_image` (0x18835728c). Otherwise a span/rect path
  (`ClippedArray`, `Shape::Lines::flush`) with no texture.
- `MetalContext::image_parameters` (0x18839de44): CA format 9 -> **MTLPixelFormatA8Unorm (1)**, image function 0x11.
  `update_image` makes it with `-newTextureWithDescriptor:` + `-replaceRegion:...bytesPerRow:` (copy, no NoCopy).
- GPU path renderer also exists: `MetalContext::draw_path_{rects,cubics,lines,curves,joins}`, shaders
  `path_*_vert/frag`, `path_blit_frag[_eo]` (framebuffer fetch, corpus note). Its coverage target is
  `add_path_buffer_texture` (0x188343a28): **R32Float (55), storageMode 3 = Memoryless, usage 5, label
  "com.apple.coreanimation.path-buffer"**, added as an extra colour attachment in `set_destination_textures`
  when ctx `+0xc48` bit 4 is set. Bit 4 = bit 3 && `[device supportsMemorylessRenderTargets]` (0x1884882e4); bit 3 =
  that same answer unless env `CA_ENABLE_MEMORYLESS=0` (0x188488228-0x1884882e0).
- Metal: `-[_MTLDevice supportsMemorylessRenderTargets]` forwards to feature queries; `_MTLDeviceFeatureQueries
  familySupportsMemorylessRenderTargets` = `supportsFamily:1001` (Apple1). The driver does not override it and claims
  Apple1+Apple2 (`metal_profile=1`). Inferred YES: backboardd builds pipelines with `attachment 1 format 80 ...
  writeMask 0x0` (the `memoryless-texture` of `add_memoryless_textures`, gated by bit 3).
- But no log has ever shown an R32Float attachment: `rw_blend_line` (redwoodmetal.m:783) prints every distinct
  (attachment, format, blend) up to 32 per process; backboardd has ~15 distinct, none `format 55`, in 0194/0196a/0197a.
  So no GPU path-renderer pipeline was built in those boots.

## Answer table
| element | CA path (layer, filter, shader) | our Metal stack? | evidence | fix + flag |
| --- | --- | --- | --- | --- |
| CC module glyph (`.ca` package parts) | CAShapeLayer -> CPU scan conversion -> A8Unorm coverage texture (update_image, replaceRegion) or span rects; uber `fixed_frag_lph_*`, image fn 0x11; some parts add plusD/destOut compositing filters, module styling adds `Bvcm` | **not-working**; the link that fails is not proven. A8Unorm via newTextureWithDescriptor is mapped (`air_metal.c:1078` -> PIPE_FORMAT_A8_UNORM, fd6 `_TC(A8_UNORM)`) and never refused in the logs, but has no driver test (`metal_drv_test.m` has no A8 case) | .ca layer census above; disassembly addresses above; no A8 refusal line in 0197a | diagnose first: proposed metal 0031 `sweetmetal_shapelog=1` (logging) + A8 test item; A/B `sweetmetal_nomemoryless=1` |
| CC connectivity image glyphs (Airplane, Cellular, AirDrop, Wi-Fi bars in the expanded view) | asset-catalog `deepmap2`, `Gray` 8-bit, CPU-decoded CGImage, 1x/3x only (`ConnectivityModule.bundle/Assets.car`) | not shown | no ASTC in any CC, SpringBoard or UIKit Artwork `.car` (all deepmap2 or vector) | none specific |
| battery body (outline) + pin | `bodyShapeLayer` stroke and `pinShapeLayer` fill: same CAShapeLayer path, no filter | not-working (same unknown link) | UIKitCore `_UIBatteryView` selectors; photo p6-p9 | same as CC |
| battery fill | plain layer, backgroundColor + cornerRadius | partially-working (drawn; capsule cut not verified) | photo p6-p9 | none |
| blur materials behind CC/dock | CABackdropLayer blur pyramid: downsample passes into the top-left sub-rect of one scratch texture | **not-working as asked**: driver ignores the viewport, "the draw covers the whole attachment" | 911 lines in 0197a, all backboardd, all halving chains at 0,0 (464x160 -> 232x80/116x40/58x20; 64x192 -> 32x96/16x48/8x24; ...), 524 in 0196a, 76 in 0194 | carry the viewport in `rwa_draw` like 0010 did for the scissor, `sweetmetal_viewport=1`; affects blur content, not glyph presence |
| ASTC / CompressedImage (not a glyph) | `update_texture` type 9 (0x188483e34): PVRTC 0xa0-0xa6 or ASTC LDR 0xcc-0xda; `-newTextureWithBytesNoCopy:` (0x188483ffc) unless the image asks to copy; **no fallback on nil** | not-working: driver answers nil (`redwoodmetal.m:3434`, RW_ONCE, 1 line per boot in backboardd 0194/0196a/0197a); ASTC formats refused by name in AegirPoster | for the wallpaper agent; not the glyph cause | wallpaper agent |

## Leads tested and closed
- "The 6 QuartzCore shaders that fail are the vibrancy ones": **falsified**. The six (`metal/out/final/QuartzCore.json`)
  are `tile_downsample_1/2/4/8` (kernels, `air.imageblock`; tile shaders, our device answers no to tile shading) and
  `fixed_frag_lph_cph/cpf` at default function constants (host corpus only; on the device MTLCompilerService folds the
  constants and every CA draw uses them). No vibrancy- or path-specific shader fails. `Bvcm`, `Bpld`, `Bvds` pipelines
  are built (labels in 0194/0196a/0197a).
- LA08/A8 rows (xnu 0183): covers CollectionsPoster masks, StoreKit and Shortcuts surfaces. The kernel logs every
  distinct refused surface up to 128 (0177); 0197a lists 23, none from SpringBoard glyphs or the status bar. CC glyphs
  and shape coverage are not IOSurfaces. **0183 does not cover this topic.**
- metal 0029 (texture layout for CompressedImage): glyphs are not CompressedImage. **Does not cover this topic.**
- metal 0028 (A8/RG8 over IOSurfaces) was on in 0197a (`sweetmetal_smallfmt=1`) and the glyphs stayed missing.

## Ranked hypotheses
1. **H1 (medium)**: the CPU-rasterised A8Unorm coverage texture is lost in our driver: 1-byte rows uploaded with the
   wrong pitch (CA rows from `format_rowbytes(9,w)`, aligned to a global, not 64), or A8 sampled with alpha 0.
   Cheapest falsification: host + device test item "A8Unorm 13x7, replaceRegion bytesPerRow 16, sample .a, read back".
2. **H2 (low-medium)**: CA selects the GPU path renderer (memoryless R32F path-buffer + `path_blit_frag` framebuffer
   fetch) and fails before a pipeline exists (e.g. the attachment is refused, or draws are dropped). Against it: no
   format-55 blend line ever. Falsify: `sweetmetal_nomemoryless=1` (device answers NO; CA bits 3 and 4 off) A/B.
3. **H3 (low)**: span-rect path (`Shape::Lines`) draws with a state we drop (vertex coverage / AA). Falsify with H1 log.
4. Vibrancy (`Bvcm` fetch) can change colour but cannot explain the battery. Not the primary cause.

## Proposed changes (not written; one build, all default-off, bisect by boot-arg)
- metal 0031 `sweetmetal_shapelog=1` (userland Metal, logging only, ~60 lines, rung reversible): first 16 of each:
  texture created with pixel format 1 or 55 or storageMode 3 (size, usage, storage, result); `-replaceRegion` on an A8
  texture (region, bytesPerRow, nonzero byte count of the source); distinct texture `-setLabel:` strings (shows
  `path-buffer`, `memoryless-texture`, `buffer-client-storage`); pipeline creation whose label holds `_Ialp` or whose
  functions are `path_*` (once each, with the result); per commit, draws that bind an A8 texture.
- metal 0032 `sweetmetal_nomemoryless=1` (~10 lines): override `-supportsMemorylessRenderTargets` to NO. Risk: CA's
  offscreen path changes (no memoryless attachment 1); reversible by boot-arg.
- `metal_drv_test.m` item: A8Unorm upload + sample at an unaligned row (host softpipe first, then device metaltest).
- Viewport (separate): `sweetmetal_viewport=1`, carry `setViewport:` into `rwa_draw` -> `pipe_viewport_state`.
- Boot line is ~605 of 607 chars: two new flags need ~45 chars; drop or shorten `sweetoslog=...` (60 chars) for that boot.

## What the next boot must log
- Any `format 55` / storageMode 3 texture, the `path-buffer` label, and any `path_*` pipeline in backboardd.
- A8Unorm textures in backboardd: count, sizes, bytesPerRow, and whether their bytes are nonzero.
- With CC open: pipelines labelled `..._Ialp` and draws binding A8 textures in the same commit.

## User check-list (at the phone)
1. In CC: brightness sun visible, Wi-Fi/Bluetooth/orientation-lock glyphs missing, Wi-Fi off slash visible?
2. Battery: green fill visible but no outline and no nub on the right?
3. Any other ring/progress/outline UI missing (Timer module ring, Screen Recording dot ring, Settings > Battery chart)?

## Open questions
- What `ctx+0x100 -> +0x10` is (selects CPU A8 image vs span rects in `Shape::render_path`).
- When `render_shape`'s arg is true for strokes (`d4 < 0`), i.e. whether the GPU path renderer is ever chosen.
- Whether `-[_MTLDeviceFeatureQueries supportsMemorylessRenderTargets]` really answers YES on our device (inferred).
