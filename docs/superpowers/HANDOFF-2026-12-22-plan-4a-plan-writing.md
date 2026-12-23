# Handoff: Music Trainer build, Plan 4A before the plan document, 2026-12-22

Paste this whole file into a new session. The working directory is
`C:\Users\BrendanFlisk\Documents\prog\music-trainer`.

This file replaces `docs/superpowers/HANDOFF-2026-12-22-plan-3-final-build.md`
and the three older handoff files. All four describe an older state.

## What this project is

An iOS app (Swift, SwiftUI) that lets a guitarist build practice routines
out of reusable blocks named motifs. The app listens through the mic,
grades the playing, and tracks progress.

## Where the work stopped

- Plan 3 is complete. The owner reported the Mac build as "success" on 2026-12-22. The Plan 3 ledger has the ruling.
- The owner approved the design of Plan 4A on 2026-12-22. Commit `29a9681` holds it.
- The plan document of Plan 4A is **not written**. The previous session read the code for it and stopped before the first line.
- No code of Plan 4A exists.

The next action is to write the plan document with the skill `superpowers:writing-plans`.

## Read these files first

| File | Content |
|---|---|
| `docs/superpowers/specs/2026-12-22-plan-4a-practice-loop-design.md` | The approved design of Plan 4A. The plan implements this file. |
| `docs/superpowers/specs/2026-12-22-motif-architecture-design.md` | The object model. It wins over the main spec. |
| `docs/superpowers/specs/2026-11-19-music-trainer-design.md` | The main spec. Its new section "The Routine View Is a List for Now" wins over the circular view text. |
| `docs/superpowers/plans/2026-12-22-plan-3-practice-store.md` | Plan 3. Use it as the model for the form of Plan 4A: header, Global Constraints, Decisions, Review Focus, Orchestrator Instructions, waves, File Structure, tasks. |
| `docs/superpowers/plans/2026-11-30-slice-1-detection-probe.md` | The Slice 1 plan. Every plan reuses its Orchestrator Instructions. |
| `.superpowers/sdd/2026-12-22-plan-3-practice-store/progress.md` | The Plan 3 ledger. It is git-ignored. |

## Rules that the owner set

- Every subagent runs on `sonnet` at most. Pass `model: sonnet` on every dispatch. This holds for reviews too.
- No Swift compiler exists on this Windows machine. Do not install one. Do not try to compile or run Swift here. The Mac of the owner is the only compiler.
- An implementer agent does not commit. The controller commits after each task.
- Commit with explicit file paths.
- Do not push. The repository has no git remote.
- The owner moves code to the Mac by copy and paste. At each gate, list the changed files for the owner. No plan can add a binary file.
- The owner reports a gate with a short statement, for example "success". Record it in the ledger as a ruling and continue. Ask for a log only if the owner reports an error.
- The execution method is the skill `superpowers:subagent-driven-development`, with the changes in the ledger rulings. The owner set this method, so do not ask for it again.
- The global `CLAUDE.md` of the owner sets strict rules for plain writing. Obey them in every reply and every document.

## Decisions of the owner on 2026-12-22

- The `App` layer is split into one plan per part. The practice loop is first. It is Plan 4A.
- The circular routine view is not built for now. The owner calls it speculative. Every screen uses a basic list view with the most basic SwiftUI implementation. This rule holds for every later plan. Project memory has the same rule.
- The app has at least three sample routines. Every motif type (the nine presets) is in at least one routine.
- The loop uses one audio engine and one time line. Timers on the main thread do not decide audio times.
- The owner approved the whole design doc, with every call of the designer in it.

## The plan series

| Plan | Content | State |
|---|---|---|
| 1 | `MusicCore`, `PracticeModel` | Complete. |
| 2 | `PracticeEngine` | Complete. |
| 3 | `PracticeStore` | Complete. |
| 4A | The practice loop: `PracticeSession`, `DetectorAdapter`, `TrainerApp`, two runner changes | Design approved. Plan not written. |
| Later | The builder, authoring, media, history views, calibration. The order is not decided. | No design. |
| Later | YouTube integration | Later slice, by decision of the owner. |

## Proposed task list for Plan 4A

The previous session formed this list and did not write it down in a plan. Change it if the code shows a better split.

| Wave | Task | Files | Note |
|---|---|---|---|
| 1 | 1. Runner: time base on plans and segments | `RunTypes.swift`, `RoutineRunner.swift`, four test files | Tasks 1 and 2 change the same file. Run them one after the other, or merge them. |
| 1 | 2. Runner: late self-grade | `RoutineRunner.swift`, `RunnerControlTests.swift` | |
| 1 | 3. `DetectorAdapter` package | New package | Parallel with tasks 1 and 2. |
| 2 | 4. `PracticeSession` scaffold, the three protocols, `SampleRoutines` | New package | Test: each sample motif passes `MotifValidator`. |
| 2 | 5. `RecordBuilder` | `PracticeSession` | |
| 3 | 6. `SessionDriver` core: segments to timed steps | `PracticeSession` | The two cases of "Between two attempts". |
| 3 | 7. `SessionDriver` controls | `PracticeSession` | Tap, self-grade, "more", pause, resume, quit, early end, `finalGradeSeconds`. |
| 3 | 8. Scripted run of each sample routine | `PracticeSession` tests | Then **Gate 1**: package tests on the Mac. |
| 4 | 9. `project.yml`, `build.sh`, app entry point | Root files, `TrainerApp/` | |
| 4 | 10. Audio engine: time line, sound output, synth, click, clip | `TrainerApp/` | |
| 4 | 11. Mic feed, note source, audio route, media library, sample clip | `TrainerApp/` | |
| 4 | 12. View model, store, launch errors | `TrainerApp/` | |
| 4 | 13. The four screens | `TrainerApp/` | Then **Gate 2**: both targets compile. Then **Gate 3**: the phone checklist. |

Tasks 6 and 7 change the same file. Tasks 10 to 13 depend on each other through protocols, so the plan must fix each signature before wave 4.

## Code facts that the plan needs

The previous session read these in the code. Make sure of each one before the plan depends on it.

### `RoutineRunner` (`Packages/PracticeEngine/Sources/PracticeEngine/RoutineRunner.swift`)

- `finalizeWaiting()` runs in four places: at the start of `finishAttempt`, in `pause()`, in `quit()`, in `beginVisit()`, and in `next()` on both paths that return `.finished`.
- For the late self-grade, remove the call in `beginVisit()` and the two calls in `next()`. Add one call in `summary()` for a run with the status `finished`.
- `finalizeWaiting()` applies a late verdict to the progression only if `w.lapSerial == lapSerial`. `beginVisit()` increases `lapSerial`. So a verdict that arrives after the runner leaves the slot cannot change the next visit.
- In `advance()`, the rest length and the count-in length use `motif.timeBase`, which has the base tempo. The design wants the time base with the value of the next attempt: `motif.timeBase.withBaseValue(value)`. The `value` is in scope in the branch `case .attempt(let value)`.
- The resume path returns a count-in from `running.timeBase`. That value already has the attempt value.
- A paused runner returns `.rest(seconds: 0)` from `next()`. The new `timeBase` value of `.rest` needs a decision for this case.
- `AttemptPlan(` has one call site: `makePlan`, near line 551. `makePlan` already computes `timeBase` as a local value.
- `more()` needs the status `running` and an open visit. After the `next()` that leaves a slot, it adds to the next motif.
- `isCounted`: with the mic open, an attempt counts only with 1 or more notes. A tap quiz attempt counts only with a choice. Every other attempt counts.
- `hasAppAudio` is true for an audible pass, for a prompt that provides `audibleDuringAnswer`, and for the option `audibleClick`.

### Tests that the `timeBase` change touches

- `RunnerControlTests.swift` compares segments by value at lines 63, 67, 84, 110, 114, and 126.
- Four test files have a `segments` helper that matches `.countIn(let seconds)` and `.rest(let seconds)`: `RunnerCoreTests`, `RunnerControlTests`, `RunnerPlanTests`, and `RunSummaryTests`.
- `EngineTestSupport.swift` has the `Make` helpers: `Make.motif(presetID, pool:, timeBase:, laps:)`, `Make.runner(...)`, `Make.played(...)`, `ScriptRandom`, `MapStats`, `FakeMedia`.

### Setting keys for the sample routines

| Part | Keys |
|---|---|
| `TimeBase.metered` options | `countInBars` (1), `restBeats` (-1), `audibleClick` (false), `clickPattern`, `swingPercent`, `gapStartBar`, `gapBars`, `timingOffsetMs` |
| `ScheduledRamp` | `span` (40), `step` (4), `attemptsPerStep` (1) |
| `CheckedRamp` | `span`, `step`, `passesToAdvance` (3), `inARow` (true), `triesPerValue` (10), `onFail` ("stepDown"), `attemptLimit` (0) |
| `LapCount` | `laps` (1) |
| `Duration` | `seconds` (300). The basic range starts at 60. |
| `NotationPrompt` | `display` ("tab"), `disclosure` ("shown"), `previewBeats`, `maxPlays` |
| `ChordPrompt` | `barsPerChord` (2), `playback` ("block"), `audible` (false) |
| `ClipPrompt` | `audiblePasses` (1), `silentPasses` (0) |
| `IntervalPrompt` | `referenceTone` (true), `disclosure` ("named") |

- A ramp has a `span`, not an end value. A ramp from 72 to 88 bpm in steps of 8 is `span` 16 and `step` 8.
- A `restBeats` of -1 means 1 bar for a pool with more than one item, and 0 for a pool with one item.
- Preset IDs: `noteQuiz`, `intervalQuiz`, `phrase`, `rhythm`, `technique`, `chordChanges`, `improvisation`, `earQuiz`, `mediaLoop`. `Preset.makeMotif(id:pool:registry:)` gives `FixedTempo`, `LapCount`, and `RandomSelector`.
- The rhythm preset is the phrase preset with `pitchPoints` 0. No rhythm target type exists.
- The media loop preset uses `NoResponse` and `NoEvaluator`.
- Chord quality IDs in `BuiltInCatalogs.chordQualities`: `maj`, `min`, `dim`, `aug`, `m7`, `7`. Interval IDs: `m3`, `M3`, `P4`, `P5`.
- `Pool(targets:transposition:inversions:)`. `Pool.allTwelveKeys` is the transposition for all 12 roots.

### `DetectorKit`

- `DetectionEngine(sampleRate:parameters:calibration:)`. `process(_ samples: [Float]) -> [EngineUpdate]`. One thread uses the engine.
- `EngineUpdate` has the cases `started`, `updated`, and `ended`, each with a `DetectionEvent`.
- `DetectionEvent` has `id`, `onsetSample`, `fast`, `slow`, `endSample`, and the computed `displayed: Detection?`.
- `Detection` has `notes: [Note]`, `kind`, and `centsOffset: Double?`. `Note.midi` maps to `Pitch(midi:)`.
- `Parameters()` has a `hopSize` of 256 and a `slowMinWindow` of 5120 samples.
- `App/AudioInput.swift` shows a working mic capture with host time stamps. It uses a session for record only.

### `PracticeStore`

- `PracticeHistoryStore(url:)` throws `StoreError.unreadable`, `newerFormat(Int)`, or `writeFailed`.
- Methods: `add(_:)`, `runs(routineID:)`, `schedule(routineID:)`, `streak(routineID:today:)`.
- `HistoryItemStats(runs:motifID:contentVersion:)` conforms to `ItemStats`.
- `LocalDay(date:calendar:)`.
- The record initializers take every stored property in declaration order. See `Records.swift`.
- The Plan 3 handoff, section "What Plan 4 must know", lists how the app fills each record field. That file is `docs/superpowers/HANDOFF-2026-12-22-plan-3-final-build.md`. Copy that section into the plan before anyone erases the file.

### Name clashes

- `Measurement` exists in `PracticeModel` and in `Foundation`. Write `PracticeModel.Measurement`.
- `Motif` is written as `PracticeModel.Motif` in the engine.
- `Duration` exists in `PracticeModel` and in the Swift standard library. Write `PracticeModel.Duration`.
- `HistoryStore` is a public type of `DetectorKit`. The store class is `PracticeHistoryStore`.

## Points that the plan must decide

The design leaves these to the builder or does not name them.

- The `timeBase` value of the `.rest(seconds: 0)` that a paused runner returns.
- The names and the shapes of the driver state, the time line protocol, the sound output protocol, and the note source protocol.
- The fixed UUID of each sample routine and each sample motif.
- The notes of the rhythm pattern, the lick, the chromatic pattern, and the sample clip.
- The method that maps the output time and the mic capture time to one time line.
- The lines of the phone checklist for Gate 3.

## Open items

- Five handoff documents are untracked: this file and the four older ones. Ask the owner before you commit or erase them.
- The Plan 2 and Plan 3 workspace folders in `.superpowers/sdd/` still exist. The Plan 3 build passed, so the owner can erase both.
- The harmonic context of the main spec needs a new field in `PracticeModel`. No plan owns it.
- The Slice 1 code has three possible errors in `CSVExporter.swift:33`, `SequenceMatcher.swift:32`, and `TestRunner.swift:179`. The Mac build passed, so they can be gone. Gate 2 of Plan 4A builds the probe target again.
- The design lists four open risks: the visual click, the fixed calibration values, the session that plays and records, and the gap of 1 bar for detector motifs. Gate 3 measures the first three.

## Next actions

1. Read the design doc and the Plan 3 plan document.
2. Write `docs/superpowers/plans/2026-12-22-plan-4a-practice-loop.md` with the skill `superpowers:writing-plans`.
3. Do the self-review of that skill.
4. Ask the owner to review the plan. Do not ask for the execution method.
5. After the approval, make the ledger at `.superpowers/sdd/2026-12-22-plan-4a-practice-loop/progress.md` and start wave 1 with the skill `superpowers:subagent-driven-development`.
