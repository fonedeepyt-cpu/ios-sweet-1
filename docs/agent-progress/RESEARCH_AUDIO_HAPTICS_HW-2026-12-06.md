# Research: speaker, earpiece and vibrator hardware path (2026-12-06)

Fidelity: host only (stock DTB, `mkadt.py`, `cxnu-b2`, `rootro`, `logs/xnu-0197a.txt`, `dc28088/main`, `gpu-dana`,
published source). No device, no build. The iOS audio stack is out of scope (another agent covers it).

## 1. Symptoms (observed)

- User report 0197a: no sound, no haptics.
- 0197a boot-args (`logs/xnu-0197a.txt:286`): no `sweethaptic`, `sweetamp`, `sweetvaudio` or `sweetpmem`. The log has
  0 lines matching haptic, amp or adsp.
- Kernel tree (`cxnu-b2/bsd/dev`): no haptic, amp or PCM driver. `sweet_spmi.c:94` reads only (SID 0, battery and RTC
  peripherals). Touch has a GENI I2C FIFO engine on SE7 (`sweet_touch.c:26`).
- ADT (`tools/mkadt.py:184-216`): `/arm-io` = gic, wdt, disp0, optional wlan; no audio node, no `/product/haptics`.
- Root (`rootro`): `/private/var/local/fw` = `modem rmtfs rw` (no `adsp`), `/private/var/local/bin` = `wland` only.
  `/Library/Audio/Plug-Ins/HAL` is empty; VirtualAudio sits in `HAL.disabled`.

## 2. Hardware path

### OBSERVED: stock base DTB (`dtb/boot_unpacked/dtb`, decoded with `scratchpad/audio-haptics-hw/fdtdump.py`)

This blob is the SoC base only (`model "...SDMMAGPIE SoC"`, `board-id <0 0>`). The board nodes (amps, haptic,
status=ok on the I2C buses) live in the dtbo overlay, which is not in the repo.

- `/soc/qcom,spmi@c440000/qcom,pm6150@1/qcom,vibrator@5300`: `qcom,qpnp-vibrator-ldo`, 3.0 V (stock.dts:4162).
- `/soc/i2c@0x890000` = `qupv3_se4_i2c` (disabled in base); `/soc/i2c@0xa8c000` = `qupv3_se9_i2c` (disabled; `fsa4480@43`
  disabled). From `__symbols__`.
- `/soc/qcom,lpass@62400000`: `pil-tz-generic`, `qcom,pas-id 1`, `firmware-name "adsp"`, proxy `vdd_lpi_cx`/`vdd_lpi_mx`,
  `qcom,signal-aop`. `/reserved-memory/pil_adsp_region@95700000` size 0x1e00000.
- `/soc/qcom,glink/adsp`: transport smem, remote-pid 2, APCS mailbox channel 0x18, SPI 0xaa, channel `apr_audio_svc`.
- `/soc/qcom,msm-audio-apr/qcom,q6core-audio/{bolero-cdc (va 62f20000, tx 62ec0000, rx 62ee0000, wsa 62f00000), sound}`.
- `pri_i2s_sck_active` uses gpio49 and `pri_i2s_data0_active` uses gpio52, both with function `pri_mi2s` (LPASS pins).

### Published board source

LineageOS `android_kernel_xiaomi_sm6150` @ `e03e5ba2`, `arch/arm64/boot/dts/qcom/xiaomi/sweet/`:
- `sweet-audio-overlay.dtsi`:
  - Speaker amps on `&qupv3_se4_i2c`: `aw882xx_smartpa@34` "TOP" (reset tlmm 64, irq tlmm 93, channel 0) and
    `@35` "BOT" (reset tlmm 72, irq tlmm 56, channel 1).
  - `dai_mi2s0` is `qcom,msm-dai-q6-mi2s` with rx-lines 1 and tx-lines 2.
  - WSA macro disabled, `wsa-max-devs 0`. `wcd937x_codec` is an aux device (headset and mics).
- `sweet-sdmmagpie.dtsi:258`: `aw8624_haptic@5A` on `&qupv3_se9_i2c`, reset tlmm 4, irq `pm6150l_gpios 10`, CONT-mode
  parameters (`vib_f0_pre 2050`, `vib_cont_drv_lev 106`, `vib_cont_td 0xF06C`, ...). There is no supply property.
  The same bus carries `bq25970-standalone@66`.
- `configs/vendor/sweet.config`: `CONFIG_INPUT_AW8624_HAPTIC=y`, `# CONFIG_LEDS_QPNP_VIBRATOR_LDO is not set`.
  So the PM6150 vibrator LDO is not the motor (inferred).

LineageOS `android_device_xiaomi_sweet` @ `894ae0b`, `configs/audio/audio_platform_info_intcodec.xml`:
`SND_DEVICE_OUT_HANDSET` and `SND_DEVICE_OUT_SPEAKER` both use `interface="PRI_MI2S_RX"`. The earpiece is therefore
the TOP AW882xx, not a WCD EAR output (inferred; DC28088 `docs/audio-plan.md` says "receiver (TOP only)").

sm7150-mainline `linux` tag v7.2 @ `fd78d179`, `sm7150-xiaomi-sweet.dts` (BSD-3-Clause):
- Sound card: `q6asmdai MM1` -> `q6afedai PRIMARY_MI2S_RX` -> `awinic,aw88263s` @0x34 and @0x35.
- `remoteproc_adsp` is `qcom,sm7150-adsp-pas` with lcx/lmx power domains, `qcom,qmp`, and a glink edge `apr-v2` carrying
  q6core, q6afe, q6asm and q6adm. The ADSP region is overridden to 0x95700000 + 0x2600000.
- aw8624 appears only as a comment on i2c9, next to LN8000 @0x51 and bq2597x @0x66.
- No `aw88263s` match in that tag's `sound/soc/codecs/aw88*`.

### Drivers (all GPL-2.0, research only)

- Speaker amps: `techpack/audio/asoc/codecs/awinic/` (same Lineage commit). The chip ID register 0x00 is 16 bit, and the
  driver accepts PID 0x1852 or 0x2032 (`aw882xx.c:1295-1325`). It needs ACF `aw882xx_pid_{1852,2032}_acf.bin`, a vendor
  blob. `aw_dsp.c` sends the speaker-protection parameters to the AFE on PRI_MI2S; that part is optional.
- Vibrator: `drivers/input/misc/aw8624_haptic/aw8624.c`. ID register 0x00 reads 0x24 (`:3146`), and the driver
  resets the chip on gpio low then high (`:3116`). CONT mode (`aw8624_haptic_cont`, `:1638`) uses only DT values;
  RAM mode needs `aw8624_haptic.bin`.

### Answer: does the speaker need ADSP + APR + AFE?

Yes, for both the speaker and the earpiece. The amps take audio only on Primary MI2S (gpio49-52, function `pri_mi2s`),
which is the LPASS LPAIF. In every published sweet source (Xiaomi/Lineage, the mainline fork, DC28088) the ADSP drives
that interface through AFE port PRIMARY_MI2S_RX. No published source drives SM7150 LPAIF directly from the AP, and the
only AP-direct LPASS drivers are mainline `lpass-sc7180`/`sc7280` for ChromeOS firmware. Not proposed. The WSA and
SoundWire speaker path is disabled on sweet. The haptic needs only I2C plus one TLMM GPIO.

## 3. Prior art in the user's own remotes (decisive)

`dc28088/main` (a669078), and also `gpu-dana` and `dana/main`: 7 kernel patches and 23 `userspace/{adsp,audio}` files.
**None are on `gpu`.** All of it targets xnu-8796.
- Haptics:
  - xnu 0157 `sweet_haptic.c`: AW8624 on SE9 @0x5a, TLMM 4, CONT mode, `sweethaptic=1` reads only, `=2` test buzzes.
  - 0159 fault mask.
  - 0160 `/dev/sweet-haptic` fed by the HAL plug-in "Actuator" (`sweethaptic=3`).
  - 0198 fast start.
  - 0196 VirtualAudio HAL plug-in (`sweetvaudio=1`) and `tools/adt-add-haptics.py` (`/product/haptics`).
  - Evidence (their NOTES.md:2959, 2975, device, user by eye): "the tap haptics feels alright", "haptics works fine now".
- Speaker:
  - xnu 0197 `sweet_amp.c` ID probe (`sweetamp=1`).
  - 0214 amp control (`sweetamp=2`, SPDX MIT, "PID2032 register ABI from MiCode vendor_qcom_opensource_audio-kernel
    65be956"; ACF supplied privately).
  - 0215 CoreAudio PCM ring.
  - Userland `wland adsp`: PAS 1 + QMP + lcx/lmx + GLINK + APR + AFE/ASM/ADM over `/dev/pmem`; firmware in
    `/var/local/fw/adsp`; SweetAudio HAL.
  - Evidence (`docs/notes/speaker-line-2026-11-06.md:40`): the user hears YouTube through the built-in speakers on 0219,
    with low volume, stutter and a tail after pause.
  - Known faults there: 1 ms waits take 17-33 ms (timer coalescing, same note lines 6-15), and the ADSP raises
    ERR-FATAL `sensor_process ... SNS_REG_INIT` (their NOTES.md:1504).

## 4. Ranked hypotheses for "no sound, no haptics" on 0197a

| # | Hypothesis | Evidence | Confidence | Cheapest falsification |
|---|---|---|---|---|
| H1 | The `gpu` line never carried the drivers: no kernel haptic/amp/PCM code, no ADSP firmware or job on the root, no HAL plug-in, no `/product/haptics` | §1 and §3 | very high (static) | already checked by grep; a port plus a boot would confirm |
| H2 | After a port, haptics on SE9 could fail if ABL left SE9 without I2C firmware | 0157 checks `SE_FW` and stops | low (it worked on DC28088) | `sweethaptic=1` read-only log |

## 5. Proposed fix (smallest first; each behind its own default-off flag)

1. **Vibrator (S).** Port DC28088 0157+0159+0160+0198 into a new `xnu/patches/01xx-sweet-haptic.patch` (`bsd/dev/sweet_haptic.c`, about 700 lines).
   - Flag: `sweethaptic=1` (read-only ID 0x24), then `=2` (3 test buzzes), then `=3` (iOS).
   - Add `--haptics` to `mkadt.py` (`/product/haptics`, logic of `adt-add-haptics.py`) and the Actuator HAL plug-in
     (0196, `sweetvaudio=1`).
   - No firmware, no PMIC writes; the IRQ (PM6150L GPIO 10) is polled. Rung: **reversible** (RAM boot).
   - Caution: SE9 also carries bq25970 @0x66 and LN8000 @0x51 (charging), so only address 0x5a may ever be written.
2. **Speaker and earpiece (M as a port, L fresh).** Port 0197, then 0214 and 0215, as `sweetamp=1`, then `=2`.
   - The ADSP stays in userland `wland adsp` (needs `sweetpmem=1` and lcx/lmx in the PMEM_RPMH allowlist, which today
     covers WLAN rails only: `notes/agents/wifi-battery-branch.md:268-290`).
   - The user must copy the ADSP mdt/bNN (modem partition) and the awinic ACF (vendor) from their own phone. Never commit them.
   - Rung: amp ID probe **reversible**; ADSP load (TZ PAS, AOP QMP, LPI rails) **needs-recovery-path**. Keep the
     vendor volume ceiling (no protection algorithm in the AFE).
3. Boot line: `sweethaptic=3 sweetvaudio=1` adds 26 chars, and `sweetamp=2 sweetpmem=1` another 22. The line is about
   605 of 607 chars, so room must come from a diagnostic arg (e.g. `sweetoslog=...`, about 70 chars).
4. License gate before import:
   - 0157 states "register sequences from Xiaomi's sm6150 aw8624.c" (GPL-2.0).
   - The DC28088 repo has no licence file (`RESEARCH_LEDGER.md:114`), though 0214 files carry MIT SPDX lines.
   - The HAL plug-in derives from HackiOS (MIT).
   - Record all three in `RESEARCH_LEDGER.md`; the user decides.

| function | part + bus + address (DT node) | Linux driver + source | XNU must do | effort | risk |
|---|---|---|---|---|---|
| vibrator | Awinic AW8624 LRA, I2C 0x5a on qupv3_se9 `/soc/i2c@0xa8c000`; reset TLMM 4, irq PM6150L gpio10 | `drivers/input/misc/aw8624_haptic/aw8624.c` Lineage sm6150@e03e5ba (GPL-2.0) | GENI I2C (SE9 clock vote), GPIO 4 reset, ID 0x24, CONT init from DT values, GO bit; no fw/rails | S (port 0157-0198) | low-med: charger chips on the same bus |
| (unused) | PM6150 vib LDO `/soc/qcom,spmi@c440000/qcom,pm6150@1/qcom,vibrator@5300` | qpnp-vibrator-ldo, disabled in sweet.config | none | - | SPMI write + PMIC: needs-recovery-path, do not use |
| speaker amp | 2x AW882xx (PID 0x2032 per 0214; "aw88263s" in mainline fork), I2C 0x34 TOP / 0x35 BOT on qupv3_se4 `/soc/i2c@0x890000`; resets TLMM 64/72 | techpack `asoc/codecs/awinic` Lineage@e03e5ba (GPL-2.0) | reset, ID, vendor ACF profile, 48k/16-bit I2S, power-up, fault poll | M (port 0197/0214) | med: no AFE protection |
| earpiece | = TOP AW882xx @0x34, receiver profile (handset backend PRI_MI2S_RX) | audio_platform_info_intcodec.xml device@894ae0b | TOP only, receiver profile | S after speaker | same |
| codec | WCD9375 (wcd937x) via SoundWire to Bolero RX/TX/VA 0x62ee/0x62ec/0x62f2_0000: headset and mic only | techpack wcd937x, bolero; mainline `wcd937x.c` | not needed for speaker/earpiece | L | high |
| ADSP-LPASS | Q6 `/soc/qcom,lpass@62400000` PAS 1 "adsp", carve-out 0x95700000 (above it: XNU RAM from 0xb0000000, `mkadt.py:13`, inferred no clash); GLINK smem pid 2, APCS bit 24, SPI 170; APR `apr_audio_svc`; AFE PRIMARY_MI2S_RX gpio49-52 | mainline `qcom_q6v5_pas`, `qcom_glink_smem`, `apr`, `q6afe/q6asm/q6adm` (GPL-2.0); fork DTS fd78d17 | PAS init/mem_setup/auth (SMC), QMP `load_state adsp on`, lcx/lmx votes, SMP2P, GLINK, APR, AFE clock+I2S config+port start, ASM/ADM stream | L (M: port wland adsp + 0215) | needs-recovery-path; ADSP sensor ERR-FATAL |

## 6. What the next boot must log

`sweethaptic=1`: SE9 FW word, AW8624 ID 0x24, GLB_STATE. `sweetamp=1`: both amp IDs (expect 0x2032), SE4 FW word.
Later: wland adsp PAS status, QMP ack, GLINK `apr_audio_svc` open, AFE port start status 0.

## 7. User check-list (at most 3)

1. `sweethaptic=2`: three short buzzes about 45 s after boot? 2. `sweethaptic=3`: keyboard tap haptic felt?
3. Speaker milestone (later): tone or video audible from the bottom and top grilles?

## 8. Open questions

- The phone's dtbo is not in the repo: DC28088 0157 quotes f0_pre 208.0 Hz "from the phone's DT", Lineage has 2050
  (205.0 Hz). A read-only dtbo dump settles it. Fitted amp PID 0x1852 or 0x2032 (per unit?); 0214 implements 2032 only.
- ADSP sensor ERR-FATAL: does the ADSP need the sensor registry files to stay up?
