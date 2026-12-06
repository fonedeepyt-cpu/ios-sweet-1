# Research: widgets (home screen / Today) after 0197a, and review of metal 0030 (2026-12-06)

Fidelity: static review of the patch and donor tree, logs of one real-device boot (0197a), static dsc 20H392 (ipsw).
Nothing built or run. 0030 has no host test (air_metal_test.c has no devupload case; TEST_LOG has no 0030 entry): `not-tested`.

## Symptoms (observed)
- User 0197a: no widgets.
- `logs/xnu-0197a.txt`: 62 chronod draws refused, all `buffer 1 of mask__vertex` (offsets 5116 x38, 5124 x9, 1300..4384)
  or `path_exterior_vertex` (168, 408, 2664); first at :1779. No fragment-stage refusal in chronod. (18 more refusals
  are AegirPoster `aegir_earth_fsh reads texture 5`, not widgets.)
- :2956 chronod `a texture over a buffer was asked for ... not over a buffer this driver already holds` (RW_ONCE, so
  the real count is unknown).
- chronod makes 310x310 / 658x310 / 658x1070 BGRA IOSurfaces (:1728, :2957, :2963) = small/medium widget at @2x.
- Notes WidgetExtension 0xDEAD10CC x5 (:2506, :3817, :4559, :5149, :5837), each a new pid; also 0196a :2542.
  Locked file: `/var/mobile/Library/Caches/com.apple.notes.objectcreation.lock`, "not in allowed directories: (null)".
- chronod wrote no os_log text despite `sweetoslog=...chronod` (only driver lines; 228 `|chronod|` lines, all redwood*).
- CalendarWidgetEx burning CPU >50% over 180 s (:5164).

## Key static facts (dsc 20H392)
- `mask__vertex` and `path_exterior_vertex` are RenderBox shaders (strings 0x1e694adba / 0x1e694afdd, image RenderBox;
  `RenderBox.framework/default.metallib`), not CoreAnimation ones. chronod renders widgets with RenderBox
  (ChronoKit `LayerSnapshotter`, `AnyLayerSnapshotter<RBLayer>`), i.e. SwiftUI widget content -> RBLayer -> Metal.
- RenderBox per-frame vertex/uniform ring: `RB::Device` ctor 0x1e6919518: size = `RB_BUFFER_SIZE` env, default
  0x10000 (64 KiB), clamp 16 KiB..4 MiB (`RB::parse_byte_size`). Regions are 4-byte aligned -> the unaligned offsets.
- Images: `RB::TextureCache::prepare(RenderFrame&, CGImage*, Params)` (0x1e68f8f8c) asks
  `minimumLinearTextureAlignmentForPixelFormat:` (0x1e68f9244), allocates an MTLBuffer (0x1e68f9308), draws the CGImage
  into it with CG, then `RB::Texture::alloc(Device*, Buffer*, ...)` (call 0x1e68f96a0) ->
  `-[MTLBuffer newTextureWithDescriptor:offset:bytesPerRow:]` (0x1e68b14ec). On nil it goes to 0x1e68f9820 with no
  fallback to the plain alloc+replace path -> the image is dropped. On reuse (0x1e68f92f4 -> 0x1e68f94c0) RB rewrites the
  SAME buffer and skips `Texture::replace` (0x1e68f96e8): it relies on the texture ALIASING the buffer.
- CA's `MetalContext::copy_image_to_texture` (0x18848426c) also calls `newLinearTextureWithDescriptor:...` but returns
  false on nil (0x1884844cc) and CA falls back: harmless.
- DEAD10CC: `NoteContext._objectCreationLock` is an `ICExclusiveLock` (Notes.framework). RunningBoard builds the
  allowed list from the process's `dataContainerURL` (RBXPCBundleProperties/RBContainerManager); "(null)" = the
  extension has no data container, so its Caches resolve to /var/mobile/Library/Caches and any held lock is "system".

## Part A: metal 0030 review (`userland/metal/0030-device-readonly-upload.patch`, donor `tools/mesa/air/air_metal.c`)
| binding path | handled? | evidence | bug risk |
|---|---|---|---|
| setVertexBuffer:offset: (+ setVertexBufferOffset:, setVertexBuffers:) | yes | offset recorded redwoodmetal.m:7006-7018, judged at draw; check_bindings :3816 -> buffer_offset_ok :2838 with vert_ssbo_written (:6966, :7841); bind_stage_inner copy :4020-4059 | low: same inputs re-judged at :4031 |
| setFragmentBuffer:offset: | yes | :6962, :7834 | low |
| setVertexBytes / setFragmentBytes / compute setBytes | n/a | newBufferWithBytes at offset 0 (redwoodmetal.m:7047-7063) -> aligned | none |
| argument-buffer members | yes | argbuf_member :2901 takes ssbo_written (:3008, :3793, :3977); member r->index == NIR binding (air_to_nir.c:1590, :1675) | low |
| compute dispatch | yes | ssbo_write_mask :3304, check_bindings :4356, bind_stage | low |
| vertex-descriptor streams (generated vertex) | n/a | pipe vertex buffers, not SSBOs; vert mask = ALL (:6963) | none |
| write detection | yes | ssbo_write_mask :248: store_ssbo/ssbo_atomic(_swap) always carry an immediate binding (air_to_nir.c:608, air_intrinsics.c:746); deref/other global stores -> ALL (:276) | low (conservative) |
| copy + bind | yes | u_upload_create(PIPE_BIND_SHADER_BUFFER) :4036, u_upload_data aligned to ssbo_offset_align (64 on a6xx, freedreno_screen.c:565) :4040, unmap before set_shader_buffers :4234, refs dropped in bind_stage :4254 | low |
Concrete issues (none blocks the chronod case):
1. Cost: copy = whole rest of the buffer (`left`, :4026). With RB's 64 KiB ring that is ~59 KiB per refused draw
   (offset ~5 KiB), read from the buffer's CPU mapping (likely write-combined: slow reads). 62 such draws in the boot
   -> fine for chronod; a risk if RenderBox runs per frame elsewhere. `r->size` (air.buffer_size) is not used to cap it
   (the constant path does, :4096). Measure: log bytes copied per commit with passlog.
2. Hazard comment :2798 says "earlier in the same command buffer"; draws are replayed at -commit (redwoodmetal.m:5752)
   and with `sweetmetal_async=1` (on in 0197a) the PREVIOUS command buffer may still be on the GPU, so its writes are
   missed too. Same as the constant path; irrelevant to RB (CPU-written vertices). Fix the comment.
3. No host test, though the spec asked for one (air_metal_test.c: unaligned read-only served, written refused).
4. Boot line: 0197a's args were 602 chars; `sweetmetal_devupload=1` (+23) and `sweetmetal_layout=1` (+20) need room.
Verdict: correct for chronod's refusals (static, high); sufficient to clear the 62 logged refusals (medium); NOT
sufficient for widgets with images (Part B #1), and draws were never exercised past this check, so later failures are
possible.

## Part B: other widget blockers (ranked)
| # | blocker | evidence | confidence | fix + flag |
|---|---|---|---|---|
| 1 | RenderBox images dropped: texture over a buffer refused, RB has no fallback | log :2956; redwoodmetal.m:4493-4501 returns nil; RB 0x1e68f96a0 -> 0x1e68f9820 | high that images drop; medium that widgets need it (any SF Symbol/icon/photo drawn as CGImage) | redwoodmetal.m + contract: `rwa_texture_from_buffer` = 2D linear resource over the buffer's own BO at offset/pitch (alias; the import already exists for IOSurfaces via resource_from_handle, air_metal.c:1743-1755). Fallback if the BO cannot be imported: texture + copy at creation AND re-copy from the buffer at every replay that binds it (RB reuses by rewriting the buffer). Flag `sweetmetal_buftex=1`. minimumLinearTextureAlignmentForPixelFormat: must answer what the alias path honours (read from the screen/fdl6, not guessed). opus-impl, medium. |
| 2 | Logged refusal (fixed by 0030) | 62 lines | high | 0030 `sweetmetal_devupload=1` |
| 3 | Unknown failures after the vertex check | draws never got past it | medium | next boot logs (below) |
| 4 | Notes widget killed at suspend (0xDEAD10CC) | lock path above; allowed dirs (null) | high on cause; low impact: Notes widget only, relaunched each time | container provisioning for plug-ins (no data container); not GPU; no flag proposed now |
| 5 | No chronod/ChronoKit logs | 0 os_log lines | high | logging, not a fix: same gap as CollectionsPoster |
Longer-term alternative to 0030's copy (covers written buffers, no copy): bind at offset & ~63 and add the remainder
to every SSBO offset of that slot via a per-draw driver uniform (NIR pass on load/store_ssbo/ssbo_atomic offsets).
Flag `sweetmetal_ssbobias=1`, compiler, opus-impl. Only if #1-cost or a written buffer shows up.

Risk rung for all of the above: reversible (userland library, flag-gated, RAM boot).

## What the next boot must log
- `devupload: ... served as a copy` lines (first 8) and 0 chronod `draw failed ... mask__vertex/path_exterior_vertex`.
- Turn the texture-over-buffer RW_ONCE into a counted log (first 8: format, size, offset, bytesPerRow) so the number of
  dropped RB images is known.
- Any new chronod `draw failed` text (the checks after the vertex buffer have never run for RB).
- chronod surface content: a non-zero-pixel count of one 310x310 chronod surface at use-count -1 (proves drawing
  without the user's eyes).

## User check-list (at most 3)
1. Swipe right from the first home page (Today view): do widget cards show text/shapes? Any blank card?
2. In a widget that has icons or images (Weather, Batteries, Photos): are the icons/pictures missing while text shows?
3. Notes widget (if present): content or placeholder?

## Open questions
- Is the buffer's BO exportable for an aliasing import (RedwoodGPU / redwood-drm shim), or only IOSurface IDs?
- Does RB run in SpringBoard/Control Centre too (missing glyphs)? Grep `mask__vertex` there once logs exist.
- Why CalendarWidgetExtension spins >50% CPU.
