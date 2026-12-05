# Investigation brief: dashed triangle-edge lines and blur dots (2026-12-05)

Read-only. Do not edit, build, or touch the phone. Answer with file:line evidence only; say "not found" when not found.
Symptom (user photo, real device): thin dashed lines run along triangle edges of CoreAnimation rounded-rect meshes
(axis-aligned slice borders AND the 45-degree quad diagonals at corners); a fine regular dot pattern over blur.
CA's fragment shader computes edge coverage as `saturate((1-|c|)/max(fwidth(c),1e-4)+0.5)`.

Trees (all read-only):
- M = `~/Developer/ios-sweet-work/metal-build/ios/mesa-25.0.7/src` (the device build of Mesa + libredwoodair)
- A = `M/compiler/air` (AIR -> NIR frontend and Metal library: air_to_nir.c, air_intrinsics.c, air_metal.c, air_run.c)
- D = `~/Developer/ios-sweet-work/metal-build/donor/userland/src/redwoodmetal.m` (the Metal plug-in, ObjC)
Skip: any `build/` directory, `.git`, logs, the repository's `logs/`.

## Q1 helper lanes (derivatives at triangle edges)
1. Where does A emit derivatives (`nir_ddx`, `nir_ddy`, fwidth) and implicit-LOD texture sampling?
2. Does anything on the device path set `info.fs.needs_quad_helper_invocations` for such a fragment shader, or call
   `nir_shader_gather_info` on it? Trace: A (shader creation in air_metal.c: how the NIR reaches
   `pipe->create_fs_state`, IR type NIR or TGSI) -> `M/gallium/drivers/freedreno/ir3/ir3_gallium.c` ->
   `M/freedreno/ir3/ir3_nir.c` / `ir3_shader.c` / `ir3_context.c` -> `M/freedreno/ir3/ir3_compiler_nir.c` (~5776)
   -> `M/gallium/drivers/freedreno/a6xx/fd6_program.cc` (~165 `lodpixmask`, `pixlodenable`). One line per hop.
3. Any other place that sets `need_pixlod` / `need_full_quad` (e.g. ir3_legalize.c DSXPP macro).

## Q2 other info fields gather_info would fill
List the `nir->info` / `info.fs` fields that ir3 or freedreno a6xx READ for a fragment or vertex shader
(e.g. inputs_read, outputs_written, system_values_read, textures_used, uses_discard, uses_sample_shading,
fs.uses_sample_qualifier, fs.needs_*, bit_sizes_*). For each: does A set it by hand (file:line) or not.

## Q3 dither inputs (`half noise_scale`, fragment buffer 5, 2 bytes via setFragmentBytes)
1. In D: `setFragmentBytes:length:atIndex:` (and vertex/compute twins). What happens for length 2: copied, rounded
   down, rounded up, padded? Follow it to the library's constant/UBO upload (search A for the upload; patch notes
   say "ubo-upload-size").
2. In A: how a 16-bit (`half`) load from a constant/device buffer is translated (load_ubo/load_global/load_ssbo,
   bit size, alignment), and in `M/freedreno/ir3` how a 16-bit UBO load is lowered.

## Q4 noise texture
In A: how `air.sample_texture` with a constexpr sampler (repeat, nearest, normalized) is built, and how
`[[position]]` is delivered (pixel_center_integer, origin). In D: the texture formats the plug-in maps for R8Unorm,
RG8Unorm, RGBA8Unorm (MTLPixelFormat 10, 30, 70) and whether any is mapped to an sRGB or different format.

## Return
One table per question: `item | file:line | what the code does (one line)`. Then max 5 bullets "suspicious".
Stop when all four tables are filled.

## Result (2026-12-05)
- `scout` (haiku), all four tables: Q1 confirmed (no gather_info on the AIR path, flag never set by hand);
  Q3 the plug-in copies the 2 bytes as is, ir3 widens a 16-bit UBO load to 32 bits plus extract (bits kept);
  Q4 formats 10/30/70 map to R8/R8G8/R8G8B8A8 UNORM, sRGB separate. Nothing suspicious in the dither inputs.
- opencode (DeepSeek V4.1 Flash, plan agent): ended in `ECONNRESET` (no internet) before its answer; its trace
  had reached the same gather_info gap. Partial cross-check only.
- Lead: verified Q1 hop by hop in the source and `a6xx.xml`; fix = metal 0027, test = metaltest 25.
