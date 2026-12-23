# Handoff: Music Trainer build, Plan 2 at the final build, 2026-12-22

Paste this whole file into a new session. The working directory is
`C:\Users\BrendanFlisk\Documents\prog\music-trainer`.

This file replaces `docs/superpowers/HANDOFF-2026-12-22-plan-2-gate-a.md` and
`docs/superpowers/HANDOFF-2026-12-22.md`. Both describe an older state.

## What this project is

An iOS app (Swift, SwiftUI) that lets a guitarist build practice routines
out of reusable blocks named motifs. The app listens through the mic,
grades the playing, and tracks progress.

## Read these files first

| File | Content |
|---|---|
| `docs/superpowers/specs/2026-11-19-music-trainer-design.md` | The main spec. Product rules, scoring, streak. |
| `docs/superpowers/specs/2026-12-22-motif-architecture-design.md` | The object model. It wins over the main spec where they conflict. |
| `docs/superpowers/plans/2026-12-22-plan-2-practice-engine.md` | Plan 2. 12 tasks in 8 waves. All tasks are committed. |
| `docs/superpowers/plans/2026-12-22-plan-1-music-core-and-practice-model.md` | Plan 1. Complete. |
| `docs/superpowers/plans/2026-11-30-slice-1-detection-probe.md` | The Slice 1 plan. Plans 1 and 2 reuse its Orchestrator Instructions. |
| `.superpowers/sdd/2026-12-22-plan-2-practice-engine/progress.md` | The Plan 2 build ledger: rulings and the state of each task. It is git-ignored. Trust it and `git log` over memory. |
| `.superpowers/sdd/2026-12-22-plan-2-practice-engine/final-review.md` | The final review of Plan 2, with the triage of every deferred finding. |
| `.superpowers/sdd/2026-12-22-plan-2-practice-engine/final-fix-report.md` | The report of the fix wave. |
| `.superpowers/sdd/2026-12-22-plan-1-music-core-and-practice-model/progress.md` | The Plan 1 ledger. It holds about 20 deferred minor findings. |

## Rules that the owner set

- Every subagent runs on `sonnet` at most. Pass `model: sonnet` on every dispatch. This holds for the final review too.
- No Swift compiler exists on this Windows machine. Do not install one. Do not try to compile or run Swift here. The Mac of the owner is the only compiler.
- An implementer agent does not commit. The controller commits after each task.
- Commit with explicit file paths. A plain `git commit` once swept in staged deletions from another task.
- Do not push. The owner pushes. The repository has no git remote.
- The owner moves code to the Mac by copy and paste. Do not ask for a git remote. At each gate, list the changed files for the owner.
- The owner reports a gate with a short statement, for example "success". Record it in the ledger as a ruling and continue. Ask for a log only if the owner reports an error.
- The execution method is the skill `superpowers:subagent-driven-development`, with the changes in the ledger rulings.
- The global `CLAUDE.md` of the owner sets strict rules for plain writing. Obey them in every reply and every document.

## How the build runs

Each task has the same cycle.

1. Write the brief: `bash <skill>/scripts/task-brief <plan> N`. The skill folder is `C:\Users\BrendanFlisk\.claude\plugins\cache\claude-plugins-official\superpowers\7.0.2\skills\subagent-driven-development`.
2. Dispatch one implementer on `sonnet`. Its prompt names `implementer-instructions.md` and the brief in the workspace folder, and gives the context that the brief cannot know: the real names and files of the symbols that the task uses.
3. Commit the files of the task with explicit paths. The message is `feat(<area>): task N <name>` and ends with the `Co-Authored-By` line.
4. Write the review package: `bash <skill>/scripts/review-package <plan> <base> <head>`.
5. Dispatch one reviewer on `sonnet`. Its prompt names `reviewer-instructions.md`, the brief, the report, and the diff file. The reviewer acts as the compiler and does the test arithmetic by hand.
6. Record the result in the ledger. A Critical or Important finding goes back to the implementer for one fix round.

Two rulings make the build faster. Tasks of one wave run in parallel, because their files do not overlap. The implementer of the next task starts while the review of the previous task runs.

After the last task, the final review runs: one whole-branch review, one fix wave by one agent, one scoped re-review.

## The plan series

| Plan | Packages | Status |
|---|---|---|
| 1 | `MusicCore`, `PracticeModel` | Complete. |
| 2 | `PracticeEngine` | All 12 tasks committed. Gate B passed. Final review done. The fix wave waits for one Mac build. |
| 3 | `PracticeStore`: records, streak, trends, persistence | Not written |
| 4 | `App`: views, builder, mic, audio, media library, `DetectorKit` adapter, the real-time loop | Not written |
| 5 | YouTube integration | Later slice, by decision of the owner |

Write Plan 3 after the final build of Plan 2 passes, because Plan 3 uses the event types of the runner. Write Plan 4 after Plans 2 and 3 compile. Plan 4 also needs UI decisions from the owner.

## State of Plan 2

Branch: `practice-model`. The tip is `9f9849b`. Make sure of the tip with `git log --oneline -15`.

| Step | Content | Commit | State |
|---|---|---|---|
| Tasks 1 to 5 | Model seam, scaffold, `RhythmGrid`, `OnsetMatcher`, `ScoreCurve`, choice and improv evaluators | `7c092a5`, `2628f0d`, `e8142e7`, `2dd2c96`, `7455081` | Compiled at Gate 0. |
| Tasks 6 to 8 | `DetectorEvaluator`, `Transport`, `Preset`, `PartRegistry.engine` | `cb39fec`, `8ea9f46`, `1ac7663` | Compiled at Gate A. |
| Task 9 | Runner, core flow | `312b84d` | Compiled at Gate B. |
| Task 10 | Runner, the plan of an attempt | `1fe4c0d` | Compiled at Gate B. |
| Task 11 | Runner, self-grade, pause, quit | `a7d60a6` | Compiled at Gate B. |
| Task 12 | Run summary, scores, gap drift | `101285a` | Compiled at Gate B. |
| Fix wave | Final review fixes | `9f9849b` | Re-review clean. Not compiled. |

Gates 0, A, and B passed on the statement of the owner. No log reached this machine.

**The build is stopped at the final build.** The owner copies the files in the next section to the Mac and runs `./build.sh`. The build passes when every test of `PracticeEngine` passes.

## Files to copy for the final build

All seven files are in `Packages/PracticeEngine`. All seven existed at Gate B and are changed.

- `Sources/PracticeEngine/RoutineRunner.swift`
- `Sources/PracticeEngine/Transport.swift`
- `Sources/PracticeEngine/RunTypes.swift` (doc comment only)
- `Tests/PracticeEngineTests/RunnerControlTests.swift`
- `Tests/PracticeEngineTests/RunnerCoreTests.swift`
- `Tests/PracticeEngineTests/RunnerPlanTests.swift`
- `Tests/PracticeEngineTests/TransportTests.swift`

## What the fix wave changed

The fix wave added eight tests and changed one.

- An ear quiz with interval targets graded every correct tap as wrong. `makePlan` now replaces the graded target of an interval with a note only if the response needs the mic.
- `finalizeOnNext` is removed. The ramp decision for a self-graded attempt now happens one attempt later for every pool size, as the spec says. A waiting attempt is finalized at the next `finishAttempt`, at `pause`, at `quit`, at `.finished`, and when a new visit starts.
- The runner keeps the verdicts of the current run per slot and joins them with the caller `ItemStats` (`JoinedStats`). The overlay is per slot, because item IDs repeat in every motif.
- Four guards stop traps on extreme values: `listenSeconds`, the clip cues, `intervalRoot`, and `barSeconds` with `countInCues`.
- A `LapEvent` uses one definition of `isExtra` (`Visit.lastAttemptExtra`).
- `finishAttempt` records nothing unless the status is `running`.
- A slot with an empty pool is skipped before its count-in.

## Behavior that Plans 3 and 4 must know

- **Final `LapEvent`.** When a time limit (`Duration`) ends a motif, the runner records one final `LapEvent` for a lap with finished attempts. That lap is partial. For such a lap, `succeeded == false` does not mean a failed ramp.
- **Late verdict.** `LapEvent.highestClean` and `succeeded` do not include the late self-grade verdict of the last attempt of a lap. The `AttemptEvent` carries that verdict.
- **Host contract.** The host must call `more()` and `selfGrade()` before the `next()` that follows the final attempt of a motif. After that call, the runner has left the motif.
- **Summary.** Call `summary()` after `next()` returns `.finished`.
- **Skipped slot.** A skipped slot that earns points scores 0, not nil. A waiting self-graded attempt is not finalized on `.skipped`. It is finalized at the next visit or at the end.

## Decisions parked for the owner

- **Time base for the host.** `Segment.countIn`, `Segment.rest`, and `AttemptPlan` carry no time base and no slot index. Plan 4 needs them to play the count-in and the click. The fix changes the public interface of `PracticeEngine`. Decide it in the Plan 4 design, or before Plan 3 if Plan 3 stores a plan.
- **Skip reason.** `SkipEvent` has no reason field. Missing media and an empty pool look the same in the history. Decide it in the Plan 3 design.
- **"More" after the final attempt.** The host contract above is a doc comment only. If the app needs the rest segment before the runner leaves the motif, the runner changes.
- **Validation at run start.** `RoutineRunner.init` does not call `MotifValidator`. The guards cover the known traps. The spec lists the validator in three places.

## Open items

- The ledger and `final-review.md` hold the deferred minor findings marked "Leave", each with a reason.
- A seed made before Task 1 has no `options` key and can fail to decode, because `TimeBase` uses a synthesized decoder. The app is not released, so no such seed exists.
- The harmonic context of the main spec needs a new field in `PracticeModel`. No plan owns it.
- The Slice 1 code has three possible errors in `CSVExporter.swift:33`, `SequenceMatcher.swift:32`, and `TestRunner.swift:179`. The owner reported that the Mac build succeeded, so they can be gone. Plan 4 must make sure.
- Three handoff documents are untracked: this file and the two older ones. Ask the owner before you commit or erase them.
- The Plan 2 workspace folder still exists. Keep it until the final build passes.

## Next actions

1. Ask the owner for the result of the final build, if the owner did not give it.
2. If the owner reports an error, read `engine-test.log`, decide whether the test or the code is wrong, and dispatch one fix agent per file on `sonnet`.
3. Record the ruling in the ledger. Plan 2 is then complete.
4. Ask the owner for the parked decisions that Plan 3 needs: the skip reason, and whether Plan 3 stores a plan with a time base.
5. Write Plan 3 (`PracticeStore`) with the skill `superpowers:writing-plans`. Read `RunTypes.swift` and `RunSummary.swift` first, because Plan 3 stores those event types.
