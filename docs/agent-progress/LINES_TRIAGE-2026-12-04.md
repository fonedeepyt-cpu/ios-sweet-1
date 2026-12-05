# Lines triage (dashed rounded edges, blur dots), 2026-12-04 — host only

Fidelity: host static analysis and host `ir3_compiler -g 618` output. Nothing ran on the phone, nothing was drawn.
Artifact: QuartzCore `default.metallib` from `b2-0189.raw` (read-only attach, sha256 `11c74cc4...`, same as 0023),
dumped to the session scratchpad (not in git).

## What draws CoreAnimation's layers
- Every `com.apple.coreanimation.draw.*` pipeline is `fixed_vert_{lph,lpf}_{spc,gen}` + the uber-shader
  `fixed_frag_lph_cph` / `_cpf` (104 KB bitcode, 58 function constants, 5 varyings, 15 textures, 6 buffers).
- Per-image behaviour is chosen by FC `fc_image_function0/1` (46/47), `fc_coord_function0/1` (48/49), `fc_filter0/1`
  (62/63), or at run time from `config_buffer` (buffer 0, 52 bytes) when `fc_generic` (FC 0, default true).
- Coverage ("mask") image functions (switch in `fixed_frag_lph_cph`, ll ~1537):
  9 = rectangle edge AA, per axis `saturate((1-|c|)/max(fwidth(c),1e-4)+0.5)` in **f16** (`fwidth.v2f16`);
  10 = circle, `d=dot(c,c)`, same formula in f32; 11 = continuous corner (squircle approximation), `fwidth` inside
  `if (d >= 0.8)`; 12 = `supercircle_id0_image`.
- Dither: `noise_tex` sampled with constexpr sampler `.119` = repeat/repeat, nearest, normalized, no mip, at
  `uint2(position) / fc_noise_width` (FC 37); result `(n - 0.5) * noise_scale` added to colour. `noise_scale` is
  fragment buffer 5, **2 bytes** (one half). Gated by `fc_has_noise_tex` (22) / `fc_has_noise_scale` (9).
- `has_point_coord = fc_generic | (fc_vertex_layout == 2)`.

## Suspects checked (host ir3, Adreno 618)
| Suspect | Result |
| --- | --- |
| `fwidth` in a per-pixel branch (function 11) reads stale neighbour lanes | **Ruled out for the compiled code**: ir3 flattens the branch; `dsx`/`dsy` run before the `sel` (asm ~4670-4720). Same for a minimal Metal test (`div.metal`). |
| Derivatives under divergent flow elsewhere | Functions 9/10 sit in a switch on a uniform value; no per-pixel branch around them seen. |
| f16 derivatives | ir3 emits `dsx (f16)(x)hrN` (16 sites). Normal ir3 behaviour; not shown wrong. Not ruled out on hardware. |
| Helper lanes ended early (`(eq)`) | No `(eq)` in the output; helpers live to the end. `discard` is not used by `fixed_frag`. |
| Constexpr samplers | `.118` clamp/linear, `.119` repeat/nearest (noise), plain clamp/nearest; all normalized. No pixel-coordinate sampler. |

**No fragment-coverage bug was found.** Not examined: the vertex stage (`fixed_vert_lph_spc` does `f2f16`: seam positions
between the 9-slice pieces), the real FC values CA passes (never logged), and the dither inputs on the device.

## Side finding (performance, priority 1) — `experimental`, host only
Function constants are **not folded**: forcing FC 46 to 9, 10 or 11 changes one instruction (`mov.u8u8 hr43.x, 9`); the
whole uber-shader is compiled every time: 23 196 instructions, 16 483 non-nops, **48 full + 48 half registers**,
54 loops (`ir3_compiler -g 618`, `fc_generic=0`). If the device path does the same (not shown: the library runs
`finalize_for_gallium` and freedreno's passes, not this tool's), every CA pipeline runs the full uber-shader at low
occupancy. Likely cause: FC-derived values go through 8-bit `addrspace(2)` globals written by the static
initialiser (`@_ZL20fc_framebuffer_fetch` etc.) and NIR does not propagate them.

## Host tool changes (host Mesa tree only, `~/Developer/ios-sweet-work/metal-build/host/mesa-25.0.7`, not in git)
`ir3_cmdline.c`: `AIR_FC="index:value,..."` sets function constants; `load_point_coord` replaced by zero (fragment) so
the uber-shader compiles; NIR print only with `AIR_NIR_PRINT=1`. A rebuild from `mk-host.sh` drops them.

## Leads for the next slice
- L1 blur dots = visible dither: test by forcing `fc_has_noise_tex` (22) = 0 on the device. Gone -> inspect `noise_scale`
  (2-byte `setFragmentBytes`) and the noise texture format.
- L2 dashed edges: needs the real FC set and vertex data of a rounded-rect draw (plug-in capture), then host replay.
- P1 FC folding: confirm on the library path (host `air_metal_test`), then fold FC globals in the frontend.

## 2026-12-05: cause candidate found (host source; device test 0196)
- The dashes sit exactly on the mesh's triangle edges (macro photos p3/p4: slice borders, doubled at the corner
  piece, plus a 45-degree line leaving each corner = the corner quad's diagonal).
- The AIR path never sets `info.fs.needs_quad_helper_invocations` (no `nir_shader_gather_info`), so ir3 leaves
  PIXLODENABLE/LODPIXMASK off: no helper invocations, and `fwidth`/implicit-LOD samples read dead lanes in quads
  a triangle covers in part. The host `ir3_compiler` triage above could not see it: that tool's path is not the
  library's. Detail: RESEARCH_LEDGER (2026-12-05), `INVESTIGATE_LINES-2026-12-05.md`.
- Fix: metal 0027 (`finalize_for_gallium` sets the flag by `nir_gather_info.c`'s rules; `sweetmetal_nohelper=1` =
  old path). Self-test: metaltest 25 (fwidth over a two-triangle strip, all 4096 px checked).
- P1 (FC folding) is likely moot on the device: MTLCompilerService folds the constants before our compiler sees
  the bitcode (RESEARCH_LEDGER 2026-12-05). The host-only finding stands for the `AIR_FC` host tool only.
