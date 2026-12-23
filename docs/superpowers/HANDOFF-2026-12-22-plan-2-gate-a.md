# Handoff: Music Trainer build, Plan 2 at Gate A, 2026-12-22

Paste this whole file into a new session. The working directory is
`C:\Users\BrendanFlisk\Documents\prog\music-trainer`.

This file replaces `docs/superpowers/HANDOFF-2026-12-22.md`, which describes an older state.

## What this project is

An iOS app (Swift, SwiftUI) that lets a guitarist build practice routines
out of reusable blocks named motifs. The app listens through the mic,
grades the playing, and tracks progress.

## Read these files first

| File | Content |
|---|---|
| `docs/superpowers/specs/2026-11-19-music-trainer-design.md` | The main spec. Product rules, scoring, streak. |
| `docs/superpowers/specs/2026-12-22-motif-architecture-design.md` | The object model. It wins over the main spec where they conflict. |
| `docs/superpowers/plans/2026-12-22-plan-2-practice-engine.md` | Plan 2. 12 tasks in 8 waves. This is the plan in progress. The owner approved it on 2026-12-22. |
| `docs/superpowers/plans/2026-12-22-plan-1-music-core-and-practice-model.md` | Plan 1. Complete. |
| `docs/superpowers/plans/2026-11-30-slice-1-detection-probe.md` | The Slice 1 plan. Plans 1 and 2 reuse its Orchestrator Instructions. |
| `.superpowers/sdd/2026-12-22-plan-2-practice-engine/progress.md` | The Plan 2 build ledger: rulings and the state of each task. It is git-ignored. Trust it and `git log` over memory. |
| `.superpowers/sdd/2026-12-22-plan-1-music-core-and-practice-model/progress.md` | The Plan 1 ledger. It holds about 20 deferred minor findings. |

## Rules that the owner set

- Every subagent runs on `sonnet` at most. Pass `model: sonnet` on every dispatch.
- No Swift compiler exists on this Windows machine. Do not install one. Do not try to compile or run Swift here. The Mac of the owner is the only compiler.
- An implementer agent does not commit. The controller commits after each task.
- Commit with explicit file paths. A plain `git commit` once swept in staged deletions from another task.
- Do not push. The owner pushes. The repository has no git remote.
- The owner moves code to the Mac by copy and paste. Do not ask for a git remote. At each gate, list the changed files for the owner.
- The owner reports a gate with a short statement, for example "Build succeeded". Record it in the ledger as a ruling and continue. Ask for a log only if the owner reports an error.
- The execution method is the skill `superpowers:subagent-driven-development`, with the changes in the ledger rulings.
- The global `CLAUDE.md` of the owner sets strict rules for plain writing. Obey them in every reply and every document.

## How the build runs

Each task has the same cycle.

1. Write the brief: `bash <skill>/scripts/task-brief docs/superpowers/plans/2026-12-22-plan-2-practice-engine.md N`. The skill folder is `C:\Users\BrendanFlisk\.claude\plugins\cache\claude-plugins-official\superpowers\7.0.2\skills\subagent-driven-development`.
2. Dispatch one implementer on `sonnet`. Its prompt names `implementer-instructions.md` and the brief in the workspace folder, and gives the context that the brief cannot know: the real names and files of the symbols that the task uses.
3. Commit the files of the task with explicit paths. The message is `feat(engine): task N <name>` and ends with the `Co-Authored-By` line.
4. Write the review package: `bash <skill>/scripts/review-package <plan> <base> <head>`.
5. Dispatch one reviewer on `sonnet`. Its prompt names `reviewer-instructions.md`, the brief, the report, and the diff file. The reviewer acts as the compiler and does the test arithmetic by hand.
6. Record the result in the ledger. A Critical or Important finding goes back to the implementer for one fix round.

The workspace folder is `.superpowers/sdd/2026-12-22-plan-2-practice-engine/`. It holds `implementer-instructions.md`, `reviewer-instructions.md`, the briefs, the reports, and the review diffs.

Two rulings make the build faster. Tasks of one wave run in parallel, because their files do not overlap. The implementer of the next task starts while the review of the previous task runs.

## The plan series

| Plan | Packages | Status |
|---|---|---|
| 1 | `MusicCore`, `PracticeModel` | Complete. Gate A passed. The final review fix wave is commit `6d85739`. |
| 2 | `PracticeEngine` | In progress. Tasks 1 to 8 of 12 are committed. |
| 3 | `PracticeStore`: records, streak, trends, persistence | Not written |
| 4 | `App`: views, builder, mic, audio, media library, `DetectorKit` adapter, the real-time loop | Not written |
| 5 | YouTube integration | Later slice, by decision of the owner |

Write Plan 3 after Gate B of Plan 2 passes, because Plan 3 uses the event types of the runner. Write Plan 4 after Plans 2 and 3 compile. Plan 4 also needs UI decisions from the owner.

## State of Plan 2

Branch: `practice-model`. Make sure of the tip with `git log --oneline -12`.

| Task | Content | Commit | State |
|---|---|---|---|
| 1 | Model seam: `TimeBase.metered` options, `usesSelfGrade`, `responseTimeMs` | `7c092a5` | Review clean. Compiled at Gate 0. |
| 2 | Package scaffold, `RunClock`, interfaces, test doubles, `build.sh` | `2628f0d` | Review clean. Compiled at Gate 0. |
| 3 | `RhythmGrid` | `e8142e7` | Review clean. Compiled at Gate 0. |
| 4 | `OnsetMatcher`, `ScoreCurve` | `2dd2c96` | Review clean. Compiled at Gate 0. |
| 5 | `ChoiceEvaluator`, `ImprovEvaluator`, `TapQuiz.buttons` | `7455081` | Review clean. Compiled at Gate 0. |
| 6 | `DetectorEvaluator` | `cb39fec` | Review clean. Not compiled. |
| 7 | `Transport` | `8ea9f46` | Review clean. Not compiled. |
| 8 | `Preset`, `PartRegistry.engine` | `1ac7663` | Review clean. Not compiled. |
| 9 | Runner, core flow | | Not started |
| 10 | Runner, the plan of an attempt | | Not started |
| 11 | Runner, self-grade, pause, quit | | Not started |
| 12 | Run summary, scores, gap drift | | Not started |

Gate 0 passed on the statement of the owner ("Build succeeded"). No log reached this machine.

**The build is stopped at Gate A.** The owner copies the files in the next section to the Mac and runs `./build.sh`. Gate A passes when every test of `PracticeEngine` passes.

## Files to copy for Gate A

All six files are in `Packages/PracticeEngine`.

- `Sources/PracticeEngine/DetectorEvaluator.swift`
- `Sources/PracticeEngine/Transport.swift`
- `Sources/PracticeEngine/Presets.swift`
- `Tests/PracticeEngineTests/DetectorEvaluatorTests.swift`
- `Tests/PracticeEngineTests/TransportTests.swift`
- `Tests/PracticeEngineTests/PresetsTests.swift`

## After Gate A

Tasks 9 to 12 run one per wave, in order. Each one changes `RoutineRunner.swift`, so they cannot run in parallel. Gate B follows Task 12. Then the final review of Plan 2 runs: one whole-branch review, one fix wave, one scoped re-review.

Points for the runner tasks:

- Task 9 creates `RunTypes.swift` and `RoutineRunner.swift`, and adds the `Make` fixtures to `EngineTestSupport.swift`. Tasks 10 to 12 use those fixtures.
- Tell each runner implementer to read the real `Progression`, `Selector`, and `EndCondition` code in `Packages/PracticeModel/Sources/PracticeModel` before the trace. The expected values of the runner tests depend on how `FixedTempo`, `ScheduledRamp`, and `CheckedRamp` count attempts and laps.
- The plan designed the tests `testSelfGradeArrivesOneAttemptLate` (Task 11) and `testGoalRampScore` (Task 12) against the `CheckedRamp` rules from memory. If the trace of the implementer disagrees with an expected value, decide first whether the test or the code is wrong.
- In `PracticeEngine`, write `PracticeModel.Measurement`, `PracticeModel.Selector`, and `PracticeModel.Duration` qualified. A bare name can be ambiguous.

## Open items

- The ledger of Plan 2 holds deferred minor findings for the final review. The largest: three `Int` conversions in `Transport.swift` (lines 94, 153, 189) trap on extreme values from unvalidated data.
- A seed made before Task 1 has no `options` key and can fail to decode, because `TimeBase` uses a synthesized decoder. The app is not released, so no such seed exists. The ruling is in the ledger.
- `Routine.maximumLaps` is enforced at seed decode and in the runner init (Task 9). `TapQuiz.maximumButtons` is enforced by `TapQuiz.buttons` (Task 5).
- The harmonic context of the main spec needs a new field in `PracticeModel`. No plan owns it.
- The Slice 1 code has three possible errors in `CSVExporter.swift:33`, `SequenceMatcher.swift:32`, and `TestRunner.swift:179`. The owner reported that the Mac build succeeded, so they can be gone. Plan 4 must make sure.
- Two documents are untracked: this file and the older handoff. Ask the owner before you commit or erase them.

## Next actions

1. Ask the owner for the Gate A result, if the owner did not give it.
2. If the owner reports an error, read `engine-test.log`, decide whether the test or the code is wrong, and dispatch one fix agent per file on `sonnet`.
3. Record the Gate A ruling in the ledger.
4. Continue with Task 9.
