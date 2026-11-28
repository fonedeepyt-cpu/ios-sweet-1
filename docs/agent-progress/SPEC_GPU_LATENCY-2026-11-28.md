# Spec: xnu 0171 `sweet-gpu-latency` (diagnostic, gated by existing `gpu_ts=1`)

Date 2026-11-28. Why: 0185b2 (real device) shows GPU busy ~20 %, exec 2.2 ms mean a submission (0165), but
commit->completion 10.9 ms (metal 0017 async) and kernel submit-to-seen-done ~10 ms. Where do ~8 ms go:
before the GPU starts (queue/kick/CP wait) or after it ends (detection)?

## Behaviour (only when `gpu_ts=1`; otherwise no code path changes)
1. At the ring write of a submission (where the fence is assigned and the WPTR written; the same place 0083's
   seen-done statistics take their start time) store `redwood_gpu_now_ticks()` (0165, CPU read of CP always-on
   counter) in a kernel-side array indexed like 0165's 64 timestamp slots (`fence % 64`).
2. Where 0165 accounts a finished submission (`ts_exec += end - start`), and where 0083's done_seen loop sees it
   done, add up per submission, in counter ticks:
   - `queue` = GPU start - CPU ring-write ticks (clamp negatives to 0, count them),
   - `exec`  = end - start (already there),
   - `seen`  = CPU ticks when first seen done - GPU end (clamp, count negatives).
   Also the max of each.
3. Extend the existing `GPU timestamps (0165)` IOLog line (keep it under 256 chars, or add one new line
   `RedwoodGPU: latency (0171): queue X us mean / Y max, exec ..., seen ... over N, neg q/s A/B`), ticks -> us at 19.2 MHz.
4. No new hardware access: only the CPU read of the always-on counter that 0165 already does. No register writes.

## Deliverable
Edit only `~/Developer/ios-sweet-work/cxnu/iokit/Kernel/arm/{SweetAdreno.cpp,RedwoodGPU.cpp}` (working tree, no commit).
Comment tag `0171`. Host compile check as for 0170. Lead makes `xnu/patches/0171-sweet-gpu-latency.patch` (diff vs HEAD for these files).
