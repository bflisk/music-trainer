# Plan 4A: Practice Loop Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking. The section "Orchestrator Instructions" below changes some points of that skill.

**Goal:** Put the practice loop on the phone. The user picks one of three sample routines, practices it with a real guitar, sees a grade for each attempt, and gets the run saved to the history file and its streak.

**Architecture:** Two new packages hold every logic part. `PracticeSession` imports no audio and no UI. It holds `SessionDriver`, the three host protocols, `RecordBuilder`, the prompt sounds and texts, and `SampleRoutines`. `DetectorAdapter` is the only code that wraps `DetectorKit` and turns its events into `PlayedNote`s. `TrainerApp` is the SwiftUI target `MusicTrainer`. It implements the three protocols with one `AVAudioEngine` and one time line, and has four list screens. Three small changes in `PracticeEngine` give the runner a time base for every segment, keep the last self-grade open until `summary()`, and key the item stats by motif.

**Tech Stack:** Swift 5 language mode (toolchain Swift 6.4.4), XCTest, Swift Package Manager, SwiftUI, AVFoundation, XcodeGen, Xcode 27.3, iOS 17.

**Spec:** `docs/superpowers/specs/2026-12-22-plan-4a-practice-loop-design.md` (the "design"). It adds to `docs/superpowers/specs/2026-12-22-motif-architecture-design.md` (the "architecture spec") and to `docs/superpowers/specs/2026-11-19-music-trainer-design.md` (the "main spec"). Read the design in full before any task. Where the design says that no compiler exists, this plan replaces it: the work now runs on the Mac.

## Plan Series

| Plan | Content | State |
|---|---|---|
| 1 | `MusicCore`, `PracticeModel` | Complete. |
| 2 | `PracticeEngine` | Complete. |
| 3 | `PracticeStore` | Complete. |
| 4A (this plan) | `PracticeSession`, `DetectorAdapter`, `TrainerApp`, three runner changes | |
| Later | The builder, authoring, media, history views, calibration | Design not written |
| Later | YouTube integration | Later slice, by decision of the owner |

## Global Constraints

- The work runs on the Mac. Swift 6.4.4, Xcode 27.3, and XcodeGen are installed. Every task runs its tests or its build. The owner set this on 2026-12-23.
- Minimum version: iOS 17 and macOS 13. Swift 5 language mode in every target (`swiftLanguageVersions: [.v5]`, `SWIFT_VERSION: "5.0"`). Do not use Swift 6 strict concurrency features.
- `PracticeSession` imports only `Foundation`, `MusicCore`, `PracticeModel`, `PracticeEngine`, and `PracticeStore`. It imports no audio framework and no UI framework.
- `DetectorAdapter` imports only `Foundation`, `DetectorKit`, `MusicCore`, and `PracticeModel`.
- Only `DetectorAdapter` imports `DetectorKit`, apart from the `App` folder of the target `MusicTrainerProbe`.
- `PracticeEngine` and `PracticeStore` do not depend on each other. `PracticeSession` connects them.
- Every public struct in a new package has an explicit `public init` that takes all stored properties in declaration order.
- Every number that the design names is a property of `SessionDefaults`, `RunSettings`, or `AdapterDefaults`, or a static constant. No task hardcodes such a number in logic.
- The driver, the runner, and the store run on the main thread. The detector runs on the mic queue of `TrainerApp`. `TrainerApp` passes values, not objects, between them.
- The app adds no binary file. Every sound comes from code: the synth, the click, and the sample clip that the app renders at first launch.
- Every screen uses `NavigationStack`, `List`, `Section`, `Button`, `Text`, and `.sheet`/`.alert`. No custom drawing and no custom layout. The click indicator is a row of `Text` dots. The app runs in portrait.
- Name clashes: write `PracticeModel.Measurement`, `PracticeModel.Duration`, and `PracticeModel.Motif` in every file that imports `Foundation` or `SwiftUI` with `PracticeModel`. Write `PracticeHistoryStore` for the store class, because `DetectorKit` has a `HistoryStore`. `PracticeStore` has a `HistoryFile` struct, so the app type for the file location is `HistoryLocation`.
- An implementer changes only the files in its task. An implementer does not commit.
- Shell scripts use LF line endings.
- The sample routines are data. The host reads only the attempt plan and the effective motif.

## Decisions Made in This Plan

The design left these points open, or named a rule that needs an exact value. The plan decides each one. The owner can change each one.

- **The paused rest.** `RoutineRunner.next()` returns `.rest(seconds: 0, timeBase: motif.timeBase)` for a paused runner. `motif` is the effective motif of the slot that the runner is in. The driver stops on a pause, so it never takes cues from this segment.
- **The time base of each segment.** `AttemptPlan.timeBase`, `Segment.countIn(seconds:timeBase:)`, and `Segment.rest(seconds:timeBase:)` carry the time base of the attempt that the segment belongs to, with the attempt value applied.
- **Item stats per motif.** The design says that the app builds one `HistoryItemStats` per motif. `RoutineRunner.init` takes one `ItemStats`, and item IDs such as `0/0/0` repeat across motifs. So the runner takes `stats: [UUID: any ItemStats]`, keyed by motif ID (Task 3).
- **Protocol names.** `PracticeTimeLine`, `SoundOutput`, and `NoteSource`. `SoundRequest` and `Tone` are their value types (Task 5).
- **One wake at a time.** `PracticeTimeLine` has `wake(at:_:)` and `cancelWake()`. A new wake replaces the pending one. The driver keeps its own ordered agenda and always asks for the earliest entry. A wake only changes what the screen shows or triggers a report. Every sound is scheduled ahead on the audio time line, so the jitter of a main-thread timer does not reach any sound or window time.
- **The driver fetches ahead.** After a count-in, a rest, or a skip, the driver calls `next()` again at once, until it gets an attempt or `.finished`. So the sounds of the next attempt are scheduled before it starts. The screen switches to the next plan only when its first segment starts.
- **The schedule lead.** No segment starts earlier than `now + scheduleLeadMs` (50 ms). This handles a late wake (Review Focus 1).
- **The note source looks back only.** `NoteSource.notes(fromTime:toTime:zeroTime:)` returns the notes whose onset time is in the closed range, with `onsetMs` counted from `zeroTime`. It answers at once from the events that the detector has seen so far. `onNote` tells the driver that a new note arrived, for the early end of a `Free` window.
- **Prompt sounds are notes.** `PracticeSession` turns each prompt into a list of `Tone`s (pitch, offset, length). The app synth only renders the list. The chord voicing: the root at MIDI `48 + root`, and each next pitch class at the first MIDI note above the previous one. An arpeggio starts one note every `arpeggioStepSeconds` (0.12 s).
- **The visual click.** `DriverState.click` holds the cues that the indicator follows. `SoundOutput` receives only the cues that are audible: every count-in, and the cues of a window or a rest only with headphones and `audibleClick` on.
- **"More" for the shown motif only.** `more()` calls the runner only while the runner is still in the visit of the plan on the screen. In the last 100 ms of a non-scoring motif, the runner has already left it. A tap there does nothing. It does not add laps to the next motif.
- **The fixed IDs.** Routines `…0101` to `…0103`, motifs `…0201` to `…0209`, slots `…0301` to `…0309`, the sample clip `…0401`. Each ID has the form `00000000-0000-4000-8000-000000000NNN` (Task 5).
- **The sample phrases.** Each note of a sample phrase has an explicit fret position. The table in Task 5 lists the notes.
- **The two time line ends.** The time line is `mach_absolute_time` in seconds. A sound for time T is scheduled at host time `T - session.outputLatency`. A mic block gets time `hostTime - session.inputLatency`. Gate 3 measures whether this is enough.
- **The project name.** `project.yml` names the project `MusicTrainer`. It has the two targets `MusicTrainer` and `MusicTrainerProbe`, each with its own scheme. `build.sh` builds both.
- **The history file.** `history.json` in Application Support. A damaged file is renamed to `history-damaged-<yyyyMMdd-HHmmss>.json`.
- **The sample clip.** 8 seconds at 120 bpm: Am, F, C, G, one bar each, rendered by the synth into `Application Support/Media/sample-clip.caf` (mono, 48 kHz, float).

## Review Focus

Each line names an input or a condition that the specs imply but that no behavior test of the main flow covers. The owning task has a test for it.

1. **A late wake.** The main thread can be late, for example after a long stall. The driver must never schedule a sound or a window in the past. It starts the next segment at `now + scheduleLeadMs` at the earliest. Test: Task 8 `testALateWakeNeverSchedulesASoundInThePast`.
2. **A report time outside the window.** For a non-scoring motif, `windowEnd - leadMs` can fall before the window start. For a scoring motif, `windowEnd + gradeDelayMs` can fall after the next attempt would start. The driver never reports before the window starts, and it never starts the next attempt before the report. Tests: Task 8 `testAWindowShorterThanTheLeadReportsAtTheWindowStart` and `testTheNextAttemptNeverStartsBeforeTheReport`.
3. **A tap outside the window.** A tap before the window opens, a second tap, and a tap after the report are ignored. Test: Task 9 `testATapInTheWindowEndsItAndGradesTheChoice`.
4. **"More" or a self-grade at the wrong moment.** "More" after the runner left the shown motif and a self-grade tap before any self-graded attempt ended do nothing. Tests: Task 9 `testMoreIsIgnoredAfterTheRunnerLeftTheShownMotif` and `testASelfGradeOutsideTheOpenZoneIsIgnored`.
5. **A detector event that is not one note.** An event with two notes, or with no displayed detection yet, gives no `PlayedNote`. A later correction of an event does not change a result that the driver already has. Tests: Task 4 `testMappingDropsAChordAndAnEventWithNoDetection` and `testALaterCorrectionDoesNotChangeAnEarlierResult`.

---

## Orchestrator Instructions

These points replace the matching points of the skill `superpowers:subagent-driven-development`. The owner set the method, so do not ask for it again.

- **Branch.** Continue on `practice-model`.
- **Ledger.** `.superpowers/sdd/2026-12-22-plan-4a-practice-loop/progress.md`.
- **Models.** Every implementer, every reviewer, and every fix agent: `model: sonnet`. Pass it on every dispatch.
- **Commits.** The controller commits after each task, with explicit file paths. Never `git add -A` or `git add .`: the tree has untracked folders that the owner has not decided on (`claude-skills/`, the handoff files). Do not push. The repository has no remote.
- **Commit message.** `feat(engine): task N <name>`, `feat(adapter): task N <name>`, `feat(session): task N <name>`, or `feat(app): task N <name>`.
- **The brief for each implementer.** The path of this plan and the number of its task, the path of the design, and this text: "Read the Global Constraints, the Decisions, and the Interfaces blocks of the tasks that yours consumes. Follow the steps in order. Run every command in the steps and report its last lines. Do not commit."
- **After each task.** The controller runs the test or build command of the task's last step itself before it commits. A task is done only when that command passes.
- **No parallel tasks in one module.** Two agents that edit the same package or the same app target break each other's builds. Only the tasks in one wave row run in parallel.

### Before wave 1

The baseline build of 2026-12-23 showed one failure: the `PracticeStore` tests do not compile with this XCTest. In `Packages/PracticeStore/Tests/PracticeStoreTests/TrendTests.swift`, the private helper `value(_:_:)` collides with an instance method of `XCTestCase`. The controller does this before wave 1:

- [ ] Rename the helper to `trendValue` and change each call in that file.
- [ ] Run `chmod +x build.sh`. The file lost its execute bit in the move to the Mac.
- [ ] Run `cd Packages/PracticeStore && swift test 2>&1 | grep -E "Executed|error:"`. Expected: `Executed N tests, with 0 failures`.
- [ ] Commit `Packages/PracticeStore/Tests/PracticeStoreTests/TrendTests.swift` and `build.sh` with the message `fix(store): rename the trend test helper for the new XCTest`.

### Waves

| Wave | Tasks | Then |
|---|---|---|
| 1 | 1, 4 | |
| 2 | 2 | |
| 3 | 3 | |
| 4 | 5 | |
| 5 | 6 | |
| 6 | 7 | |
| 7 | 8 | |
| 8 | 9 | |
| 9 | 10 | **Gate 1** |
| 10 | 11 | |
| 11 | 12 | |
| 12 | 13 | |
| 13 | 14 | |
| 14 | 15 | **Gate 2**, then **Gate 3** |

- **Gate 1 (package gate).** The controller runs `./build.sh`. Pass: `kit-test.log`, `core-test.log`, `model-test.log`, `engine-test.log`, `store-test.log`, `adapter-test.log`, and `session-test.log` each end with `exit: 0`.
- **Gate 2 (build gate).** The controller runs `./build.sh`. Pass: Gate 1 holds, and `app-build.log` and `trainer-build.log` each end with `BUILD SUCCEEDED`. Then the simulator check of Task 15 step 5.
- **Gate 3 (phone gate).** The owner opens `MusicTrainer.xcodeproj`, sets the signing team for the target `MusicTrainer`, installs it on the iPhone, and follows the checklist at the end of this plan. The owner reports with a short statement, for example "success". Record it in the ledger as a ruling. Ask for details only if the owner reports a problem.

### Stop and ask the owner

- A fix needs a change to a rule of the design or of this plan's Decisions.
- A task needs a file that belongs to another task.
- A test fails three rounds in a row on the same assertion.

---

## File Structure

```
build.sh                                        adapter and session tests (Tasks 4, 5), both app builds (Task 11)
project.yml                                     project MusicTrainer, target MusicTrainer (Task 11)
.gitignore                                      TrainerApp/Info.plist (Task 11)
Packages/PracticeEngine/Sources/PracticeEngine/
  RunTypes.swift                                AttemptPlan.timeBase, Segment time bases (Task 1)
  RoutineRunner.swift                           time bases (Task 1), late self-grade (Task 2), stats per motif (Task 3)
Packages/PracticeEngine/Tests/PracticeEngineTests/
  EngineTestSupport.swift                       Make.metered (Task 1), Make.runner stats (Task 3)
  RunnerCoreTests.swift                         segments helper (Task 1), stats (Task 3)
  RunnerControlTests.swift                      values, late self-grade tests (Tasks 1, 2)
  RunnerPlanTests.swift                         segments helper, time base test (Task 1), stats test (Task 3)
  RunSummaryTests.swift                         segments helper (Task 1)
Packages/DetectorAdapter/                       (Task 4)
  Package.swift
  Sources/DetectorAdapter/DetectionMapping.swift
  Sources/DetectorAdapter/DetectorAdapter.swift
  Tests/DetectorAdapterTests/DetectionMappingTests.swift
  Tests/DetectorAdapterTests/DetectorAdapterTests.swift
  Tests/DetectorAdapterTests/AdapterSynth.swift
Packages/PracticeSession/
  Package.swift                                 (Task 5)
  Sources/PracticeSession/
    Host.swift                                  PracticeTimeLine, SoundOutput, NoteSource, SoundRequest, Tone (Task 5)
    SessionDefaults.swift                       SessionDefaults (Task 5)
    SessionSetup.swift                          effective motifs, validation, mic use, stats (Task 5)
    SampleRoutines.swift                        SampleIDs, SampleRoutines (Task 5)
    RecordBuilder.swift                         RecordBuilder (Task 6)
    PromptSounds.swift                          PromptSounds (Task 7)
    Presentation.swift                          Tab, PromptText, SessionText (Task 7)
    DriverState.swift                           DriverPhase, DriverState, ClickRun, VisitProgress, AttemptFeedback (Task 8)
    SessionDriver.swift                         SessionDriver (Tasks 8, 9)
  Tests/PracticeSessionTests/
    SessionTestSupport.swift                    T, ManualTimeLine, RecordingOutput, ScriptedNotes, Fixture (Tasks 5, 8)
    SampleRoutinesTests.swift                   (Task 5)
    SessionSetupTests.swift                     (Task 5)
    RecordBuilderTests.swift                    (Task 6)
    PromptSoundsTests.swift                     (Task 7)
    PresentationTests.swift                     (Task 7)
    DriverTimingTests.swift                     (Task 8)
    DriverControlTests.swift                    (Task 9)
    ScriptedRunTests.swift                      (Task 10)
TrainerApp/
  MusicTrainerApp.swift                         entry point (Task 11), scene phase (Task 14)
  Audio/HostTime.swift                          mach time in seconds (Task 12)
  Audio/MainTimeLine.swift                      PracticeTimeLine (Task 12)
  Audio/AudioEngineHost.swift                   session, engine, mic blocks, SoundOutput (Task 12)
  Audio/PluckSynth.swift                        the plucked-string synth (Task 12)
  Audio/ClickSound.swift                        the click sound (Task 12)
  Audio/SampleClip.swift                        renders the sample clip file (Task 12)
  Audio/MicFeed.swift                           NoteSource over DetectorAdapter (Task 13)
  Audio/LiveAudioRoute.swift                    AudioRoute (Task 13)
  MediaFileLibrary.swift                        MediaLibrary (Task 13)
  HistoryLocation.swift                         the history file location and the damaged-file rename (Task 14)
  PracticeViewModel.swift                       the view model (Task 14)
  Views/RoutineListView.swift                   (Task 11 placeholder, Task 15)
  Views/RoutineDetailView.swift                 (Task 15)
  Views/PracticeView.swift                      the practice screen and the pause sheet (Task 15)
  Views/SummaryView.swift                       (Task 15)
```

---

### Task 1: Runner: the time base of every segment

**Files:**
- Modify: `Packages/PracticeEngine/Sources/PracticeEngine/RunTypes.swift` (`AttemptPlan`, `Segment`)
- Modify: `Packages/PracticeEngine/Sources/PracticeEngine/RoutineRunner.swift` (`next`, `advance`, `makePlan`)
- Test: `Packages/PracticeEngine/Tests/PracticeEngineTests/EngineTestSupport.swift`
- Test: `Packages/PracticeEngine/Tests/PracticeEngineTests/RunnerCoreTests.swift`
- Test: `Packages/PracticeEngine/Tests/PracticeEngineTests/RunnerControlTests.swift`
- Test: `Packages/PracticeEngine/Tests/PracticeEngineTests/RunnerPlanTests.swift`
- Test: `Packages/PracticeEngine/Tests/PracticeEngineTests/RunSummaryTests.swift`

**Interfaces — Consumes:** `TimeBase.withBaseValue(_:)`, `Transport.countInSeconds(_:)`, `Transport.restSeconds(_:poolCount:)`.

**Interfaces — Produces:**

```swift
// RunTypes.swift
public struct AttemptPlan: Equatable, Sendable {
    // existing fields, then after `base`:
    public let timeBase: TimeBase          // the time base of the motif with the attempt value applied
    // existing fields ...
    public init(slotIndex: Int, motifID: UUID, contentVersion: Int, routineLap: Int, motifLap: Int,
                itemID: String, target: Target, gradedTarget: Target, referencePitch: Pitch?,
                value: Double, base: Double, timeBase: TimeBase, passKind: PassKind, micOpen: Bool,
                isExtra: Bool, promptSeconds: Double, listenSeconds: Double,
                acceptedLabels: [String], buttons: [String])
}

public enum Segment: Equatable, Sendable {
    case countIn(seconds: Double, timeBase: TimeBase)
    case attempt(AttemptPlan)
    case rest(seconds: Double, timeBase: TimeBase)
    case skipped(slotIndex: Int)
    case finished
}
```

- [ ] **Step 1: Change the existing tests to the new shapes.**
  - In the `segments` helper of `RunnerCoreTests.swift`, `RunnerControlTests.swift`, `RunnerPlanTests.swift`, and `RunSummaryTests.swift`, change `case .countIn(let seconds):` to `case .countIn(let seconds, _):` and `case .rest(let seconds):` to `case .rest(let seconds, _):`.
  - In `RunnerCoreTests.swift` (`testDurationEndsAfterTheAttemptInProgress`) and `RunSummaryTests.swift` (`testADurationVisitScoresItsLastLap`), change `case .rest(let s):` to `case .rest(let s, _):`.
  - In `RunnerControlTests.swift`, change the six segment equality assertions (lines 63, 67, 84, 110, 114, 126 today) to carry the time base: `.countIn(seconds: 2, timeBase: m120)`, `.rest(seconds: 2, timeBase: m120)`, `.rest(seconds: 2, timeBase: m120)`, `.rest(seconds: 0, timeBase: m120)`, `.countIn(seconds: 2, timeBase: m120)`, and `.rest(seconds: 0.5, timeBase: TimeBase.standard(.free))`.

- [ ] **Step 2: Add the helper and two new tests.**

```swift
// EngineTestSupport.swift, in enum Make
static func metered(_ tempo: Double) -> TimeBase {
    .metered(tempo: tempo, beatsPerBar: 4, beatUnit: 4)
}
```

```swift
// RunnerPlanTests.swift
func testSegmentsCarryTheTimeBaseOfTheAttempt() {
    let m120 = Make.metered(120); let m124 = Make.metered(124); let m128 = Make.metered(128)
    let one = Make.onePhrase()
    let twoPhrases = Pool(targets: one.targets + one.targets, transposition: [], inversions: false)   // 2 items, so a rest is 1 bar
    var m = Make.motif("phrase", pool: twoPhrases, timeBase: m120, laps: 2)
    m.progression = ScheduledRamp(settings: Settings(values: ["span": .number(8), "step": .number(4)]))
    let r = Make.runner([m])
    XCTAssertEqual(r.next(), .countIn(seconds: 2, timeBase: m120))
    guard case .attempt(let first) = r.next() else { return XCTFail() }
    XCTAssertEqual(first.timeBase, m120)
    r.finishAttempt(Make.played(60, at: 0), responseTimeMs: nil)
    XCTAssertEqual(r.next(), .rest(seconds: 240.0 / 124.0, timeBase: m124))   // 1 bar at the tempo of the next attempt
    guard case .attempt(let second) = r.next() else { return XCTFail() }
    XCTAssertEqual(second.value, 124); XCTAssertEqual(second.timeBase, m124)
    r.finishAttempt(Make.played(60, at: 0), responseTimeMs: nil)
    XCTAssertEqual(r.next(), .rest(seconds: 240.0 / 128.0, timeBase: m128))
    guard case .attempt(let third) = r.next() else { return XCTFail() }
    XCTAssertEqual(third.value, 128); XCTAssertEqual(third.timeBase, m128)
    r.finishAttempt(Make.played(60, at: 0), responseTimeMs: nil)
    XCTAssertEqual(r.next(), .countIn(seconds: 2, timeBase: m120))            // the second motif lap starts at 120
}
```

```swift
// RunnerControlTests.swift
func testAPausedRunnerReturnsARestWithTheTimeBaseOfTheSlot() {
    let r = Make.runner([Make.motif("phrase", pool: Make.onePhrase(), timeBase: m120)])
    _ = r.next()
    guard case .attempt = r.next() else { return XCTFail() }
    r.pause()
    XCTAssertEqual(r.next(), .rest(seconds: 0, timeBase: m120))
    XCTAssertTrue(r.resume())
    XCTAssertEqual(r.next(), .countIn(seconds: 2, timeBase: m120))
}
```

- [ ] **Step 3: Run the tests. They fail to compile.**
  Run: `cd Packages/PracticeEngine && swift test 2>&1 | grep -E "error:" | head`
  Expected: errors about the extra argument `timeBase` in `countIn` and `rest`.

- [ ] **Step 4: Write the code.**
  - In `RunTypes.swift`, add `timeBase` to `AttemptPlan` after `base`, in the init after `base: Double`, and assign it. Change `Segment` as shown in Interfaces.
  - In `RoutineRunner.swift`:
    - The paused return of `next()` becomes `.rest(seconds: 0, timeBase: slotRuns[slotIndex].motif.timeBase)`.
    - The resume count-in in `advance()` returns `.countIn(seconds: seconds, timeBase: running.timeBase)`.
    - At the start of `case .attempt(let value):` in `advance()`, add `let timeBase = motif.timeBase.withBaseValue(value)`. The count-in keeps `Transport.countInSeconds(motif.timeBase)` and returns `.countIn(seconds: seconds, timeBase: timeBase)`. The rest uses `Transport.restSeconds(timeBase, poolCount: run.items.count)` and returns `.rest(seconds: seconds, timeBase: timeBase)`. `InProgress` uses the same local.
    - In `makePlan`, pass `timeBase: timeBase` after `base:`. The local `timeBase` already exists there.

- [ ] **Step 5: Run the package tests.**
  Run: `cd Packages/PracticeEngine && swift test 2>&1 | grep -E "Executed .* tests|error:|failed"`
  Expected: the last line is `Executed N tests, with 0 failures` with N = 75 (73 before this task).

- [ ] **Step 6: Commit.** The seven files of the task. Message: `feat(engine): task 1 time base of every segment`.

---

### Task 2: Runner: late self-grade

**Files:**
- Modify: `Packages/PracticeEngine/Sources/PracticeEngine/RoutineRunner.swift` (`next`, `beginVisit`, `summary`, and the doc comments of `next` and `summary`)
- Test: `Packages/PracticeEngine/Tests/PracticeEngineTests/RunnerControlTests.swift`

**Interfaces — Consumes:** Task 1.

**Interfaces — Produces:** the same public functions. The behavior changes:
- `next()` does not call `finalizeWaiting()`.
- `beginVisit(_:)` does not call `finalizeWaiting()`.
- `summary()` calls `finalizeWaiting()` first if `status == .finished`.

The open self-grade still closes at the next `finishAttempt`, `pause`, or `quit`. `finalizeWaiting()` changes the progression only if `w.lapSerial == lapSerial`, and `beginVisit` increases `lapSerial`, so a late verdict never changes a later visit.

- [ ] **Step 1: Change three tests and add three tests in `RunnerControlTests.swift`.**

  In `testSelfGradeArrivesOneAttemptLate`, replace the lines after the last `XCTAssertEqual(play()?.value, 124)` with:

```swift
        XCTAssertNil(play())
        XCTAssertEqual(r.attempts.count, 3)                                  // attempt 4 still waits
        _ = r.summary()                                                       // summary closes it with no verdict
        XCTAssertEqual(r.attempts.map { $0.result.verdict }, [.pass, .pass, .pass, nil])
        XCTAssertEqual(r.attempts.map { $0.plan.value }, [120, 120, 124, 124])
        XCTAssertEqual(r.laps.count, 1); XCTAssertEqual(r.laps[0].attempts, 4)
        XCTAssertEqual(r.laps[0].highestClean, 124); XCTAssertTrue(r.laps[0].succeeded)
```

  In `testATapDuringTheRestGradesTheLastAttempt`, replace the final `XCTAssertEqual(r.next(), .finished)` and the line after it with:

```swift
        XCTAssertEqual(r.next(), .finished)
        XCTAssertEqual(r.attempts.map { $0.result.verdict }, [.pass])         // attempt 2 still waits
        _ = r.summary()
        XCTAssertEqual(r.attempts.map { $0.result.verdict }, [.pass, nil])
```

  In `testATapDuringTheNextAttemptGradesTheAttemptBefore`, replace the end of the test with:

```swift
        r.selfGrade(.fail)                                                    // the tap grades attempt 2
        XCTAssertEqual(r.next(), .finished)
        XCTAssertEqual(r.attempts.map { $0.result.verdict }, [.pass])         // attempt 2 still waits
        _ = r.summary()
        XCTAssertEqual(r.attempts.map { $0.result.verdict }, [.pass, .fail])
```

  Add:

```swift
func testTheFinalSelfGradeStaysOpenUntilSummary() {
    let chords = Pool(targets: [.chord(Chord(root: 0, quality: q("maj"), inversion: 0))],
                       transposition: [], inversions: false)
    let r = Make.runner([Make.motif("chordChanges", pool: chords, timeBase: m120)])
    XCTAssertEqual(r.next(), .countIn(seconds: 2, timeBase: m120))
    guard case .attempt = r.next() else { return XCTFail() }
    r.finishAttempt(Make.played(60, at: 0), responseTimeMs: nil)          // waits for a tap
    XCTAssertEqual(r.next(), .finished)                                    // next() leaves it open
    XCTAssertEqual(r.attempts.count, 0)
    r.selfGrade(.pass)                                                    // the tap arrives after .finished
    let first = r.summary()                                               // summary() closes it
    XCTAssertEqual(r.attempts.map { $0.result.verdict }, [.pass])
    XCTAssertNil(r.laps[0].highestClean)                                   // the late verdict is not in the lap
    XCTAssertEqual(first.status, .finished)
    XCTAssertEqual(r.summary(), first)                                     // a second call changes nothing
}

func testASelfGradeClosesAtTheNextFinishAttempt() {
    let chords = Pool(targets: [.chord(Chord(root: 0, quality: q("maj"), inversion: 0)),
                                  .chord(Chord(root: 7, quality: q("maj"), inversion: 0))],
                       transposition: [], inversions: false)
    let r = Make.runner([Make.motif("chordChanges", pool: chords, timeBase: m120, laps: 2)])
    XCTAssertEqual(r.next(), .countIn(seconds: 2, timeBase: m120))
    guard case .attempt = r.next() else { return XCTFail() }
    r.finishAttempt(Make.played(60, at: 0), responseTimeMs: nil)          // attempt 1 waits
    XCTAssertEqual(r.next(), .rest(seconds: 2, timeBase: m120))
    r.selfGrade(.pass)
    guard case .attempt = r.next() else { return XCTFail() }               // attempt 2 starts
    XCTAssertEqual(r.attempts.count, 0)                                    // the tap does not close it by itself
    r.finishAttempt(Make.played(60, at: 0), responseTimeMs: nil)          // closes attempt 1, attempt 2 waits
    XCTAssertEqual(r.attempts.map { $0.result.verdict }, [.pass])
}

func testALateSelfGradeDoesNotChangeTheNextVisit() {
    var m = Make.motif("technique", pool: Make.onePhrase(), timeBase: m120)
    m.progression = CheckedRamp(settings: Settings(values: ["span": .number(4), "step": .number(4),
                                                              "passesToAdvance": .number(1)]))
    let r = Make.runner([m], laps: 2)
    func nextAttempt() -> AttemptPlan? {
        while true {
            switch r.next() {
            case .attempt(let p): return p
            case .finished: return nil
            default: continue
            }
        }
    }
    XCTAssertEqual(nextAttempt()?.value, 120)                             // visit 1, attempt 1
    r.finishAttempt(Make.played(60, at: 0), responseTimeMs: nil)          // waits for a tap
    XCTAssertEqual(nextAttempt()?.value, 120)                             // visit 2 starts; no verdict has arrived
    r.selfGrade(.pass)                                                    // the tap arrives during visit 2
    r.finishAttempt(Make.played(60, at: 0), responseTimeMs: nil)          // closes visit 1's attempt
    XCTAssertEqual(r.attempts.map { $0.result.verdict }, [.pass])
    XCTAssertEqual(nextAttempt()?.value, 120)                             // visit 2 did not advance from visit 1's pass
    r.quit()
    XCTAssertEqual(r.next(), .finished)
    XCTAssertEqual(r.attempts.count, 2)                                    // visit 2's attempt waited and quit() closed it
}
```

- [ ] **Step 2: Run the tests. The six tests above fail.**
  Run: `cd Packages/PracticeEngine && swift test --filter RunnerControlTests 2>&1 | grep -E "error:|failed|Executed"`
  Expected: failures in the six tests above, and no compile error.

- [ ] **Step 3: Write the code.**
  - `next()` becomes:
    ```swift
    public func next() -> Segment {
        if status == .paused { return .rest(seconds: 0, timeBase: slotRuns[slotIndex].motif.timeBase) }
        if status == .finished || status == .quit { return .finished }
        return advance()
    }
    ```
  - Remove the `finalizeWaiting()` call from `beginVisit(_:)`.
  - Add `if status == .finished { finalizeWaiting() }` as the first line of `summary()`.
  - The doc comment of `next()` becomes: "A self-graded attempt waits for the tap of the user until the next `finishAttempt`, `pause`, or `quit`. At the end of a run, `next()` leaves it open and `summary()` closes it."
  - The doc comment of `summary()` becomes: "Call it after `next()` returns `.finished`. For a finished run, `summary()` closes the waiting self-graded attempt first."

- [ ] **Step 4: Run the package tests.**
  Run: `cd Packages/PracticeEngine && swift test 2>&1 | grep -E "Executed .* tests|error:|failed"`
  Expected: `Executed 78 tests, with 0 failures`.

- [ ] **Step 5: Commit.** The two files. Message: `feat(engine): task 2 late self-grade`.

---

### Task 3: Runner: item stats per motif

**Files:**
- Modify: `Packages/PracticeEngine/Sources/PracticeEngine/RoutineRunner.swift` (the `stats` property, `init`, the `JoinedStats` call in `advance`)
- Test: `Packages/PracticeEngine/Tests/PracticeEngineTests/EngineTestSupport.swift` (`Make.runner`)
- Test: `Packages/PracticeEngine/Tests/PracticeEngineTests/RunnerCoreTests.swift` (the direct `RoutineRunner(` call near line 121)
- Test: `Packages/PracticeEngine/Tests/PracticeEngineTests/RunnerPlanTests.swift`

**Interfaces — Consumes:** Task 2.

**Interfaces — Produces:**

```swift
public init(routine: Routine, library: MotifLibrary, registry: PartRegistry, settings: RunSettings,
            clock: any RunClock, route: any AudioRoute, media: any MediaLibrary,
            stats: [UUID: any ItemStats], random: any RandomSource) throws
```

The selector of a slot reads `stats[motif.id]`, joined with the verdicts of the current run as today. A motif with no entry has no history.

- [ ] **Step 1: Change the helpers and write the failing test.**
  - `Make.runner` takes `stats: [UUID: any ItemStats] = [:]` in place of `stats: (any ItemStats)? = nil`, and passes it through. Change each test that passes `stats:` to Make.runner to give `[motif.id: theStats]`.
  - The direct `RoutineRunner(` call in `RunnerCoreTests.swift` passes `stats: [:]`.
  - Add to `RunnerPlanTests.swift`:

```swift
func testEachMotifReadsItsOwnStats() {
    var a = Make.motif("noteQuiz", pool: Make.notes([0, 2]))
    a.selector = WeightedSelector(settings: .empty)
    var b = Make.motif("noteQuiz", pool: Make.notes([0, 2]))
    b.selector = WeightedSelector(settings: .empty)
    // The item IDs are "0/0/0" and "1/0/0" in both motifs.
    let statsA = MapStats(["0/0/0": [.pass, .pass, .pass, .pass, .pass]])   // weights 1 and 3
    let statsB = MapStats(["1/0/0": [.pass, .pass, .pass, .pass, .pass]])   // weights 3 and 1
    let r = Make.runner([a, b], random: [0.3], stats: [a.id: statsA, b.id: statsB])
    var picked: [String] = []
    while true {
        switch r.next() {
        case .attempt(let p): picked.append(p.itemID); r.finishAttempt(Make.played(48, at: 0), responseTimeMs: nil)
        case .finished: XCTAssertEqual(picked, ["1/0/0", "0/0/0"]); return
        default: continue
        }
    }
}
```

  With a draw of 0.3 and a weight total of 4, the remainder 1.2 passes the first weight of `a` (1) and stops at its second item. For `b` it stops at the first item (weight 3).

- [ ] **Step 2: Run the tests. They fail to compile.**
  Run: `cd Packages/PracticeEngine && swift test 2>&1 | grep -E "error:" | head -5`
  Expected: an error that `[UUID : any ItemStats]` does not convert to `(any ItemStats)?`.

- [ ] **Step 3: Write the code.** Change the stored property and the init parameter to `[UUID: any ItemStats]`. In `advance()`, build `JoinedStats(base: stats[motif.id], overlay: …)`. Change the doc comment of the init to say that `stats` is keyed by motif ID.

- [ ] **Step 4: Run the package tests.**
  Run: `cd Packages/PracticeEngine && swift test 2>&1 | grep -E "Executed .* tests|error:|failed"`
  Expected: `Executed 79 tests, with 0 failures`.

- [ ] **Step 5: Commit.** The four files. Message: `feat(engine): task 3 item stats per motif`.

---

### Task 4: `DetectorAdapter` package

**Files:**
- Create: `Packages/DetectorAdapter/Package.swift`
- Create: `Packages/DetectorAdapter/Sources/DetectorAdapter/DetectionMapping.swift`
- Create: `Packages/DetectorAdapter/Sources/DetectorAdapter/DetectorAdapter.swift`
- Create: `Packages/DetectorAdapter/Tests/DetectorAdapterTests/DetectionMappingTests.swift`
- Create: `Packages/DetectorAdapter/Tests/DetectorAdapterTests/DetectorAdapterTests.swift`
- Create: `Packages/DetectorAdapter/Tests/DetectorAdapterTests/AdapterSynth.swift`
- Modify: `build.sh` (one test line)

**Interfaces — Consumes:** `DetectionEngine`, `DetectionEvent`, `EngineUpdate`, `Detection`, `PathResult`, `Note`, `Parameters`, `Calibration` (`DetectorKit`); `PlayedNote` (`PracticeModel`); `Pitch` (`MusicCore`).

**Interfaces — Produces:**

```swift
public enum AdapterDefaults {
    public static let retentionSeconds: Double = 60
}

public enum DetectionMapping {
    /// Nil if the event has no displayed detection, or if that detection does not have exactly one note.
    /// `centsError` is the `centsOffset` of the fast path, or 0. Times are seconds on the time line.
    public static func playedNote(_ event: DetectionEvent, onsetTime: Double, endTime: Double?, zeroTime: Double) -> PlayedNote?
}

/// Wraps one detection engine. One thread uses it.
public final class DetectorAdapter {
    /// `process` turns samples into engine updates. The tests pass a script.
    public init(sampleRate: Double, process: @escaping ([Float]) -> [EngineUpdate],
                retentionSeconds: Double = AdapterDefaults.retentionSeconds)
    /// Wraps a real `DetectionEngine`.
    public convenience init(sampleRate: Double, parameters: Parameters = Parameters(),
                            calibration: Calibration = .uncalibrated)
    /// `firstSampleTime` is the time line time of `samples[0]`. Returns true if an event got its first one-note detection.
    @discardableResult
    public func process(_ samples: [Float], firstSampleTime: Double) -> Bool
    /// The notes whose onset time is in `fromTime...toTime`, sorted by onset. Times count from `zeroTime`.
    /// An event that has not ended has an `endMs` of nil.
    public func notes(fromTime: Double, toTime: Double, zeroTime: Double) -> [PlayedNote]
}
```

The adapter counts every sample that it receives. Each `process` call stores one anchor: (the index of its first sample, `firstSampleTime`). The time of sample `s` is the time of the last anchor at or before `s`, plus `(s - anchorIndex) / sampleRate`. A sample before the first stored anchor uses the first anchor. The adapter keeps the newest version of each event by `id`. It drops events and anchors that are older than `retentionSeconds` before the newest anchor.

- [ ] **Step 1: Write the package file and the tests.**

  `Package.swift` follows `Packages/PracticeStore/Package.swift`: tools 5.9, platforms `.iOS(.v17), .macOS(.v13)`, dependencies on `../DetectorKit`, `../MusicCore`, `../PracticeModel`, a test target that depends on all four, and `swiftLanguageVersions: [.v5]`.

  `AdapterSynth.swift`: copy `silence(seconds:sampleRate:noiseDb:)` and `pluck(note:seconds:sampleRate:…)` from `Packages/DetectorKit/Tests/DetectorKitTests/Synth.swift`. In place of `note.frequency(offsetCents:)`, compute `440 * pow(2, (Double(midi) - 69) / 12)`.

  Test fixtures, at the top of each test file:

```swift
private func path(_ midis: [Int], cents: Double? = nil) -> PathResult {
    PathResult(detection: Detection(notes: midis.map { Note(midi: $0) }, kind: midis.count == 1 ? .note : .chord,
                                    name: "", centsOffset: cents),
               decisionSample: 0, algorithmTimeMs: 0, correctionCount: 0)
}
```

  `DetectionMappingTests.swift`:

```swift
func testMappingTakesTheSingleNoteAndTheFastCents() {
    let e = DetectionEvent(id: 1, onsetSample: 0, fast: path([57], cents: 12))
    XCTAssertEqual(DetectionMapping.playedNote(e, onsetTime: 10.5, endTime: 10.8, zeroTime: 10.2),
                   PlayedNote(pitch: Pitch(midi: 57), centsError: 12, onsetMs: 300, endMs: 600))
}
func testMappingUsesZeroCentsWithoutAFastPath() {
    let e = DetectionEvent(id: 1, onsetSample: 0, slow: path([57]))
    XCTAssertEqual(DetectionMapping.playedNote(e, onsetTime: 10, endTime: nil, zeroTime: 10)?.centsError, 0)
}
func testMappingDropsAChordAndAnEventWithNoDetection() {
    XCTAssertNil(DetectionMapping.playedNote(DetectionEvent(id: 1, onsetSample: 0, slow: path([45, 52, 57])),
                                             onsetTime: 0, endTime: nil, zeroTime: 0))
    XCTAssertNil(DetectionMapping.playedNote(DetectionEvent(id: 2, onsetSample: 0),
                                             onsetTime: 0, endTime: nil, zeroTime: 0))
}
func testAnOnsetBeforeTimeZeroIsNegative() {
    let e = DetectionEvent(id: 1, onsetSample: 0, fast: path([57]))
    XCTAssertEqual(DetectionMapping.playedNote(e, onsetTime: 10.5, endTime: nil, zeroTime: 10.6)!.onsetMs, -100, accuracy: 1e-9)
}
```

  `DetectorAdapterTests.swift` uses a sample rate of 1000 and a scripted `process` closure that returns the next queued `[EngineUpdate]` for each call:

```swift
func testOnsetAndEndFollowTheSampleClock()                 // 1000 samples at t = 10; .started(onset 500), later .ended(end 800)
    // notes(fromTime: 10, toTime: 11, zeroTime: 10.2) == [PlayedNote(57, 0 cents, onsetMs 300, endMs 600)]
func testAnOpenEventHasNoEnd()                             // .started only: endMs == nil
func testTheWindowQueryKeepsTheClosedRangeOnly()           // onsets at 10.1, 10.2, 10.5, 10.8, 10.9; query 10.2...10.8 gives 3 notes in onset order
func testEachBlockAnchorsItsOwnSamples()                   // block 1: 1000 samples at t = 10; block 2: 1000 samples at t = 11.002
    // an onset at sample 1500 has time 11.502
func testALaterCorrectionDoesNotChangeAnEarlierResult()    // query gives pitch 57; .updated with fast path [58]; the first result still has 57, a new query has 58
func testProcessReportsOnlyANewNote()                      // .started(one note) -> true; .updated of the same event -> false;
    // .started with a chord -> false; .updated that turns a chord-less event into one note -> true
func testOldEventsAreDropped()                             // event at t = 10; a later block at t = 100; notes(0...200) is empty
func testARealEngineFindsOnePluckedNote() {
    let rate = 48000.0
    let adapter = DetectorAdapter(sampleRate: rate, calibration: Calibration(tuningOffsetCents: 0, noiseFloorDb: -70,
                                                                             stringLevelsDb: [0, 0, 0, 0, 0, 0]))
    let signal = AdapterSynth.silence(seconds: 0.5, sampleRate: rate) + AdapterSynth.pluck(midi: 57, seconds: 1.0, sampleRate: rate)
    var start = 0
    while start < signal.count {
        let end = min(signal.count, start + 1024)
        adapter.process(Array(signal[start..<end]), firstSampleTime: 5 + Double(start) / rate)
        start = end
    }
    let notes = adapter.notes(fromTime: 5, toTime: 7, zeroTime: 5)
    XCTAssertEqual(notes.map { $0.pitch.midi }, [57])
    XCTAssertEqual(notes[0].onsetMs, 500, accuracy: 30)
}
```

- [ ] **Step 2: Run the tests. They fail to compile.**
  Run: `cd Packages/DetectorAdapter && swift test 2>&1 | grep -E "error:" | head -5`
  Expected: `cannot find 'DetectionMapping' in scope` or the same for `DetectorAdapter`.

- [ ] **Step 3: Write `DetectionMapping.swift` and `DetectorAdapter.swift`** to the signatures above.

- [ ] **Step 4: Add the test line to `build.sh`**, after the store test lines:
  ```bash
  (cd Packages/DetectorAdapter && swift test 2>&1) > build-logs/adapter-test.log
  echo "adapter tests exit: $?" >> build-logs/adapter-test.log
  ```
  Add `build-logs/adapter-test.log` to the final `tail` line.

- [ ] **Step 5: Run the package tests.**
  Run: `cd Packages/DetectorAdapter && swift test 2>&1 | grep -E "Executed .* tests|error:|failed"`
  Expected: `Executed 12 tests, with 0 failures`.

- [ ] **Step 6: Commit.** The seven files. Message: `feat(adapter): task 4 detector adapter`.

---

### Task 5: `PracticeSession` scaffold, host protocols, setup, and sample routines

**Files:**
- Create: `Packages/PracticeSession/Package.swift`
- Create: `Packages/PracticeSession/Sources/PracticeSession/Host.swift`
- Create: `Packages/PracticeSession/Sources/PracticeSession/SessionDefaults.swift`
- Create: `Packages/PracticeSession/Sources/PracticeSession/SessionSetup.swift`
- Create: `Packages/PracticeSession/Sources/PracticeSession/SampleRoutines.swift`
- Create: `Packages/PracticeSession/Tests/PracticeSessionTests/SessionTestSupport.swift`
- Create: `Packages/PracticeSession/Tests/PracticeSessionTests/SampleRoutinesTests.swift`
- Create: `Packages/PracticeSession/Tests/PracticeSessionTests/SessionSetupTests.swift`
- Modify: `build.sh` (one test line)

**Interfaces — Consumes:** Tasks 1 to 3. `Preset`, `PartRegistry.engine`, `RoutineRunner`, `Cue`, `RunClock`, `MediaLibrary` (`PracticeEngine`); `MotifValidator`, `ValidationIssue`, `Routine`, `Slot`, `MotifLibrary` (`PracticeModel`); `HistoryItemStats`, `RunRecord` (`PracticeStore`).

**Interfaces — Produces:**

```swift
// Host.swift
/// Host time of the audio system, in seconds. It is the RunClock of the runner.
public protocol PracticeTimeLine: RunClock {
    /// Calls `action` on the driver's thread at `time` or later. A new call replaces the pending one.
    func wake(at time: Double, _ action: @escaping () -> Void)
    func cancelWake()
}

public struct Tone: Equatable, Sendable {
    public let pitch: Pitch
    public let offsetSeconds: Double       // from the start time of the request
    public let seconds: Double
    public init(pitch: Pitch, offsetSeconds: Double, seconds: Double)
}

public enum SoundRequest: Equatable, Sendable {
    case click(startTime: Double, cues: [Cue])                       // cue times count from startTime
    case tones(startTime: Double, tones: [Tone])
    case clip(ClipTarget, startTime: Double, speed: Double)
}

public protocol SoundOutput: AnyObject {
    /// Every start time is on the time line and not in the past.
    func play(_ request: SoundRequest)
    func stopAll()
}

public protocol NoteSource: AnyObject {
    /// The notes with an onset time in fromTime...toTime, sorted by onset. Times count from zeroTime.
    func notes(fromTime: Double, toTime: Double, zeroTime: Double) -> [PlayedNote]
    /// The host calls it on the driver's thread after each new note.
    var onNote: (() -> Void)? { get set }
}
```

```swift
// SessionDefaults.swift
public struct SessionDefaults: Equatable, Sendable {
    public var gradeDelayMs: Double          // 150
    public var leadMs: Double                // 100
    public var finalGradeSeconds: Double     // 3
    public var scheduleLeadMs: Double        // 50
    public var arpeggioStepSeconds: Double   // 0.12
    public init(gradeDelayMs: Double, leadMs: Double, finalGradeSeconds: Double, scheduleLeadMs: Double,
                arpeggioStepSeconds: Double)
    public static let standard: SessionDefaults
}
```

```swift
// SessionSetup.swift
public enum SessionSetup {
    /// One effective motif per slot, in slot order.
    public static func effectiveMotifs(routine: Routine, library: MotifLibrary, registry: PartRegistry) throws -> [PracticeModel.Motif]
    /// The issues of each slot that has at least one. The media capabilities of a motif are the union of
    /// `media.resolve(clip.media)?.capabilities` over the clip targets of its pool ([] for none or unresolved).
    public static func issues(motifs: [PracticeModel.Motif], instrument: Instrument, media: any MediaLibrary) -> [Int: [ValidationIssue]]
    /// True if a motif's response provides `.notesPerformance`.
    public static func usesMic(_ motifs: [PracticeModel.Motif]) -> Bool
    /// One `HistoryItemStats` per motif, keyed by motif ID, from every stored run.
    public static func stats(runs: [RunRecord], motifs: [PracticeModel.Motif]) -> [UUID: any ItemStats]
}
```

```swift
// SampleRoutines.swift
public enum SampleIDs {
    public static let fretboardAndEar: UUID   // ...0101
    public static let timeAndTechnique: UUID  // ...0102
    public static let songWork: UUID          // ...0103
    public static let noteQuiz, intervalQuiz, earQuiz, rhythm, phrase, technique,
                      chordChanges, improvisation, mediaLoop: UUID   // ...0201 to ...0209, in this order
    public static func slot(_ n: Int) -> UUID   // n = 1...9 gives ...0301 to ...0309, in the motif order above
    public static let sampleClip: UUID        // ...0401
}

public enum SampleRoutines {
    public static let clipSeconds: Double = 8
    public static let sampleClipRef: MediaRef   // id sampleClip, .localFile, "Sample clip", 8 s, youTubeID nil
    public static func routines() -> [Routine]                      // in the order of the design table
    public static func library(registry: PartRegistry = .engine) -> MotifLibrary
}
```

Each ID is `UUID(uuidString: "00000000-0000-4000-8000-000000000NNN")!` with NNN from the list.

**The sample motifs.** Each motif starts from `Preset.makeMotif(id:pool:registry:)` with the preset of its name, so its name is the preset name and its prompt, response, and evaluator are the preset's. Then the changes in the last column. `T(n)` is `.metered(tempo: n, beatsPerBar: 4, beatUnit: 4, options: …)`. Every routine has `laps: 1`, `instrument: .guitar6`, and one slot per motif with no override.

| Routine | Motif | Pool | Time base | Changes |
|---|---|---|---|---|
| Fretboard and ear | Note quiz | notes with pitch classes 0, 2, 4, 5, 7, 9, 11, octave nil | `.free(timeoutSeconds: 5, pauseSeconds: 0.5, strict: false)` | `WeightedSelector`, `LapCount` 8 |
| | Interval quiz | intervals 3, 4, 5, 7, ascending | the same free time base | `LapCount` 6 |
| | Ear quiz | chords `maj`, `min`, `dim`, `aug` on root 0, transposition `Pool.allTwelveKeys` | the same free time base | `LapCount` 8 |
| Time and technique | Rhythm | the rhythm phrase | `T(80)` | `LapCount` 4 |
| | Phrase | the lick | `T(72)` | `ScheduledRamp` span 16, step 8; `LapCount` 1 |
| | Technique drill | the chromatic phrase | `T(80)` | `CheckedRamp` span 16, step 8, `passesToAdvance` 1, `triesPerValue` 3; `LapCount` 1 |
| Song work | Chord changes | Am (9, `min`), C (0, `maj`), G (7, `maj`), D (2, `maj`) | `T(80)`, `restBeats` 0 | `OrderedSelector`, `LapCount` 8 |
| | Improvisation | Am7 (9, `m7`), D7 (2, `7`) | `T(90)`, `restBeats` 0 | prompt `barsPerChord` 4, `OrderedSelector`, `LapCount` 4 |
| | Media loop | the clip `sampleClipRef` from 0 to 8 | `.clip(speed: 1, bpm: nil, beatOffsetSeconds: 0, countInSeconds: 2)` | prompt `audiblePasses` 2, `silentPasses` 1; `Duration` 60 |

**The sample phrases.** (pitch, start beat, length in beats, string, fret). String 0 is low E. `pinned` is false.

| Phrase | Notes |
|---|---|
| Rhythm (1 bar) | (45, 0, 1, 1, 0), (45, 1, 0.5, 1, 0), (45, 1.5, 0.5, 1, 0), (45, 2, 1, 1, 0), (45, 3, 1, 1, 0) |
| Lick (2 bars) | (57, 0, 1, 2, 7), (60, 1, 1, 3, 5), (62, 2, 1, 3, 7), (64, 3, 1, 4, 5), (67, 4, 1, 4, 8), (64, 5, 1, 4, 5), (62, 6, 1, 3, 7), (57, 7, 1, 2, 7) |
| Chromatic (1 bar) | (45, 0, 0.5, 0, 5), (46, 0.5, 0.5, 0, 6), (47, 1, 0.5, 0, 7), (48, 1.5, 0.5, 0, 8), (50, 2, 0.5, 1, 5), (51, 2.5, 0.5, 1, 6), (52, 3, 0.5, 1, 7), (53, 3.5, 0.5, 1, 8) |

- [ ] **Step 1: Write the package file, the test support, and the tests.**

  `Package.swift` follows `Packages/PracticeEngine/Package.swift`, with dependencies on `../MusicCore`, `../PracticeModel`, `../PracticeEngine`, and `../PracticeStore`, and a test target that depends on all five.

  `SessionTestSupport.swift` starts with an enum `T` of fixtures. Tasks 6 to 10 add to this file.

```swift
enum T {
    static let m120 = TimeBase.metered(tempo: 120, beatsPerBar: 4, beatUnit: 4)
    static let free5 = TimeBase.free(timeoutSeconds: 5, pauseSeconds: 0.5, strict: false)
    /// The preset motif from `PartRegistry.engine` with a new UUID. `timeBase` replaces the default. `LapCount` with `laps`.
    static func motif(_ presetID: String, pool: Pool, timeBase: TimeBase? = nil, laps: Int = 1) -> PracticeModel.Motif
    static func notes(_ pitchClasses: [Int]) -> Pool
    static func onePhrase(_ midi: Int = 60) -> Pool          // one note at beat 0, length 1
    static func twoPhrases() -> Pool                         // the same phrase twice: 2 items
    static func chords(_ qualityIDs: [String], root: Int = 0) -> Pool
    static func q(_ id: String) -> ChordQuality              // BuiltInCatalogs.chordQualities.row(id: id)!
    static func runner(_ motifs: [PracticeModel.Motif], laps: Int = 1, headphones: Bool = false, random: [Double] = [0],
                       clock: any RunClock = ManualClock(), missing: Set<UUID> = []) -> RoutineRunner
}
struct ScriptRandom: RandomSource { /* the values in order, then the last again */ }
struct AllMedia: MediaLibrary { let missing: Set<UUID> }   // resolves every ref not in `missing` to a source with every capability
```

  `SampleRoutinesTests.swift`:

```swift
func testThereAreThreeRoutinesWithFixedIDs() {
    XCTAssertEqual(SampleRoutines.routines().map { $0.id },
                   [SampleIDs.fretboardAndEar, SampleIDs.timeAndTechnique, SampleIDs.songWork])
    XCTAssertEqual(SampleRoutines.routines().map { $0.name }, ["Fretboard and ear", "Time and technique", "Song work"])
    XCTAssertEqual(SampleRoutines.routines(), SampleRoutines.routines())
    XCTAssertEqual(SampleRoutines.routines().flatMap { $0.slots.map { $0.id } }, (1...9).map { SampleIDs.slot($0) })
}
func testEverySampleMotifPassesTheValidator()       // each effective motif: MotifValidator.validate(…, media: Set(MediaCapability.allCases)) == []
func testEachOfTheNinePresetsIsUsedOnce()           // motif names == Preset.all names as a set; each motif's prompt, response,
                                                    // and evaluator box kinds equal those of its preset
func testTheRoutinesCoverEveryKind() {
    // From all nine effective motifs:
    // time base kinds == [.metered, .clip, .free]
    // progression kinds == ["fixed", "scheduledRamp", "checkedRamp"]
    // end condition kinds == ["lapCount", "duration"]
    // selector kinds == ["random", "ordered", "weighted"]
    // evaluator kinds == ["detector", "choice", "self", "improv", "noEvaluator"]   (each as a Set)
}
func testTheTableValues() {
    // phrase: tempo 72, ScheduledRamp span 16 step 8
    // technique: tempo 80, CheckedRamp span 16 step 8 passesToAdvance 1 triesPerValue 3
    // chord changes: tempo 80, restBeats 0, ordered, laps 8, 4 targets
    // improvisation: tempo 90, restBeats 0, barsPerChord 4, laps 4
    // media loop: Duration seconds 60, audiblePasses 2, silentPasses 1, clip end 8
    // note quiz: weighted, laps 8, timeout 5; interval quiz: laps 6, semitones [3, 4, 5, 7]; ear quiz: laps 8, 48 pool items
    // rhythm: tempo 80, laps 4, 5 notes, every note pitch 45
    // lick: 8 notes, length 8 beats; chromatic: 8 notes, length 4 beats
}
func testEachSampleRoutineRunsToTheEndWithThePlainRunner()   // a loop over next() with a ManualClock: advance it by the seconds of each
                                                             // count-in and rest, and by promptSeconds + listenSeconds of each attempt;
                                                             // answer .notes([]) or .choice(plan.buttons[0]); status == .finished for each routine
```

  `SessionSetupTests.swift`:

```swift
func testEffectiveMotifsApplyTheSlotOverrides()   // a slot with baseValue 100 gives tempo 100; the motif id is unchanged
func testIssuesListOnlyTheSlotsWithProblems()      // motifs [valid phrase, phrase with an empty pool] -> [1: [.emptyPool]]
func testTheSampleRoutinesHaveNoIssues()           // for each routine with AllMedia(missing: []) -> [:]
func testUsesMic()                                 // [noteQuiz] -> true; [earQuiz, mediaLoop] -> false
func testStatsAreKeyedByMotif()                    // two runs with attempts of motif A (item "0/0/0" fail) and motif B (item "0/0/0" pass):
                                                   // stats[A.id]!.recentVerdicts(itemID: "0/0/0") == [.fail]; stats[B.id]... == [.pass]
```

- [ ] **Step 2: Run the tests. They fail to compile.**
  Run: `cd Packages/PracticeSession && swift test 2>&1 | grep -E "error:" | head -5`
  Expected: `cannot find 'SampleRoutines' in scope` or similar.

- [ ] **Step 3: Write the four source files** to the signatures and tables above.

- [ ] **Step 4: Add the test line to `build.sh`**, after the adapter lines:
  ```bash
  (cd Packages/PracticeSession && swift test 2>&1) > build-logs/session-test.log
  echo "session tests exit: $?" >> build-logs/session-test.log
  ```
  Add `build-logs/session-test.log` to the final `tail` line.

- [ ] **Step 5: Run the package tests.**
  Run: `cd Packages/PracticeSession && swift test 2>&1 | grep -E "Executed .* tests|error:|failed"`
  Expected: `Executed 11 tests, with 0 failures`.

- [ ] **Step 6: Commit.** The nine files. Message: `feat(session): task 5 scaffold, host protocols, setup, sample routines`.

---

### Task 6: `RecordBuilder`

**Files:**
- Create: `Packages/PracticeSession/Sources/PracticeSession/RecordBuilder.swift`
- Create: `Packages/PracticeSession/Tests/PracticeSessionTests/RecordBuilderTests.swift`

**Interfaces — Consumes:** Task 5. `AttemptEvent`, `LapEvent`, `SkipEvent`, `RunSummary` (`PracticeEngine`); `RunRecord`, `AttemptRecord`, `LapRecord`, `SkipRecord`, `ValueUnit`, `RecordedPass`, `RecordedSkipReason`, `RunOutcome`, `LocalDay` (`PracticeStore`).

**Interfaces — Produces:**

```swift
public enum RecordBuilder {
    /// `motifs` are the effective motifs by slot index. The outcome is `.finished` for a finished run, else `.quit`.
    public static func record(id: UUID, routineID: UUID, motifs: [PracticeModel.Motif], startedAt: Date, day: LocalDay,
                              summary: RunSummary, attempts: [AttemptEvent], laps: [LapEvent], skips: [SkipEvent]) -> RunRecord
    public static func attemptRecord(_ event: AttemptEvent, motif: PracticeModel.Motif) -> AttemptRecord
    public static func unit(_ kind: TimeBaseKind) -> ValueUnit       // metered: tempo, clip: speed, free: timeout
}
```

The field rules come from the Plan 3 handoff, section "What Plan 4 must know":

| Record field | Source |
|---|---|
| `unit` | `unit(motif.timeBase.kind)` |
| `label` | `plan.target.answerLabel` if the response of the motif provides `.choicePerformance`, else nil |
| `pass` | `RecordedPass(rawValue: plan.passKind.rawValue)` |
| `seconds` | `plan.promptSeconds + plan.listenSeconds` |
| `evaluatorKind`, `scoreSettings` | `motif.evaluator.box.kind`, `motif.evaluator.box.settings` |
| `LapRecord.motifID` | `motifs[lap.slotIndex].id` |
| `SkipRecord.reason` | `RecordedSkipReason(rawValue: skip.reason.rawValue)` |
| `score`, `slotScores`, `wasPaused`, `streakEligible` | the same fields of `summary` |

Every other field copies the field of the same name.

- [ ] **Step 1: Write the tests.** One fixture runs a real runner over three motifs: a detector phrase at `T.m120` (1 lap), an ear quiz on `T.chords(["maj", "min"])` with `T.free5` (1 lap), and a media loop whose clip is missing (skipped). It answers each attempt with `.notes([PlayedNote(pitch: 60, …, onsetMs: 0, …)])` or `.choice(plan.target.answerLabel)`.

```swift
func testAttemptRecordsTakeTheirFieldsFromThePlanAndTheMotif()
    // attempts.count == 2
    // [0]: unit .tempo, label nil, pass .normal, seconds == 2, evaluatorKind "detector", scoreSettings == phrase.evaluator.box.settings
    // [1]: unit .timeout, label == plan.target.answerLabel, seconds == 2 + 5, evaluatorKind "choice"
func testLapsAndSkipsGetTheirMotifIDs()           // laps[0].motifID == phrase.id; skips == [SkipRecord(slotIndex: 2, routineLap: 1, motifID: clip.id, reason: .missingMedia)]
func testTheRunFieldsComeFromTheSummary()         // id, routineID, day, startedAt passed through; outcome .finished; score/slotScores/streakEligible == summary's
func testAQuitRunHasTheOutcomeQuit()              // runner.quit() before the end -> outcome .quit, score nil
func testUnits()                                  // .metered -> .tempo, .clip -> .speed, .free -> .timeout
```

- [ ] **Step 2: Run the tests. They fail to compile.**
  Run: `cd Packages/PracticeSession && swift test --filter RecordBuilderTests 2>&1 | grep -E "error:" | head -3`
  Expected: `cannot find 'RecordBuilder' in scope`.

- [ ] **Step 3: Write `RecordBuilder.swift`.**

- [ ] **Step 4: Run the package tests.**
  Run: `cd Packages/PracticeSession && swift test 2>&1 | grep -E "Executed .* tests|error:|failed"`
  Expected: `Executed 16 tests, with 0 failures`.

- [ ] **Step 5: Commit.** The two files. Message: `feat(session): task 6 record builder`.

---

### Task 7: Prompt sounds and texts

**Files:**
- Create: `Packages/PracticeSession/Sources/PracticeSession/PromptSounds.swift`
- Create: `Packages/PracticeSession/Sources/PracticeSession/Presentation.swift`
- Create: `Packages/PracticeSession/Sources/PracticeSession/DriverState.swift` (only `VisitProgress` and `AttemptFeedback`)
- Create: `Packages/PracticeSession/Tests/PracticeSessionTests/PromptSoundsTests.swift`
- Create: `Packages/PracticeSession/Tests/PracticeSessionTests/PresentationTests.swift`

**Interfaces — Consumes:** Task 5. `RhythmGrid`, `RunSettings`, `AttemptPlan`, `RunSummary` (`PracticeEngine`); `Instrument.positions(for:)`, `Chord.symbol`, `Pitch.name` (`MusicCore`).

**Interfaces — Produces:**

```swift
public enum PromptSounds {
    /// The tones that the prompt plays before the window, offsets from the start of the attempt. [] for no sound.
    public static func tones(plan: AttemptPlan, prompt: any Prompt, settings: RunSettings, defaults: SessionDefaults) -> [Tone]
    /// The voicing: the root at MIDI 48 + root, then each next pitch class at the first MIDI note above the previous one.
    public static func voicing(_ chord: Chord) -> [Pitch]
}
```

| Prompt and target | Tones |
|---|---|
| `IntervalPrompt` with `referenceTone` on and a `referencePitch` | one tone: the reference pitch, offset 0, `settings.referenceToneSeconds` |
| `ChordPrompt` with `audible` on, a `.free` time base | the voicing. Block: every note at offset 0 for `settings.chordPromptSeconds`. Arpeggio: note i at `i * arpeggioStepSeconds`, length `chordPromptSeconds - offset` |
| `ChordPrompt` in a metered motif | none: the design has no audible backing for a metered chord |
| `NotationPrompt` with `disclosure` heard or both | `maxPlays` copies of the phrase. Copy k starts at `k * plan.listenSeconds`. A note starts at `RhythmGrid(timeBase: plan.timeBase).timeMs(beat: startBeat) / 1000` within its copy and lasts `lengthBeats * 60 / tempo` |
| every other case | none |

```swift
public enum Tab {
    /// Six lines, high e first: "e|", "B|", "G|", "D|", "A|", "E|". Each note is one column: "-" and then its fret,
    /// padded with "-" on the right to the widest fret of the phrase. The other strings get dashes of the same width.
    /// Each line ends with "-|". A note with no position uses the first entry of `instrument.positions(for:)`.
    public static func lines(_ phrase: Phrase, instrument: Instrument) -> [String]
}

public struct PromptDisplay: Equatable, Sendable {
    public let title: String
    public let detail: String?
    public let tab: [String]?
    public init(title: String, detail: String?, tab: [String]?)
}

public enum PromptText {
    public static func display(plan: AttemptPlan, motif: PracticeModel.Motif, instrument: Instrument) -> PromptDisplay
}

public enum SessionText {
    public static func progress(_ progress: VisitProgress, now: Double) -> String      // "Lap 2 of 4", "0:42 of 1:00"
    public static func feedback(_ feedback: AttemptFeedback) -> String
    public static func issue(_ issue: ValidationIssue) -> String
    public static func streakNote(_ summary: RunSummary) -> String?
    public static func value(_ timeBase: TimeBase) -> String                            // "80 bpm", "1.0x", "5 s"
    public static func end(_ motif: PracticeModel.Motif) -> String                     // "ramp", "4 laps", "1:00"
}
```

`VisitProgress` and `AttemptFeedback` belong to Task 8. This task defines them in `DriverState.swift` exactly as Task 8's Interfaces show, so Task 7 compiles alone. Task 8 adds the rest of that file.

| `PromptText` target | `title` | `detail` | `tab` |
|---|---|---|---|
| note | the pitch class name, or `Pitch.name` if the octave is set | the instrument range "E2–E6" if `showRegister` is on | nil |
| interval, named | "\(answerLabel) up" or "\(answerLabel) down" | "from \(referencePitch.name)" | nil |
| interval, blind | "Listen" | nil | nil |
| phrase, shown or both | the motif name | nil | `Tab.lines` |
| phrase, heard | "Listen" | nil | nil |
| chord | `chord.symbol`; "Listen" if the response provides `.choicePerformance` | nil | nil |
| clip | `clip.media.displayName` | "audible pass" or "silent pass" | nil |

`SessionText.feedback`: "pass  132 points", "fail  40 points", "no points" for a nil score, "graded good" or "graded again" after a self-grade, "tap good or again" while a self-grade waits. After a tap quiz attempt it adds "  answer: " and every accepted label joined by ", ". `SessionText.streakNote`: nil if `summary.streakEligible`; "The run did not finish." if the status is not finished; else "An attempt had no note or no answer." `SessionText.end`: "ramp" for a `scheduledRamp` or `checkedRamp` progression, else "n laps" for `LapCount` or "m:ss" for `Duration`.

- [ ] **Step 1: Write the tests.**

```swift
// PromptSoundsTests.swift
func testTheVoicingStacksUpFromTheRoot() {
    XCTAssertEqual(PromptSounds.voicing(Chord(root: 0, quality: T.q("maj"), inversion: 0)).map { $0.midi }, [48, 52, 55])
    XCTAssertEqual(PromptSounds.voicing(Chord(root: 9, quality: T.q("min"), inversion: 0)).map { $0.midi }, [57, 60, 64])
    XCTAssertEqual(PromptSounds.voicing(Chord(root: 2, quality: T.q("7"), inversion: 0)).map { $0.midi }, [50, 54, 57, 60])
}
func testAReferenceTonePlaysForOneSecond()           // interval plan -> [Tone(pitch: plan.referencePitch!, offsetSeconds: 0, seconds: 1)]; referenceTone off -> []
func testAFreeAudibleChordPlaysAsABlock()            // ear quiz plan, C major -> 3 tones at offset 0, 2 s each
func testAnArpeggioStartsOneNoteEveryStep()          // playback "arpeggio" -> offsets [0, 0.12, 0.24], lengths [2, 1.88, 1.76]
func testAMeteredChordPlaysNothing()                 // chord changes plan with audible on -> []
func testAHeardPhrasePlaysEachCopy()                 // onePhrase at 120, maxPlays 2, disclosure "heard": offsets [0, 2], lengths [0.5, 0.5]
```

```swift
// PresentationTests.swift
func testTabPutsEachNoteOnItsString() {
    let phrase = Phrase(notes: [
        PhraseNote(pitch: Pitch(midi: 57), startBeat: 0, lengthBeats: 1, position: FretPosition(string: 2, fret: 7), pinned: false),
        PhraseNote(pitch: Pitch(midi: 60), startBeat: 1, lengthBeats: 1, position: FretPosition(string: 3, fret: 5), pinned: false)])
    XCTAssertEqual(Tab.lines(phrase, instrument: .guitar6),
                   ["e|-----|", "B|-----|", "G|---5-|", "D|-7---|", "A|-----|", "E|-----|"])
}
func testTabPadsToTheWidestFret()                   // (57, string 2, fret 7), (67, string 3, fret 12) ->
                                                    // ["e|-------|", "B|-------|", "G|----12-|", "D|-7-----|", "A|-------|", "E|-------|"]
func testTabUsesTheFirstPositionForANoteWithout()   // pitch 45, position nil -> on string 0 ("E" line) at fret 5
func testPromptTextForEachTarget()                  // one assertion per row of the table
func testProgressText()                             // .laps(current: 2, total: 4) -> "Lap 2 of 4"; .time(startedAt: 10, limitSeconds: 60), now 52 -> "0:42 of 1:00"
func testFeedbackText()                             // pass with score 132 -> "pass  132 points"; waiting -> "tap good or again"; tap quiz adds "  answer: m"
func testStreakNote()                               // eligible -> nil; quit -> "The run did not finish."; not every attempt counted -> "An attempt had no note or no answer."
func testValueAndEndText()                          // T(80) -> "80 bpm"; clip speed 1 -> "1.0x"; free 5 -> "5 s"; ramp -> "ramp"; LapCount 4 -> "4 laps"; Duration 60 -> "1:00"
```

- [ ] **Step 2: Run the tests. They fail to compile.**
  Run: `cd Packages/PracticeSession && swift test --filter "PromptSoundsTests|PresentationTests" 2>&1 | grep -E "error:" | head -3`
  Expected: `cannot find 'PromptSounds' in scope` or similar.

- [ ] **Step 3: Write `PromptSounds.swift`, `Presentation.swift`, and the two types in `DriverState.swift`.** Add `DriverState.swift` to this task's commit.

- [ ] **Step 4: Run the package tests.**
  Run: `cd Packages/PracticeSession && swift test 2>&1 | grep -E "Executed .* tests|error:|failed"`
  Expected: `Executed 30 tests, with 0 failures`.

- [ ] **Step 5: Commit.** The five files. Message: `feat(session): task 7 prompt sounds and texts`.

---

### Task 8: `SessionDriver` core: segments to timed steps

**Files:**
- Modify: `Packages/PracticeSession/Sources/PracticeSession/DriverState.swift`
- Create: `Packages/PracticeSession/Sources/PracticeSession/SessionDriver.swift`
- Modify: `Packages/PracticeSession/Tests/PracticeSessionTests/SessionTestSupport.swift`
- Create: `Packages/PracticeSession/Tests/PracticeSessionTests/DriverTimingTests.swift`

**Interfaces — Consumes:** Tasks 5 and 7. `RoutineRunner`, `Segment`, `AttemptPlan`, `Transport`, `RunSettings`, `AudioRoute`, `GradeContext` (`PracticeEngine`, `PracticeModel`).

**Interfaces — Produces:**

```swift
// DriverState.swift
public enum DriverPhase: Equatable, Sendable {
    case ready
    case countIn(start: Double, end: Double)
    case prompt(start: Double, end: Double)        // the prompt sound plays, the window has not opened
    case window(start: Double, end: Double)        // the end moves earlier after a tap or an early end
    case rest(start: Double, end: Double)
    case paused
    case finalGrade(until: Double)                 // the last self-grade stays open
    case finished
}

public enum VisitProgress: Equatable, Sendable {
    case laps(current: Int, total: Int)            // LapCount: plan.motifLap of laps + extra laps
    case time(startedAt: Double, limitSeconds: Double)   // Duration: the first window start of the visit; seconds + extra
}

public struct ClickRun: Equatable, Sendable {
    public let startTime: Double
    public let cues: [Cue]
    public let beatsPerBar: Int                    // 1 for a time base that is not metered
    public init(startTime: Double, cues: [Cue], beatsPerBar: Int)
}

public struct AttemptFeedback: Equatable, Sendable {
    public let plan: AttemptPlan
    public let result: AttemptResult?              // nil while a self-grade waits
    public let selfGrade: Verdict?
    public init(plan: AttemptPlan, result: AttemptResult?, selfGrade: Verdict?)
}

public struct DriverState: Equatable, Sendable {
    public var phase: DriverPhase
    public var plan: AttemptPlan?                  // the attempt that the screen shows
    public var progress: VisitProgress?
    public var click: ClickRun?
    public var feedback: AttemptFeedback?
    public var selfGradeOpen: Bool
    public var summary: RunSummary?
    public init(phase: DriverPhase, plan: AttemptPlan?, progress: VisitProgress?, click: ClickRun?,
                feedback: AttemptFeedback?, selfGradeOpen: Bool, summary: RunSummary?)
    public static let initial: DriverState         // .ready, every optional nil, selfGradeOpen false
}
```

```swift
// SessionDriver.swift
public final class SessionDriver {
    public let runner: RoutineRunner
    public private(set) var state: DriverState
    public var onChange: ((DriverState) -> Void)?
    public var onFinish: ((RunSummary) -> Void)?      // called once
    /// `motifs` are the effective motifs by slot index (`SessionSetup.effectiveMotifs`).
    public init(runner: RoutineRunner, motifs: [PracticeModel.Motif], instrument: Instrument, settings: RunSettings,
                route: any AudioRoute, timeLine: any PracticeTimeLine, output: any SoundOutput, notes: any NoteSource,
                defaults: SessionDefaults = .standard)
    public func start()
}
```

**The timing rules.** `now` is `timeLine.now`. `lead = scheduleLeadMs / 1000`. The driver keeps a `cursor`: the time at which the next segment may start.

1. `start()` (only from `.ready`): `cursor = now + lead`, then fetch.
2. **Fetch.** Call `runner.next()` until it returns an attempt or `.finished`:
   - `.countIn(s, tb)`: start `= max(cursor, now + lead)`. Agenda: at start, phase `.countIn(start, start + s)`, `click = ClickRun(start, Transport.countInCues(tb), …)`, `plan` = the plan that follows. Sound: `.click(startTime: start, cues: countInCues(tb))` if the cues are not empty (a clip count-in has none). `cursor = start + s`.
   - `.rest(s, tb)`: start `= max(cursor, now + lead)`. Agenda: at start, phase `.rest(start, start + s)`, `click` with `Transport.attemptCues(seconds: s, timeBase: tb, clip: nil)`. Sound: the same cues if they are audible (rule 5). `cursor = start + s`. If a scoring gap waits (rule 4), the rest is not placed. Its length goes into the gap.
   - `.skipped`: nothing.
   - `.attempt(plan)`: `segmentStart = max(cursor, now + lead)`, or the gap end of rule 4. `windowStart = segmentStart + plan.promptSeconds`, `windowEnd = windowStart + plan.listenSeconds`. Agenda: at `segmentStart`, phase `.prompt(segmentStart, windowStart)` if `promptSeconds > 0`, else `.window(windowStart, windowEnd)`, and `plan`, `progress`. At `windowStart`, phase `.window(…)` and `click` with `Transport.attemptCues(seconds: listenSeconds, timeBase: plan.timeBase, clip: the clip target or nil)`. At the report time (rule 3), the report. Sounds, all at fetch time: `.tones(startTime: segmentStart, …)` from `PromptSounds.tones` if not empty; `.clip(target, startTime: windowStart, speed: plan.value)` for a clip in an `.audible` pass; `.click(startTime: windowStart, …)` if audible (rule 5). `cursor = windowEnd`.
   - `.finished`: if `selfGradeOpen`, phase `.finalGrade(until: now + finalGradeSeconds)` and the finish at that time. Else finish now.
3. **The report time.** If the evaluator of the motif earns points: `windowEnd + gradeDelayMs / 1000`. Else `max(windowStart, windowEnd - leadMs / 1000)`. Never earlier than `now`.
4. **The scoring gap.** After the report of a scoring attempt in a metered motif, the next attempt of a metered time base starts at `windowEnd + bars * Transport.barSeconds(next.timeBase)`, with `bars = max(1, ceil(required / bar - 1e-9))` and `required = max(restSeconds, gradeDelayMs / 1000 + scheduleLeadMs / 1000)`. `restSeconds` is the length of the `.rest` that came before the attempt, or 0. The gap is a rest phase from `windowEnd` with the click cues of its length at the next tempo. A count-in cancels the gap: it starts at `max(cursor, now + lead)`.
5. **An audible click.** A count-in click is always audible. A window or rest click is audible only if `route.headphones` and the `audibleClick` option of its time base is on.
6. **The report.** Build the performance from the response of the motif:
   - `.notesPerformance`: if `plan.micOpen`, the notes from `notes.notes(fromTime: windowStart - earlyListenMs / 1000, toTime: min(windowEnd, now), zeroTime: windowStart)`. If `promptSeconds > 0` and the route has no headphones, drop each note with `onsetMs < settings.guardMs`. If `plan.micOpen` is false, `.notes([])` and no query.
   - `.choicePerformance`: `.choice(label)` with the response time of the tap, or `.none`.
   - otherwise `.none`.
   Call `runner.finishAttempt`. `feedback = AttemptFeedback(plan, result: runner.attempts.last if its plan == plan, else nil, selfGrade: nil)`. `selfGradeOpen = motif.evaluator.usesSelfGrade`. `cursor = windowEnd`. Then fetch.
7. **The finish.** `summary = runner.summary()`, phase `.finished`, `selfGradeOpen = false`, `onFinish(summary)` once. The finish does not stop sound.

Every state change calls `onChange` once with the new state.

- [ ] **Step 1: Write the test doubles in `SessionTestSupport.swift`.**

```swift
final class ManualTimeLine: PracticeTimeLine {
    private(set) var now: Double = 0
    var lateBy: Double = 0                                  // each wake fires this much after its time
    private var pending: (time: Double, action: () -> Void)?
    var hasPendingWake: Bool { pending != nil }
    func wake(at time: Double, _ action: @escaping () -> Void) { pending = (time, action) }
    func cancelWake() { pending = nil }
    /// Fires each wake whose time is at or before `t`, in order. Then moves to `t`. Time never goes back.
    func advance(to t: Double) {
        while let p = pending, p.time <= t {
            pending = nil
            now = max(now, p.time + lateBy)
            p.action()
        }
        now = max(now, t)
    }
}

final class RecordingOutput: SoundOutput {
    private let timeLine: ManualTimeLine
    private(set) var requests: [SoundRequest] = []
    private(set) var calledAt: [Double] = []                // timeLine.now at each play
    private(set) var stopCount = 0
    init(timeLine: ManualTimeLine)
    func play(_ request: SoundRequest)
    func stopAll()
}

struct NoteQuery: Equatable { let from: Double; let to: Double; let zero: Double }

final class ScriptedNotes: NoteSource {
    var onNote: (() -> Void)?
    private(set) var queries: [NoteQuery] = []
    func play(_ midi: Int, at time: Double)                 // stores the note; does not call onNote
    func notes(fromTime: Double, toTime: Double, zeroTime: Double) -> [PlayedNote]   // records the query; 0 cents, endMs nil
}

/// The defaults with a schedule lead of 0, so that the expected times stay round.
let testDefaults = SessionDefaults(gradeDelayMs: 150, leadMs: 100, finalGradeSeconds: 3, scheduleLeadMs: 0,
                                   arpeggioStepSeconds: 0.12)

final class Fixture {
    let timeLine = ManualTimeLine()
    let output: RecordingOutput
    let notes = ScriptedNotes()
    let runner: RoutineRunner
    let driver: SessionDriver
    private(set) var finishCount = 0
    init(_ motifs: [PracticeModel.Motif], laps: Int = 1, headphones: Bool = false, defaults: SessionDefaults = testDefaults,
         random: [Double] = [0], missing: Set<UUID> = [])
}

func XCTAssertPhase(_ phase: DriverPhase, _ expected: DriverPhase, accuracy: Double = 1e-9,
                    file: StaticString = #filePath, line: UInt = #line)
func XCTAssertQuery(_ query: NoteQuery?, from: Double, to: Double, zero: Double,
                    file: StaticString = #filePath, line: UInt = #line)
```

  The tests advance to 0.01 s after an expected event, because sums such as `4 + 0.15` are not exact.

- [ ] **Step 2: Write the tests in `DriverTimingTests.swift`.**

```swift
func testACountInPlaysOnEveryRouteAndTheWindowFollows() {
    let f = Fixture([T.motif("phrase", pool: T.onePhrase(), timeBase: T.m120)])
    f.driver.start()
    XCTAssertPhase(f.driver.state.phase, .countIn(start: 0, end: 2))
    XCTAssertEqual(f.output.requests, [.click(startTime: 0, cues: Transport.countInCues(T.m120))])
    XCTAssertEqual(f.driver.state.plan?.slotIndex, 0)
    f.timeLine.advance(to: 2.01)
    XCTAssertPhase(f.driver.state.phase, .window(start: 2, end: 4))
    XCTAssertEqual(f.driver.state.click, ClickRun(startTime: 2, cues: Transport.attemptCues(seconds: 2, timeBase: T.m120, clip: nil),
                                                  beatsPerBar: 4))
    XCTAssertEqual(f.output.requests.count, 1)                       // the window click is visual only on the speaker
}

func testAScoringMeteredMotifWaitsForTheGradeDelayAndGapsOneBar() {
    let f = Fixture([T.motif("phrase", pool: T.onePhrase(), timeBase: T.m120, laps: 2)])
    f.notes.play(60, at: 2.0)
    f.driver.start()
    f.timeLine.advance(to: 4.1)
    XCTAssertEqual(f.runner.attempts.count, 0)                       // no report before windowEnd + gradeDelay
    f.timeLine.advance(to: 4.16)
    XCTAssertEqual(f.runner.attempts.map { $0.result.verdict }, [.pass])
    XCTAssertQuery(f.notes.queries.last, from: 1.85, to: 4, zero: 2)
    XCTAssertPhase(f.driver.state.phase, .rest(start: 4, end: 6))     // a rest of 0 becomes a gap of 1 bar
    f.timeLine.advance(to: 6.01)
    XCTAssertPhase(f.driver.state.phase, .window(start: 6, end: 8))
}

func testARestOfOneBarCostsNoExtraTimeAtTheNextTempo() {
    var m = T.motif("phrase", pool: T.twoPhrases(), timeBase: T.m120)
    m.progression = ScheduledRamp(settings: Settings(values: ["span": .number(4), "step": .number(4)]))
    let f = Fixture([m])
    let m124 = TimeBase.metered(tempo: 124, beatsPerBar: 4, beatUnit: 4)
    f.driver.start()
    f.timeLine.advance(to: 4.16)
    XCTAssertPhase(f.driver.state.phase, .rest(start: 4, end: 4 + 240.0 / 124.0))
    XCTAssertEqual(f.driver.state.click?.cues, Transport.attemptCues(seconds: 240.0 / 124.0, timeBase: m124, clip: nil))
    f.timeLine.advance(to: 6)
    XCTAssertEqual(f.driver.state.plan?.value, 124)
}

func testANonScoringMotifReportsBeforeTheWindowEndsAndLoopsWithNoGap() {
    let f = Fixture([T.motif("technique", pool: T.onePhrase(), timeBase: T.m120, laps: 2)])
    f.notes.play(60, at: 2.5)
    f.driver.start()
    f.timeLine.advance(to: 3.89)
    XCTAssertTrue(f.notes.queries.isEmpty)
    f.timeLine.advance(to: 3.91)
    XCTAssertQuery(f.notes.queries.last, from: 1.85, to: 3.9, zero: 2)
    XCTAssertTrue(f.driver.state.selfGradeOpen)
    XCTAssertNil(f.driver.state.feedback?.result)
    XCTAssertPhase(f.driver.state.phase, .window(start: 2, end: 4))
    f.timeLine.advance(to: 4.01)
    XCTAssertPhase(f.driver.state.phase, .window(start: 4, end: 6))
}

func testAFreeScoringMotifRestsThePauseAfterTheReport() {
    let f = Fixture([T.motif("noteQuiz", pool: T.notes([9]), timeBase: T.free5, laps: 2)])
    f.driver.start()
    XCTAssertPhase(f.driver.state.phase, .window(start: 0, end: 5))
    f.timeLine.advance(to: 5.16)
    XCTAssertPhase(f.driver.state.phase, .rest(start: 5.15, end: 5.65))
    f.timeLine.advance(to: 5.66)
    XCTAssertPhase(f.driver.state.phase, .window(start: 5.65, end: 10.65))
}

func testAPromptSoundPlaysBeforeTheWindowAndTheGuardDropsEarlyNotesOnTheSpeaker() {
    for headphones in [false, true] {
        let pool = Pool(targets: [.interval(semitones: 7, ascending: true)], transposition: [], inversions: false)
        let f = Fixture([T.motif("intervalQuiz", pool: pool, timeBase: T.free5)], headphones: headphones)
        f.driver.start()
        let root = f.driver.state.plan!.referencePitch!
        XCTAssertPhase(f.driver.state.phase, .prompt(start: 0, end: 1))
        XCTAssertEqual(f.output.requests, [.tones(startTime: 0, tones: [Tone(pitch: root, offsetSeconds: 0, seconds: 1)])])
        f.notes.play(root.midi + 7, at: 1.1)                          // 100 ms into the window: inside the 200 ms guard
        f.timeLine.advance(to: 6.16)
        XCTAssertEqual(f.runner.attempts.first?.result.verdict, headphones ? .pass : .fail)
    }
}

func testTheMicClosedByRuleSendsNoNotes() {
    var m = T.motif("chordChanges", pool: T.chords(["maj"]), timeBase: T.m120)
    m.prompt = ChordPrompt(settings: Settings(values: ["audible": .bool(true)]))     // app audio during the answer
    let f = Fixture([m])
    f.driver.start()
    f.timeLine.advance(to: 5.91)
    XCTAssertTrue(f.notes.queries.isEmpty)
    XCTAssertEqual(f.output.requests.count, 1)                       // the count-in only: no backing for a metered chord
}

func testAnAudibleClickNeedsHeadphonesAndTheOption() {
    let clicked = TimeBase.metered(tempo: 120, beatsPerBar: 4, beatUnit: 4, options: Settings(values: ["audibleClick": .bool(true)]))
    let phones = Fixture([T.motif("phrase", pool: T.onePhrase(), timeBase: clicked)], headphones: true)
    phones.driver.start()
    XCTAssertEqual(phones.output.requests.last, .click(startTime: 2, cues: Transport.attemptCues(seconds: 2, timeBase: clicked, clip: nil)))
    let speaker = Fixture([T.motif("phrase", pool: T.onePhrase(), timeBase: clicked)])
    speaker.driver.start()
    XCTAssertEqual(speaker.output.requests.count, 1)
}

func testAClipPlaysOnlyInAnAudiblePass() {
    let clip = ClipTarget(media: SampleRoutines.sampleClipRef, start: 0, end: 4)
    var m = T.motif("mediaLoop", pool: Pool(targets: [.clip(clip)], transposition: [], inversions: false),
                    timeBase: .clip(speed: 1, bpm: nil, beatOffsetSeconds: 0, countInSeconds: 2), laps: 3)
    m.prompt = ClipPrompt(settings: Settings(values: ["audiblePasses": .number(1), "silentPasses": .number(1)]))
    let f = Fixture([m])
    f.driver.start()
    XCTAssertPhase(f.driver.state.phase, .countIn(start: 0, end: 2))
    XCTAssertEqual(f.output.requests, [.clip(clip, startTime: 2, speed: 1)])     // the clip count-in is silent
    f.timeLine.advance(to: 5.91)                                     // pass 2 is silent
    XCTAssertEqual(f.output.requests.count, 1)
    f.timeLine.advance(to: 9.91)                                     // pass 3 is audible
    XCTAssertEqual(f.output.requests.last, .clip(clip, startTime: 10, speed: 1))
}

func testALateWakeNeverSchedulesASoundInThePast() {
    let clicked = TimeBase.metered(tempo: 120, beatsPerBar: 4, beatUnit: 4, options: Settings(values: ["audibleClick": .bool(true)]))
    let f = Fixture([T.motif("technique", pool: T.onePhrase(), timeBase: clicked, laps: 2)], headphones: true, defaults: .standard)
    f.driver.start()                                                 // count-in 0.05...2.05, window 2.05...4.05
    f.timeLine.advance(to: 2.06)
    f.timeLine.lateBy = 3
    f.timeLine.advance(to: 3.96)                                     // the report is due at 3.95 and fires at 6.95
    f.timeLine.lateBy = 0
    for (request, at) in zip(f.output.requests, f.output.calledAt) {
        switch request {
        case .click(let t, _), .tones(let t, _), .clip(_, let t, _): XCTAssertGreaterThanOrEqual(t, at)
        }
    }
    f.timeLine.advance(to: 7.01)
    XCTAssertPhase(f.driver.state.phase, .window(start: 7, end: 9))  // max(4.05, 6.95 + 0.05)
}

func testAWindowShorterThanTheLeadReportsAtTheWindowStart() {
    var d = testDefaults; d.leadMs = 3000
    let f = Fixture([T.motif("technique", pool: T.onePhrase(), timeBase: T.m120)], defaults: d)
    f.driver.start()
    f.timeLine.advance(to: 2.01)
    XCTAssertQuery(f.notes.queries.last, from: 1.85, to: 2, zero: 2)
    XCTAssertPhase(f.driver.state.phase, .finalGrade(until: 5))
}

func testTheNextAttemptNeverStartsBeforeTheReport() {
    var d = testDefaults; d.gradeDelayMs = 5000
    let f = Fixture([T.motif("phrase", pool: T.onePhrase(), timeBase: T.m120, laps: 2)], defaults: d)
    f.driver.start()
    f.timeLine.advance(to: 9.01)                                     // the report is at 4 + 5
    XCTAssertPhase(f.driver.state.phase, .rest(start: 4, end: 10))    // 3 bars cover 5 s
}
```

- [ ] **Step 3: Run the tests. They fail to compile.**
  Run: `cd Packages/PracticeSession && swift test --filter DriverTimingTests 2>&1 | grep -E "error:" | head -3`
  Expected: `cannot find 'SessionDriver' in scope`.

- [ ] **Step 4: Write `SessionDriver.swift` and finish `DriverState.swift`** to the timing rules. The driver keeps an agenda sorted by time, with insertion order for equal times. It runs every entry at or before `now` and then calls `timeLine.wake(at:)` for the earliest entry left.

- [ ] **Step 5: Run the package tests.**
  Run: `cd Packages/PracticeSession && swift test 2>&1 | grep -E "Executed .* tests|error:|failed"`
  Expected: `Executed 42 tests, with 0 failures`.

- [ ] **Step 6: Commit.** The four files. Message: `feat(session): task 8 driver core`.

---

### Task 9: `SessionDriver` controls

**Files:**
- Modify: `Packages/PracticeSession/Sources/PracticeSession/SessionDriver.swift`
- Create: `Packages/PracticeSession/Tests/PracticeSessionTests/DriverControlTests.swift`

**Interfaces — Consumes:** Task 8.

**Interfaces — Produces:**

```swift
extension SessionDriver {
    public func tap(_ label: String)
    public func selfGrade(_ verdict: Verdict)
    public func more()
    public func pause()
    public func resume()
    public func quit()
}
```

The rules:

- **Tap.** Only in phase `.window(start, end)` with `start <= now <= end`, only for a plan with buttons, and only the first tap of the attempt. The tap stores the label and the response time `(now - start) * 1000`, sets the phase to `.window(start, now)`, and moves the report to rule 3 of Task 8 with `windowEnd = now`.
- **The early end.** On `notes.onNote`, only in a window of a `.free` time base with `plan.micOpen` and a motif whose response provides `.notesPerformance`: query the notes as for the report, up to `now`. With `strict`, any note ends the window. Otherwise the window ends if `motif.evaluator.grade(.notes(notes), target: plan.gradedTarget, context: GradeContext(timeBase: plan.timeBase, instrument: instrument, selfGrade: nil))` gives `.pass`. The end works like a tap: `windowEnd = now`, and the report moves.
- **Self-grade.** Only while `selfGradeOpen`. It calls `runner.selfGrade(verdict)` and sets `feedback.selfGrade`.
- **More.** Only while the runner is running and the visit of the latest fetched plan (slot index and routine lap) equals the visit of `state.plan`. It calls `runner.more()` and adds `settings.moreLaps` or `settings.moreSeconds` to `progress`.
- **Pause.** Only in `.countIn`, `.prompt`, `.window`, or `.rest`. It calls `output.stopAll()`, `timeLine.cancelWake()`, clears the agenda, the tap, and the scoring gap, calls `runner.pause()`, sets `selfGradeOpen = false` and the phase `.paused`.
- **Resume.** Only in `.paused`. If `runner.resume()` returns true: `cursor = now + lead`, then fetch. If false: the finish.
- **Quit.** In any phase except `.ready` and `.finished`. It calls `output.stopAll()`, `timeLine.cancelWake()`, clears the agenda, calls `runner.quit()`, then the finish.

- [ ] **Step 1: Write the tests.**

```swift
func testATapInTheWindowEndsItAndGradesTheChoice() {
    let f = Fixture([T.motif("earQuiz", pool: T.chords(["maj", "min"]), timeBase: T.free5)])
    f.driver.start()
    let answer = f.driver.state.plan!.target.answerLabel
    let wrong = f.driver.state.plan!.buttons.first { $0 != answer }!
    XCTAssertPhase(f.driver.state.phase, .prompt(start: 0, end: 2))
    f.timeLine.advance(to: 1); f.driver.tap(answer)                  // before the window: ignored
    f.timeLine.advance(to: 3); f.driver.tap(answer)
    XCTAssertPhase(f.driver.state.phase, .window(start: 2, end: 3))
    f.driver.tap(wrong)                                              // a second tap: ignored
    f.timeLine.advance(to: 3.16)
    XCTAssertEqual(f.runner.attempts.map { $0.result.verdict }, [.pass])
    XCTAssertEqual(f.runner.attempts[0].result.measurements[0].responseTimeMs!, 1000, accuracy: 1e-6)
    f.driver.tap(wrong)                                              // after the report: ignored
    XCTAssertEqual(f.runner.attempts.count, 1)
}
func testNoTapGivesNoAnswer()                       // advance to 7.16: verdict .fail, counted false
func testAFreeMicWindowEndsAtTheFirstPassingNote()  // note quiz on pc 9: a note 60 at 0.5 + onNote -> still .window(0, 5);
                                                    // a note 57 at 1.0 + onNote -> .window(0, 1); at 1.16 the verdict is .pass
func testStrictEndsAtTheFirstNote()                 // strict free time base: the note 60 at 0.5 -> .window(0, 0.5); verdict .fail
func testASelfGradeTapGradesTheLastAttemptAndTheFinalOneWaits() {
    let f = Fixture([T.motif("technique", pool: T.onePhrase(), timeBase: T.m120, laps: 2)])
    f.notes.play(60, at: 2.1); f.notes.play(60, at: 4.1)
    f.driver.start()
    f.timeLine.advance(to: 3.91)
    f.driver.selfGrade(.pass)
    XCTAssertEqual(f.driver.state.feedback?.selfGrade, .pass)
    f.timeLine.advance(to: 5.91)
    XCTAssertPhase(f.driver.state.phase, .finalGrade(until: 8.9))
    XCTAssertTrue(f.driver.state.selfGradeOpen)
    f.driver.selfGrade(.fail)
    f.timeLine.advance(to: 8.91)
    XCTAssertEqual(f.driver.state.phase, .finished)
    XCTAssertEqual(f.runner.attempts.map { $0.result.verdict }, [.pass, .fail])
    XCTAssertEqual(f.finishCount, 1)
}
func testARunWithNoOpenSelfGradeFinishesAtOnce()    // scoring phrase, 1 lap: at 4.16 the phase is .finished and summary.status == .finished
func testASelfGradeOutsideTheOpenZoneIsIgnored()    // technique, 1 lap: selfGrade(.pass) at 2.5 -> no change; at the end the verdict is nil
func testMoreAddsLapsToTheShownMotif()              // scoring phrase, 1 lap: more() at 2.5 -> progress .laps(current: 1, total: 3);
                                                    // advance to 20: 3 attempts, then .finished
func testMoreIsIgnoredAfterTheRunnerLeftTheShownMotif() {
    let a = T.motif("technique", pool: T.onePhrase(), timeBase: T.m120)
    let b = T.motif("phrase", pool: T.onePhrase(), timeBase: T.m120)
    let f = Fixture([a, b])
    f.driver.start()
    f.timeLine.advance(to: 3.95)                                     // A reported at 3.9; the runner is in B; the screen shows A
    XCTAssertEqual(f.driver.state.plan?.slotIndex, 0)
    f.driver.more()
    f.timeLine.advance(to: 30)
    XCTAssertEqual(f.runner.attempts.filter { $0.plan.slotIndex == 1 }.count, 1)
}
func testPauseStopsSoundAndResumeRepeatsThePlanAfterACountIn() {
    let f = Fixture([T.motif("phrase", pool: T.onePhrase(), timeBase: T.m120)])
    f.driver.start()
    f.timeLine.advance(to: 2.5)
    let plan = f.driver.state.plan
    f.driver.pause()
    XCTAssertEqual(f.output.stopCount, 1)
    XCTAssertEqual(f.driver.state.phase, .paused)
    XCTAssertEqual(f.runner.status, .paused)
    XCTAssertFalse(f.timeLine.hasPendingWake)
    f.timeLine.advance(to: 10)
    f.driver.resume()
    XCTAssertPhase(f.driver.state.phase, .countIn(start: 10, end: 12))
    XCTAssertEqual(f.output.requests.last, .click(startTime: 10, cues: Transport.countInCues(T.m120)))
    f.timeLine.advance(to: 12.01)
    XCTAssertPhase(f.driver.state.phase, .window(start: 12, end: 14))
    XCTAssertEqual(f.driver.state.plan, plan)
}
func testQuitEndsTheRunAsAQuit()                    // quit() in the window: .finished, summary.status .quit, stopCount 1, finishCount 1; a second quit() changes nothing
func testAResumeAfterTheLimitEndsTheRun()           // pause at 2.5, advance 1801 s, resume(): .finished with status .quit
func testQuitDuringTheFinalGradeFinishesAtOnce()    // technique, 1 lap: at 3.91 .finalGrade; quit() -> .finished, summary.status .finished
func testPauseIsIgnoredWhenNotRunning()             // pause() before start() and after the finish: the phase does not change, stopCount 0
```

- [ ] **Step 2: Run the tests. They fail to compile.**
  Run: `cd Packages/PracticeSession && swift test --filter DriverControlTests 2>&1 | grep -E "error:" | head -3`
  Expected: `value of type 'SessionDriver' has no member 'tap'` or similar.

- [ ] **Step 3: Write the six controls and the early end** in `SessionDriver.swift`. The driver sets `notes.onNote` in its init.

- [ ] **Step 4: Run the package tests.**
  Run: `cd Packages/PracticeSession && swift test 2>&1 | grep -E "Executed .* tests|error:|failed"`
  Expected: `Executed 56 tests, with 0 failures`.

- [ ] **Step 5: Commit.** The two files. Message: `feat(session): task 9 driver controls`.

---

### Task 10: A scripted run of each sample routine

**Files:**
- Create: `Packages/PracticeSession/Tests/PracticeSessionTests/ScriptedRunTests.swift`
- Modify: `Packages/PracticeSession/Tests/PracticeSessionTests/SessionTestSupport.swift` (a `ScriptedPlayer`)

**Interfaces — Consumes:** Tasks 5 to 9.

**Interfaces — Produces:** tests only.

`ScriptedPlayer` plays a perfect user. It watches `driver.onChange`:
- When the phase becomes `.window(start, _)` for a new plan and the motif uses the mic: for a note target, it plays MIDI `(octave + 1) * 12 + pitchClass`, or `48 + pitchClass` with no octave, at `start + 0.3`. For a phrase, it plays each note at `start + RhythmGrid(timeBase: plan.timeBase).targetTimesMs(phrase)[i] / 1000`. For any other target, it plays MIDI 57 at `start + 0.3`.
- In a window with buttons, once `now >= start + 0.5`, it taps `plan.target.answerLabel` once.
- While `selfGradeOpen` and the feedback has no self-grade, it calls `selfGrade(.pass)`.

The run loop advances the time line in steps of 0.05 s and calls the player after each step, until the phase is `.finished` or the time passes 1000 s.

- [ ] **Step 1: Write the tests.** Each test makes `Fixture(try SessionSetup.effectiveMotifs(routine: r, library: SampleRoutines.library(), registry: .engine), defaults: .standard)` for one sample routine, attaches a `ScriptedPlayer`, and runs the loop.

```swift
func testFretboardAndEarRunsToTheEnd()     // status .finished, streakEligible; attempts per slot [8, 6, 8]; every verdict .pass
func testTimeAndTechniqueRunsToTheEnd()    // status .finished, streakEligible; slot 0: 4 attempts, slot 1: values [72, 80, 88],
                                           // slot 2: at least 3 attempts; every verdict of slots 0 and 1 is .pass
func testSongWorkRunsToTheEnd()            // status .finished, streakEligible; slot 0: 8 attempts, slot 1: 4, slot 2: 7 or 8
func testEachRunSavesAndCountsForTheStreak()   // for each routine: RecordBuilder.record(…) -> PracticeHistoryStore at a temp URL -> add;
                                               // a new store at the same URL has 1 run, and streak(routineID:today:) == 1
```

- [ ] **Step 2: Run the tests.**
  Run: `cd Packages/PracticeSession && swift test --filter ScriptedRunTests 2>&1 | grep -E "error:|failed|Executed"`
  Expected: they pass. A failure here is a driver bug or a sample routine bug. Find the cause before you change an expected value. If a count differs because of a rule of the runner, report it with the trace.

- [ ] **Step 3: Run the package tests.**
  Run: `cd Packages/PracticeSession && swift test 2>&1 | grep -E "Executed .* tests|error:|failed"`
  Expected: `Executed 60 tests, with 0 failures`.

- [ ] **Step 4: Commit.** The two files. Message: `feat(session): task 10 scripted runs of the sample routines`.

Then **Gate 1**.

---

### Task 11: Project, build script, and app entry point

**Files:**
- Modify: `project.yml`
- Modify: `build.sh`
- Modify: `.gitignore`
- Create: `TrainerApp/MusicTrainerApp.swift`
- Create: `TrainerApp/Views/RoutineListView.swift` (a placeholder that Task 15 replaces)

**Interfaces — Consumes:** `SampleRoutines` (Task 5).

**Interfaces — Produces:** the target `MusicTrainer` and its scheme; the project `MusicTrainer.xcodeproj`.

- [ ] **Step 1: Change `project.yml`.**
  - `name: MusicTrainer`.
  - `packages:` adds `MusicCore`, `PracticeModel`, `PracticeEngine`, `PracticeStore`, `PracticeSession`, and `DetectorAdapter`, each with `path: Packages/<name>`.
  - The target `MusicTrainerProbe` and its scheme stay as they are.
  - A new target `MusicTrainer`: `type: application`, `platform: iOS`, `sources: [TrainerApp]`, a dependency on each of the six packages. The app does not import `DetectorKit`; `DetectorAdapter` brings it. Settings: `SWIFT_VERSION: "5.0"`, `TARGETED_DEVICE_FAMILY: "1"`, `PRODUCT_BUNDLE_IDENTIFIER: com.example.MusicTrainer`. Info: `path: TrainerApp/Info.plist`, with `NSMicrophoneUsageDescription: The app listens to the guitar to grade each attempt.`, `UISupportedInterfaceOrientations: [UIInterfaceOrientationPortrait]`, and `UILaunchScreen: {}`.
  - A scheme `MusicTrainer` that builds the target `MusicTrainer`, with `run: config: Release`.
- [ ] **Step 2: Change `build.sh`.** `rm -rf MusicTrainer.xcodeproj MusicTrainerProbe.xcodeproj` before `xcodegen generate`. Both `xcodebuild` calls use `-project MusicTrainer.xcodeproj`. After the probe build, add the same block for `-scheme MusicTrainer`, with the logs `trainer-build-full.log` and `trainer-build.log`. Add `trainer-build.log` to the final `tail` line.
- [ ] **Step 3: Change `.gitignore`.** Add `TrainerApp/Info.plist` and `build-logs/trainer-build-full.log`.
- [ ] **Step 4: Write the entry point.** `MusicTrainerApp` is the `@main` `App`. Its `WindowGroup` shows `RoutineListView()`. The placeholder lists the names of `SampleRoutines.routines()` in a `List` inside a `NavigationStack` titled "Routines".
- [ ] **Step 5: Build both targets.**
  Run: `xcodegen generate >/dev/null && for s in MusicTrainer MusicTrainerProbe; do xcodebuild -project MusicTrainer.xcodeproj -scheme $s -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build 2>&1 | grep -E "error:|BUILD (SUCCEEDED|FAILED)"; done`
  Expected: `** BUILD SUCCEEDED **` twice.
- [ ] **Step 6: Commit.** The five files. Message: `feat(app): task 11 project, build script, entry point`.

---

### Task 12: Audio engine, time line, and sounds

**Files:**
- Create: `TrainerApp/Audio/HostTime.swift`
- Create: `TrainerApp/Audio/MainTimeLine.swift`
- Create: `TrainerApp/Audio/AudioEngineHost.swift`
- Create: `TrainerApp/Audio/PluckSynth.swift`
- Create: `TrainerApp/Audio/ClickSound.swift`
- Create: `TrainerApp/Audio/SampleClip.swift`

**Interfaces — Consumes:** `PracticeTimeLine`, `SoundOutput`, `SoundRequest`, `Tone` (Task 5); `CueKind` (`PracticeEngine`); `SampleRoutines.clipSeconds` (Task 5).

**Interfaces — Produces:**

```swift
enum HostTime {
    static func now() -> Double                          // mach_absolute_time in seconds
    static func ticks(forSeconds seconds: Double) -> UInt64
}

final class MainTimeLine: PracticeTimeLine {
    var now: Double { get }                              // HostTime.now()
    func wake(at time: Double, _ action: @escaping () -> Void)   // a DispatchSourceTimer on the main queue; re-arms if it fires early
    func cancelWake()
}

struct MicBlock {
    let samples: [Float]
    let firstSampleTime: Double                          // the capture host time minus session.inputLatency
}

final class AudioEngineHost: SoundOutput {
    let micQueue: DispatchQueue                          // serial, .userInteractive
    var onMicBlock: ((MicBlock) -> Void)?                // called on micQueue
    var onInterruption: (() -> Void)?                    // called on the main queue
    private(set) var inputSampleRate: Double
    init(clipURL: @escaping (MediaRef) -> URL?)
    func start() throws                                  // session, engine, players; call on the main queue
    func stop()
    func play(_ request: SoundRequest)
    func stopAll()
}

enum PluckSynth {
    /// Mixes one plucked tone per entry into one buffer. Deterministic.
    static func render(_ tones: [Tone], sampleRate: Double) -> [Float]
}

enum ClickSound {
    static func samples(_ kind: CueKind, sampleRate: Double) -> [Float]
}

enum SampleClip {
    /// Writes the clip if the file does not exist. Returns its URL.
    static func ensure(in directory: URL) throws -> URL
}
```

The rules:

- **Session.** `.playAndRecord`, mode `.measurement`, options `[.defaultToSpeaker, .allowBluetoothA2DP]`, preferred sample rate 48000, preferred IO buffer `256 / 48000` s, then `setActive(true)`.
- **Graph.** `inputNode` goes to an `AVAudioSinkNode`. Copy the sink block of `App/AudioInput.swift`: it reads the host time of the block, copies the samples, and delivers a `MicBlock` on `micQueue`. Check the input format before the connect, as `AudioInput` does. Two `AVAudioPlayerNode`s (click, tones) go to the main mixer with a mono float format at the output rate. A third player goes through an `AVAudioUnitTimePitch` (pitch 0) to the mixer, for the clip.
- **Times.** A request for time line time T is scheduled at `AVAudioTime(hostTime: HostTime.ticks(forSeconds: T - session.outputLatency))`. A click request schedules one `ClickSound` buffer per cue at `startTime + cue.timeMs / 1000`. A tones request schedules one `PluckSynth` buffer at `startTime`. A clip request sets `timePitch.rate = Float(speed)` and calls `scheduleSegment` for the frames from `clip.start` to `clip.end`.
- **Stop.** `stopAll()` stops each player and plays it again, which clears every scheduled buffer.
- **Interruptions.** On `AVAudioSession.interruptionNotification` (began), on a route change with the reason `.oldDeviceUnavailable`, and on `mediaServicesWereResetNotification`, call `onInterruption`.
- **Synth.** Karplus-Strong. The delay line length is `sampleRate / frequency`. It is filled with noise from a fixed seed. The feedback is the mean of two neighbors times 0.996. The peak is 0.3, and the last 10 ms of each tone fade to 0. The mix is clipped to -1...1.
- **Click.** A normal cue is a 1000 Hz sine of 20 ms. An accent cue is 1500 Hz. Each has an exponential decay and a peak of 0.5.
- **Sample clip.** Am, F, C, G, one bar each at 120 bpm (8 s). Each bar has the chord voicing of `PromptSounds.voicing` as an arpeggio on the beats, plus the root an octave down on beat 1. Rendered by `PluckSynth` and written with `AVAudioFile` as `sample-clip.caf` (mono, 48 kHz, float) in `directory`.

- [ ] **Step 1: Write the six files** to the signatures and rules above.
- [ ] **Step 2: Build the target.**
  Run: `xcodegen generate >/dev/null && xcodebuild -project MusicTrainer.xcodeproj -scheme MusicTrainer -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build 2>&1 | grep -E "error:|BUILD (SUCCEEDED|FAILED)"`
  Expected: `** BUILD SUCCEEDED **`.
- [ ] **Step 3: Commit.** The six files. Message: `feat(app): task 12 audio engine, time line, sounds`.

---

### Task 13: Mic feed, audio route, and media library

**Files:**
- Create: `TrainerApp/Audio/MicFeed.swift`
- Create: `TrainerApp/Audio/LiveAudioRoute.swift`
- Create: `TrainerApp/MediaFileLibrary.swift`

**Interfaces — Consumes:** `AudioEngineHost`, `MicBlock` (Task 12); `DetectorAdapter` (Task 4); `NoteSource` (Task 5); `AudioRoute`, `MediaLibrary`, `MediaSource` (`PracticeEngine`); `SampleIDs` (Task 5).

**Interfaces — Produces:**

```swift
final class MicFeed: NoteSource {
    var onNote: (() -> Void)?
    /// Makes a DetectorAdapter at host.inputSampleRate with Calibration.uncalibrated, used only on host.micQueue.
    /// Sets host.onMicBlock. A block that brings a new note calls onNote on the main queue.
    init(host: AudioEngineHost)
    /// Runs adapter.notes on host.micQueue with sync.
    func notes(fromTime: Double, toTime: Double, zeroTime: Double) -> [PlayedNote]
}

struct LiveAudioRoute: AudioRoute {
    var headphones: Bool { get }     // an output port of type headphones, bluetoothA2DP, bluetoothHFP, bluetoothLE, or usbAudio
    var bluetooth: Bool { get }      // an output port of type bluetoothA2DP, bluetoothHFP, or bluetoothLE
}

struct MediaFileLibrary: MediaLibrary {
    let sampleClipURL: URL?
    /// The sample clip ID resolves to a source with every MediaCapability if the file exists. Every other ref resolves to nil.
    func resolve(_ ref: MediaRef) -> (any MediaSource)?
    func url(for ref: MediaRef) -> URL?
}
```

Both route values read `AVAudioSession.sharedInstance().currentRoute` on each access.

- [ ] **Step 1: Write the three files.**
- [ ] **Step 2: Build the target** with the command of Task 12 step 2. Expected: `** BUILD SUCCEEDED **`.
- [ ] **Step 3: Commit.** The three files. Message: `feat(app): task 13 mic feed, audio route, media library`.

---

### Task 14: View model, store, and launch errors

**Files:**
- Create: `TrainerApp/HistoryLocation.swift`
- Create: `TrainerApp/PracticeViewModel.swift`
- Modify: `TrainerApp/MusicTrainerApp.swift`

**Interfaces — Consumes:** Tasks 5 to 9, 12, 13. `PracticeHistoryStore`, `StoreError`, `LocalDay` (`PracticeStore`).

**Interfaces — Produces:**

```swift
enum HistoryLocation {
    static func historyURL() throws -> URL                       // Application Support/history.json; makes the folder
    static func mediaFolder() throws -> URL                      // Application Support/Media; makes the folder
    /// Renames the file to history-damaged-<yyyyMMdd-HHmmss>.json in the same folder. Never deletes it.
    static func setAside(_ url: URL, now: Date) throws -> URL
}

struct RoutineRow: Identifiable, Equatable { let id: UUID; let name: String; let motifCount: Int; let streak: Int? }
struct SlotRow: Identifiable, Equatable { let id: UUID; let position: Int; let name: String; let value: String; let end: String }
struct RoutineDetail: Equatable { let rows: [SlotRow]; let laps: Int; let problems: [String]; let canStart: Bool }
struct SummaryLine: Identifiable, Equatable { let id: Int; let name: String; let text: String }
struct FinishedRun: Equatable {
    let routineName: String
    let score: Double?
    let lines: [SummaryLine]                  // one per slot: the score, or "no points"
    let withoutPoints: Int                    // summary.motifsWithoutPoints
    let streak: Int?                          // nil with no store
    let streakNote: String?                   // SessionText.streakNote
    let saveFailed: Bool
}
enum StartQuestion: Identifiable, Equatable {
    case micDenied
    case headphones(slots: [Int])             // runner.slotsNeedingHeadphones()
    var id: String { get }
}
enum Screen: Hashable { case detail(UUID), practice, summary }

@MainActor
final class PracticeViewModel: ObservableObject {
    @Published var path: [Screen]
    @Published private(set) var damagedHistory: StoreError?      // set at launch for .unreadable or .newerFormat
    @Published private(set) var driverState: DriverState
    @Published private(set) var finished: FinishedRun?
    @Published var question: StartQuestion?
    @Published private(set) var bluetoothWarning: Bool
    let routines: [Routine]
    init()
    func rows() -> [RoutineRow]
    func detail(for routineID: UUID) -> RoutineDetail
    func start(_ routineID: UUID)
    func continueWithoutGrading()                                // the answer to .headphones
    func startNewHistory()                                       // setAside, then a new empty store
    func continueWithoutHistory()                                // no store: no streak, no save
    func tap(_ label: String); func selfGrade(_ verdict: Verdict); func more(); func pause(); func resume(); func quit()
    func now() -> Double                                         // the time line, for the click indicator
    func appLeftTheForeground()                                  // pause
}
```

The rules for `start`:

1. Build the effective motifs with `SessionSetup.effectiveMotifs`. If `SessionSetup.issues` is not empty, do nothing: the detail screen already disables Start.
2. If `SessionSetup.usesMic(motifs)` and the record permission is denied, set `question = .micDenied`. If the permission is undetermined, ask with `AVAudioApplication.requestRecordPermission`, then go on or stop.
3. Build the runner: `PartRegistry.engine`, `RunSettings.standard`, `clock: timeLine`, `route: LiveAudioRoute()`, `media: MediaFileLibrary`, `stats: SessionSetup.stats(runs: store?.file.runs ?? [], motifs:)`, `random: SystemRandom()`.
4. If `runner.slotsNeedingHeadphones()` is not empty, set `question = .headphones(slots:)` and wait for `continueWithoutGrading()`. The runner already closes the mic for those motifs without headphones.
5. Make sure that the sample clip exists (`SampleClip.ensure(in: mediaFolder())`). Start the `AudioEngineHost`, make the `MicFeed` and the `SessionDriver`, keep the start `Date()` and `LocalDay(date:calendar: .current)`, push `.practice`, and call `driver.start()`.

On `onFinish`: build the record with `RecordBuilder`, call `store?.add`, set `saveFailed` if it throws, build `FinishedRun`, stop the audio host, and replace `.practice` with `.summary` in `path`. On `onInterruption` and on `appLeftTheForeground()`: `driver.pause()`. `bluetoothWarning` is `LiveAudioRoute().bluetooth` at the start of the run.

`MusicTrainerApp` makes one `PracticeViewModel` as a `@StateObject`, passes it to `RoutineListView` as an environment object, and calls `appLeftTheForeground()` when `scenePhase` leaves `.active`.

- [ ] **Step 1: Write the two new files and change the entry point.**
- [ ] **Step 2: Build the target** with the command of Task 12 step 2. Expected: `** BUILD SUCCEEDED **`.
- [ ] **Step 3: Commit.** The three files. Message: `feat(app): task 14 view model, store, launch errors`.

---

### Task 15: The four screens

**Files:**
- Modify: `TrainerApp/Views/RoutineListView.swift`
- Create: `TrainerApp/Views/RoutineDetailView.swift`
- Create: `TrainerApp/Views/PracticeView.swift`
- Create: `TrainerApp/Views/SummaryView.swift`

**Interfaces — Consumes:** Task 14. `PromptText`, `SessionText` (Task 7).

**Interfaces — Produces:** the screens of the design, section "What the User Sees".

- **Routine list.** `NavigationStack(path: $model.path)` titled "Routines". One row per `RoutineRow`: the name, and below it "n motifs   streak s" ("streak –" with no store). A tap pushes `.detail(id)`. The alert for `damagedHistory` has the buttons "Start a new history" and "Continue with no history".
- **Routine detail.** One row per `SlotRow`: "position  name  value  end". A line "Routine laps: n". Each problem as a red line. A Start button, disabled if `canStart` is false. The alert for `question`: `.micDenied` says that the app needs the mic and has OK. `.headphones` has "Run without grading" (`continueWithoutGrading`) and "Cancel".
- **Practice.** A `List` with, top to bottom: "Lap r  ·  motif name  ·  slot+1 of count"; the progress text; "value unit"; the click dots in a `TimelineView(.animation)` that reads `model.now()` (one `Text` per cue of the current bar: "●" for the current cue, "○" for the others, a larger font for an accent); the `PromptDisplay` (the TAB lines in a monospaced font); for a `.free` window and for a clip count-in, the seconds left; for a clip window, a `ProgressView` of the elapsed part of the window; the feedback line; the answer buttons of a tap quiz (one `Button` per `plan.buttons` entry); the "good" and "again" buttons while `selfGradeOpen`; the buttons "More" and "Pause". If `bluetoothWarning` is set, one line: "Bluetooth: timing grades are not reliable." The pause sheet has "Resume" and "Quit".
- **Summary.** The routine name, "Score: n" (or "Score: none"), one line per `SummaryLine`, "n motifs earn no points" if `withoutPoints > 0`, "Streak: n" if a store exists, the streak note, "The run was not saved." if `saveFailed`, and a "Done" button that empties `path`.

- [ ] **Step 1: Write the four views.**
- [ ] **Step 2: Build the target** with the command of Task 12 step 2. Expected: `** BUILD SUCCEEDED **`.
- [ ] **Step 3: Run Gate 2's script.** Run `./build.sh`. Expected: every test log ends with `exit: 0`, and `app-build.log` and `trainer-build.log` end with `BUILD SUCCEEDED`.
- [ ] **Step 4: Commit.** The four files. Message: `feat(app): task 15 the four screens`.
- [ ] **Step 5: The simulator check (the controller).** Build for the simulator with `-destination 'platform=iOS Simulator,name=iPhone 15'`, boot it, install the app with `xcrun simctl install`, and launch it with `xcrun simctl launch`. Take a screenshot of the routine list with `xcrun simctl io booted screenshot`, and look at it. It shows three routines with "3 motifs". Then tap into one routine in the simulator if a tap tool exists, or skip that part and say so in the ledger.

Then **Gate 3**.

---

## Gate 3: The Phone Checklist

The owner runs each sample routine on the iPhone with a guitar, first on the speaker and then with wired headphones. For each line, the owner notes what feels wrong. A short report such as "success" is enough if nothing does.

**Every routine**

1. The routine list shows three routines, each with "3 motifs" and a streak.
2. Start asks for the mic once. After the run, the summary shows a score line per motif and the streak, and the streak in the routine list goes up by 1.
3. Pause during a window stops all sound. Resume plays a count-in and repeats the attempt. Quit shows the summary.
4. Locking the phone or a phone call pauses the run.

**Fretboard and ear**

5. Note quiz: the note name shows. Playing it ends the window at once. A wrong note gives "fail". 8 attempts.
6. Interval quiz: the reference tone plays, and the name shows with "from" the root. Playing the answer gives "pass". The tail of the reference tone on the speaker does not count as a note.
7. Ear quiz: the chord plays. "Listen" shows with buttons. A tap ends the window, and the result line shows the accepted answer.

**Time and technique**

8. Rhythm: the count-in is audible on the speaker. The dots follow the beat. The timing grade of a careful take is a "pass". There is a gap of 1 bar between attempts.
9. Phrase: the TAB is readable. The tempo goes 72, 80, 88.
10. Technique drill: "good" and "again" show after the first attempt. The drill loops with no gap. The tempo goes up one attempt after a "good".

**Song work**

11. Chord changes: the chord symbols go Am, C, G, D with no gap. The self-grade after the last chord still counts (3 seconds).
12. Improvisation: Am7 and D7, 4 bars each, with no gap.
13. Media loop: the clip plays twice, then one silent pass, for about 60 seconds. "More" adds 60 seconds.

**Time line (these measure the open risks of the design)**

14. With headphones and a click, do the onsets of a careful rhythm take grade as "pass" with small timing errors? If every take is late or early by the same amount, report the sign and the size.
15. On the speaker, does the mic still hear the guitar clearly while the app plays a sound (play and record in one session)?
16. Are there missed notes or false notes with the fixed detector values?
17. Is the visual click alone enough to play in time?

---

## What Later Plans Get From This Plan

- `SessionDriver` drives any routine that the builder makes. The sample routines need no special code.
- `PromptSounds.voicing` is the one chord voicing. A later plan with audible backing for metered chords uses it.
- The runner takes stats keyed by motif.
- Gate 3 decides whether calibration moves up to the next plan.
