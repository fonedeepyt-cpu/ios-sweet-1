# Research: UI stutters at 750x1624@2x, 60 Hz (2026-12-06)

Fidelity: host analysis of real-device kernel rings (`logs/xnu-*.txt`) and source reading. Nothing built,
nothing booted. All causes below are `not-tested` as fixes. Scripts (scratch, not durable):
`/private/tmp/claude-501/s/693555101166/scratchpad/stutters/persec.py`, `corr.py` (per-second parse of
`SWEET FPS` lines; events are mapped to the second of the next `SWEET FPS` line). "Busy second" = >= 30
swaps unless stated. `tools/sweet-fps-summary.py` was run on 0188a/0194/0196a/0197a (avg/p50 below).

## 1. Symptoms (OBSERVED)

- User: 0197a "no freezes, many stutters (as before)" (`FINDINGS_0197-2026-12-05.md:4`); 0194 "all smooth"
  (`TEST_LOG.md:747`); 0174s "extremely smooth, some freezes" (`TEST_LOG.md` 0174s row). "As before": not a new regression.
- Swap rate is NOT lower in 0197a: normal avg/p50 34.7/39 (0194), 31.8/29 (0196a), **39.7/46 (0197a)**.
- What the log can see per second (`SweetFramebuffer.cpp:1559`): swaps, longest swap gap, `late` = swap gaps
  > 20 ms (`:2158`), presents, `waited for the GPU` = ticks whose pending swap was not drawn (`:1415`).
  No per-frame data exists in these boots (`gpu_ts`, `passlog`, `touch_lat` all off since 0189v).

| boot | busy s | swaps/s | presents/s | stale ticks/s | starved s (presents < swaps/2) | late gaps/s (>= 40 swaps) |
| --- | --- | --- | --- | --- | --- | --- |
| 0185b (synthetic swipes) | 220 | 44.4 | 40.7 | 3.7 | 0 % | 8.4 |
| 0188a (synthetic swipes) | 221 | 44.7 | 44.3 | 0.3 | 0 % | 7.7 |
| 0174s (user, "extremely smooth") | 23 | 49.4 | 36.6 | 15.3 | 13 % | 14.1 (n=20) |
| 0194 (user, "all smooth") | 145 | 48.0 | 25.7 | 22.8 | 43 % (all in s 300-449, iPhone Storage open) | 7.2 |
| 0196a (user) | 157 | 48.6 | 38.8 | 10.2 | 10 % | 8.2 |
| 0196c (user) | 317 | 48.3 | 44.8 | 4.4 | 2 % | 8.2 |
| 0197a (user, "many stutters") | 300 | 48.3 | 32.6 | 16.2 | 22 % | 8.4 |
| 0192x (XR 828x1792) | 241 | 57.0 | 9.5 | 38.5 | 87 % | - |

Two independent stutter kinds are visible: (S1) display-side: CoreAnimation swaps but the panel does not get
the frame (presents << swaps); (S2) CA-side: ~8 swap gaps > 20 ms per busy second in EVERY boot, synthetic included.

## 2. Ranked causes

| # | cause | evidence | confidence | cheapest falsification | fix + flag |
| --- | --- | --- | --- | --- | --- |
| 1 | **Present starvation (S1).** The vsync tick shows a swap only if its GPU work is done at that instant (`drawn()` -> `topaz_surface_drawn(s, 0)`, one look, zero patience: `SweetFramebuffer.cpp:1368`, `RedwoodGPU.cpp:467-478`); a not-done frame waits a full 16.7 ms and is dropped if a newer swap arrives (`swap()` overwrites `fPending`, `:2145`; requeue only if `!fDirty`, `:1386`). With async completion CA swaps right after commit, so when its swap lands a few ms before the tick every tick misses | 0197a L4615: `60 swaps (17 ms longest, 0 late), 0 presents (... 60 waited for the GPU) ... GPU 5 ms pending (fence 30540)` + `waiting swap 3800 layer 0 surface 3: GPU fence 30540`; same at L4671 (0 ms pending, fence 32385 vs surface 32383), L4691, L4700, L5128. CA is paced perfectly (0 late) while the panel shows 0-9 frames/s for 1-7 s runs (s 170-187, 212-243, 600+). The pending frame's fence is the newest submission and is done or <= 5 ms from done at the stats instant (`redwood_gpu_pending_ms`, `SweetAdreno.cpp:657`). Same mechanism as 0192n (native, total starvation) | high (mechanism, code + log); medium that it is the user's "stutter" (0194 had 43 % starved seconds and was called smooth: a slow screen) | one boot with fix A: in starved windows presents/s must rise to ~swaps/s; stale ticks become "late presents" | **A (kernel, SweetFramebuffer.cpp, ~40 lines): `sweetfb_late=N`** (default 0 = today): a tick that finds the frame not drawn hands it to the presenter thread (0145 code, started when the flag is set), which waits on the fence up to N ms (`topaz_surface_drawn(s, N)`, already supports a timeout and drops `gGPULock` while sleeping) and presents it; superseded only if the next tick finds a newer *drawn* swap. Flip (0170) waits for the latch before writing (`flipWait`), so no tearing. N = 6. **B (alternative): `sweetfb_prev=1`** keep the previous swap record; at a tick whose newest swap is not drawn, present the newest drawn older one (never older than what is shown). Rung: reversible (RAM boot) |
| 2 | **CA misses its 16.7 ms deadline ~8x a busy second (S2)**, worse in blur passes | late gaps/s in busy seconds 7.2-8.4 in every boot incl. synthetic 0188a (7.7). 0197a busy seconds with a blur-pyramid marker (`viewport rectangle is not implemented`): late 16.8/s, swaps 50.1 (n=14) vs 7.5/s, 53.4 without (n=198); 0196a 15.7 vs 7.9 (n=3, weak). backboardd commit-to-completion (async line): 9.2-10.5 ms in user sessions (0189u, 0191s, 0192x, 0194, 0196a/b/c), 4.4-6.4 ms in synthetic runs (0186r, 0188a, 0189), 7.5 ms (0197a). Kernel walk 505-536 us x ~3.4 submissions a frame (summary tool) | medium (constant, measured per second only; per-frame cost split unknown) | next boot with `gpu_ts=1`: if exec + queue per frame << c2c, the time is CPU/lock/poll, not GPU | no fix proposed without per-frame data; candidates in order: fewer submissions per frame (each ~0.5 ms walk + hand-off), metal viewport (below), `SWEET_CPUMAX=1` (0.5 ms, FPS_INVESTIGATION 6) |
| 3 | **Ignored viewport in blur pyramids** (`redwoodmetal.m:7101-7117` in the donor: the draw covers the whole attachment; logged once per encoder via `printf`+`fflush`) | 911 lines 0197a / 523 0196a / 76 0194, all backboardd; sizes 232x80, 116x40, 58x20 of 464x160, 240x32..30x4 of 480x64 = downsample chains; bursts up to 123/s (0197a s 478) during the late-gap-heavy seconds of row 2. Count grows with use of blur UI, not with uptime as such | medium as a correctness bug (each level overwrites the whole texture: wrong blur), low as a time cost (<= 4 x 74k px a pyramid; ~120 tee writes/s) | rate-limit the line only: if blur seconds keep 2x late gaps, the logging is innocent (expected) | **C (metal): `sweetmetal_viewport=1`** set the Gallium viewport (`set_viewport_states` scale/translate from `MTLViewport`) instead of complaining; also caps the per-pass print. Correctness first; frame time gain unproven |
| 4 | **CollectionsPoster LA08 refusal storm** co-located with starvation | `SWEET GPU: N surface refusals so far` every 4096: 4096@s139 ... 49152@s242 (~900/s), 53248@s600 .. 69632@s616 (~1000/s); 0194/0196a never reached 4096. Busy seconds inside those windows: presents 17.2/s of 51.9 swaps, 59 % starved; outside: 38.4 of 46.9, 8 % starved | low-medium as a cause (may be a marker of the lock-screen poster being animated) | **0198a (kernel 0183, rows to 64) is the test**: refusals vanish; if starvation stays in those windows, #1 alone explains it | covered by 0183 (built, not booted) |
| 5 | Software 60 Hz grid not locked to the panel (`vsync 60 Hz on a fixed grid`, `SWEET FLIP: guard off (no usable timing engine)` L1331-1332): a beat between grid and panel refresh would give periodic double-shown frames | inference only; cannot be measured (no scan position) | low, untested | read-only: does the MDP status register 0170 already reads carry an INTF vsync bit? Must come from Linux `dpu_hw_interrupts.c` for SM6150, not guessed | none now |

## 3. Leads falsified (at 1 s resolution)

- (1) `sweetoslog` tee: 1,196 teed lines in 618 s from the 4 daemons (AegirPoster 942, chronod 228, PosterBoard 26);
  backboardd is not in the list; serial=0 (no UART). Busy seconds with teed lines: late 9.1 vs 8.0, stale 13.9 vs 22.0. No effect.
- (2) metal 0027 helper invocations: 0196b (`sweetmetal_nohelper=1`) vs 0196c (helpers on): c2c 9506 vs 9663 us,
  late gaps 13.3 vs 8.2 per busy second, presents/swaps 45.4/49.9 vs 44.8/48.3. No measurable cost.
- (3) Crash-loop respawns: AegirPoster (18 aborts 0197a, 3 in 0194), lskdd (132 execs), fairplayd.H2/bluetoothd
  (59 each, every ~10 s), xpcproxy (~1/s) are in every boot incl. smooth ones. 0197a busy seconds with an
  AegirPoster event: late 8.5 vs 8.4, longest gap 64.6 vs 91.2 ms, stale 6.6 vs 20.7. No alignment.
- (4) Fixed clocks / thermal: no DVFS (no ramp), SWEET THERM 46-55 C over the whole boot, no throttle. The render
  thread is bound to cpu 7 (A76) by default (`sweetfb_bind`, `SweetFramebuffer.cpp:889-897`). Not a stutter source.
- (5) Completion seen only at the tick: TRUE for the display (row 1), not for the app poller (~0.3-0.4 ms a poll).
- `vsync timer 399-450 ms` seconds (26 in 0197a) are display-off periods (`SWEET FB: display off`, L5285, L7670), not stalls.

## 4. Proposed changes (smallest first; none written)

| id | layer, files | flag (default off) | size | risk rung |
| --- | --- | --- | --- | --- |
| A | kernel `iokit/Kernel/arm/SweetFramebuffer.cpp` (tick not-drawn branch, presenter) | `sweetfb_late=6` (15 chars) | ~40 lines | reversible (RAM boot); review: presenter/tick races on `fPresentBusy`, refs of `fPresentRef` |
| B | same file, alternative to A | `sweetfb_prev=1` (15 chars) | ~50 lines | reversible; surface reuse by CA must be checked (a recycled surface has a newer `drawn` fence, so it is skipped) |
| C | metal library (`air_metal.c` draw path + `redwoodmetal.m setViewport`) | `sweetmetal_viewport=1` (22 chars) | ~30 lines | reversible (userdata flash of the payload: snapshot-first) |
| D | kernel diagnostic (below) | `sweetfb_ftrace=1` (17 chars) | ~60 lines | reversible |

Boot line: 0198a uses 603 of 607 chars. A or B need 15: drop `sweetoslog=chronod` (19) once 0198a's chronod check is read.

## 5. What the next boot must log

- `gpu_ts=1` (exists, 0165/0171; 9 chars): queue/exec per submission in a user session (last measured 0188a, synthetic).
- D `sweetfb_ftrace=1`, one line a second: histogram of swap-to-done at the tick (done before / 0-2 / 2-5 / 5-10 /
  >10 ms after), swaps replaced while not drawn (dropped frames), present-interval histogram (17 / 33 / 50 / more ms),
  and the swap's phase before the tick (0-2 / 2-5 / 5-10 / >10 ms). This decides A vs B and S2's split.
- From 0198a as built: rerun the busy-second table above (starved %, refusal windows) to test row 4 for free.

## 6. User check-list (at most 3)

1. Wake the phone and unlock: does the lock-screen wallpaper / unlock animation hitch or hold still for a second?
2. Open and close Control Centre and a folder five times: smooth, or regular hitches?
3. Scroll Settings for 10 s: count visible hitches (rough number).

## 7. Open questions

- Why CA's swap lands just before the tick (phase-locked): CA gets only VSYNC notifications, no swap-complete or
  present timestamps (`TEST_LOG.md` 0172p verdict), so its own latency feedback may think every frame is on time.
- Whether a pending framebuffer's `drawn` fence is also bumped by later submissions that only read it
  (`RedwoodGPU.cpp:1950-1960` sets `drawn` for every named buffer); D's phase/latency bins answer it.
- Why user sessions show c2c 9-10 ms against 4-6 ms in synthetic runs (content, other GPU clients: 0197a 202
  submissions/s in busy 5 s windows vs 62 in 0188a).
