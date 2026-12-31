# Lumo Browser — staged Windows build workflow: design notes

Date: 2026-12-31 · Research/design only. Nothing uploaded, nothing run, no paid service used.
Draft: `chromium/.github/workflows/build-windows-staged.yml`
Background: `BUILD-FEASIBILITY.md`, `CHROMIUM-BASE-PLAN.md`, `chromium/README-BANGLA.md`

## সৎ সারকথা (honest summary first)

The staged design is real and proven by ungoogled-chromium-windows itself, but
**this draft has never run and cannot run yet**: the stage script it calls
(`scripts/ci-stage.ps1`) does not exist, the Lumo patches have never been
applied to a real Chromium tree, and one money question must be answered
before the first run — artifact storage (see §4). Public-repo runner
*minutes* are free; tens of GB of checkpoint *storage* may not be.

## 1. Why staged

- GitHub-hosted jobs stop at **6 hours**. A full Chromium build on a 4-core
  public-repo Windows runner (4 CPU / 16 GB RAM) takes far longer — a
  comparable ungoogled fork reports ~36 hours wall-clock for x64 through a
  chained pipeline.
- ungoogled-chromium-windows solves this with **16 sequential jobs per
  architecture**: each job restores the previous job's build tree from an
  artifact, compiles more, and passes the tree on. Lumo copies that shape
  for **x64 only** first (32-bit/ARM64 would triple time and storage; the
  base plan already says 64-bit first, others on demand).
- Each stage compiles only until an internal deadline (default **280 minutes
  from job start**, the figure the comparable fork uses), leaving headroom
  inside the 360-minute limit to pack and upload a checkpoint that may be
  ~15 GB or more. `timeout-minutes: 355` is the backstop, not the plan.

## 2. How the draft workflow is shaped

```
workflow_dispatch (manual only, pinned upstream tag input)
  build-1 ──checkpoint──▶ build-2 ──checkpoint──▶ ... ──▶ build-16
     │                        │                              │
     └─ any stage that finishes uploads the FINAL package instead,
        deletes the previous checkpoint, and later stages are skipped
  cleanup (only if some stage finished): delete leftover checkpoints
```

- **Manual trigger only.** No push/PR/tag trigger: in a public repo that
  prevents fork PRs from starting multi-day builds and keeps every run a
  deliberate decision. (Upstream triggers on tags; Lumo should not, yet.)
- **Inputs:** pinned `upstream_tag` (required, no default — never build
  "master" by accident), `lumo_version` label, `apply_lumo_patches`
  (default **false**: first prove unmodified upstream builds end-to-end,
  per the base plan's step order, then turn Lumo patches on),
  `stage_deadline_minutes` (default 280).
- **Checkpoint naming:** `lumo-win-x64-stage-<run_id>-<stage>`, retention
  **1 day**, `overwrite: true` so re-running a stage replaces its own
  checkpoint while stages never overwrite each other. Final package:
  `lumo-win-x64-final-<version>-<run_id>`, retention 3 days.
- **Delete-after-replace:** a stage deletes the previous checkpoint only
  *after* its own replacement (or the final package) uploaded successfully,
  so a failed upload never destroys the resume point. Deletion uses the
  REST API (`DELETE /repos/{owner}/{repo}/actions/artifacts/{id}`) with the
  built-in `GITHUB_TOKEN`; failures are logged, not fatal, and the cleanup
  job retries the sweep.
- **Cleanup job** runs only when some stage reported `finished=true`. If
  the chain fails mid-way it must not run — the last checkpoint is what
  "re-run failed jobs" resumes from. Stage 1 additionally sweeps stale
  checkpoints (>24 h, other runs) before starting.
- **Guards:** stage 1 fails immediately if the repo is private (private
  repos get a 2 CPU / 8 GB runner and billed minutes/storage — every
  assumption here breaks). Concurrency group queues a second dispatch and
  never cancels a running chain.
- **No secrets, least privilege:** `permissions: contents: read,
  actions: write` (the write is only for artifact deletion),
  `persist-credentials: false`, no signing keys, no API keys, no release
  publishing. The workflow produces an artifact for manual inspection;
  releasing (with AGPL source, hashes, SmartScreen wording) stays a human
  decision, as in the existing single-job draft.
- **Runner label pinned** to `windows-2025`, not floating `windows-latest`.
  Whether that image carries the Visual Studio 2026 + Windows SDK
  10.0.28000 the current upstream requires is **unverified** — upstream's
  own prepare step installs the SDK itself; Lumo's stage script must check
  VS/SDK versions and fail in minute 2, not hour 5.

## 3. The missing piece: `scripts/ci-stage.ps1` contract

The workflow is a skeleton. Before any run, this script must be written
(and unit-checked with a fake tree) to do, per stage:

1. Report free disk/RAM; fail early below a threshold (see §5).
2. Stage 1: clone ungoogled-chromium-windows at the pinned tag
   (`--recurse-submodules`) to a short path (e.g. `C:\lumo\upstream` —
   MAX_PATH must be lifted for Python, per upstream). Later stages:
   unpack the restored checkpoint from `$env:LUMO_RESTORE_DIR` to the
   **same** path (build trees embed absolute paths; changing path between
   stages can invalidate everything).
3. If `apply_lumo_patches`: inject Lumo patches so they apply **after**
   upstream's own patches but before GN generation. Exactly how (append to
   upstream patch series vs. apply in a window inside `build.py --ci`) is
   **unknown until the pinned upstream `build.py` is read** — this is the
   single biggest unknown. `patches/series` order and
   `branding/apply-branding.py` are the inputs; `patches/args.gn` must be
   merged with upstream's `flags.gn`, not replace it blindly.
4. Run upstream `build.py --ci -j 3` (3 jobs on a 4-core runner leaves
   headroom; upstream CI mode is what makes resume-after-deadline work).
   Never install depot_tools — upstream forbids it.
5. Detect completion from `build.py`'s exit behaviour (upstream's stage
   action treats exit 0 as finished; deadline-stop must be distinguishable
   from a real compile error — a real error must fail the job, not be
   checkpointed as "progress").
6. Not finished: prune what resume does not need (download cache, `.git`
   objects if safe — verify, do not guess), pack the tree with 7-Zip into
   `$env:LUMO_CHECKPOINT_DIR`, write `finished=false` to `$GITHUB_OUTPUT`.
7. Finished: run upstream `package.py`, then Lumo's NSIS installer
   (`installer/lumo.nsi`) once the real exe name/output path are known,
   copy zip + installer + `SHA256SUMS.txt` into `$env:LUMO_FINAL_DIR`,
   write `finished=true`.

Also still missing around it: pinning third-party actions to commit SHAs
(draft uses major-version tags), and deciding the repository root — the
draft assumes `chromium/` is the repo root because `.github/workflows`
must sit at the root to be discovered; the older `build-windows.yml`
draft's paths (`chromium/patches/...`) assume the parent folder is root,
so one of the two must move before either can work.

## 4. Storage cleanup and the money question (read before first run)

Checkpoint artifacts are the design's weak point:

- One checkpoint is plausibly **10–20 GB** (a recorded upstream x64
  full-tree artifact was ~15.7 GB). Delete-after-replace keeps roughly
  **one** checkpoint alive at a time, plus the final package — that part
  of the design is doing its job.
- But GitHub Free includes only **500 MB** of artifact/Packages storage
  per account, shared across all repos. Storage is metered in GB-hours;
  overage is $0.25/GB-month **when the account can be billed**, and
  uploads are blocked ("Artifact storage quota has been hit") when it
  cannot — reports include public repositories. Usage recounts only
  every 6–12 hours after deletion, so even perfect cleanup can leave
  uploads failing for hours.
- Rough exposure if billed: one 15 GB checkpoint held continuously for
  ~36 hours ≈ 540 GB-hours ≈ 0.75 GB-month ≈ **$0.19** — small, but
  "small" is not "free", and without a payment method the failure mode
  is a blocked upload at hour 30, not a bill.
- **Before the first real run, verify on the actual account:** billing
  page storage usage, whether a budget/spending limit stops Actions,
  and whether public-repo artifacts are exempt in practice. Set the repo
  artifact retention to 1 day as a backstop. Do not discover this at
  stage 9. This corrects the feasibility file's optimism that public
  repo storage is simply "free".

## 5. Disk on the runner

GitHub documents 14 GB SSD for standard runners, yet real Windows images
have repeatedly shown ~75–90 GB free — upstream's whole pipeline depends
on that undocumented reality. It can shrink with any image update.
Mitigations in the design: pinned image label, stage script checks free
space before compiling and fails fast with the number in the log, prune
before checkpointing, short build path. If disk ever truly drops to the
documented figure, this approach dies and the fallback is the owner's PC
or a paid VM (feasibility file §4) — no workflow trick fixes 14 GB.

## 6. Failure and resume matrix

| Failure | What happens | Recovery |
|---|---|---|
| Compile error in stage k | Job fails, no new checkpoint; stage k−1 checkpoint still exists (retention 1 day) | Fix patch, **re-run failed jobs** within the day |
| Upload blocked (storage quota) | Stage fails after hours of compile; previous checkpoint intact | Free storage, wait for recount (6–12 h), re-run — checkpoint may expire first; this is the worst case |
| Runner image disk shrinks | Stage 1 disk check fails fast | Reassess runner/approach; no partial state lost |
| Not finished after 16 stages | Stage 16 fails loudly, checkpoint kept 1 day | Design a resume dispatch (new run restoring that checkpoint) or raise stage count; do not just re-dispatch from zero |
| Patch no longer applies | Stage 1 (or patch-injection step) fails in minutes | Rebase patch by hand — expected monthly cost, keep patch set small |
| Two dispatches at once | Second queues (concurrency group) | None needed; never cancel the running chain |

## 7. What is untested / unknown (complete list)

1. `scripts/ci-stage.ps1` does not exist; the workflow has never run.
2. Lumo patch injection point inside upstream `build.py --ci` (§3.3).
3. `build.py --ci` deadline/exit-code semantics at the pinned tag.
4. VS 2026 / SDK 10.0.28000 availability on `windows-2025` images.
5. Real checkpoint size and pack/upload time (drives the 280-min deadline).
6. Artifact-storage billing/blocking on the owner's account (§4).
7. NSIS packaging from the real build output (exe name, output path).
8. Repository root layout (`chromium/` vs parent) and action SHA pinning.
9. Exact upstream tag string for the chosen release.
10. Whether 16 stages suffice for Lumo's patch set (upstream needs up to
    16 for x64; Lumo adds a little — stage-16 failure path exists for
    this reason).

## 8. Suggested order of first experiments (cheap to expensive)

1. Write `ci-stage.ps1` against a fake tree; test checkpoint pack/unpack,
   output writing, disk guard locally.
2. Read pinned upstream `build.py` + `.github/actions/stage` to settle
   §3.3/§3.5; check runner image VS/SDK via a 2-minute dispatch of a
   throwaway probe workflow (public repo, no artifacts).
3. Verify account storage/billing (§4) and set retention/budget.
4. First real chain: `apply_lumo_patches=false`, pinned tag. Expect
   ~1–2 days wall-clock and at least one failure to learn from.
5. Only then: patches on, NSIS packaging, hash, manual test install on
   the owner's Windows PC before any release talk.

## Sources

- ungoogled-chromium-windows Actions design (16 chained jobs/arch,
  1-day artifact retention): https://deepwiki.com/ungoogled-software/ungoogled-chromium-windows/5.1-github-actions-configuration
- Comparable fork's staged build (280-minute deadline, `-j 3`, ~36 h x64): https://github.com/VizzleTF/alerse-win
- Upstream prepare step (Python, SDK 10.0.28000 install): https://github.com/ungoogled-software/ungoogled-chromium-windows/blob/master/.github/actions/prepare/action.yml
- Artifact storage quota behaviour (500 MB Free, GB-hours, 6–12 h recount, public repos affected): https://superci.dev/blog/github-actions-artifact-storage-quota
- Runner limits (6 h job, public 4 CPU/16 GB, documented 14 GB disk): https://superci.dev/blog/github-actions-limits

## 9. Pipeline fixes after Run #6 + smoke proof (2027-01-01)

Run #6 (52999563298) failed in Stage 1 pre-build with 0 artifacts and a
189-byte cache: pre-build steps ran outside checkpoint protection.
Fixes in `scripts/ci-stage.ps1` + workflow: ALL phases checkpoint + log
on any failure (phase/error in manifest, log artifact always uploaded,
7-Zip-missing Compress-Archive fallback, stats never crash the build);
stage chain uses `always()` so a deadline-failed stage hands off;
one rolling cache per upstream tag (newest restore, prune to newest 2,
cache dir capped 4000 MB, checkpoint ≤240 MB / 1-day retention);
workflow inputs validated via env (no free-string PowerShell injection);
disk floor 42 GB.

Smoke mode (`smoke_mode=true` dispatch): 2 cheap stages, no clone/SDK.
Stage 1 compiles a tiny file through sccache; Stage 2 must report
sccache hits > 0, proving actions/cache resume (checkpoint is
manifest-only when LUMO_CACHE_DIR is set, so this is the real path).
Success numbers to record: cache bytes per stage, hits, checkpoint
size, log artifact present. Only then dispatch the full 6-stage run.
One run only, never duplicates.
