# Research: Files app has no "On My iPhone" (LocalStorageFileProvider never exec'd), 2026-12-06

Status: research only. Fidelity: host analysis of (a) the army's read-only root mount (`rootro`, an image
copied back from the phone: file dates up to 2026-11-11, unified log of the Nov 8 and Nov 10 boots, i.e.
`seeded1.raw`/`work1.raw` lineage, TEST_LOG:125), (b) dsc 20H392 with `ipsw`, (c) kernel logs
0189u/0190/0194/0197a (grep). Nothing built or booted. No December userland log exists on the host.

## New diagnostic channel (the main result)
The root keeps the iOS unified log: `/private/var/db/diagnostics/{Persist,Special,Signpost,HighVolume,timesync}`
and `/private/var/db/uuidtext`. Copied into a folder `X.logarchive` plus `Info.plist` `{OSArchiveVersion=4}`,
macOS `log show --archive X.logarchive` reads it (one warning, "partial or missing metadata"). That gives
Error/Default os_log of every daemon. `sweetoslog` (0178) does not: 0 os_log lines teed in 0190/0197a
(only redwoodmetal's own fprintf reaches stderr), so OS_ACTIVITY_DT_MODE output never reaches the kernel ring.
Note: the army scratchpad was wiped mid-task; the log extracts are gone. Quotes below are copied from them;
to reproduce, mount the image read-only and rerun the predicate in "D1".

## Chain
| step | expected | observed (root image / logs) | evidence |
| --- | --- | --- | --- |
| 1 fileproviderd setup gate | `_computeUnlockedStatusAndSetup`: unlocked-since-boot AND `!BYSetupAssistantNeedsToRun()` -> `_setup`; else every XPC client is refused | at daemon start the buddy check fails; clients refused | unified log `[ERROR] denying connection because the device is not set up` x4 at 11-08 16:06:55.445, 11-10 13:43:18.847, 11-10 16:45:12.706 (searchd: Cocoa 4099, gives up after 3 retries). Code: `-[FPDServer listener:shouldAcceptNewConnection:]` 0x1c4a2632c (ivar +0x78 unlocked, +0x79 `isPastBuddy`), `-[FPDServer _computeUnlockedStatusAndSetup]` 0x1c4a4fa30 |
| 1a cause of the refusal | `BYSetupAssistantNeedsToRun` (0x1a3af1290) = `!sem_open("purplebuddy.sentinel")` on a customer build; SpringBoard creates the sentinel (`BYSetLaunchSentinel`) | race: fileproviderd checks 1.5-2.5 s before SpringBoard logs `Set Launch Sentinel` (13:43:20.350, 16:06:57.843) | `_LaunchSentinelExists` 0x1a3afd9dc; buddy prefs on root: SetupDone=1, SetupFinishedAllSteps=1, SetupVersion=11 |
| 1b recovery | recheck on every new connection (accept `_block_invoke_2` -> `_computeUnlockedStatusAndSetup`) and on `BYSetupAssistantFinishedDarwinNotification` | healed in all 3 archived boots | `-[FPDServer _monitorUnlockedStatus]` 0x1c4a4f8dc; step 3 times |
| 2 pkd discovery (`com.apple.fileprovider-nonui`) | LocalStorage among matches | `Completed discovery. Final # of matches: 8`, incl. `com.apple.FileProvider.LocalStorage` | unified log, fileproviderd 11-10 17:02:48 |
| 3 provider registration (`-[FPDProviderDescriptor initWithExtension:]` 0x1c4a285b8) | LS record; `groupContainerURLs[group.com.apple.FileProvider.LocalStorage]`; storage URL `<group>/File Provider Storage` | `registering: <FPDLocalStorageExtension ... uuid 83398EEB-DC5A-485B-B7DC-ED108349F3E4>` at 11-08 16:07:02.541, 11-10 13:43:21.829, 11-10 17:02:47.856 | unified log; LS csstore holds `{group.com.apple.FileProvider.LocalStorage: /private/var/mobile/Containers/Shared/AppGroup/AA24C479-...}` |
| 4 containers | group + plug-in data container | AppGroup `AA24C479-...` (only `Library/Caches`), PluginKitPlugin `9B0F9440-...`; both by MobileInstallation, uid 501 | MCM metadata plists |
| 4a `File Provider Storage/` | created lazily | absent - EXPECTED: `-[FPDDomain createRootURLWithCompletion:]` (0x1c4a61a08) creates it on first client request by launching the extension (`newFileProviderProxyWithTimeout:pid:` -> `itemForItemID:` -> `createRootByImportingURL:`) | disassembly |
| 5 Files asks fileproviderd for domains, shows "On My iPhone" | Files XPC -> domain list -> "On My iPhone" -> enumerate -> step 4a | NOT OBSERVED on host: Files never ran in the archived boots (its data container is empty); December boots have no userland log on the host | 0194 L3019, 0197a L7236 `exec Files` |
| 6 extension launch | on demand (step 4a / enumeration) | never in any boot - consequence of step 5 | no `exec LocalStorageFileProvider`; PhotosFileProvider exec'd only right after `exec MobileSlideShow` (0194 L4027-8, 0197a L7364-70) |

## First broken link
- Proven working on the copied-back root: steps 2-4 (pkd discovery, LS group container, provider
  registration, containers). The 0176 sandbox-extension path and step 6 are downstream; the missing
  `File Provider Storage/` and the missing exec are both consequences of no client request.
- The break is at step 5 (Files <-> fileproviderd) in the December boots: confidence medium that it is here,
  cause not proven. Static analysis cannot go further without a December unified log.

## Ranked hypotheses for step 5
1. H1 (medium): fileproviderd still refuses Files in December (`denying connection because the device is not
   set up` or the first-unlock variant, cold.1) - e.g. the sentinel or unlocked-since-boot never becomes true
   in that boot, or Files' first refusal is not retried by its domain observer. Falsify: D1, look for the
   denial at the time `Files` starts.
2. H2 (low-medium): Files receives domains but drops LocalStorage. Candidates: persona (pkd: `assigning to
   persona ID 1000 since it has no containing bundle` - LocalStorage only; UserManagement `Persona List failed
   ... Code=2` x17 in fileproviderd; `createRootURLWithCompletion:` switches persona via
   `generateAndRestorePersonaContextWithPersonaUniqueString:`), `isHiddenDefaultDomain` ->
   `FPDomainUnavailableError`, or a user-disabled state. Falsify: D1, Files/fileproviderd `[ERROR]` lines.
3. Ruled out (evidence above): pkd discovery, LS database registration, containers, MDM
   (`-[MCProfileConnection isLocalStorageAllowed]` 0x19ef79ad4 = !(Shared iPad && transient user)),
   AMFI/signature (extension is matched and registered), missing `File Provider Storage/`.

## Proposed fix
- D1, diagnostic, do first (layer: none on the device; host + recovery read; rung reversible, read-only).
  Boot the current image (0198a or 0197a args) unchanged; user opens Files -> Browse 2-5 min after the home
  screen and taps around. Then OrangeFox recovery, read-only: `userdata` = the HFS+ root at offset 0
  (`tools/metal-flash-test.sh:16-18`, raw2simg -> flash userdata). Either (a) if OrangeFox lists `hfsplus` in
  `/proc/filesystems`: `mount -t hfsplus -o ro` the userdata block device and `adb pull`
  `/private/var/db/diagnostics` (+ `/private/var/db/uuidtext` only for new UUIDs); or (b) copy the image back
  as was done for `seeded1.raw` (100 GiB now; slow). Host: build `X.logarchive`, then
  `log show --archive X.logarchive --style compact --predicate 'process == "fileproviderd" OR process ==
  "Files" OR process == "pkd" OR process == "LocalStorageFileProvider" OR subsystem == "com.apple.FileProvider"
  OR eventMessage CONTAINS "Sentinel"'`. No kernel flag, no boot-line room needed.
- F-H1 (only if D1 shows the denial at Files time): fix in the layer that feeds the gate - the AKS stand-in
  (`xnu/patches/0038`, `0055`) if `Not instantiating file providers until first unlock` appears, or the
  sentinel/SpringBoard ordering if `not set up` appears. Size and flag decided after D1.
  Dead end recorded: `ForceNoBuddy` cannot be used - `+[BYPreferencesController buddyPreferencesInternal]`
  (block at 0x1a3af20d0) returns nil unless `os_variant_has_internal_ui("com.apple.purplebuddy")`.
- F-H2 (only if D1 shows a persona/hidden error): root or UserManagement fix, decided after D1.
- Not proposed: any kernel sandbox change (0176 is not on this path).

## What the next boot must log
The kernel ring cannot carry os_log. The next boot needs only the user step above plus D1 afterwards.

## User check-list (at the phone)
1. Files -> Browse: which Locations appear (none at all / "Recently Deleted" only / others)? None = H1.
2. Browse -> "..." (top right) -> Edit: is "On My iPhone" listed but switched off?
3. Open Files once more 5 min later: same result?

## Open questions
- Does OrangeFox's kernel mount hfsplus read-only? (decides D1 a vs b)
- Does Files' domain observer retry after a refused first connection? (static, DocumentManagerUICore/Files;
  not analysed - the sources observer is not in DocumentManagerCore)
- Why OS_ACTIVITY_DT_MODE yields no stderr output (libsystem_trace condition) - matters for 0178 `sweetoslog`.
- The archived boots used the 16 GiB pre-December root; the 100 GiB grow (0188g) and later roots are not
  covered by this evidence.
