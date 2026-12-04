# Next: lines, slice 2 - capture CA's real shader inputs (plug-in flag), then host replay

State 2026-12-04 (details: `LINES_TRIAGE-2026-12-04.md`, `VISIBLE_FAULTS-2026-12-04.md`, TEST_LOG last row):
- Phone root = `b2-0189.raw` + AirFair sync bundles disabled (0194; rollback `grow-test.raw`). Kernel 0181. Image 0194
  (scale 2, Metal). Boot-args ~600 of 607 chars (base args: TEST_LOG 0194 / git show a2aede4:docs/agent-progress/NEXT_PROMPT.md).
- Host triage done: CA draws everything with the `fixed_frag_lph_cph` uber-shader. Its edge/corner coverage code
  (image functions 9/10/11) compiles to sane ir3 (divergent `fwidth` flattened; no discard; no `(eq)`). No fragment
  coverage bug found. Not examined: vertex stage seams (`fixed_vert_lph_spc` f16), real FC values, dither inputs.
- Side finding (perf, host only): FCs are not folded, every variant compiles the full uber-shader (23k instr, 48 regs).

Proposed slice (one metal build, one flash of the root). Flash of `b2-0189.raw` + this payload via
`tools/metal-flash-test.sh`: APPROVED by the user on 2026-12-04 for this slice (previous session). CLAUDE.md wants the
confirmation in the current session: re-confirm in one line just before flashing (product `sweet`, rollback image
present, rung stated).
1. Plug-in boot-arg `sweetmetal_fc=<idx:val,...>` forcing function constants at pipeline creation (bisect tool), and
   a once-per-label log of every set FC value (lets the host compile the exact variants).
2. On the phone, with `sweetshot*` args removed for room: A = base; B = `sweetmetal_fc=22:0` (no dither noise texture).
   User checks blur dots and dashed edges. Dots gone in B -> dither (`noise_scale` 2-byte buffer 5 / noise texture).
3. With the logged FCs: host `AIR_FC` compile of the rounded-rect variant; if still clean, capture vertex data next.
Parallel option (host only, no device): confirm the FC-folding finding on the library path (`air_metal_test`).
Stop after each boot; TEST_LOG row; rewrite this file.

Other open items: Collections wallpaper (SpringBoard 'RGhA' bpe 8 rows not 128-aligned); native canvas needs no
`sweetmetal_async`; Files "On My iPhone"; AegirPoster aborts; rdar bar; sound/haptics.
