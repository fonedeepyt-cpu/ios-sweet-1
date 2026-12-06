# Research: wallpaper (Collections, thumbnails, XR bands, AegirPoster), 2026-12-06

Read-only. Phone not used. Sources: logs `xnu-0191s/0192x/0197a.txt` (grep), root `rootro` (read-only),
dsc 20H392 (`ipsw dyld`), Mesa 25.0.7 (`~/Developer/ios-sweet-work/metal-build/ios/mesa-25.0.7`).
OBSERVED = log line, file:line or dsc address. INFERRED = marked.

## Summary table

| symptom | path in the stack | covered by 0029/0183? | remaining cause (ranked) | evidence | fix + flag |
|---|---|---|---|---|---|
| Collections (iOS 16) not drawn | CollectionsPoster (WallpaperKit appex) loads `7400.WWDC_2022-375w-812h@3x~iphone.wallpaper`: 3 CA packages, plain CALayers with PNG contents (HEIC converted by sweet-root-fixes.py), colorMatrix/hueRotate filters, sourceAtop; layer tree rendered by backboardd | Partly. 0183 shares the LA08 masks refused in 0197a, but 0191s was black with NO CollectionsPoster refusal | 1) screen-configuration dependent, mechanism open (0191s 750x1624@2x black; 0192x XR 828x1792@2x drawn, same kernel 0179/userland, no smallfmt) 2) LA08 masks refused (0197a only, 0183 fixes) 3) one jetsam per-process-limit kill (0197a) | see H1-H3 | first get the poster's own log (CFLOG_FORCE_STDERR, below); cheap A/B: 0198a at `SWEET_SCALE=xr` vs `=2` |
| no wallpaper thumbnails | PosterBoard snapshots via `+[IOSurface(BaseBoard) bs_IOSurfaceWithWidth:height:options:]` ('RGhA' from PaperBoardUI `PBUICALocalRenderer pixelFormatForBSIOSurfaceOptions:`); SpringBoard 0.7x 'RGhA' surface over client memory | 0029: probably NOT (0x0 is the caller's size, not CA's); 0182/0183: NO for the wrapped SpringBoard surface | 1) snapshot size 0x0 asked by the caller (poster content/scene has no size; INFERRED) 2) SpringBoard 525x1137 'RGhA' wrapped surface refused every frame 3) asset-catalog ASTC images: 0029 refuses ASTC layouts | T1-T3 | T2: userland shadow copy for read-only imports of refused wrapped surfaces (`sweetmetal_shadow=1`, SPEC_SURFACE_SHADOW, opus-impl) |
| black bands at XR (0192x) | Collections drawn at XR, cut by black horizontal bands with thin coloured lines | NO | open; candidate: partial upload/coherency of large CA images (TEST_LOG 0192x note); `gpu_cleanall=1` did not change the glyph lines (VISIBLE_FAULTS) | TEST_LOG.md:745 only | none proposed yet; needs a 0198a XR boot + photo |
| AegirPoster abort (uncaught NSException) | AegirPoster -> NanoUniverse Aegir renderer -> Metal; earth/star textures are ASTC in `NanoUniverse.framework/*.art` | NO | 1) ASTC 6x6/10x10 textures refused by redwoodmetal -> earth draw fails -> command buffer error -> exception (thrower unknown) | A1-A4 | ASTC LDR texture support in redwoodmetal (`sweetmetal_astc=1`); capture the reason (`sweetmetal_exc=1` or CFLOG_FORCE_STDERR) |

## Collections not drawn

- H1 (medium on "config dependent", low on mechanism). OBSERVED: TEST_LOG.md:742 (0191s, SCALE=2) "Collections
  posters black (preview black, grey placeholders)"; TEST_LOG.md:745 (0192x, XR) "Collections wallpaper and gallery
  previews drawn but with black horizontal bands". Same kernel 0179, both without `sweetmetal_smallfmt`. In 0191s
  the only refusal is SpringBoard 'RGhA' (not CollectionsPoster). The iOS 16, Clownfish and Stripe collections ship only
  `375w-812h@3x`, `393w-852h@3x`, `430w-932h@3x` bundles (`/Library/Wallpaper/Collections/*`); Bokeh is generic.
  `tools/mkadt.py:122` sets display-scale 2 under scale2, so the device class string is "375w-812h@2x~iphone"
  (WallpaperKit format "%.0fw-%.0fh@%@x~%@", dsc 0x1b244cf26). The "ignore logical screen class" default
  (`-[NSUserDefaults(WKAdditions) wk_ignoreLogicalScreenClassForWallpaperBundle]`, 0x1b23c8e60) is gated by
  `sf_isInternalInstall`: not usable. INFERRED: bundle selection or asset scale differs per config; XR (414w-896h@2x)
  is not shipped either, so pure class matching does not explain XR drawing. Mechanism OPEN.
  Decides it: CollectionsPoster's WallpaperKit lines "Looking for default wallpaper based on deviceProductType ...
  logicalScreenClass" / "No wallpaper bundle found at URL" (dsc 0x1b2451a21 / 0x1b2450a4b). They are os_log and do
  not reach the tee today (0 CollectionsPoster lines in 0197a with `sweetoslog`).
- H2 (covered by 0183). 0197a only: backboardd refuses CollectionsPoster LA08 142x142 bpr 288, 174x174 bpr 352,
  264x134 bpr 544 (xnu-0197a.txt:3512-3522, thousands). The same surfaces existed in 0192x
  (xnu-0192x.txt:1814-1825) but were never imported (no smallfmt), and 0192x drew. So `sweetmetal_smallfmt=1`
  turned them from "not imported" into "imported and refused". 0183 bit 16 rounds them to 64.
- H3 (low). `CRASH CollectionsPoste ... reason ns 1 code 0x7` (xnu-0197a.txt:5174-5177) = jetsam namespace,
  per-process memory limit (INFERRED from xnu JETSAM_REASON_MEMORY_PERPROCESSLIMIT = 7). Decoded @3x layers are
  ~29 MB (Head 1105x1160, Leg 1326x1160, Arm 1326x1326, Body 1271x1823, Head Mask 650x683, all RGBA8). Once only.
- Not the cause: `-newTextureWithBytesNoCopy:` returns nil (RW_ONCE, xnu-0197a.txt:2232). In QuartzCore
  `MetalContext::update_texture` (0x188483cb0) it is used only for texture type 0x09 = GPU-compressed data
  (PVRTC 160-167 / ASTC 204-218, gated by device bits at +0xa3c), and nil is NOT retried (cbz -> skip at
  0x188484004). It matters for asset-catalog ASTC images (T3), not for PNG layers.

## Thumbnails

- T1. The 6 failed PosterBoard creates are named "BaseBoard" (xnu-0197a.txt:3248-3256): that name is BaseBoard's
  `+[IOSurface(BaseBoard) bs_IOSurfaceWithWidth:height:options:]` (IOSurface+BaseBoard.m, dsc 0x18ddcf266; selector
  referenced by PosterBoard.framework 0x1c1895960 and PaperBoardUI 0x1b0d868de). Width/height 0 come from the caller
  (snapshot of a poster whose content/scene size is 0; INFERRED). FINDINGS_0197 section 1 ties them to the nil texture
  layout; that link is not shown (CA's CompressedImage does not create IOSurfaces named "BaseBoard").
- T2. SpringBoard 525x1137 'RGhA' bpr 4208 is made "around client memory" (xnu-0197a.txt:5075, 4784496 bytes =
  4208*1137) and refused (5083, 7324, 7349, 7627, 8175). 0182 bit 4 and 0183 skip surfaces with IOSurfaceAddress,
  so 0198a still refuses it. (FINDINGS_0197 "bit 4 not exercised" is wrong: it was excluded, not absent.)
  XR had the same (580x1255 bpr 4640, xnu-0192x.txt:4809). 0.7x scale = PosterBoard/SpringBoard snapshot (INFERRED).
- T3. CA's CompressedImage path is ASTC/PVRTC only: `CompressedImage::new_image_with_texture_data` (0x18835864c)
  maps `CGImageTextureDataGetPixelFormat` 186..218 to a code; if !CADeviceSupportsASTC it logs "%s compressed
  texture not supported on this device, falling back to software"; else `new_mtl_texture_layout` (+1184).
  CADeviceSupportsASTC = `MGGetBoolAnswer("ji56BO1mUeT7Qg9RO7Er9w")` (0x1883944b4), true for D22AP (INFERRED).
  So layouts are asked for ASTC formats; 0029 refuses formats `rwd_format_of_metal` does not know (ASTC) -> still
  nil. Next boot: 0029's "first 8 layouts" lines name the formats -- that line decides T3.

## AegirPoster

- A1 OBSERVED: before each abort, "pixel format 198/190/208 is one of the ASTC compressed formats" (xnu-0197a.txt
  3306, 3320-3322), "the draw failed: aegir_earth_fsh reads texture 5 and 5 textures were bound", then libc++abi
  "terminating due to uncaught exception of type NSException" (around 3387). MTLPixelFormat 190 = ASTC_6x6_sRGB,
  198 = ASTC_10x10_sRGB, 208 = ASTC_6x6_LDR (QuartzCore's table at 0x188483e50 uses 0xd0 = 208 for 6x6 LDR).
- A2 OBSERVED: `NanoUniverse.framework/*.art` = 8-byte header (fmt, mips, w, h u16) + data. Sizes match ASTC with
  full mip chains exactly: c3a/c3n/c4n 4096^2 13 mips ASTC 6x6 = 9,961,536 B; c3e/c4a 3072^2 12 mips 6x6 =
  5,592,432 B; s1a 4096^2 13 mips ASTC 10x10 = 3,589,696 B (starfield, format 198 follows the starfield pipeline).
- A3 Backtrace (unslid, `ipsw dyld a2s --slide 0x3e754000`): pthread_kill <- abort <- demangling_terminate_handler
  <- _objc_terminate <- std::terminate <- _dispatch_client_callout <- _dispatch_block_invoke_direct <-
  __FBSSERIALQUEUE_IS_CALLING_OUT_TO_A_BLOCK__ <- -[FBSSerialQueue _targetQueue_performNextIfPossible].
  The thrower's frames are gone (terminate at the noexcept callout). NanoUniverse's own texture failure only logs
  ("failed to create texture", __NUNAegirCreateTexture.cold.1, os_log_error); textures have a nullTexture fallback
  (`textureWithProviderDelegate:uuid:nullTexture:`). Thrower and reason: OPEN.
- A4 Adreno 618 samples ASTC LDR natively: Mesa `src/freedreno/fdl/fd6_format_table.c:324-352` (_T_ entries
  ASTC_4x4..12x12 and _SRGB, texture-only); turnip `src/freedreno/vulkan/tu_device.cc:372`
  `textureCompressionASTC_LDR = true` (HDR false, :475). Linear layout: `fd6_layout.c:250-252`
  pitch0 = align(nblocksx * cpp, 1 << pitchalign), cpp = 16 for ASTC; explicit linear pitch alignment
  `fd6_layout.c:181-202` = 1 << ((log2(16) - 2) + 6) = 256 bytes.
- Fix (userland Metal, flag `sweetmetal_astc=1`, default off; MIT Mesa tables, no GPL): map MTLPixelFormat ASTC LDR
  and sRGB (186-200, 204-218) to PIPE_FORMAT_ASTC_*; size/pitch in 16-byte blocks; replaceRegion copies block rows
  (bytesPerRow = ceil(w/bw)*16); refuse HDR (222+). Texture-only, no render target. Needs a host test of the block
  arithmetic and a metaltest sampling an ASTC 4x4 texture. Risk rung: reversible (boot-arg). Same flag can make
  0029's layout serve ASTC (block arithmetic) and `-newTextureWithBytesNoCopy:` copy compressed data once
  (CompressedImage memory is not rewritten after decode; INFERRED, check before relying on it).

## Capturing the NSException reason (AegirPoster, mediaserverd)

- 0178 injects OS_ACTIVITY_DT_MODE, but extensions wrote 0 os_log lines in 0197a (only redwoodmetal and libc++abi
  reach the tee). CoreFoundation and libsystem_trace both read `CFLOG_FORCE_STDERR` (dsc 0x187112451,
  0x19c9d3330); CF's "*** Terminating app due to uncaught exception '%@', reason: '%@' *** First throw call
  stack" is 0x187115951. Option A (kernel, small): 0178 also adds `CFLOG_FORCE_STDERR=1` (no new boot-arg).
  Option B (userland, sure for Metal processes): redwoodmetal installs `objc_setUncaughtExceptionHandler` chaining
  the old one, printing name, reason and callStackReturnAddresses (`sweetmetal_exc=1`). mediaserverd may not load
  Metal: A covers it.

## Viewport lead (from the lead; wallpaper relevance only)

911 lines, all backboardd: "viewport rectangle is not implemented (asked for 232x80 at 0,0 of a 464x160
attachment)", also 116x40, 58x20, 64x192 / 480x64 / 768x256 families: 1/2, 1/4, 1/8 sub-rects at 0,0 = a downsample
pyramid in one texture (blur). Ignoring the viewport draws each level over the whole attachment. Affects blurred
backdrops over the wallpaper (lock screen, editor, dock), not the Collections layers (their caml has no blur).

## Next boot must log

1. 0029: the first 8 layouts with pixel format (ASTC or not) in PosterBoard/CollectionsPoster/SpringBoard.
2. 0183: "rows 288 -> 320 (sweetgpu_share bit 16)" for CollectionsPoster, and no CollectionsPoster "not shared".
3. The NSException reason line (option A or B) for AegirPoster.
4. CollectionsPoster WallpaperKit lines (needs option A): which bundle/screen class it loads.
5. SpringBoard 'RGhA' wrapped surfaces still refused (expected; T2).

## User check-list (at the phone, max 3)

1. Lock screen with the iOS 16 (WWDC 2022) wallpaper: drawn, black, or banded?
2. Add New Wallpaper gallery: do the Collections and Astronomy thumbnails show?
3. Astronomy (Earth) poster: drawn or blank?

## Open questions

- Why 0192x (XR) drew Collections and 0191s (SCALE=2) did not; decided by item 4 above or an A/B boot.
- Who throws in AegirPoster after the failed earth draw (item 3).
- Whether PosterBoard's snapshot surface stays 0x0 once the poster draws (T1 depends on H1).
