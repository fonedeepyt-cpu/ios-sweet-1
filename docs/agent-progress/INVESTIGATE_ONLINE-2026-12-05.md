# Online research brief (2026-12-05) — read-only, web sources only

Context: Metal on an Adreno 618 through Mesa 25.0.7 freedreno/ir3 (gallium, a6xx). Our own AIR->NIR frontend
never ran `nir_shader_gather_info`, so `info.fs.needs_quad_helper_invocations` stayed false, ir3 left
`need_pixlod`/`need_full_quad` false and fd6 wrote SP_FS_CTRL_REG0 PIXLODENABLE=0, LODPIXMASK=0. Symptom: dashed
lines along every triangle edge where the fragment shader uses `fwidth`. Fix being tested: set the flag.

Answer with URLs (Mesa GitLab commits/issues/MRs, freedreno docs, mailing lists, blog posts). Say "not found"
when not found. Do not edit any file.

1. On a6xx, what exactly happens without PIXLODENABLE / LODPIXMASK: are helper lanes not launched, or launched
   but not kept alive? Any Mesa commit or issue that documents it (e.g. turnip/freedreno "helper invocations",
   "pixlod", "lodpixmask", "needs_quad_helper_invocations", "need_full_quad").
2. Known Mesa bugs where a frontend that skips `nir_shader_gather_info` (rusticl, clover, nine, zink, etc.) lost
   `needs_quad_helper_invocations` and got wrong derivatives on freedreno or another driver. How was it fixed?
3. Any known Adreno/ir3 issue with half-precision (f16) derivatives (`dsx`/`dsy` on half registers) or with
   coarse vs fine derivatives that could also give edge artifacts.
4. Apple CoreAnimation / QuartzCore Metal shaders: any public description of its dither (noise texture,
   `noise_scale`), or of blur artefacts ("dot pattern") when its shaders run on a non-Apple GPU.

Return: one short table per question `finding | URL | relevance (one line)`, then at most 5 bullets of advice.

## Result (2026-12-05)
opencode (DeepSeek V4.1 Flash) ended in `ECONNRESET` again before its final answer. Leads it found (URLs from its
trace, not re-checked by the lead): zink MR 28466 "zink: call gather_info during shader creation"; a Mesa fix for a
frontend that lost its `nir_shader_gather_info` call (`4e797ac530b0`, issue 8117); a turnip fragment shader dump
with `needs_quad_helper_invocations: true` (issue 8673). Consistent with metal 0027; the fix stands on the device
result (TEST_LOG 0196a/b), not on these.
