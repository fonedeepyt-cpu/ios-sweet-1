# Next: pick the next graphics fault (lines are fixed); close 0027 with warm + stress

State 2026-12-05 (details: TEST_LOG last section, RESEARCH_LEDGER last two rows, LINES_TRIAGE 2026-12-05 section):
- Phone root = `b2-0189.raw` + payload metal 0026 (FC log/force hooks, `sweetmetal_fc=`) + 0027 (helper
  invocations, `sweetmetal_nohelper=1` = old path) + metaltest 25 (rollback `grow-test.raw`). Kernel 0181, scale 2.
- Boot images `shim/out/shim-boot-0196a.img` (base + `sweetmetal_fc=log`), `-0196b` (nohelper), `-0196c` (no noise
  tex). Base args = 0196a minus `sweetmetal_fc=log` (TEST_LOG 0196a row); 579-601 of 607 chars.
- Dashed lines: FIXED (user, 0196a; back with `sweetmetal_nohelper=1`, 0196b). metaltest 25 catches the fault
  with no camera (125 px wrong on the diagonal when off, 0 when on). Blur dots: not seen since (inference: same fault).
- `sweetgpu_reboot=600` is enough for a user check; `sweetnull=backboardd,SpringBoard,metaltest` puts metaltest
  in the log (replaces `sweetfreeze_names`, iPhone Storage is fixed).
- Flash note: after every userdata flash (3 of 3) the recovery hop wedges USB; the user holds Power+Vol-down.

Open, by priority (user report 0196a): 1) PosterBoard: no iOS 16 wallpaper, Collections black (lead: SpringBoard
surface 525x1137 'RGhA' bpe 8 bpr 4208 refused, needs 128-byte rows, VISIBLE_FAULTS 0191s; user suspects the scale-2
canvas); 2) no widgets (WidgetExtension 0xDEAD10CC kills, TEST_LOG 0161a: check before blaming the GPU);
3) rdar:45025538 bar; 4) no sound, no haptics; 5) Files "On My iPhone" (iPhone Storage in Files);
6) metaltest 04 texture roundtrip failed once (0196c, CPU path, intermittent); 7) 0027 warm + stress
(job `--runs 20`, one flash) for Definition of done.

Proposed slice (user to choose): investigate 1) in bulk first (kernel surface rule + PosterBoard logs of 0196a,
haiku scout + opencode online), then one batch build, flag-gated, then boots. Fold 7) into the same flash.
Stop after each boot; TEST_LOG row; rewrite this file.
