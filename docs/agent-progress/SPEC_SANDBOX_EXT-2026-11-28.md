# Spec: sandbox extension issue/consume (Files app "can't access storage"), 2026-11-28

Status: hypothesis with static evidence; not built, not booted.

## Symptom (user, 2026-11-28)
Files app cannot open the phone's storage; iOS does not detect the full storage.

## Evidence
- `LocalStorageFileProvider` (the "On My iPhone" provider,
  `/System/Library/Frameworks/FileProvider.framework/PlugIns/LocalStorageFileProvider.appex`,
  group `group.com.apple.FileProvider.LocalStorage`) is **never exec'd** in any log
  (`grep -a -l "exec LocalStorageFileProvider" logs/*.txt` = none), while `Files` and `fileproviderd` are
  exec'd in 0186r, 0187x, 0188a, 0188b. The group container exists on `work1.raw` but has only `Library/`
  (no `File Provider Storage/`).
- Kernel stand-in sandbox `bsd/kern/sweet_amfi.c` (patches 0050, 0107): op 5 (extension issue) and op 6
  (extension consume) return ENOENT. Logs: `SWEET Sandbox: tccd op 5` (first issue), `fileproviderd op 7`
  (release); op 6 never appears = nobody ever got a token to consume. FileProvider hands file access between
  fileproviderd, the extension and the app as sandbox-extension tokens, so every issue returns NULL.
- No Files/fileprovider CRASH lines (patch 0043) in 0186r-0188b: failure is silent, not a crash.

## ABI (static, iOS 16.7 dsc `cache/dsc-20H392`, `ipsw dyld disass`)
- `__sandbox_extension_issue` (0x1d1af4f98): mallocs 0x800, then `__sandbox_ms("Sandbox", 5, args)`, args =
  7 x u64: `[0] class (char*)`, `[1] type (u32)`, `[2] path/data (char*)`, `[3] flags (u32)`,
  `[4] out buffer (char*, 2048 bytes)`, `[5] pid (sxtw int)`, `[6] u32`. Returns the buffer (token string) on
  0, NULL + errno otherwise. Flag bit 0: token is the literal "invalid" and no syscall is made.
- `sandbox_extension_consume` (0x1d1af4ecc): "invalid" -> returns 0 without syscall; else args =
  `{char *token, u64 strlen+1, int64 *handle}`, `__sandbox_ms("Sandbox", 6, args)`; returns `*handle`
  (pre-set 0) on 0, -1 otherwise.

## Change (kernel, one patch, default off: boot-arg `sweetsbext=1`)
- op 5: copyinstr class (<=128) and path (<=MAXPATHLEN) when non-NULL; build a token in the real format
  `<64 hex>;00;00000000;00000000;00000000;000000000000001a;<class>;01;01000004;0000000000000000;<path>`
  (hex = any stable value; nothing validates it: the stand-in enforces nothing); copyout NUL-terminated to
  `[4]`, max 2048; return 0. On copyin failure keep ENOENT.
- op 6: copyin args, write a positive counter to `*handle` (`[2]`), return 0.
- op 7 already returns 0. Log the first 8 issues (`SWEET Sandbox: issue <proc> <class> <path>`).
No security change: the stand-in already allows every check; this only stops lying about tokens.

## Test (RAM boot, reversible)
0188a image args + `sweetsbext=1`; user opens Files -> Browse -> On My iPhone. Expect
`exec LocalStorageFileProvider` in the log and op 6 seen. Regressions to watch: tccd, SpringBoard count, metaltest 24/24.
Writer: opus-impl (kernel). Reviewer before build.
