# Sweep report, 2026-12-05

Scope: agent-facing notes, mainly what changed or was contradicted since the 2026-11-21 sweep (previous report:
git `5e4dd86`). Report only, nothing else edited. Checker: an independent read-only sonnet agent given neutral
claims (C1-C22); its evidence was spot-checked (C8, C10, C12, C14, C18, C20, C21).
Fidelity: host (repo, git history, `check-patch.py`). The phone was not touched.

Another session committed `0bb6697` (xnu 0182, its spec and brief) while this ran. State files may move again.

## 1. Outdated

### 1a. Whole file (the only archive candidate)

| File | Claim | False now | Reason gone | Checker |
| --- | --- | --- | --- | --- |
| `docs/agent-progress/00_KICKOFF.md` | "Today is Phase 0 only ... Do not edit functional code" (paste-this prompt) | Phase 0, 1, 1b done (`PROJECT_STATE.md:5`) | the GPU decision it existed to produce was accepted 2026-11-08 (`DECISIONS.md`), later overridden by Metal as primary; no tracked file references it | FALSE (C14) |

Proposed action: archive the whole file.

### 1b. Stale sections in live files (edit by hand, archive nothing)

| # | File | Claim | Evidence | Check |
| --- | --- | --- | --- | --- |
| 1 | `PROJECT_STATE.md` header and Revision | "records through `0e06cf4`", 2026-11-20; origin is `limonetexd/ios-sweet-gpu` | origin is `limonetexd/ios-sweet`; HEAD is `0bb6697` | C1 FALSE |
| 2 | `PROJECT_STATE.md` Host line | "`check-patch.py` 151/151" | 200 tracked `.patch` files, exit 0 | C2 FALSE |
| 3 | `PROJECT_STATE.md` Handoff | 2026-11-22 "metaltest 24/24 closed" as current pointer | `NEXT_PROMPT.md` is 2026-12-05, metaltest 25 | C4 FALSE |
| 4 | `PROJECT_STATE.md` Top three tasks | dotted blur left; 1125x2436 capped at 30 | blur dots not seen since 0027 (inference, `TEST_LOG.md:764`); 0171a best 51. Widgets still missing, 60 fps still not reached: keep those. Battery icon, Control Centre glyphs: unknown | C5 partly FALSE |
| 5 | `FEATURE_MATRIX.md` patch guard row | "151/151" | 200, exit 0 | C8 FALSE |
| 6 | `FEATURE_MATRIX.md` home gesture row | `not-tested`, "README says it does not work" | swipe home works (`NOTES.md:1190`), app exit in `TEST_LOG.md:155,208` | C10 FALSE |
| 7 | `FEATURE_MATRIX.md` MDP page flip row | `not-tested`, research only | xnu 0170 built and A/B booted (`TEST_LOG.md:718`) | C11 FALSE |
| 8 | `FEATURE_MATRIX.md` wallpaper row | `not-working` (blanket, evidence from 0159) | other wallpapers render, Collections black (`TEST_LOG.md:742`). Label may become `partially-working` | C7 partly FALSE |
| 9 | `METAL_FINDINGS.md` section 8 | "Work list, in order" | superseded by section 10 and `NEXT_PROMPT.md`; blit encoder is metal 0021 | C16 FALSE |
| 10 | `SPEC-0016-commit-no-wait.md` Status | "not yet on the phone" | booted 0164a, closed neutral (`TEST_LOG.md:473`). Rest of the spec is a valid record | C18 FALSE |
| 11 | `SUBAGENTS.md` delegation contract | "all six lines" | its template has seven (`Limit`); global template has six | C15 FALSE |
| 12 | `README.md:9-34` (public) | fork state of 2026-11-11: 15/19, no blit encoder | metaltest 25, blit in metal 0021, dashed lines fixed | C20 FALSE |

`README.md` "No GPU", `cpus=6`, "cannot leave an app" are inside the labelled upstream section or its build
instructions (C21). The upstream text has a caveat for "No GPU" only; the other two read as current.

## 2. Conflicts (you decide which side is right)

- **`AGENTS.md` vs practice (NOTES.md):** it asks for a dated `NOTES.md` entry after each milestone. Last
  `NOTES.md` commit is 11-21; 28 commits since 11-22 (C12, C22). Either add the entry or drop the rule in favour of
  `docs/agent-progress/`.
- **`AGENTS.md` vs `CLAUDE.md` Safety:** "confirm each destructive step" vs standing approval for `userdata` flashes
  of a `work1.raw`-based test root (C13). Also: the current phone root is `b2-0189.raw`; whether it counts as "built
  from `work1.raw`" is not recorded in `CLAUDE.md`.
- **Memory `batch-fixes-per-boot`:** says it overrides "one change per build/boot" in the project `CLAUDE.md`. That
  rule is in the global `~/.claude/CLAUDE.md`; the project file does not state the override. It is recorded in
  `DECISIONS.md` (2026-11-28).
- **`PROJECT_STATE.md` "GL stays the default":** true for boot-arg defaults (`tools/sweet-gpu-image.sh:17`), while
  `DECISIONS.md` and recent boots treat Metal as primary. Kept; consider rewording (C3).

## 3. Kept / unverifiable

- `PROJECT_STATE.md` warning on `tools/xnu-tree.sh:44-45` (`reset --hard`, `clean -fdx`): TRUE, guard needed. Keep.
- `tools/validate-repo.py` FAILED (`FEATURE_MATRIX.md`): still TRUE. Keep.
- `SPEC_SURFACE_SHADOW-2026-12-04.md` "not built": TRUE; parked, RGhA refusal partly addressed by 0182. Keep.
- `NEXT_PROMPT.md` root and boot images: files exist; what is on the phone now is UNKNOWN. Keep.
- `SPEC_0182`, `BRIEF_POSTERBOARD`: active work of the other session. Keep. `SPEC_0182` names a scratchpad tree
  under `/private/tmp`, which a reboot can clear.
- Memories `agent-may-boot-the-phone`, `agent-owns-fastboot-return`, `first-boot-needs-30-min`,
  `user-tests-when-present`, `build-on-mac-not-github`, `opencode-cross-check`: no contradiction found. Not sent to
  the checker. Keep.
- Other specs, surveys, research notes, `TEST_LOG.md`, `RESEARCH_LEDGER.md`: dated records. Not checked claim by
  claim. Keep.
- `notes/**`, `docs/QEMU_TESTING.md`, `GPU_DECISION.md` (carries a superseded note), `.claude/agents/*`: not
  re-checked this pass. Keep.
- Uncommitted edits to `CLAUDE.md` and `SUBAGENTS.md` (dedup against global rules) predate this sweep; untouched.
