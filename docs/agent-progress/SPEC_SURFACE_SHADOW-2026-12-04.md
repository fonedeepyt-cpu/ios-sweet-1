# Spec: owned shadow textures for IOSurfaces the GPU cannot take (metal 0026), 2026-12-04

Status: spec, not built. Fixes candidate cause of the black wallpaper; may cover glyph/mask faults.

## Evidence (0189u, real device; VISIBLE_FAULTS-2026-12-04.md)
- Kernel rule 0099 (`RedwoodGPU.cpp` surfaceBuffer) hands a surface to the GPU only if bpe 4, one plane
  and `bytesPerRow % 64 == 0` (A618 pitch alignment). Otherwise kIOReturnUnsupported (0xe00002c7).
- The kernel keeps caller rows (`SweetSurface.cpp` 622). CollectionsPoster's surface 10 (1x1 BGRA, bpr 16)
  is refused >2048 times in one boot; the wallpaper is black. SpringBoard makes 184x124 bpr 736, LA08
  glyph surfaces with 32-byte-aligned rows (Dana NOTES 2026-11-02: 480/224/736).
- Under GL (eagl) a refused surface was copied into a texture; under redwoodmetal
  `-newTextureWithDescriptor:iosurface:plane:` returns nil and CA draws nothing for that layer.
- Kernel 0177 lists every refused surface with its maker: read that log (0190) before building, to
  confirm the set of formats/sizes this must handle.

## Change (userland/metal/0026-surface-shadow.patch, flag `sweetmetal_shadow=1`, default off)
Tree: `~/Developer/ios-sweet-work/metal-build/donor/userland/src` (has 0001-0025). Files: redwoodmetal.m,
redwooddrawable.m (message text only).
1. `-newTextureWithDescriptor:iosurface:plane:` (redwoodmetal.m ~3959): when `rwd_texture_for_surface`
   fails AND the flag is on AND the descriptor is read-only (usage has neither ShaderWrite 0x2 nor
   RenderTarget 0x4), type 2D, sampleCount 1, mipmapLevelCount 1: make an ordinary texture with the
   same descriptor (the path of `-newTextureWithDescriptor:` ~3336, so the XR alias applies the same way),
   attach the IOSurface to it (CFRetain), and fill it once. Otherwise behave exactly as today (nil).
2. `RedwoodMetalTexture` gets `_shadowSurface` (retained, NULL when not a shadow), `_shadowPlane`,
   `_shadowSeed`. `-dealloc` CFReleases it. A method `-redwoodRefreshShadow` returns at once when
   `_shadowSurface == NULL` or `IOSurfaceGetSeed()` equals `_shadowSeed`; else: IOSurfaceLock(read-only,
   &seed), base = GetBaseAddressOfPlane (GetBaseAddress when the surface has 0 planes), rows =
   GetBytesPerRowOfPlane (or GetBytesPerRow), check `rows >= width * bpp` and
   `rows * (height - 1) + width * bpp <= IOSurfaceGetAllocSize`, then the existing
   `-replaceRegion:mipmapLevel:withBytes:bytesPerRow:` (which takes rw_lib_lock; mesa.texture_write
   orders itself against queued GPU work in Gallium), IOSurfaceUnlock, store the seed.
   IOSurface functions by `dlsym(RTLD_DEFAULT, ...)`, resolved once, as redwooddrawable.m does for
   IOSurfaceGetID; if any is missing, no shadow (log once).
3. Call `-redwoodRefreshShadow` where a texture is bound for reading: render encoder fragment and vertex
   texture binds (~6960, ~7242, and the array forms), compute `setTexture:atIndex:`, blit encoder copies
   whose source is a texture. Nowhere else.
4. Logging: first time per call site with RW_AGAIN: `shadow: IOSurface %u %ux%u '%4.4s' rows %u -> owned
   texture`; count refills and bytes and print them with the existing periodic stats if there is one,
   else every 256th refill. Fix the stale text in redwooddrawable.m: 0xe00002c7 also means "rows not a
   multiple of 64 / not one 4-byte plane" (kernel rule 0099), not only wrapped client memory.

## Known limits (accept, document in the patch)
- Draws are replayed at -commit (metal 0011), the refill happens at bind time: draws of an earlier,
  uncommitted command buffer of the same process may see the newer content. One frame early, not torn.
- CPU copy per content change: fine for 1x1 and glyph atlases; a full-screen surface that changes every
  frame would cost ~5 ms per change (750x1624x4). Count it.
- Multi-plane YUV surfaces are out of scope (refuse as today; log).

## Tests
Host: `tools/metal-host` softpipe if it can create an IOSurface stand-in; else build-only.
Device (root flash under standing approval, one boot, flag on vs off by boot-arg): wallpaper visible
(user), glyph/rounded-edge lines (user, photo), `shadow:` lines and refill counts, 0177 refusal lines
unchanged in kernel (the kernel still refuses; userland now copes), metaltest 24/24, no panic, swaps/s
not worse than 0189u.
