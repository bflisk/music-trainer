# Handoff: Music Trainer build, Plan 3 at the Mac build, 2026-12-22

Paste this whole file into a new session. The working directory is
`C:\Users\BrendanFlisk\Documents\prog\music-trainer`.

This file replaces `docs/superpowers/HANDOFF-2026-12-22-plan-2-final-build.md`,
`docs/superpowers/HANDOFF-2026-12-22-plan-2-gate-a.md`, and
`docs/superpowers/HANDOFF-2026-12-22.md`. All three describe an older state.

## What this project is

An iOS app (Swift, SwiftUI) that lets a guitarist build practice routines
out of reusable blocks named motifs. The app listens through the mic,
grades the playing, and tracks progress.

## Read these files first

| File | Content |
|---|---|
| `docs/superpowers/specs/2026-11-19-music-trainer-design.md` | The main spec. Product rules, scoring, streak. |
| `docs/superpowers/specs/2026-12-22-motif-architecture-design.md` | The object model. It wins over the main spec where they conflict. |
| `docs/superpowers/plans/2026-12-22-plan-3-practice-store.md` | Plan 3. 7 tasks in 3 waves. All tasks are committed. |
| `docs/superpowers/plans/2026-12-22-plan-2-practice-engine.md` | Plan 2. Complete. |
| `docs/superpowers/plans/2026-12-22-plan-1-music-core-and-practice-model.md` | Plan 1. Complete. |
| `docs/superpowers/plans/2026-11-30-slice-1-detection-probe.md` | The Slice 1 plan. Plans 1 to 3 reuse its Orchestrator Instructions. |
| `.superpowers/sdd/2026-12-22-plan-3-practice-store/progress.md` | The Plan 3 build ledger: rulings and the state of each task. It is git-ignored. Trust it and `git log` over memory. |
| `.superpowers/sdd/2026-12-22-plan-3-practice-store/final-review.md` | The final review of Plan 3, with the triage of every deferred finding. |
| `.superpowers/sdd/2026-12-22-plan-3-practice-store/final-fix-report.md` | The report of the fix wave. |
| `.superpowers/sdd/2026-12-22-plan-2-practice-engine/progress.md` | The Plan 2 ledger. It also holds the two owner decisions for Plan 3. |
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

Three rulings make the build faster. Tasks of one wave run in parallel, because their files do not overlap. The implementer of the next task starts while the review of the previous task runs. In Plan 3, the final review and its fix wave ran before the first Mac build, so the owner builds once.

After the last task, the final review runs: one whole-branch review, one fix wave by one agent, one scoped re-review.

## The plan series

| Plan | Packages | Status |
|---|---|---|
| 1 | `MusicCore`, `PracticeModel` | Complete. |
| 2 | `PracticeEngine` | Complete. The final build passed on 2026-12-22. |
| 3 | `PracticeStore`, one field in `PracticeEngine` | All 7 tasks committed. Final review and fix wave done. Not compiled. It waits for one Mac build. |
| 4 | `App`: views, builder, mic, audio, media library, `DetectorKit` adapter, the real-time loop | Not written |
| 5 | YouTube integration | Later slice, by decision of the owner |

Write Plan 4 after the Mac build of Plan 3 passes. Plan 4 needs UI decisions from the owner.

## State of Plan 3

Branch: `practice-model`. The tip is `e1d54b1`. Make sure of the tip with `git log --oneline -12`.

| Step | Content | Commit | State |
|---|---|---|---|
| Plan document | | `4581c11`, `e1d54b1` | Committed. |
| Task 1 | `SkipReason` and `SkipEvent.reason` in `PracticeEngine` | `ce3a44c` | Review clean. Not compiled. |
| Task 2 | Package scaffold, `LocalDay`, `Schedule`, `StoreDefaults`, `build.sh` | `86c9b74` | Review clean. Not compiled. |
| Task 3 | Records and the `Make` test helpers | `e887f0a` | Review clean. Not compiled. |
| Task 4 | `Streak` | `7e12c63` | Review clean. Not compiled. |
| Task 5 | `HistoryItemStats` | `e730a72` | Review clean. Not compiled. |
| Task 6 | `Trend` | `5578f6f` | Review clean. Not compiled. |
| Task 7 | The history file | `a544040` | Review clean. Not compiled. |
| Fix wave | Final review fixes | `f695531` | Re-review clean. Not compiled. |

**The build is stopped at the Mac build.** The owner copies the files in the next section to the Mac and runs `./build.sh`. The build passes when every test of `PracticeEngine` and `PracticeStore` passes. The new log is `build-logs/store-test.log`.

## Files to copy for the Mac build

Four files existed before Plan 3 and are changed.

- `build.sh`
- `Packages/PracticeEngine/Sources/PracticeEngine/RoutineRunner.swift`
- `Packages/PracticeEngine/Sources/PracticeEngine/RunTypes.swift`
- `Packages/PracticeEngine/Tests/PracticeEngineTests/RunnerPlanTests.swift`

Fourteen files are new. All are in `Packages/PracticeStore`.

- `Package.swift`
- `Sources/PracticeStore/LocalDay.swift`
- `Sources/PracticeStore/Records.swift`
- `Sources/PracticeStore/Streak.swift`
- `Sources/PracticeStore/HistoryItemStats.swift`
- `Sources/PracticeStore/Trend.swift`
- `Sources/PracticeStore/HistoryStore.swift`
- `Tests/PracticeStoreTests/StoreTestSupport.swift`
- `Tests/PracticeStoreTests/LocalDayTests.swift`
- `Tests/PracticeStoreTests/RecordsTests.swift`
- `Tests/PracticeStoreTests/StreakTests.swift`
- `Tests/PracticeStoreTests/HistoryItemStatsTests.swift`
- `Tests/PracticeStoreTests/TrendTests.swift`
- `Tests/PracticeStoreTests/HistoryStoreTests.swift`

## Owner decisions for Plan 3

The owner decided both on 2026-12-22.

- `SkipEvent` has a `reason` field with the cases `missingMedia` and `emptyPool`. The stored skip keeps it.
- An `AttemptRecord` stores `value`, `base`, and a unit tag: `tempo`, `speed`, or `timeout`. It does not store a `TimeBase`.

## Rulings of the controller in Plan 3

The owner can change each one. The ledger has the cost of each.

- The runner also skips a slot when the selector returns no valid pick. That skip uses `.emptyPool`.
- The class of Task 7 is `PracticeHistoryStore` in the code. The plan calls it `HistoryStore`. `DetectorKit` has a public `HistoryStore`, and the app imports both packages. The file names did not change.
- The fix wave corrected seven items. `final-fix-report.md` lists them.
- Three findings are left. An absurd year in a damaged file can overflow `LocalDay`. Some test files have an `import Foundation` that they do not need. The write error path of the store has no test.

## Design decisions of Plan 3

The plan section "Decisions Made in This Plan" has the full list. These are the ones that the owner has not confirmed.

- One JSON file holds all runs and all schedules. Every change writes the whole file.
- The streak is per routine. No global streak exists.
- A due day that is today and has no run does not break the streak.
- The store computes the streak with the current schedule, so a schedule edit can change the number.
- A quit run is stored. It never extends the streak.
- "Erase the history of one routine" also erases the attempts of shared motifs in those runs. No erase command changes a schedule.
- The store throws for a file that it cannot read, and never changes that file.

## What Plan 4 must know

From `PracticeStore`:

- `PracticeStore` and `PracticeEngine` do not depend on each other. The app converts `AttemptEvent`, `LapEvent`, `SkipEvent`, and `RunSummary` to records. `PassKind` and `SkipReason` convert by raw value.
- The app fills `unit` from the kind of the time base, `label` from the answer label of the intended target, `seconds` from `promptSeconds + listenSeconds`, and `evaluatorKind` and `scoreSettings` from the evaluator of the effective motif.
- The app builds one `HistoryItemStats` per motif and gives it to the runner as `ItemStats`.
- The app decides what to do after `StoreError.unreadable`.
- The app owns the recompute of scores from raw measurements, because that step needs the evaluators of `PracticeEngine`.
- The app owns the saved state of a paused run, for the 30-minute resume rule.
- `PracticeHistoryStore` has no lock. The host calls it from one thread.
- The app passes each `Date` and each `LocalDay`. No store code calls `Date()`.

From `PracticeEngine` (carried from the Plan 2 handoff):

- **Final `LapEvent`.** When a time limit (`Duration`) ends a motif, the runner records one final `LapEvent` for a lap with finished attempts. That lap is partial. For such a lap, `succeeded == false` does not mean a failed ramp.
- **Late verdict.** `LapEvent.highestClean` and `succeeded` do not include the late self-grade verdict of the last attempt of a lap. The `AttemptEvent` carries that verdict. The `highestClean` trend of `PracticeStore` reads the attempts, so it includes the late verdict.
- **Host contract.** The host must call `more()` and `selfGrade()` before the `next()` that follows the final attempt of a motif. After that call, the runner has left the motif.
- **Summary.** Call `summary()` after `next()` returns `.finished`.
- **Skipped slot.** A skipped slot that earns points scores 0, not nil. A waiting self-graded attempt is not finalized on `.skipped`. It is finalized at the next visit or at the end.

## Decisions parked for the owner

- **Time base for the host.** `Segment.countIn`, `Segment.rest`, and `AttemptPlan` carry no time base. Plan 4 needs them to play the count-in and the click. The fix changes the public interface of `PracticeEngine`. Decide it in the Plan 4 design.
- **"More" after the final attempt.** The host contract above is a doc comment only. If the app needs the rest segment before the runner leaves the motif, the runner changes.
- **Validation at run start.** `RoutineRunner.init` does not call `MotifValidator`. The guards cover the known traps. The spec lists the validator in three places.
- **Global streak.** The main spec names a global streak count in one place. Plan 3 has a per-routine streak only.
- **UI decisions.** Plan 4 needs them before it is written.

## Open items

- The ledgers and the two `final-review.md` files hold the deferred minor findings marked "Leave", each with a reason.
- A seed made before Task 1 of Plan 2 has no `options` key and can fail to decode. The app is not released, so no such seed exists.
- The harmonic context of the main spec needs a new field in `PracticeModel`. No plan owns it.
- The Slice 1 code has three possible errors in `CSVExporter.swift:33`, `SequenceMatcher.swift:32`, and `TestRunner.swift:179`. The owner reported that the Mac build succeeded, so they can be gone. Plan 4 must make sure.
- Four handoff documents are untracked: this file and the three older ones. Ask the owner before you commit or erase them.
- The Plan 2 and Plan 3 workspace folders still exist. Keep the Plan 3 folder until the Mac build passes.

## Next actions

1. Ask the owner for the result of the Mac build, if the owner did not give it.
2. If the owner reports an error, read `engine-test.log` and `store-test.log`, decide whether the test or the code is wrong, and dispatch one fix agent per file on `sonnet`.
3. Record the ruling in the ledger. Plan 3 is then complete.
4. Ask the owner for the parked decisions that Plan 4 needs: the time base for the host, the "more" contract, the validation at run start, and the UI decisions.
5. Design Plan 4 with the skill `superpowers:brainstorming`, then write it with the skill `superpowers:writing-plans`. Plan 4 is the first plan with UI and device code, so it needs a design step first.
