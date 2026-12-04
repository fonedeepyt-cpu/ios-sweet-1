# Upstream status 2026-12-04

Method: `git fetch dipa dc28088 dana`, `gh api repos/<r>/forks`, `gh api repos/dipa-studio/ios-sweet/compare/main...<owner>:<branch>`.
OpenCode could not run: it has no provider credentials (`opencode auth list`: "No authenticated integrations"). Reddit was not checked; it still needs a logged-in OpenCode or a human.

| source | last push | what changed | relevance to our list (brightness, wallpaper, Files, glyphs, sound, GPU) | credibility |
|---|---|---|---|---|
| dipa-studio/ios-sweet main | 2026-10-23 | nothing new | none | upstream base |
| DC28088/ios-sweet main | 2026-11-27 (a669078) | SpringBoard on GPU notes, bicubic as linear, MPS workaround: already in UPSTREAM_STATUS-2026-11-28 | already surveyed | commits only, no device logs here |
| DanaTheScripterAlt/ios-sweet main | 2026-11-21 | 0249 jetsam limits boot-arg: already surveyed | none new | commits only |
| github.com/snexxo4ek/ios-sweet | 2026-12-04 | Wi-Fi WCN3990 build (`wifi.yml`, wlan firmware 4 MB, patch 0013 skips servreg RESTART_PD while wlan_pd is uninit); touch k6a variant uses PM6150L L7C | Wi-Fi (priority 2), not on the current list | active, CI only, no result seen |
| github.com/muratcan5757-arch/ios-ginkgo | 2026-12-02 | Redmi Note 8 (ginkgo) port: shim GPU power-up (GPUCP clocks, SMMU CB0 identity table, GDSC order) | GPU power-up on another SoC (SM6125); only a reference | 52 commits, no device evidence checked |
| github.com/Zent-0/ios-sweet | 2026-12-04 | Redmi Note 7 (lavender) overlay, machine config | other device | uploads only |
| github.com/samadomenico010/ios-sweet | 2026-11-30 | QEMU virtio-mmio/blk fixes (M3) | emulator rung, none for the device | commits only |
| github.com/andott28/ios-sweet, vvirei333, VikTDD06/ios-rtwo, forks of DC28088 and Dana | to 2026-12-04 | CI registration only, or not ahead of dipa main | none | n/a |

Findings: nothing new for brightness, wallpaper, Files, glyphs or sound. The only fresh device work is snexxo4ek's Wi-Fi line (servreg / wlan_pd); read it when Wi-Fi comes up in the priority list.
