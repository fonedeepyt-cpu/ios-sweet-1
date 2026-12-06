# Research: iOS-side audio and haptics interface (2026-12-06)

Scope: what iOS 16.7 (20H392, iPhone10,3/D22AP identity) needs above the hardware to (a) stop mediaserverd dying,
(b) play system sounds into a working (even silent) output, (c) accept haptics. Sweet hardware (codec, amp, motor) is
out of scope. Fidelity: host-only static analysis (dyld cache via `ipsw`, read-only root mount, real D22AP ADT,
device logs). Nothing booted. Scratch: `/private/tmp/claude-501/s/693555101166/scratchpad/audio-haptics/`.

## Symptoms (OBSERVED)

- mediaserverd aborts once per boot, same unslid PC in three boots: `logs/xnu-0197a.txt:5535-5538`,
  `logs/xnu-0196a.txt:5831-5834`, `logs/xnu-0194.txt:4724`. Symbolized (`ipsw dyld a2s`, slide 0x3e754000):
  `__pthread_kill` <- `abort+124` <- `demangling_terminate_handler+300` <- `_objc_terminate+124` <- `std::terminate+52`
  (0x1d1ade3d4) <- `_dispatch_client_callout+36` (0x18db98794) <- `_dispatch_lane_serial_drain`. An uncaught C++
  exception thrown inside a dispatch block. The thrower is not in the log (mediaserverd stderr is not teed).
- `exec kbd` (keyboard daemon) precedes the abort within ~80 lines in all three logs (0197a ~5463, 0196a, 0194).
- `logs/xnu-0197a.txt:1531` `IOK SpringBoard: path IODeviceTree:/product/haptics -> none`; `:1685` same for
  `/product/audio`; `:5107` `IONameMatch vibrator -> none`; `:5108` `IONameMatch audio-actuator* -> none`.
- `:1285` / `:1304` backboardd waits on `Button Haptics Asset Interface` and `AppleSPUHapticsAudioDriver` (notify).
- User report 0197a: no sound, no haptics.
- Root: `/Library/Audio/Plug-Ins/HAL/` is empty; `VirtualAudio.plugin` sits in `HAL.disabled`
  (`tools/sweet-root-tweaks.py:110-116`). Earlier SIGSEGV with it enabled: `NOTES.md:1247` (ApplyBeamFormerPreference,
  VAD 'vdef' missing, "no /product/audio").
- `tools/mkadt.py:53-63,248-255` copies the D22AP `/product` *properties* only; its child nodes are dropped.

## How the stack is built on a real iPhone X (OBSERVED in artifacts)

1. Kernel: D22AP ADT has the Taptic Engine as an audio endpoint: `/arm-io/mca5/mca5a/audio-haptic`,
   `compatible=audio-data,actuator`, `data-sources` = "Actuator" @ 48000 Hz; speaker amp `/arm-io/i2c2/audio-speaker-top`
   (`audio-control,cs35l26`), codec `/arm-io/spi2/audio-codec` (`cs42l75`), calibration node
   `/arm-io/haptics-support-interface` (syscfg TCal/PSCl). Apple's kernel audio drivers publish them as IOAudio2 devices.
2. HAL (CoreAudio, in mediaserverd): matches `IOAudio2Device` (CoreAudio 0x1afb22d5e, loads `com.apple.iokit.IOAudio2`,
   private user-client ABI with kernel traps) and loads plug-ins from `/System/Library/Audio/Plug-Ins/HAL` (`.driver`,
   AudioServerPlugIn type `443ABAB8-E7B3-491A-B985-BEB9187030DB`, e.g. AppleUSBAudio.driver) and
   `/Library/Audio/Plug-Ins/HAL` (`.plugin`) (CoreAudio 0x1afb14e91, 0x1afb1acc2). It always has its own
   `Null_Device` (CoreAudio.framework/Info.plist `NullAudioDriverConfiguration`, transport 'null').
3. VirtualAudio.plugin (legacy AudioHardwarePlugIn F8BB1C28, /Library) builds the virtual devices (VADs) everyone
   routes to: `VirtualAudioDevice_Default/SystemLocal/SpeakerAlert/Actuator/...`. It does no IOService matching
   (imports only `IORegistryEntryFromPath`, `IORegistryEntryCreateCFProperty`, MG); reads `IODeviceTree:/product/audio`,
   `MGGetProductType` ("Unsupported product type" otherwise), `/Library/Audio/Tunings/D22/VAD/*.austrip`
   (present on the root, incl. `d22_actuator_general`, `d22_speaker_general`). It recognises physical devices by UID;
   strings present: "Speaker", "Hawking", "Actuator", "Codec", "Receiver"; "Could not find actuator port after 8 seconds
   of waiting"; "SerializationContext is ready. Allowing all devices".
4. Daemons: everything audio and haptic runs in **mediaserverd** (its plist serves `com.apple.audio.hapticd`,
   `SystemSoundServer-iOS`, `AudioSession`, ... under `#IfFeatureFlagDisabled CoreAudioServices/audiomxd`; no audiomxd
   binary on the root). No separate haptics daemon.

## How haptics are routed (OBSERVED, dyld cache 20H392)

- iPhone10,3 haptics = an **audio output device**: VAD `VirtualAudioDevice_Actuator` fed by the physical "Actuator" port.
- Vibrate/ringtone patterns: MediaExperience `_FigVibratorInitialize` (0x195a93b3c) uses libVibeSynthEngine if
  `_VibeSynthEngineHasHardwareSupport` (0x1f3eb3bfc) finds HAL device UID `VirtualAudioDevice_Actuator`; **otherwise**
  it falls back to `FigVibrator_IOKit`: `IOServiceGetMatchingService(IOServiceNameMatching("vibrator"))`
  (`_FigVibratorIsVibratorAvailable` 0x195a93ab0) and `IORegistryEntrySetCFProperties` on it
  (`_FVIOKit_StartIOServiceVibration` 0x195a42608, `_FVIOKit_StopVibrator` 0x195a428b4) with keys
  `hertz_millisecs` (CFArray: intensity dict `{intensity: SInt32}`, then on/off CFNumber ms entries), `repeat`.
- CoreHaptics: XPC `com.apple.audio.hapticd` (CoreHaptics 0x1af5a48d7) -> AVHapticServer in AudioToolbox ->
  `AQHapticOutputNode` needs the Actuator VAD ("AQMEIO_HAL for kVirtualAudioDeviceUID_Actuator not found!" 0x1a0aca035).
  No IOKit fallback. System-sound haptics go via `SSCoreHapticsPlayer` (CHHapticEngine), same need.
- MobileGestalt vibrator capability (libMobileGestalt sub_19c575448): IONameMatch `vibrator` || `audio-actuator*` ||
  `maggie-arc` -> the log's `:5107/:5108` misses. `/product/haptics` (D22AP: `closed-loop=1`,
  `supports-3rd-party-haptics=1`) is read by MG (4 call sites). Upstream claim (HakiOS `docs/ru/notes.md:1714`, not
  verified here): it yields `DeviceSupportsClosedLoopHaptics`, which makes Darwin play haptics as waveforms on "Actuator";
  without it Darwin looks for the legacy `vibrator`.
- backboardd's `AppleSPUHapticsAudioDriver` / `Button Haptics Asset Interface` matches: INFERRED newer-device (button
  haptics) paths, not needed for D22 identity.

## Ranked hypotheses: why mediaserverd aborts now

| # | hypothesis | evidence | confidence | cheapest falsification |
|---|---|---|---|---|
| H1 | No VADs exist (VirtualAudio removed); the first system-sound/keyboard-click/feedback request (kbd starting) hits a mediaserverd path (AudioToolbox SystemSoundServer / MediaExperience) that throws on the missing VAD inside a dispatch block | terminate-from-dispatch bt, `exec kbd` before all 3 aborts, no VAD can exist today | medium | tee mediaserverd stderr: libc++abi prints the exception type and what() |
| H2 | An unrelated mediaserverd subsystem (AirPlay, video queue) throws | none specific | low | same log |

The earlier (VirtualAudio enabled) SIGSEGV had a different root cause: VirtualAudio with zero physical devices.

## Proposed fixes (smallest first; none built)

- **F0 logging, no build**: add `mediaserverd` to `sweetnull=` and `sweetoslog=` (both exist: patches 0048, 0178).
  Needs 12-24 boot-line chars; the line is at ~605/607, so drop another name first. Rung: reversible.
- **F1 = S1 silent sink** (userland + root + ADT): new AudioServerPlugIn `SweetAudio.driver` in
  `/System/Library/Audio/Plug-Ins/HAL` publishing UID "Speaker" (2ch out, 48 kHz, samples discarded, volume control) and
  "Hawking" (1ch silent input; upstream says VirtualAudio will not build the speaker route without it); re-enable
  VirtualAudio (`sweet-root-tweaks.py --audio`, default old behaviour); `mkadt.py` copies the D22AP `/product/audio`
  child node (behind an option). Clock = mach_absolute_time. Size ~500-700 lines C, written from Apple's public
  AudioServerPlugIn.h (macOS SDK; the iOS SDK lacks the header). Gate: root-level (VirtualAudio without our devices
  crash-loops), so rung **snapshot-first** (userdata flash via `tools/metal-flash-test.sh`, rollback image); plug-in
  reads `sweetaudio=0` to publish devices but emit nothing to any kernel sink. Effort M.
- **F2 = S2a legacy vibrator** (kernel): an IOService published with name `vibrator` whose `setProperties` accepts
  `hertz_millisecs`/`repeat`; `sweetvib=1` logs requests only (mock rung), `sweetvib=2` drives the motor via the hardware
  agent's driver. Makes MG report a vibrator and gives kSystemSoundID_Vibrate + ringtone/alert vibration. Does NOT give
  CoreHaptics or UIKit feedback. Valid only while no Actuator VAD exists (i.e. before F3). ~150 lines. Rung: reversible.
- **F3 = S2b full haptics**: on top of F1 add UID "Actuator" (1ch out, 48 kHz) to SweetAudio.driver, copy D22AP
  `/product/haptics` in mkadt, kernel sink (char device or user client) for the waveform -> motor driver (other agent).
  Gives CoreHaptics, UIKit feedback, VibeSynth vibrations. Effort M + hardware. F2 and F3 are mutually exclusive by
  iOS design (VibeSynth wins when the Actuator VAD exists).
- S3 real speaker: plug-in "Speaker" output to a kernel sink -> ADSP/codec (roadmap C9). Effort L, high risk.

Reference code: HakiOS (`~/Developer/ios-sweet-work/upstream/hakios-xnu-kernel`): `userland/src/audio_plugin.c`
(1041 lines; MIT per its LICENSE; four devices Speaker/Hawking/Actuator/Codec; VirtualAudio kept enabled),
`drivers/haptic/hakios.haptic.c` (APSL-2.0; `/dev/hakios-haptic`, redwood AW86927 LRA). GitHub shows NOASSERTION;
army rule: research only, no code copied. Ledger row exists (`RESEARCH_LEDGER.md:101`).

## What the next boot must log

1. mediaserverd stderr + os_log (F0): the libc++abi line and the last 50 lines before it.
2. With F1: `sweetiolog=...,mediaserverd` to see `IODeviceTree:/product/audio` resolve; VirtualAudio "VAD Creation",
   "Allowing all devices"; no SIGSEGV/abort in mediaserverd for the whole run; plug-in's own one-line-per-device log.
3. With F2: one kernel line per `setProperties` (array length, first on/off ms, repeat).

## User check-list (max 3)

1. Press volume up/down: does a volume HUD appear (F1)?
2. Type a few characters in a text field: any keyboard freeze, and did mediaserverd abort (log)?
3. Settings > Sounds & Haptics > Ringtone > Vibration > tap a pattern: does the phone buzz (F2/F3) or the log show it?

## Open questions

- Exact exception type/what() of today's abort (F0 answers it).
- How a new bundle loaded into mediaserverd is trusted on this port (same path as redwoodmetal?).
- Whether VirtualAudio's D22 tables need "Receiver"/"Codec" too to avoid asserts (upstream ships Codec as well).
- Whether MG caches vibrator/closed-loop answers on userdata (no MobileGestalt cache found on the root mount).
- 0196a has 5 mediaserverd execs but one CRASH line: the other exits are unexplained (SIGKILL/jetsam not logged).
