# Plan 2: PracticeEngine Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking. The Orchestrator Instructions of `2026-11-30-slice-1-detection-probe.md` replace every "run the test" step of that skill, because this machine has no Swift compiler.

**Goal:** Build the package that runs a routine: the runner, the timing, the three evaluators that the model left out, the scoring, the mic rule, and the presets.

**Architecture:** `PracticeEngine` holds pure logic with no audio, no UI, and no storage. The host asks the runner for the next segment, plays it, and reports the answer of the user. The runner reads time only from a clock object, so every test uses a manual clock.

**Tech Stack:** Swift 5.9 in Swift 5 language mode, XCTest, Swift Package Manager, iOS 17, macOS 13.

**Spec:** `docs/superpowers/specs/2026-12-22-motif-architecture-design.md` (the "design"). It adds to `docs/superpowers/specs/2026-11-19-music-trainer-design.md` (the "main spec"). Read the design before any task.

## Plan Series

| Plan | Packages | State |
|---|---|---|
| 1 | `MusicCore`, `PracticeModel` | Complete. Gate A passed on 2026-12-22. |
| 2 (this plan) | `PracticeEngine` | |
| 3 | `PracticeStore` | Not written |
| 4 | `App` | Not written |
| 5 (later slice) | `App`: `YouTubeSource` | |

## Global Constraints

- No Swift toolchain exists on this machine. Do not install one. Do not try to compile or run Swift here.
- `PracticeEngine` imports only `Foundation`, `MusicCore`, and `PracticeModel`. Its tests import only `XCTest` and those three modules.
- `PracticeEngine` depends on `MusicCore` and `PracticeModel`. It does not depend on `DetectorKit` or on `PracticeStore`.
- Minimum version: iOS 17 and macOS 13. Swift 5 language mode in every target. Do not use Swift 6 strict concurrency features.
- Every public struct has an explicit `public init` that takes all stored properties in declaration order.
- Every number that the design or the main spec names is a default value of a `SettingDescriptor`, a field of `RunSettings`, or a static constant. No task hardcodes such a number in logic.
- A definition type never changes during a run. All run state is in `RoutineRunner`.
- The runner reads time from `RunClock`. No file calls `Date()`, `DispatchQueue`, `Timer`, or `Task.sleep`.
- Three names of `PracticeModel` also exist in system modules: `Measurement`, `Selector`, and `Duration`. Write `PracticeModel.Measurement`, `PracticeModel.Selector`, and `PracticeModel.Duration` in every file of this plan. A bare name can be ambiguous outside `PracticeModel`.
- An implementer changes only the files in its task. An implementer does not commit.
- Shell scripts use LF line endings.

## Decisions Made in This Plan

The design left these points open. The plan decides them. The owner can change them.

- **Pull model.** The runner does not run a timer. The host calls `next()`, plays the segment that it returns, and calls `finishAttempt` after an attempt. Plan 4 writes the real-time loop that does this.
- **`Transport` is a set of pure functions.** It computes the length of each segment and the click times. The audio code of Plan 4 plays them.
- **Metered options.** `TimeBase.metered` gains one value, `options: Settings`, with a default of `.empty`. It holds the count-in bars, the rest beats, swing, the timing offset, the click pattern, the gap click, and the audible click. The seed carries it with the time base.
- **A rhythm pattern is a phrase.** The Rhythm preset uses a phrase target and a `DetectorEvaluator` with `pitchPoints` 0. A part with 0 points is off, and the pass rule then ignores pitch. Rests are the gaps between notes. Accents wait for the dynamics part.
- **Swing unit.** An eighth-note swing warps each span of 1 beat. A sixteenth-note swing warps each span of 0.5 beat. This is correct when the beat unit is a quarter note.
- **Click pattern.** One text value. Each character is one beat of the bar: `A` is an accent, `x` is a normal click, and each other character is silent. An empty text means an accent on beat 1 and a normal click on each other beat. The beat grouping of the main spec is written with accents.
- **Gap click.** The gap is inside one attempt. `gapStartBar` is the first silent bar, counted from 1. `gapBars` is the number of silent bars.
- **Score parameters are settings of the evaluator.** Each has no basic constraint, so basic mode hides it and uses the default. The seed carries them.
- **Fall shape.** The timing and speed points fall on a straight line from the full-score window to a zero point. The attempt score has a floor of 0.
- **Prompted notes.** For a note target, the first correct note decides. With the strict setting of a `Free` time base, the first note decides. Wrong notes before it are recorded and cost no points.
- **Intervals.** The app gives the root. The runner picks a random root so that both notes are inside the range of the instrument. The user plays the answer note only. The runner gives the evaluator a note target for the answer note.
- **Tap answers.** The runner knows the pool, so the runner computes the accepted labels. A tap on an accepted label reaches the evaluator as the intended label. `GradeContext` gains `responseTimeMs` for the speed part.
- **Self-grade timing.** An evaluator declares `usesSelfGrade`. The runner counts such an attempt at once with no verdict and records the verdict when the next attempt ends. A late verdict changes the ramp only if the ramp still has the value at which the attempt was played.
- **Count-in and rest.** A count-in comes before the first attempt of each slot, and after a lap that had more than one attempt. A rest comes between the other attempts of one motif. Automatic rest is one bar when the pool has two or more items, and 0 otherwise.
- **Goal ramp.** A progression that requires a verdict is a goal ramp. Its lap score is the best attempt at the highest clean value, times that value divided by the base. Every other lap score is the sum of each attempt score times its value divided by the base.
- **Records.** The runner emits `AttemptEvent`, `LapEvent`, and `SkipEvent`. `PracticeStore` defines the stored records in Plan 3. The app converts between them in Plan 4.
- **The validator rule for the speed part has no code here.** Each prompt of a note or interval target either ends before the answer or appears when the listening window opens. The response time has a start point in both cases.

## Review Focus

Each line names an input that the design does not mention. The owning task has a test for it.

1. **An onset before time zero, or two onsets near one target.** The matcher must match the nearest onset and count the other as an extra note. Tests in Task 4 and Task 6.
2. **A tempo or a timeout of 0 from a slot override.** `Transport` must return 0 seconds, not infinity. Test in Task 7.
3. **A pool that expands to no item.** The runner must skip the slot. It must not loop. Test in Task 10.
4. **`finishAttempt` with no attempt in progress, or twice for one attempt.** The runner must ignore the call. Test in Task 9.
5. **A self-grade tap when no attempt is waiting for one.** The runner must ignore the tap. Test in Task 11.

---

## Orchestrator Instructions

The Orchestrator Instructions of `2026-11-30-slice-1-detection-probe.md` apply, with the points that Plan 1 replaced. These points replace the matching points there.

- **Branch.** Continue on `practice-model`.
- **Commit message.** `feat(engine): task N <name>`.
- **Models.** Every implementer and every reviewer: `sonnet`.
- **The owner moves code by copy and paste.** At each gate, list the changed files for the owner.

| Wave | Tasks | Then |
|---|---|---|
| 1 | 1, 2 | |
| 2 | 3, 4, 5 | **Gate 0** |
| 3 | 6, 7 | |
| 4 | 8 | **Gate A** |
| 5 | 9 | |
| 6 | 10 | |
| 7 | 11 | |
| 8 | 12 | **Gate B** |

- **Gate 0.** Pass: `model-test.log` and `engine-test.log` show that every test passes. This gate is also the first compile of the Plan 1 fix wave (commit `6d85739`).
- **Gate A.** Pass: every test of `PracticeEngine` passes.
- **Gate B.** Pass: every test of `MusicCore`, `PracticeModel`, and `PracticeEngine` passes.

Every task uses the same five steps.

- [ ] Step 1: Write the tests of the task.
- [ ] Step 2: Write the code to the signatures of the task.
- [ ] Step 3: Trace each assertion by hand against the code. Report each assertion that you cannot confirm.
- [ ] Step 4: Static review by a fresh reviewer.
- [ ] Step 5: The orchestrator commits the files of the task.

---

## File Structure

```
build.sh                                   add one test run (Task 2)
Packages/PracticeModel/                    three additions (Task 1)
Packages/PracticeEngine/
  Package.swift
  Sources/PracticeEngine/
    Interfaces.swift                       RunClock, ManualClock, AudioRoute, MediaSource, MediaLibrary, PitchDetecting, RunSettings
    Grid.swift                             RhythmGrid
    Matching.swift                         OnsetMatch, OnsetMatcher, ScoreCurve
    ChoiceEvaluator.swift                  ChoiceEvaluator, ImprovEvaluator, TapQuiz.buttons
    DetectorEvaluator.swift                DetectorEvaluator
    Transport.swift                        Cue, Transport
    Presets.swift                          PartRegistry.engine, Preset
    RunTypes.swift                         PassKind, AttemptPlan, Segment, AttemptEvent, LapEvent, SkipEvent, RunStatus, RunnerError
    RoutineRunner.swift                    RoutineRunner
    RunSummary.swift                       RunSummary, RunScore, GapDrift
  Tests/PracticeEngineTests/               one test file per source file, plus EngineTestSupport.swift
```

---

### Task 1: The model seam

**Files:**
- Modify: `Packages/PracticeModel/Sources/PracticeModel/TimeBase.swift`, `Parts.swift`, `StandardParts.swift`, `Results.swift`, `MotifValidator.swift`
- Modify: `Packages/PracticeModel/Tests/PracticeModelTests/TimeBaseTests.swift`, `StandardPartsTests.swift`, `MotifValidatorTests.swift`

**Interfaces — Produces:**

```swift
// TimeBase.swift
case metered(tempo: Double, beatsPerBar: Int, beatUnit: Int, options: Settings = .empty)
public var options: Settings                                  // .empty for clip and free
public static let meteredOptions: [SettingDescriptor]

// Parts.swift: a new requirement of Evaluator, with a default of false in a protocol extension
var usesSelfGrade: Bool { get }

// StandardParts.swift
SelfEvaluator.usesSelfGrade == true

// Results.swift: a fourth stored property of GradeContext
public let responseTimeMs: Double?                            // the time of a tap answer
public init(timeBase: TimeBase, instrument: Instrument, selfGrade: Verdict?, responseTimeMs: Double? = nil)
```

Every existing call `.metered(tempo:beatsPerBar:beatUnit:)` and `GradeContext(timeBase:instrument:selfGrade:)` stays valid because of the default values. Correct every pattern that matches `.metered` with three values. `withBaseValue` keeps the options.

**Descriptors (`meteredOptions`).** B is the basic constraint and A is the advanced constraint.

| Key | Default | B | A |
|---|---|---|---|
| `countInBars` | 1 | 0...8 step 1 | same |
| `restBeats` (-1 = automatic) | -1 | -1...64 step 1 | same |
| `swingPercent` | 50 | 50...75 step 1 | same |
| `swingUnit` | `eighth` | choices `eighth`, `sixteenth` | same |
| `audibleClick` | false | any bool | same |
| `timingOffsetMs` | 0 | none (hidden) | -200...200 step 1 |
| `clickPattern` | empty text | none (hidden) | no range, no step, no choices |
| `gapStartBar` (0 = no gap) | 0 | none (hidden) | 0...64 step 1 |
| `gapBars` | 2 | none (hidden) | 1...16 step 1 |

**Rules.**

- `MotifValidator.validate` also checks the options of a metered time base. For each stored key that has a descriptor in `meteredOptions`, an advanced constraint that does not allow the value gives `.settingOutOfRange(kind: "timeBase", key:)`. A stored key with no descriptor is skipped.
- Nothing else in the validator changes.

**Tests.**

```swift
// TimeBaseTests
func testMeteredOptions() {
    let plain = TimeBase.metered(tempo: 100, beatsPerBar: 4, beatUnit: 4)
    XCTAssertEqual(plain.options, .empty)
    XCTAssertEqual(plain, TimeBase.standard(.metered))
    let swung = TimeBase.metered(tempo: 100, beatsPerBar: 4, beatUnit: 4,
                                 options: Settings(values: ["swingPercent": .number(66)]))
    XCTAssertEqual(swung.options.number("swingPercent", TimeBase.meteredOptions), 66)
    XCTAssertEqual(swung.withBaseValue(120).options, swung.options)
    XCTAssertEqual(swung.withBaseValue(120).baseValue, 120)
    XCTAssertEqual(TimeBase.standard(.free).options, .empty)
    XCTAssertEqual(TimeBase.meteredOptions.count, 9)
    for d in TimeBase.meteredOptions { XCTAssertEqual(d.problems(), [], d.key) }
}
// StandardPartsTests
func testOnlyTheSelfEvaluatorUsesTheSelfGrade() {
    XCTAssertTrue(SelfEvaluator(settings: .empty).usesSelfGrade)
    XCTAssertFalse(NoEvaluator(settings: .empty).usesSelfGrade)
    let c = GradeContext(timeBase: .standard(.free), instrument: .guitar6, selfGrade: nil)
    XCTAssertNil(c.responseTimeMs)
}
// MotifValidatorTests
func testMeteredOptionsAreChecked() {
    var m = Fixtures.noteQuiz()
    m.timeBase = .metered(tempo: 100, beatsPerBar: 4, beatUnit: 4,
                          options: Settings(values: ["swingPercent": .number(90)]))
    XCTAssertEqual(MotifValidator.validate(m, instrument: .guitar6, media: []),
                   [.settingOutOfRange(kind: "timeBase", key: "swingPercent")])
}
```

---

### Task 2: Scaffold, clock, and interfaces

**Files:**
- Create: `Packages/PracticeEngine/Package.swift`, `Sources/PracticeEngine/Interfaces.swift`, `Tests/PracticeEngineTests/InterfacesTests.swift`, `Tests/PracticeEngineTests/EngineTestSupport.swift`
- Modify: `build.sh`

**Package file.** Copy the form of `Packages/PracticeModel/Package.swift`. The package depends on `../MusicCore` and `../PracticeModel`. The target depends on both. The test target depends on `PracticeEngine`, `PracticeModel`, and `MusicCore`.

**`build.sh`.** After the `PracticeModel` test run, add the same two lines for `Packages/PracticeEngine`, with the log `build-logs/engine-test.log` and the label `engine tests exit`. Add the log to the final `tail` line.

**Interfaces — Produces:**

```swift
public protocol RunClock: AnyObject { var now: Double { get } }          // seconds. It never goes back.
public final class ManualClock: RunClock {
    public private(set) var now: Double
    public init(now: Double = 0)
    public func advance(_ seconds: Double)                               // a negative value changes nothing
}
public protocol AudioRoute { var headphones: Bool { get } }
public struct FixedRoute: AudioRoute { public let headphones: Bool; public init(headphones: Bool) }
public protocol MediaSource { var capabilities: Set<MediaCapability> { get } }
public protocol MediaLibrary { func resolve(_ ref: MediaRef) -> (any MediaSource)? }
public protocol PitchDetecting: AnyObject {
    func start()                                                         // time zero of onsetMs
    func stop() -> [PlayedNote]
}
public struct RunSettings: Equatable, Sendable {
    public var moreLaps: Int                 // 2
    public var moreSeconds: Double           // 60
    public var guardMs: Double               // 200. The host ignores onsets before it. 0 on headphones.
    public var resumeLimitSeconds: Double    // 1800
    public var referenceToneSeconds: Double  // 1
    public var chordPromptSeconds: Double    // 2
    public var earlyListenMs: Double         // 150. The host opens the mic this long before time zero.
    public var gapMinimumNotes: Int          // 8
    public init(moreLaps: Int, moreSeconds: Double, guardMs: Double, resumeLimitSeconds: Double,
                referenceToneSeconds: Double, chordPromptSeconds: Double, earlyListenMs: Double, gapMinimumNotes: Int)
    public static let standard: RunSettings                              // the values in the comments
}
```

**`EngineTestSupport.swift`** holds test doubles that later test files use. Later tasks add to this file.

```swift
struct ScriptRandom: RandomSource      // init(_ values: [Double]). Returns the values in order, then repeats the last. Empty = 0.
struct MapStats: ItemStats             // init(_ table: [String: [Verdict]])
struct FakeSource: MediaSource         // capabilities = all cases
struct FakeMedia: MediaLibrary         // init(missing: Set<UUID>). resolve returns nil for a missing id, FakeSource otherwise.
typealias M = PracticeModel.Measurement
```

**Tests (`InterfacesTests`):**

```swift
func testManualClock() {
    let c = ManualClock()
    XCTAssertEqual(c.now, 0)
    c.advance(2.5); c.advance(-1)
    XCTAssertEqual(c.now, 2.5)
}
func testStandardRunSettings() {
    let s = RunSettings.standard
    XCTAssertEqual(s.moreLaps, 2); XCTAssertEqual(s.moreSeconds, 60); XCTAssertEqual(s.guardMs, 200)
    XCTAssertEqual(s.resumeLimitSeconds, 1800); XCTAssertEqual(s.referenceToneSeconds, 1)
    XCTAssertEqual(s.chordPromptSeconds, 2); XCTAssertEqual(s.earlyListenMs, 150); XCTAssertEqual(s.gapMinimumNotes, 8)
}
func testFakeMedia() {
    let id = UUID()
    let ref = MediaRef(id: id, source: .localFile, displayName: "a", durationSeconds: 30, youTubeID: nil)
    XCTAssertNil(FakeMedia(missing: [id]).resolve(ref))
    XCTAssertNotNil(FakeMedia(missing: []).resolve(ref))
}
```

Use the real case name of `MediaSourceKind` for a local file.

---

### Task 3: Rhythm grid

**Files:**
- Create: `Packages/PracticeEngine/Sources/PracticeEngine/Grid.swift`, `Tests/PracticeEngineTests/GridTests.swift`

**Interfaces — Consumes:** `TimeBase` with `options` and `meteredOptions` (Task 1), `Phrase`.

**Interfaces — Produces:**

```swift
public struct RhythmGrid: Equatable, Sendable {
    public let tempo: Double
    public let swingPercent: Double
    public let swingPairBeats: Double
    public let offsetMs: Double
    public init(tempo: Double, swingPercent: Double, swingPairBeats: Double, offsetMs: Double)
    public init(timeBase: TimeBase)
    public func warped(_ beat: Double) -> Double
    public func timeMs(beat: Double) -> Double
    public func targetTimesMs(_ phrase: Phrase) -> [Double]
    public static func lengthBeats(_ phrase: Phrase) -> Double            // the largest startBeat + lengthBeats. 0 for no notes.
}
```

**Rules.**

- `init(timeBase:)`. Metered: the tempo, and the options `swingPercent`, `swingUnit` (`eighth` gives 1, `sixteenth` gives 0.5), and `timingOffsetMs`. Clip with a BPM: the tempo is the BPM times the speed, straight, offset 0. Every other case: tempo 60, straight, offset 0.
- `warped`. With pair `w = swingPairBeats` and `r = swingPercent ÷ 100`: `k = floor(beat ÷ w)` and `p = beat ÷ w − k`. If `p < 0.5`, the position is `p × 2r`. Otherwise it is `r + (p − 0.5) × 2(1 − r)`. The result is `(k + position) × w`.
- `timeMs` is `warped(beat) × 60000 ÷ tempo + offsetMs`. A tempo of 0 or less gives `offsetMs`.

**Tests (`GridTests`).** Compare with an accuracy of 1e-6.

```swift
func testStraightGrid() {
    let g = RhythmGrid(tempo: 120, swingPercent: 50, swingPairBeats: 1, offsetMs: 0)
    XCTAssertEqual(g.timeMs(beat: 1), 500, accuracy: 1e-6)
    XCTAssertEqual(g.timeMs(beat: 0.5), 250, accuracy: 1e-6)
    XCTAssertEqual(RhythmGrid(tempo: 120, swingPercent: 50, swingPairBeats: 1, offsetMs: -10).timeMs(beat: 1), 490, accuracy: 1e-6)
    XCTAssertEqual(RhythmGrid(tempo: 0, swingPercent: 50, swingPairBeats: 1, offsetMs: 7).timeMs(beat: 3), 7, accuracy: 1e-6)
}
func testEighthSwing() {
    let g = RhythmGrid(tempo: 120, swingPercent: 66, swingPairBeats: 1, offsetMs: 0)
    XCTAssertEqual(g.timeMs(beat: 0.5), 330, accuracy: 1e-6)
    XCTAssertEqual(g.timeMs(beat: 0.25), 165, accuracy: 1e-6)
    XCTAssertEqual(g.timeMs(beat: 1.0), 500, accuracy: 1e-6)
    XCTAssertEqual(g.timeMs(beat: 1.5), 830, accuracy: 1e-6)
}
func testSixteenthSwing() {
    let g = RhythmGrid(tempo: 120, swingPercent: 60, swingPairBeats: 0.5, offsetMs: 0)
    XCTAssertEqual(g.timeMs(beat: 0.25), 150, accuracy: 1e-6)
    XCTAssertEqual(g.timeMs(beat: 0.5), 250, accuracy: 1e-6)
    XCTAssertEqual(g.timeMs(beat: 0.75), 400, accuracy: 1e-6)
}
func testGridFromATimeBase() {
    let options = Settings(values: ["swingPercent": .number(66), "swingUnit": .text("sixteenth"), "timingOffsetMs": .number(5)])
    XCTAssertEqual(RhythmGrid(timeBase: .metered(tempo: 90, beatsPerBar: 4, beatUnit: 4, options: options)),
                   RhythmGrid(tempo: 90, swingPercent: 66, swingPairBeats: 0.5, offsetMs: 5))
    XCTAssertEqual(RhythmGrid(timeBase: .clip(speed: 0.5, bpm: 100, beatOffsetSeconds: 0, countInSeconds: 2)).tempo, 50)
    XCTAssertEqual(RhythmGrid(timeBase: .standard(.free)).tempo, 60)
}
func testPhraseTimes() {
    func n(_ beat: Double) -> PhraseNote { PhraseNote(pitch: Pitch(midi: 60), startBeat: beat, lengthBeats: 0.5, position: nil, pinned: false) }
    let p = Phrase(notes: [n(0), n(1), n(1.5)])
    XCTAssertEqual(RhythmGrid(tempo: 120, swingPercent: 50, swingPairBeats: 1, offsetMs: 0).targetTimesMs(p), [0, 500, 750])
    XCTAssertEqual(RhythmGrid.lengthBeats(p), 2)
    XCTAssertEqual(RhythmGrid.lengthBeats(Phrase(notes: [])), 0)
}
```

---

### Task 4: Onset matching and the score curve

**Files:**
- Create: `Packages/PracticeEngine/Sources/PracticeEngine/Matching.swift`, `Tests/PracticeEngineTests/MatchingTests.swift`

**Interfaces — Produces:**

```swift
public struct OnsetMatch: Equatable, Sendable {
    public let onsetForTarget: [Int?]          // one entry per target: the index of its onset
    public let extras: [Int]                   // onset indexes, ascending
    public init(onsetForTarget: [Int?], extras: [Int])
}
public enum OnsetMatcher {
    public static func match(targetsMs: [Double], onsetsMs: [Double], windowMs: Double) -> OnsetMatch
}
public enum ScoreCurve {
    public static func points(errorMs: Double, fullMs: Double, zeroMs: Double, maximum: Double) -> Double
}
```

**Rules (main spec, Onset matching).**

1. Each onset chooses its nearest target. If two targets are at the same distance, it chooses the earlier target.
2. If the distance is more than `windowMs`, the onset is an extra note. A distance equal to `windowMs` matches.
3. If several onsets choose one target, the nearest onset matches. If two are at the same distance, the earlier onset matches. Each other onset is an extra note. It does not try a second target.
4. `ScoreCurve.points` uses the absolute error. At or inside `fullMs`, the result is `maximum`. At or past `zeroMs`, the result is 0. Between them, the result is `maximum × (zeroMs − error) ÷ (zeroMs − fullMs)`.

**Tests (`MatchingTests`):**

```swift
func testNearestOnsetWinsAndTheOtherIsExtra() {                           // Review Focus 1
    let m = OnsetMatcher.match(targetsMs: [0, 500, 1000], onsetsMs: [10, 480, 530, 1300], windowMs: 100)
    XCTAssertEqual(m.onsetForTarget, [0, 1, nil])
    XCTAssertEqual(m.extras, [2, 3])
}
func testTiesAndEdges() {
    XCTAssertEqual(OnsetMatcher.match(targetsMs: [0, 100], onsetsMs: [50], windowMs: 100).onsetForTarget, [0, nil])
    XCTAssertEqual(OnsetMatcher.match(targetsMs: [0], onsetsMs: [100], windowMs: 100).onsetForTarget, [0])
    XCTAssertEqual(OnsetMatcher.match(targetsMs: [0], onsetsMs: [-30], windowMs: 100).onsetForTarget, [0])
    XCTAssertEqual(OnsetMatcher.match(targetsMs: [], onsetsMs: [5, 9], windowMs: 100).extras, [0, 1])
    XCTAssertEqual(OnsetMatcher.match(targetsMs: [0, 500], onsetsMs: [], windowMs: 100).onsetForTarget, [nil, nil])
    XCTAssertEqual(OnsetMatcher.match(targetsMs: [500], onsetsMs: [460, 540], windowMs: 100),
                   OnsetMatch(onsetForTarget: [0], extras: [1]))
}
func testScoreCurve() {
    XCTAssertEqual(ScoreCurve.points(errorMs: 20, fullMs: 20, zeroMs: 120, maximum: 10), 10)
    XCTAssertEqual(ScoreCurve.points(errorMs: -70, fullMs: 20, zeroMs: 120, maximum: 10), 5, accuracy: 1e-9)
    XCTAssertEqual(ScoreCurve.points(errorMs: 120, fullMs: 20, zeroMs: 120, maximum: 10), 0)
    XCTAssertEqual(ScoreCurve.points(errorMs: 200, fullMs: 20, zeroMs: 120, maximum: 10), 0)
    XCTAssertEqual(ScoreCurve.points(errorMs: 30, fullMs: 50, zeroMs: 50, maximum: 10), 10)
    XCTAssertEqual(ScoreCurve.points(errorMs: 60, fullMs: 50, zeroMs: 50, maximum: 10), 0)
}
```

---

### Task 5: Choice evaluator, improv evaluator, and tap buttons

**Files:**
- Create: `Packages/PracticeEngine/Sources/PracticeEngine/ChoiceEvaluator.swift`, `Tests/PracticeEngineTests/ChoiceEvaluatorTests.swift`

**Interfaces — Consumes:** `Evaluator`, `GradeContext.responseTimeMs` (Task 1), `ScoreCurve` (Task 4), `ChordMatcher`, `TapQuiz.maximumButtons`, `RandomSource`.

**Interfaces — Produces:**

```swift
public struct ChoiceEvaluator: Evaluator {      // kind "choice". requires [.choicePerformance, .twoOrMoreLabels]. provides [.verdict]. earnsPoints true.
    public static func acceptedLabels(for target: Target, in pool: [Target]) -> [String]
}
public struct ImprovEvaluator: Evaluator {      // kind "improv". No descriptors. requires [.notesPerformance]. provides []. earnsPoints false.
    public static func adherence(_ result: AttemptResult) -> Double?
}
public extension TapQuiz {
    static func buttons(labels: [String], target: String, random: inout any RandomSource) -> [String]
}
```

**Descriptors of `ChoiceEvaluator`.** All are hidden in basic mode.

| Key | Default | A |
|---|---|---|
| `pitchPoints` | 10 | 0...100 step 1 |
| `speedPoints` | 10 | 0...100 step 1 |
| `speedFullMs` | 1000 | 0...10000 step 100 |
| `speedZeroMs` | 5000 | 0...60000 step 100 |

**Rules.**

- `ChoiceEvaluator.grade`. For `.choice(label)`: the answer is correct if the label equals `target.answerLabel`. A correct answer earns `pitchPoints`, plus the speed curve of `context.responseTimeMs` if that value exists. A wrong answer earns 0. The verdict is pass or fail. The result has one measurement: `M(targetIndex: 0, correct:, centsError: nil, timingErrorMs: nil, responseTimeMs: context.responseTimeMs)`.
- Every other performance is a timeout: fail, score 0, and one measurement with `correct` false and no response time.
- `acceptedLabels`. For a chord target: collect the distinct qualities of the chord targets in `pool`, in pool order. Call `ChordMatcher.matches` with the pitch classes of the target chord. Map each match to its name, and an empty name to `maj`. If the list does not contain `target.answerLabel`, put that label first. For every other target: the list holds `target.answerLabel` only.
- `ImprovEvaluator.grade`. For `.notes`, each played note gives `M(targetIndex: nil, correct:, centsError: note.centsError, timingErrorMs: nil, responseTimeMs: note.onsetMs)`. For a chord target, `correct` says whether the pitch class of the note is in `chord.pitchClasses`. For every other target, `correct` is nil. The verdict and the score are nil. Every other performance gives `.ungraded`.
- `adherence` is the share of measurements with `correct == true` among those with a non-nil `correct`. With none, it is nil.
- `TapQuiz.buttons`. If `labels` has at most `maximumButtons` entries, return `labels`. Otherwise start with `others`, the labels without `target`. Repeat `maximumButtons − 1` times: take the index `min(Int(random.nextUnit() × others.count), others.count − 1)` and move that label to the chosen set. Return the labels that are the target or chosen, in the order of `labels`.

**Tests (`ChoiceEvaluatorTests`).** `q(_:)` returns `BuiltInCatalogs.chordQualities.row(id:)!`. `ctx(_ ms: Double?)` returns a `GradeContext` with `.standard(.free)`, `.guitar6`, no self-grade, and that response time.

```swift
func testCorrectAnswerEarnsPitchAndSpeed() {
    let e = ChoiceEvaluator(settings: .empty)
    let target = Target.chord(Chord(root: 0, quality: q("min"), inversion: 0))          // label "m"
    let fast = e.grade(.choice("m"), target: target, context: ctx(800))
    XCTAssertEqual(fast.verdict, .pass); XCTAssertEqual(fast.score, 20)
    XCTAssertEqual(fast.measurements, [M(targetIndex: 0, correct: true, centsError: nil, timingErrorMs: nil, responseTimeMs: 800)])
    XCTAssertEqual(e.grade(.choice("m"), target: target, context: ctx(3000)).score, 15)   // 10 + 10 x 2000 / 4000
    XCTAssertEqual(e.grade(.choice("m"), target: target, context: ctx(nil)).score, 10)
    let wrong = e.grade(.choice("dim"), target: target, context: ctx(800))
    XCTAssertEqual(wrong.verdict, .fail); XCTAssertEqual(wrong.score, 0)
    let late = e.grade(.none, target: target, context: ctx(nil))
    XCTAssertEqual(late.verdict, .fail)
    XCTAssertEqual(late.measurements, [M(targetIndex: 0, correct: false, centsError: nil, timingErrorMs: nil, responseTimeMs: nil)])
}
func testAcceptedLabels() {
    let c6 = Target.chord(Chord(root: 0, quality: q("6"), inversion: 0))                 // C E G A
    let am7 = Target.chord(Chord(root: 9, quality: q("m7"), inversion: 0))               // A C E G
    let c = Target.chord(Chord(root: 0, quality: q("maj"), inversion: 0))
    XCTAssertEqual(ChoiceEvaluator.acceptedLabels(for: c6, in: [c6, am7, c]), ["6", "m7"])
    XCTAssertEqual(ChoiceEvaluator.acceptedLabels(for: c, in: [c6, am7, c]), ["maj"])
    XCTAssertEqual(ChoiceEvaluator.acceptedLabels(for: .interval(semitones: 4, ascending: true), in: [c]),
                   [Target.interval(semitones: 4, ascending: true).answerLabel])
}
func testImprovMarksChordTones() {
    func note(_ midi: Int, _ ms: Double) -> PlayedNote { PlayedNote(pitch: Pitch(midi: midi), centsError: 0, onsetMs: ms, endMs: nil) }
    let chord = Target.chord(Chord(root: 0, quality: q("maj"), inversion: 0))
    let r = ImprovEvaluator(settings: .empty).grade(.notes([note(60, 0), note(64, 500), note(66, 1000), note(67, 1500)]),
                                                    target: chord, context: ctx(nil))
    XCTAssertNil(r.verdict); XCTAssertNil(r.score)
    XCTAssertEqual(r.measurements.map { $0.correct }, [true, true, false, true])
    XCTAssertEqual(r.measurements[2].responseTimeMs, 1000)
    XCTAssertEqual(ImprovEvaluator.adherence(r), 0.75)
    XCTAssertNil(ImprovEvaluator.adherence(.ungraded))
    XCTAssertEqual(ImprovEvaluator(settings: .empty).grade(.none, target: chord, context: ctx(nil)), .ungraded)
}
func testButtons() {
    let ten = ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j"]
    var zero: any RandomSource = ScriptRandom([0])
    XCTAssertEqual(TapQuiz.buttons(labels: ["a", "b"], target: "b", random: &zero), ["a", "b"])
    XCTAssertEqual(TapQuiz.buttons(labels: ten, target: "j", random: &zero), ["a", "b", "c", "d", "e", "f", "g", "j"])
    var high: any RandomSource = ScriptRandom([0.99, 0])
    XCTAssertEqual(TapQuiz.buttons(labels: ten, target: "j", random: &high), ["a", "b", "c", "d", "e", "f", "i", "j"])
}
func testDescriptorsObeyTheRules() {
    for d in ChoiceEvaluator.descriptors { XCTAssertEqual(d.problems(), [], d.key) }
}
```

The implementer confirms the names of the rows `6` and `m7` in `BuiltInCatalogs.swift` and reports a difference.

---

### Task 6: Detector evaluator

**Files:**
- Create: `Packages/PracticeEngine/Sources/PracticeEngine/DetectorEvaluator.swift`, `Tests/PracticeEngineTests/DetectorEvaluatorTests.swift`

**Interfaces — Consumes:** `RhythmGrid` (Task 3), `OnsetMatcher`, `ScoreCurve` (Task 4), `Evaluator`, `PlayedNote`, `Instrument.range`.

**Interfaces — Produces:**

```swift
public struct DetectorEvaluator: Evaluator      // kind "detector". requires [.notesPerformance, .singleNoteTargets]. provides [.verdict]. earnsPoints true.
```

**Descriptors.** All are hidden in basic mode. The values are placeholders that the owner tunes with real playing data.

| Key | Default | A |
|---|---|---|
| `centsRange` | 25 | 1...100 step 1 |
| `timingWindowMs` | 50 | 5...500 step 5 |
| `passPercent` | 85 | 1...100 step 1 |
| `pitchPoints` | 10 | 0...100 step 1 |
| `timingPoints` | 10 | 0...100 step 1 |
| `timingFullMs` | 20 | 0...500 step 5 |
| `timingZeroMs` | 150 | 0...1000 step 5 |
| `speedPoints` | 10 | 0...100 step 1 |
| `speedFullMs` | 1000 | 0...10000 step 100 |
| `speedZeroMs` | 5000 | 0...60000 step 100 |
| `extraPenalty` | 2 | 0...100 step 1 |
| `matchWindowMs` | 150 | 10...1000 step 10 |

**Rules.** `M(...)` below is `PracticeModel.Measurement`. An extra note always gives `M(targetIndex: nil, correct: false, centsError: note.centsError, timingErrorMs: nil, responseTimeMs: note.onsetMs)`.

- A performance that is not `.notes`, a chord target, a clip target, and an interval target each give `.ungraded`. The runner converts an interval into a note before it calls the evaluator.
- **Note target `.note(pitchClass, octave)`.**
  - A played note is correct if its pitch class equals the target pitch class, its octave equals the target octave when one is set, its cents error is inside `centsRange`, and its pitch is inside `context.instrument.range`.
  - The deciding note is the first correct note. If the time base is `.free` with `strict` true, the deciding note is the first note.
  - A correct deciding note: pass. The score is `pitchPoints` plus the speed curve of its `onsetMs`. The measurements are `M(0, true, its cents, nil, its onsetMs)`, then one extra-note measurement for each note before it.
  - A wrong deciding note (strict): fail, score 0, and `M(0, false, its cents, nil, its onsetMs)`.
  - No deciding note: fail, score 0, `M(0, false, nil, nil, nil)`, then one extra-note measurement for each played note.
  - The extra-note penalty does not apply to a note target.
- **Phrase target.**
  - The target times come from `RhythmGrid(timeBase: context.timeBase).targetTimesMs(phrase)`. The matcher runs with `matchWindowMs`.
  - For a matched note: the timing error is the onset minus the target time. The pitch is right if the played pitch equals the target pitch and the cents error is inside `centsRange`. With `pitchPoints` 0, the pitch is always right and earns nothing.
  - The note earns `pitchPoints` for a right pitch, plus the timing curve of the error with `timingFullMs`, `timingZeroMs`, and `timingPoints`.
  - The note is clean if the pitch is right and the absolute timing error is at most `timingWindowMs`.
  - A matched note gives `M(index, clean, its cents, timing error, nil)`. A target with no onset gives `M(index, false, nil, nil, nil)` and no points.
  - The score is the sum of the note points minus `extraPenalty` for each extra note, and at least 0.
  - The verdict is pass if the phrase has a note and the clean notes divided by the sum of targets and extras is at least `passPercent ÷ 100`. Otherwise it is fail.
  - The measurements list the targets in order, then the extras in onset order.

**Tests (`DetectorEvaluatorTests`).** `note(_ midi:, _ ms:, cents:)` builds a `PlayedNote` with no end. `metered` is `GradeContext(timeBase: .metered(tempo: 120, beatsPerBar: 4, beatUnit: 4), instrument: .guitar6, selfGrade: nil)`. `free` uses `.standard(.free)`. `phrase` has four quarter notes at beats 0, 1, 2, 3 with the pitches 60, 62, 64, 65. Its target times are 0, 500, 1000, 1500.

```swift
func testFirstCorrectNoteDecides() {
    let e = DetectorEvaluator(settings: .empty)
    let r = e.grade(.notes([note(56, 300, cents: 2), note(57, 1200, cents: -5)]), target: .note(pitchClass: 9, octave: nil), context: free)
    XCTAssertEqual(r.verdict, .pass)
    XCTAssertEqual(r.score ?? 0, 19.5, accuracy: 1e-9)                    // 10 + 10 x 3800 / 4000
    XCTAssertEqual(r.measurements, [M(targetIndex: 0, correct: true, centsError: -5, timingErrorMs: nil, responseTimeMs: 1200),
                                    M(targetIndex: nil, correct: false, centsError: 2, timingErrorMs: nil, responseTimeMs: 300)])
}
func testStrictMakesTheFirstNoteDecide() {
    let strict = GradeContext(timeBase: .free(timeoutSeconds: 5, pauseSeconds: 0.5, strict: true), instrument: .guitar6, selfGrade: nil)
    let r = DetectorEvaluator(settings: .empty).grade(.notes([note(56, 300, cents: 2), note(57, 1200, cents: -5)]),
                                                      target: .note(pitchClass: 9, octave: nil), context: strict)
    XCTAssertEqual(r.verdict, .fail); XCTAssertEqual(r.score, 0)
    XCTAssertEqual(r.measurements, [M(targetIndex: 0, correct: false, centsError: 2, timingErrorMs: nil, responseTimeMs: 300)])
}
func testNoteRules() {
    let e = DetectorEvaluator(settings: .empty); let a = Target.note(pitchClass: 9, octave: nil)
    XCTAssertEqual(e.grade(.notes([note(57, 100, cents: 30)]), target: a, context: free).verdict, .fail)     // outside 25 cents
    XCTAssertEqual(e.grade(.notes([note(57, 100, cents: 0)]), target: .note(pitchClass: 9, octave: 4), context: free).verdict, .fail)
    XCTAssertEqual(e.grade(.notes([note(69, 100, cents: 0)]), target: .note(pitchClass: 9, octave: 4), context: free).verdict, .pass)
    XCTAssertEqual(e.grade(.notes([note(33, 100, cents: 0)]), target: a, context: free).verdict, .fail)      // A1 is below the guitar
    let none = e.grade(.notes([]), target: a, context: free)
    XCTAssertEqual(none.verdict, .fail)
    XCTAssertEqual(none.measurements, [M(targetIndex: 0, correct: false, centsError: nil, timingErrorMs: nil, responseTimeMs: nil)])
    XCTAssertEqual(e.grade(.none, target: a, context: free), .ungraded)
    XCTAssertEqual(e.grade(.notes([note(57, 0, cents: 0)]), target: .interval(semitones: 4, ascending: true), context: free), .ungraded)
}
func testPhraseScoreAndPassRule() {
    let e = DetectorEvaluator(settings: .empty)
    let played = [note(60, 10, cents: 3), note(62, 520, cents: -30), note(64, 1085, cents: 0), note(70, 1300, cents: 0)]
    let r = e.grade(.notes(played), target: .phrase(phrase), context: metered)
    XCTAssertEqual(r.score ?? 0, 43, accuracy: 1e-9)                      // 20 + 10 + 15 + 0 - 2
    XCTAssertEqual(r.verdict, .fail)                                      // 1 clean of 4 targets + 1 extra
    XCTAssertEqual(r.measurements, [
        M(targetIndex: 0, correct: true, centsError: 3, timingErrorMs: 10, responseTimeMs: nil),
        M(targetIndex: 1, correct: false, centsError: -30, timingErrorMs: 20, responseTimeMs: nil),
        M(targetIndex: 2, correct: false, centsError: 0, timingErrorMs: 85, responseTimeMs: nil),
        M(targetIndex: 3, correct: false, centsError: nil, timingErrorMs: nil, responseTimeMs: nil),
        M(targetIndex: nil, correct: false, centsError: 0, timingErrorMs: nil, responseTimeMs: 1300)])
}
func testCleanPhrasePasses() {
    let played = [note(60, 0, cents: 0), note(62, 500, cents: 0), note(64, 1000, cents: 0), note(65, 1500, cents: 0)]
    let r = DetectorEvaluator(settings: .empty).grade(.notes(played), target: .phrase(phrase), context: metered)
    XCTAssertEqual(r.verdict, .pass); XCTAssertEqual(r.score, 80)
}
func testAnEarlyOnsetMatchesTheFirstNote() {                              // Review Focus 1
    let one = Phrase(notes: [PhraseNote(pitch: Pitch(midi: 60), startBeat: 0, lengthBeats: 1, position: nil, pinned: false)])
    let r = DetectorEvaluator(settings: .empty).grade(.notes([note(60, -30, cents: 0)]), target: .phrase(one), context: metered)
    XCTAssertEqual(r.measurements[0].timingErrorMs, -30)
    XCTAssertEqual(r.verdict, .pass)
}
func testPitchPartOffGradesRhythmOnly() {
    let e = DetectorEvaluator(settings: Settings(values: ["pitchPoints": .number(0)]))
    let played = [note(40, 0, cents: 40), note(41, 500, cents: 40), note(42, 1000, cents: 40), note(43, 1500, cents: 40)]
    let r = e.grade(.notes(played), target: .phrase(phrase), context: metered)
    XCTAssertEqual(r.verdict, .pass); XCTAssertEqual(r.score, 40)
}
func testSwingMovesTheTargets() {
    let options = Settings(values: ["swingPercent": .number(66)])
    let swung = GradeContext(timeBase: .metered(tempo: 120, beatsPerBar: 4, beatUnit: 4, options: options), instrument: .guitar6, selfGrade: nil)
    let pair = Phrase(notes: [PhraseNote(pitch: Pitch(midi: 60), startBeat: 0, lengthBeats: 0.5, position: nil, pinned: false),
                              PhraseNote(pitch: Pitch(midi: 62), startBeat: 0.5, lengthBeats: 0.5, position: nil, pinned: false)])
    let r = DetectorEvaluator(settings: .empty).grade(.notes([note(60, 0, cents: 0), note(62, 330, cents: 0)]), target: .phrase(pair), context: swung)
    XCTAssertEqual(r.measurements[1].timingErrorMs ?? 99, 0, accuracy: 1e-6)
}
func testDescriptorsObeyTheRules() {
    XCTAssertEqual(DetectorEvaluator.descriptors.count, 12)
    for d in DetectorEvaluator.descriptors { XCTAssertEqual(d.problems(), [], d.key); XCTAssertNil(d.basic, d.key) }
}
```

---

### Task 7: Transport

**Files:**
- Create: `Packages/PracticeEngine/Sources/PracticeEngine/Transport.swift`, `Tests/PracticeEngineTests/TransportTests.swift`

**Interfaces — Consumes:** `TimeBase.options`, `meteredOptions` (Task 1), `RunSettings` (Task 2), `RhythmGrid.lengthBeats` (Task 3).

**Interfaces — Produces:**

```swift
public enum CueKind: String, Sendable { case accent, normal }
public struct Cue: Equatable, Sendable {
    public let timeMs: Double
    public let kind: CueKind
    public init(timeMs: Double, kind: CueKind)
}
public enum Transport {
    public static func barSeconds(_ timeBase: TimeBase) -> Double
    public static func countInSeconds(_ timeBase: TimeBase) -> Double
    public static func restSeconds(_ timeBase: TimeBase, poolCount: Int) -> Double
    public static func listenSeconds(target: Target, timeBase: TimeBase, prompt: any Prompt) -> Double
    public static func promptSeconds(target: Target, timeBase: TimeBase, prompt: any Prompt, settings: RunSettings) -> Double
    public static func countInCues(_ timeBase: TimeBase) -> [Cue]
    public static func attemptCues(seconds: Double, timeBase: TimeBase, clip: ClipTarget?) -> [Cue]
}
```

A prompt setting is read by its key from `type(of: prompt).descriptors`. A prompt that has no descriptor with that key does not have the setting.

**Rules.**

- `barSeconds`. Metered: `beatsPerBar × 60 ÷ tempo`. A tempo of 0 or less gives 0. Every other time base gives 0.
- `countInSeconds`. Metered: `countInBars × barSeconds`. Clip: `countInSeconds`. Free: 0.
- `restSeconds`. Metered: `restBeats × 60 ÷ tempo`. A `restBeats` of -1 gives one bar when `poolCount` is more than 1, and 0 otherwise. Free: `pauseSeconds`. Clip: 0.
- `listenSeconds`.
  - Free: `timeoutSeconds`, and at least 0.
  - Clip: for a clip target, `(end − start) ÷ speed`. A speed of 0 or less gives 0. Every other target gives 0.
  - Metered: a number of bars times `barSeconds`. A phrase needs `lengthBeats ÷ beatsPerBar` bars, rounded up, and at least 1. A chord target with a prompt that has `barsPerChord` needs that number. Every other target needs 1 bar.
- `promptSeconds`.
  - A prompt with `disclosure` equal to `heard` or `both`, on a phrase target: `maxPlays × listenSeconds`, plus one bar.
  - A prompt with `referenceTone` true: `settings.referenceToneSeconds`.
  - A chord target on a `Free` time base with a prompt that has `audible` true: `settings.chordPromptSeconds`.
  - Every other case: 0.
- **Click kind.** For beat `b` of a bar, counted from 0: with an empty `clickPattern`, beat 0 is an accent and each other beat is normal. Otherwise the character at `b mod length` decides: `A` is an accent, `x` is normal, and each other character gives no cue.
- A metered time base with a tempo of 0 or less gives no cue in both functions.
- `countInCues`. Metered: one cue per beat of the count-in bars at `beat × 60000 ÷ tempo`, with the click kind. Every other time base: none.
- `attemptCues`.
  - Metered: one cue per whole beat that starts before `seconds`. A beat is in bar `beat ÷ beatsPerBar + 1`, with whole-number division. With `gapStartBar` more than 0, the bars from `gapStartBar` up to but not including `gapStartBar + gapBars` have no cue. The click is not swung and has no timing offset.
  - Clip with a BPM and a clip target: the beats of the media are at `beatOffsetSeconds + k × 60 ÷ bpm` for each whole number `k`. For each beat time `t` with `start ≤ t < end`, one normal cue at `(t − start) ÷ speed × 1000`.
  - Every other case: none.

**Tests (`TransportTests`).** `m120` is `.metered(tempo: 120, beatsPerBar: 4, beatUnit: 4)`. `m120(_ options:)` adds options. `phrase(beats:)` is one note at beat 0 with that length. Compare times with an accuracy of 1e-6.

```swift
func testBarsCountInAndRest() {
    XCTAssertEqual(Transport.barSeconds(m120), 2)
    XCTAssertEqual(Transport.countInSeconds(m120), 2)
    XCTAssertEqual(Transport.countInSeconds(m120(["countInBars": .number(2)])), 4)
    XCTAssertEqual(Transport.countInSeconds(.standard(.clip)), 2)
    XCTAssertEqual(Transport.countInSeconds(.standard(.free)), 0)
    XCTAssertEqual(Transport.restSeconds(m120, poolCount: 3), 2)
    XCTAssertEqual(Transport.restSeconds(m120, poolCount: 1), 0)
    XCTAssertEqual(Transport.restSeconds(m120(["restBeats": .number(2)]), poolCount: 1), 1)
    XCTAssertEqual(Transport.restSeconds(.standard(.free), poolCount: 1), 0.5)
    XCTAssertEqual(Transport.restSeconds(.standard(.clip), poolCount: 5), 0)
}
func testZeroTempoGivesZeroSeconds() {                                    // Review Focus 2
    let zero = TimeBase.metered(tempo: 0, beatsPerBar: 4, beatUnit: 4)
    XCTAssertEqual(Transport.barSeconds(zero), 0)
    XCTAssertEqual(Transport.countInSeconds(zero), 0)
    XCTAssertEqual(Transport.restSeconds(zero, poolCount: 2), 0)
    XCTAssertEqual(Transport.attemptCues(seconds: 4, timeBase: zero, clip: nil), [])
    let clip = ClipTarget(media: MediaRef(id: UUID(), source: .localFile, displayName: "a", durationSeconds: 30, youTubeID: nil), start: 10, end: 20)
    XCTAssertEqual(Transport.listenSeconds(target: .clip(clip), timeBase: .clip(speed: 0, bpm: nil, beatOffsetSeconds: 0, countInSeconds: 2),
                                           prompt: ClipPrompt(settings: .empty)), 0)
    XCTAssertEqual(Transport.listenSeconds(target: .note(pitchClass: 0, octave: nil),
                                           timeBase: .free(timeoutSeconds: -3, pauseSeconds: 0.5, strict: false),
                                           prompt: NoteNamePrompt(settings: .empty)), 0)
}
func testListenSeconds() {
    let shown = NotationPrompt(settings: .empty)
    XCTAssertEqual(Transport.listenSeconds(target: .phrase(phrase(beats: 6)), timeBase: m120, prompt: shown), 4)
    XCTAssertEqual(Transport.listenSeconds(target: .phrase(phrase(beats: 4)), timeBase: m120, prompt: shown), 2)
    XCTAssertEqual(Transport.listenSeconds(target: .note(pitchClass: 0, octave: nil), timeBase: m120, prompt: NoteNamePrompt(settings: .empty)), 2)
    let chord = Target.chord(Chord(root: 0, quality: BuiltInCatalogs.chordQualities.row(id: "maj")!, inversion: 0))
    XCTAssertEqual(Transport.listenSeconds(target: chord, timeBase: m120, prompt: ChordPrompt(settings: .empty)), 4)
    XCTAssertEqual(Transport.listenSeconds(target: .note(pitchClass: 0, octave: nil), timeBase: .standard(.free), prompt: NoteNamePrompt(settings: .empty)), 5)
    let clip = ClipTarget(media: MediaRef(id: UUID(), source: .localFile, displayName: "a", durationSeconds: 30, youTubeID: nil), start: 10, end: 20)
    XCTAssertEqual(Transport.listenSeconds(target: .clip(clip), timeBase: .clip(speed: 0.5, bpm: nil, beatOffsetSeconds: 0, countInSeconds: 2),
                                           prompt: ClipPrompt(settings: .empty)), 20)
}
func testPromptSeconds() {
    let s = RunSettings.standard
    let heard = NotationPrompt(settings: Settings(values: ["disclosure": .text("heard")]))
    XCTAssertEqual(Transport.promptSeconds(target: .phrase(phrase(beats: 6)), timeBase: m120, prompt: heard, settings: s), 10)   // 2 x 4 + 2
    XCTAssertEqual(Transport.promptSeconds(target: .phrase(phrase(beats: 6)), timeBase: m120, prompt: NotationPrompt(settings: .empty), settings: s), 0)
    XCTAssertEqual(Transport.promptSeconds(target: .interval(semitones: 4, ascending: true), timeBase: .standard(.free),
                                           prompt: IntervalPrompt(settings: .empty), settings: s), 1)
    let chord = Target.chord(Chord(root: 0, quality: BuiltInCatalogs.chordQualities.row(id: "maj")!, inversion: 0))
    let audible = ChordPrompt(settings: Settings(values: ["audible": .bool(true)]))
    XCTAssertEqual(Transport.promptSeconds(target: chord, timeBase: .standard(.free), prompt: audible, settings: s), 2)
    XCTAssertEqual(Transport.promptSeconds(target: chord, timeBase: m120, prompt: audible, settings: s), 0)
}
func testCues() {
    XCTAssertEqual(Transport.countInCues(m120), [Cue(timeMs: 0, kind: .accent), Cue(timeMs: 500, kind: .normal),
                                                 Cue(timeMs: 1000, kind: .normal), Cue(timeMs: 1500, kind: .normal)])
    let backbeat = Transport.attemptCues(seconds: 4, timeBase: m120(["clickPattern": .text("-x-x")]), clip: nil)
    XCTAssertEqual(backbeat.map { $0.timeMs }, [500, 1500, 2500, 3500])
    XCTAssertTrue(backbeat.allSatisfy { $0.kind == .normal })
    let gap = Transport.attemptCues(seconds: 6, timeBase: m120(["gapStartBar": .number(2), "gapBars": .number(1)]), clip: nil)
    XCTAssertEqual(gap.map { $0.timeMs }, [0, 500, 1000, 1500, 4000, 4500, 5000, 5500])
    XCTAssertEqual(gap[4].kind, .accent)
    XCTAssertEqual(Transport.attemptCues(seconds: 5, timeBase: .standard(.free), clip: nil), [])
}
func testClipCues() {
    let clip = ClipTarget(media: MediaRef(id: UUID(), source: .localFile, displayName: "a", durationSeconds: 30, youTubeID: nil), start: 10, end: 12)
    let cues = Transport.attemptCues(seconds: 4, timeBase: .clip(speed: 0.5, bpm: 120, beatOffsetSeconds: 0.25, countInSeconds: 2), clip: clip)
    XCTAssertEqual(cues.count, 4)
    for (cue, expected) in zip(cues, [500.0, 1500, 2500, 3500]) { XCTAssertEqual(cue.timeMs, expected, accuracy: 1e-6) }
}
```

---

### Task 8: Presets and the engine registry

**Files:**
- Create: `Packages/PracticeEngine/Sources/PracticeEngine/Presets.swift`, `Tests/PracticeEngineTests/PresetsTests.swift`

**Interfaces — Consumes:** `ChoiceEvaluator`, `ImprovEvaluator` (Task 5), `DetectorEvaluator` (Task 6), `PartRegistry.standard`, `MotifValidator`.

**Interfaces — Produces:**

```swift
public extension PartRegistry {
    static var engine: PartRegistry            // .standard, then detector, choice, improv on the evaluator axis
}
public struct Preset: Equatable, Sendable, Identifiable {
    public let id: String
    public let name: String
    public let timeBases: [TimeBaseKind]       // the first one is the default
    public let prompt: PartBox
    public let response: PartBox
    public let evaluator: PartBox
    public init(id: String, name: String, timeBases: [TimeBaseKind], prompt: PartBox, response: PartBox, evaluator: PartBox)
    public static let all: [Preset]
    public func makeMotif(id: UUID, pool: Pool, registry: PartRegistry) throws -> Motif
}
```

`makeMotif` gives the motif the preset name, content version 1, `TimeBase.standard` of the first time base, `FixedTempo`, `LapCount`, and `RandomSelector`, each with empty settings.

**The presets, in this order.** A box with no settings uses `.empty`.

| id | Name | Time bases | Prompt | Response | Evaluator |
|---|---|---|---|---|---|
| `noteQuiz` | Note quiz | free, metered | `noteName` | `mic` | `detector` |
| `intervalQuiz` | Interval quiz | free, metered | `interval` | `mic` | `detector` |
| `phrase` | Phrase | metered | `notation` | `mic` | `detector` |
| `rhythm` | Rhythm | metered | `notation` | `mic` | `detector` with `pitchPoints` 0 |
| `technique` | Technique drill | metered | `notation` | `mic` | `self` |
| `chordChanges` | Chord changes | metered | `chord` | `mic` | `self` |
| `improvisation` | Improvisation | metered | `chord` | `mic` | `improv` |
| `earQuiz` | Ear quiz | free | `chord` with `audible` true | `tap` | `choice` |
| `mediaLoop` | Media loop | clip | `clip` | `noResponse` | `noEvaluator` |

**Tests (`PresetsTests`).** `samplePool(_ id:)` returns a pool that fits the preset: three note targets for `noteQuiz`, two interval targets for `intervalQuiz`, one phrase with the pitch 60 for `phrase`, `rhythm`, and `technique`, the chords C major and C minor for `chordChanges`, `improvisation`, and `earQuiz`, and one local clip target from 10 to 20 for `mediaLoop`. Each has no transposition and no inversions.

```swift
func testEngineRegistry() {
    XCTAssertEqual(PartRegistry.engine.kinds(on: .evaluator), ["noEvaluator", "self", "detector", "choice", "improv"])
    XCTAssertEqual(PartRegistry.engine.kinds(on: .prompt), PartRegistry.standard.kinds(on: .prompt))
}
func testEveryPresetBuildsAValidMotif() throws {
    XCTAssertEqual(Preset.all.map { $0.id }, ["noteQuiz", "intervalQuiz", "phrase", "rhythm", "technique",
                                              "chordChanges", "improvisation", "earQuiz", "mediaLoop"])
    for preset in Preset.all {
        let motif = try preset.makeMotif(id: UUID(), pool: samplePool(preset.id), registry: .engine)
        XCTAssertEqual(MotifValidator.validate(motif, instrument: .guitar6, media: []), [], preset.id)
        XCTAssertEqual(motif.timeBase.kind, preset.timeBases[0], preset.id)
        XCTAssertEqual(motif.name, preset.name)
        XCTAssertEqual(motif.contentVersion, 1)
    }
}
func testRhythmPresetTurnsThePitchPartOff() throws {
    let rhythm = Preset.all.first { $0.id == "rhythm" }!
    XCTAssertEqual(rhythm.evaluator.settings.number("pitchPoints", DetectorEvaluator.descriptors), 0)
}
```

The implementer traces `testEveryPresetBuildsAValidMotif` against the real `MotifValidator` for all nine presets. If a preset gives an issue, the implementer stops and reports the preset and the issue. The implementer does not change the validator.

---

### Task 9: Runner, core flow

**Files:**
- Create: `Packages/PracticeEngine/Sources/PracticeEngine/RunTypes.swift`, `RoutineRunner.swift`, `Tests/PracticeEngineTests/RunnerCoreTests.swift`
- Modify: `Tests/PracticeEngineTests/EngineTestSupport.swift`

**Interfaces — Consumes:** `Routine.effectiveMotif`, `Pool.expanded`, the part protocols, `Transport` (Task 7), `Preset`, `PartRegistry.engine` (Task 8), `RunClock`, `AudioRoute`, `MediaLibrary`, `RunSettings` (Task 2).

**Interfaces — Produces:**

```swift
// RunTypes.swift
public enum PassKind: String, Codable, Sendable { case normal, audible, silent }
public struct AttemptPlan: Equatable, Sendable {
    public let slotIndex: Int
    public let motifID: UUID
    public let contentVersion: Int
    public let routineLap: Int                 // from 1
    public let motifLap: Int                   // from 1, inside one visit of the slot
    public let itemID: String
    public let target: Target                  // what the prompt presents
    public let gradedTarget: Target            // what the evaluator receives
    public let referencePitch: Pitch?          // the root of an interval
    public let value: Double                   // the tempo, the speed, or the timeout of this attempt
    public let base: Double                    // the base value of the motif
    public let passKind: PassKind
    public let micOpen: Bool
    public let isExtra: Bool
    public let promptSeconds: Double
    public let listenSeconds: Double
    public let acceptedLabels: [String]
    public let buttons: [String]
    public init(...)                           // all stored properties in this order
}
public enum Segment: Equatable, Sendable {
    case countIn(seconds: Double), attempt(AttemptPlan), rest(seconds: Double), skipped(slotIndex: Int), finished
}
public struct AttemptEvent: Equatable, Sendable {
    public let plan: AttemptPlan
    public let result: AttemptResult
    public let counted: Bool                   // the attempt counts for the streak
    public let micClosedByRule: Bool
    public let gapDriftBpm: Double?
    public init(plan: AttemptPlan, result: AttemptResult, counted: Bool, micClosedByRule: Bool, gapDriftBpm: Double?)
}
public struct LapEvent: Equatable, Sendable {
    public let slotIndex: Int
    public let routineLap: Int
    public let motifLap: Int
    public let attempts: Int
    public let highestClean: Double?
    public let succeeded: Bool
    public let isExtra: Bool
    public init(...)
}
public struct SkipEvent: Equatable, Sendable {
    public let slotIndex: Int
    public let routineLap: Int
    public let motifID: UUID
    public init(...)
}
public enum RunStatus: String, Sendable { case ready, running, paused, finished, quit }
public enum RunnerError: Error, Equatable { case invalidRoutine }

// RoutineRunner.swift
public final class RoutineRunner {
    public init(routine: Routine, library: MotifLibrary, registry: PartRegistry, settings: RunSettings,
                clock: any RunClock, route: any AudioRoute, media: any MediaLibrary,
                stats: (any ItemStats)?, random: any RandomSource) throws
    public private(set) var status: RunStatus
    public private(set) var attempts: [AttemptEvent]
    public private(set) var laps: [LapEvent]
    public private(set) var skips: [SkipEvent]
    public func next() -> Segment
    public func finishAttempt(_ performance: Performance, responseTimeMs: Double?)
    public func more()
}
```

**Rules.**

- `init` throws `RunnerError.invalidRoutine` if `routine.laps` is outside 1...`Routine.maximumLaps` or the routine has no slot. It resolves the effective motif of every slot and passes on an error from `effectiveMotif`. It expands each pool once with the instrument of the routine. The status is `ready`.
- **Per slot, for the whole run:** the motif, the expanded items, and the `SelectorState`, which starts at `.start`. The selector state continues across routine laps.
- **Per visit of a slot:** a `ProgressionState` from `begin(base: motif.timeBase.baseValue, holdAtEnd: motif.endCondition.isTimeBased)`, a `MotifProgress` that starts at `.start`, the motif lap number that starts at 1, the number of attempts in the current motif lap, the clock time of the first attempt, a count-in flag that starts true, and a rest flag that starts false. A ramp restarts on every visit.
- **`next()`.** If the status is `finished` or `quit`, return `.finished`. If an attempt is in progress, return it again. Otherwise set the status to `running` and repeat these steps until one returns:
  1. Set `progress.elapsedSeconds` to the clock time minus the time of the first attempt of this visit. It is 0 before the first attempt.
  2. If `endCondition.isComplete(progress)`, leave the slot. The next slot follows. After the last slot, the next routine lap starts at slot 0. After the last routine lap, set the status to `finished` and return `.finished`.
  3. Ask `progression.next`. For `.lapComplete`: if the lap had no attempt, leave the slot as in step 2. Otherwise append a `LapEvent`, add 1 to `progress.lapsCompleted`, add 1 to the motif lap number, and begin a new `ProgressionState`. If the lap had more than one attempt, set the count-in flag and clear the rest flag. Then go to step 1.
  4. For `.attempt(value)`: if the count-in flag is set, clear both flags. If `Transport.countInSeconds(motif.timeBase)` is more than 0, return `.countIn` with it.
  5. If the rest flag is set, clear it. If `Transport.restSeconds(motif.timeBase, poolCount: items.count)` is more than 0, return `.rest` with it.
  6. Build the plan, store it as the attempt in progress, store the clock time if this is the first attempt of the visit, and return `.attempt`.
- **The plan in this task.** The selector picks the item. Task 10 defines what happens when the selector returns nil. The time base of the attempt is `motif.timeBase.withBaseValue(value)`. `promptSeconds` and `listenSeconds` come from `Transport` with that time base. `isExtra` is `endCondition.isComplete` of the progress with both extra amounts set to 0. `gradedTarget` equals `target`. `referencePitch` is nil. `passKind` is `normal`. `micOpen` says whether the response provides `.notesPerformance`. `acceptedLabels` and `buttons` are empty. Task 10 replaces these six defaults.
- The `LapEvent` of a lap is extra if `endCondition.isComplete` of the progress with both extra amounts set to 0 was true before the lap was counted.
- **`finishAttempt`.** With no attempt in progress, do nothing. Otherwise grade with `GradeContext(timeBase: attempt time base, instrument: routine.instrument, selfGrade: nil, responseTimeMs: responseTimeMs)` and `plan.gradedTarget`. Call `progression.record`. Add 1 to the attempts of the motif lap. Append an `AttemptEvent` with no gap drift. Set the rest flag. Clear the attempt in progress.
- `counted`: with an open mic, the performance is `.notes` with at least one note. With a response that provides `.choicePerformance`, the performance is `.choice`. In every other case, true.
- **`more()`.** With the status `running` and a slot in a visit: add `settings.moreSeconds` to `progress.extraSeconds` if the end condition is time based. Otherwise add `settings.moreLaps` to `progress.extraLaps`. In every other state, do nothing.

**`EngineTestSupport.swift` gains `Make`.**

```swift
enum Make {
    static func motif(_ presetID: String, pool: Pool, timeBase: TimeBase? = nil, laps: Int = 1) -> Motif
    //  the preset motif from PartRegistry.engine. timeBase replaces the default. The end condition is LapCount with that number.
    static func runner(_ motifs: [Motif], laps: Int = 1, headphones: Bool = false, random: [Double] = [0],
                       clock: ManualClock = ManualClock(), missing: Set<UUID> = [], stats: (any ItemStats)? = nil) -> RoutineRunner
    //  one slot per motif with no override, .guitar6, RunSettings.standard, FixedRoute, FakeMedia, ScriptRandom
    static func played(_ midi: Int, at ms: Double) -> Performance          // one note with 0 cents
    static func notes(_ pitchClasses: [Int]) -> Pool                       // note targets with no octave
    static func onePhrase(_ midi: Int = 60) -> Pool                        // one phrase: one note at beat 0, length 1
    static func ordered(_ m: Motif) -> Motif                               // the same motif with an OrderedSelector
}
```

A motif is a struct with `var` parts, so a test changes a part after `Make.motif`.

**Tests (`RunnerCoreTests`).** `m120` is `.metered(tempo: 120, beatsPerBar: 4, beatUnit: 4)`. `segments(_ r:, answer:)` calls `next()` until `.finished`, calls `finishAttempt(answer, responseTimeMs: nil)` after each attempt, and returns the list of segments with a short name for each: `countIn 2.0`, `attempt`, `rest 0.5`, `skipped 0`, `finished`.

```swift
func testFreeNoteQuizThreeLaps() {
    let r = Make.runner([Make.motif("noteQuiz", pool: Make.notes([0]), laps: 3)])
    XCTAssertEqual(r.status, .ready)
    guard case .attempt(let first) = r.next() else { return XCTFail() }
    XCTAssertEqual(first.value, 5); XCTAssertEqual(first.base, 5); XCTAssertEqual(first.listenSeconds, 5)
    XCTAssertEqual(first.promptSeconds, 0); XCTAssertEqual(first.routineLap, 1); XCTAssertEqual(first.motifLap, 1)
    XCTAssertEqual(first.itemID, "0/0/0"); XCTAssertTrue(first.micOpen); XCTAssertFalse(first.isExtra)
    XCTAssertEqual(r.next(), .attempt(first))                             // the attempt in progress comes back
    r.finishAttempt(Make.played(48, at: 800), responseTimeMs: nil)
    XCTAssertEqual(segments(r, answer: Make.played(48, at: 800)), ["rest 0.5", "attempt", "rest 0.5", "attempt", "finished"])
    XCTAssertEqual(r.status, .finished)
    XCTAssertEqual(r.attempts.count, 3); XCTAssertEqual(r.laps.count, 3)
    XCTAssertEqual(r.attempts[0].result.verdict, .pass); XCTAssertEqual(r.attempts[0].result.score, 20)
    XCTAssertTrue(r.attempts.allSatisfy { $0.counted })
    XCTAssertEqual(r.laps[2].motifLap, 3); XCTAssertEqual(r.laps[2].attempts, 1)
}
func testMeteredCountInAndRoutineLaps() {
    let r = Make.runner([Make.motif("phrase", pool: Make.onePhrase(), timeBase: m120, laps: 2)], laps: 2)
    XCTAssertEqual(segments(r, answer: Make.played(60, at: 0)),
                   ["countIn 2.0", "attempt", "attempt", "countIn 2.0", "attempt", "attempt", "finished"])
    XCTAssertEqual(r.attempts.map { $0.plan.routineLap }, [1, 1, 2, 2])
    XCTAssertEqual(r.attempts.map { $0.plan.motifLap }, [1, 2, 1, 2])
    XCTAssertEqual(r.attempts[0].plan.listenSeconds, 2)
}
func testCountInBetweenMotifs() {
    let r = Make.runner([Make.motif("noteQuiz", pool: Make.notes([0])), Make.motif("phrase", pool: Make.onePhrase(), timeBase: m120)])
    XCTAssertEqual(segments(r, answer: Make.played(60, at: 0)), ["attempt", "countIn 2.0", "attempt", "finished"])
    XCTAssertEqual(r.attempts.map { $0.plan.slotIndex }, [0, 1])
}
func testDurationEndsAfterTheAttemptInProgress() {
    var m = Make.motif("noteQuiz", pool: Make.notes([0]))
    m.endCondition = PracticeModel.Duration(settings: Settings(values: ["seconds": .number(20)]))
    let clock = ManualClock(); let r = Make.runner([m], clock: clock)
    var count = 0
    loop: while true {
        switch r.next() {
        case .attempt: clock.advance(5); r.finishAttempt(Make.played(48, at: 0), responseTimeMs: nil); count += 1
        case .rest(let s): clock.advance(s)
        case .finished: break loop
        default: XCTFail()
        }
    }
    XCTAssertEqual(count, 4)                                              // the attempts start at 0, 5.5, 11, and 16.5 seconds
}
func testMoreAddsLapsAndMarksThemExtra() {
    let r = Make.runner([Make.motif("noteQuiz", pool: Make.notes([0]))])
    r.more()                                                              // no motif is active yet
    _ = r.next(); r.more()
    r.finishAttempt(Make.played(48, at: 0), responseTimeMs: nil)
    XCTAssertEqual(segments(r, answer: Make.played(48, at: 0)), ["rest 0.5", "attempt", "rest 0.5", "attempt", "finished"])
    XCTAssertEqual(r.attempts.map { $0.plan.isExtra }, [false, true, true])
    XCTAssertEqual(r.laps.map { $0.isExtra }, [false, true, true])
}
func testOrderedSelectorContinuesAcrossRoutineLaps() {
    let r = Make.runner([Make.ordered(Make.motif("noteQuiz", pool: Make.notes([0, 2, 4]), laps: 2))], laps: 2)
    _ = segments(r, answer: Make.played(48, at: 0))
    XCTAssertEqual(r.attempts.map { $0.plan.itemID }, ["0/0/0", "1/0/0", "2/0/0", "0/0/0"])
}
func testFinishAttemptWithNoAttemptIsIgnored() {                          // Review Focus 4
    let r = Make.runner([Make.motif("noteQuiz", pool: Make.notes([0]))])
    r.finishAttempt(Make.played(48, at: 0), responseTimeMs: nil)
    XCTAssertEqual(r.attempts.count, 0)
    _ = r.next()
    r.finishAttempt(Make.played(48, at: 0), responseTimeMs: nil)
    r.finishAttempt(Make.played(48, at: 0), responseTimeMs: nil)
    XCTAssertEqual(r.attempts.count, 1)
}
func testInvalidRoutines() {
    let m = Make.motif("noteQuiz", pool: Make.notes([0]))
    let library = MotifLibrary(motifs: [m.id: m])
    func make(_ laps: Int, _ slots: [Slot]) throws -> RoutineRunner {
        try RoutineRunner(routine: Routine(id: UUID(), name: "r", instrument: .guitar6, laps: laps, slots: slots),
                          library: library, registry: .engine, settings: .standard, clock: ManualClock(),
                          route: FixedRoute(headphones: false), media: FakeMedia(missing: []), stats: nil, random: ScriptRandom([0]))
    }
    let slot = Slot(id: UUID(), motifID: m.id, baseValue: nil, progression: nil, endCondition: nil)
    XCTAssertThrowsError(try make(0, [slot])) { XCTAssertEqual($0 as? RunnerError, .invalidRoutine) }
    XCTAssertThrowsError(try make(1, [])) { XCTAssertEqual($0 as? RunnerError, .invalidRoutine) }
    let orphan = Slot(id: UUID(), motifID: UUID(), baseValue: nil, progression: nil, endCondition: nil)
    XCTAssertThrowsError(try make(1, [orphan]))
}
```

---

### Task 10: Runner, the plan of an attempt

**Files:**
- Modify: `Packages/PracticeEngine/Sources/PracticeEngine/RoutineRunner.swift`
- Create: `Packages/PracticeEngine/Tests/PracticeEngineTests/RunnerPlanTests.swift`

**Interfaces — Consumes:** Task 9, `ChoiceEvaluator.acceptedLabels`, `TapQuiz.buttons` (Task 5).

**Interfaces — Produces:**

```swift
public func slotsNeedingHeadphones() -> [Int]      // on RoutineRunner
```

**Rules.** These replace the six plan defaults of Task 9. The random source is used in this order for one plan: the selector, the root of an interval, the buttons.

- **Missing media.** On the first step of a visit, if the pool has a clip target whose `MediaRef` gives nil from `media.resolve`, append a `SkipEvent`, leave the slot, and return `.skipped(slotIndex:)`.
- **Empty pool.** If the selector returns nil, append a `SkipEvent`, leave the slot, and return `.skipped(slotIndex:)`.
- **Pass kind.** A prompt that has the settings `audiblePasses` and `silentPasses` alternates. With `a` audible and `s` silent passes and `a + s` more than 0, the pass at counter `c` is audible if `c mod (a + s)` is less than `a`, and silent otherwise. The counter belongs to the slot for the whole run and grows by 1 for each plan. Every other prompt gives `normal`.
- **App audio.** An attempt has app audio if its pass is audible, or if its pass is normal and either the prompt provides `.audibleDuringAnswer` or the metered option `audibleClick` is true.
- **Mic rule.** The motif needs the mic if its response provides `.notesPerformance`. `micOpen` is true if the motif needs the mic and either the route has headphones or the attempt has no app audio.
- **A closed mic.** If the motif needs the mic and `micOpen` is false, `finishAttempt` grades `.none` in place of the performance and sets `micClosedByRule`. The attempt counts.
- `slotsNeedingHeadphones` returns each slot index whose motif needs the mic and has app audio in at least one pass kind, when the route has no headphones. With headphones, it returns an empty list. The app asks the user once before the run.
- **Interval.** For `.interval(semitones, ascending)`, the answer is `semitones` above the root, or below it if `ascending` is false. The valid roots are the MIDI numbers in the range of the instrument whose answer is also in the range, in ascending order. With no valid root, the plan keeps the defaults. Otherwise the root is the entry at `min(Int(random.nextUnit() × count), count − 1)`. `referencePitch` is the root. `gradedTarget` is `.note` with the pitch class and the octave of the answer.
- **Tap answers.** If the response provides `.choicePerformance`: `acceptedLabels` is `ChoiceEvaluator.acceptedLabels(for: target, in: motif.pool.targets)`, and `buttons` is `TapQuiz.buttons` with the labels of the pool expansion and `target.answerLabel`.
- In `finishAttempt`, a `.choice` whose label is in `plan.acceptedLabels` becomes `.choice(plan.target.answerLabel)` before grading.

**Tests (`RunnerPlanTests`).** `clipPool(id:)` is one local clip target from 10 to 20 with that media id. `q` and `segments` are as before.

```swift
func testIntervalBecomesANoteWithAReferencePitch() {
    let pool = Pool(targets: [.interval(semitones: 4, ascending: true), .interval(semitones: 7, ascending: false)], transposition: [], inversions: false)
    let r = Make.runner([Make.ordered(Make.motif("intervalQuiz", pool: pool, laps: 2))], random: [0])
    guard case .attempt(let up) = r.next() else { return XCTFail() }
    XCTAssertEqual(up.target, .interval(semitones: 4, ascending: true))
    XCTAssertEqual(up.referencePitch, Pitch(midi: 40))                    // the lowest valid root on the guitar
    XCTAssertEqual(up.gradedTarget, .note(pitchClass: 8, octave: 2))      // MIDI 44
    XCTAssertEqual(up.promptSeconds, 1)
    r.finishAttempt(Make.played(44, at: 500), responseTimeMs: nil)
    XCTAssertEqual(r.attempts[0].result.verdict, .pass)
    _ = r.next()                                                          // the rest
    guard case .attempt(let down) = r.next() else { return XCTFail() }
    XCTAssertEqual(down.referencePitch, Pitch(midi: 47))
    XCTAssertEqual(down.gradedTarget, .note(pitchClass: 4, octave: 2))    // MIDI 40
}
func testClipPassesAlternateAndTheMicFollowsTheRoute() {
    func loop(headphones: Bool) -> RoutineRunner {
        var m = Make.motif("mediaLoop", pool: clipPool(id: UUID()), laps: 4)
        m.prompt = ClipPrompt(settings: Settings(values: ["audiblePasses": .number(1), "silentPasses": .number(1)]))
        m.response = MicResponse(settings: .empty)
        return Make.runner([m], headphones: headphones)
    }
    let speaker = loop(headphones: false)
    XCTAssertEqual(segments(speaker, answer: Make.played(60, at: 0)), ["countIn 2.0", "attempt", "attempt", "attempt", "attempt", "finished"])
    XCTAssertEqual(speaker.attempts.map { $0.plan.passKind }, [.audible, .silent, .audible, .silent])
    XCTAssertEqual(speaker.attempts.map { $0.plan.micOpen }, [false, true, false, true])
    XCTAssertEqual(speaker.attempts.map { $0.micClosedByRule }, [true, false, true, false])
    XCTAssertTrue(speaker.attempts.allSatisfy { $0.counted })
    XCTAssertEqual(speaker.attempts[0].plan.listenSeconds, 10)
    XCTAssertEqual(speaker.slotsNeedingHeadphones(), [0])
    let phones = loop(headphones: true)
    _ = segments(phones, answer: Make.played(60, at: 0))
    XCTAssertEqual(phones.attempts.map { $0.plan.micOpen }, [true, true, true, true])
    XCTAssertEqual(phones.slotsNeedingHeadphones(), [])
}
func testAnOpenMicWithNoOnsetDoesNotCount() {
    let r = Make.runner([Make.motif("noteQuiz", pool: Make.notes([0]))])
    _ = r.next(); r.finishAttempt(.notes([]), responseTimeMs: nil)
    XCTAssertFalse(r.attempts[0].counted)
}
func testAudibleClickClosesTheMicOnTheSpeaker() {
    let loud = TimeBase.metered(tempo: 120, beatsPerBar: 4, beatUnit: 4, options: Settings(values: ["audibleClick": .bool(true)]))
    let r = Make.runner([Make.motif("phrase", pool: Make.onePhrase(), timeBase: loud), Make.motif("noteQuiz", pool: Make.notes([0]))])
    XCTAssertEqual(r.slotsNeedingHeadphones(), [0])
    _ = r.next()
    guard case .attempt(let plan) = r.next() else { return XCTFail() }
    XCTAssertFalse(plan.micOpen)
    r.finishAttempt(Make.played(60, at: 0), responseTimeMs: nil)
    XCTAssertEqual(r.attempts[0].result, .ungraded)
    XCTAssertTrue(r.attempts[0].micClosedByRule)
}
func testMissingMediaSkipsTheMotif() {
    let gone = UUID()
    let r = Make.runner([Make.motif("mediaLoop", pool: clipPool(id: gone)), Make.motif("noteQuiz", pool: Make.notes([0]))], missing: [gone])
    XCTAssertEqual(segments(r, answer: Make.played(48, at: 0)), ["skipped 0", "attempt", "finished"])
    XCTAssertEqual(r.skips.count, 1); XCTAssertEqual(r.skips[0].slotIndex, 0)
    XCTAssertEqual(r.status, .finished)
}
func testAnEmptyPoolSkipsTheMotif() {                                     // Review Focus 3
    let empty = Pool(targets: [], transposition: [], inversions: false)
    let r = Make.runner([Make.motif("noteQuiz", pool: empty), Make.motif("noteQuiz", pool: Make.notes([0]))])
    XCTAssertEqual(segments(r, answer: Make.played(48, at: 0)), ["skipped 0", "attempt", "finished"])
}
func testEarQuizAcceptsEveryMatchingQuality() {
    let pool = Pool(targets: [.chord(Chord(root: 0, quality: q("6"), inversion: 0)), .chord(Chord(root: 9, quality: q("m7"), inversion: 0))],
                    transposition: [], inversions: false)
    let r = Make.runner([Make.ordered(Make.motif("earQuiz", pool: pool, laps: 2))])
    guard case .attempt(let plan) = r.next() else { return XCTFail() }
    XCTAssertEqual(plan.acceptedLabels, ["6", "m7"]); XCTAssertEqual(plan.buttons, ["6", "m7"])
    XCTAssertEqual(plan.promptSeconds, 2); XCTAssertFalse(plan.micOpen)
    r.finishAttempt(.choice("m7"), responseTimeMs: 500)
    XCTAssertEqual(r.attempts[0].result.verdict, .pass); XCTAssertEqual(r.attempts[0].result.score, 20)
    XCTAssertEqual(r.attempts[0].result.measurements[0].responseTimeMs, 500)
    _ = r.next(); _ = r.next()
    r.finishAttempt(.none, responseTimeMs: nil)                           // a timeout
    XCTAssertEqual(r.attempts[1].result.verdict, .fail); XCTAssertFalse(r.attempts[1].counted)
}
func testARampLapGetsACountIn() {
    var m = Make.motif("phrase", pool: Make.onePhrase(), timeBase: m120, laps: 2)
    m.progression = ScheduledRamp(settings: Settings(values: ["span": .number(8), "step": .number(4)]))
    let r = Make.runner([m])
    XCTAssertEqual(segments(r, answer: Make.played(60, at: 0)),
                   ["countIn 2.0", "attempt", "attempt", "attempt", "countIn 2.0", "attempt", "attempt", "attempt", "finished"])
    XCTAssertEqual(r.attempts.map { $0.plan.value }, [120, 124, 128, 120, 124, 128])
    XCTAssertEqual(r.attempts.map { $0.plan.base }, [120, 120, 120, 120, 120, 120])
    XCTAssertEqual(r.laps.map { $0.attempts }, [3, 3])
}
```

---

### Task 11: Runner, self-grade, pause, and quit

**Files:**
- Modify: `Packages/PracticeEngine/Sources/PracticeEngine/RoutineRunner.swift`
- Create: `Packages/PracticeEngine/Tests/PracticeEngineTests/RunnerControlTests.swift`

**Interfaces — Consumes:** Task 10, `Evaluator.usesSelfGrade` (Task 1).

**Interfaces — Produces:**

```swift
public private(set) var wasPaused: Bool            // on RoutineRunner
public func selfGrade(_ verdict: Verdict)
public func pause()
public func resume() -> Bool
public func quit()
```

**Rules for the self-grade (design, Self-grading).**

- The runner keeps a lap serial number. It grows by 1 at each `.lapComplete` and at each new visit of a slot.
- **An attempt of a motif whose evaluator has `usesSelfGrade`.** `finishAttempt` first finalizes a waiting attempt. Then it calls `progression.record(.ungraded, ...)`, so the attempt counts for the lap now. It stores the attempt as the waiting attempt with the lap serial number and no verdict. It appends no event yet.
- `selfGrade` sets the verdict of the waiting attempt. A second tap replaces the first. With no waiting attempt, it does nothing.
- **To finalize the waiting attempt:** grade it with `GradeContext.selfGrade` set to its verdict, and append the `AttemptEvent`. If the verdict is not nil, the lap serial number is unchanged, and `progression.next` on a copy of the state returns `.attempt` with the value of the waiting attempt, then call `progression.record` with the result on the real state and subtract 1 from `attemptsInLap` of that state. The subtraction removes the second count of one attempt.
- **The waiting attempt is finalized at these moments:** at the start of `finishAttempt` for the next attempt. At the start of the first `next()` call after a `.countIn` or a `.rest` was returned. In `pause()` and `quit()`. When `next()` returns `.finished`.
- The events stay in attempt order, because the waiting attempt is always finalized before a later attempt is stored.

**Rules for pause, resume, and quit (main spec, Streak, pause, and schedule).**

- `pause()`. With the status `running`: finalize a waiting attempt, set the status to `paused`, set `wasPaused`, and store the clock time. An attempt in progress is void. It gives no event, and the runner keeps its plan. `finishAttempt` during a pause does nothing.
- `resume()`. With the status `paused`: if the clock time minus the pause time is more than `settings.resumeLimitSeconds`, set the status to `quit` and return false. Otherwise add the pause length to the time of the first attempt of the visit, set the status to `running`, set the count-in flag, and return true. In every other state, return false.
- After a resume, `next()` returns the count-in. Then it returns the kept plan again, with no new pick from the selector. If no plan was kept, the normal steps continue.
- `next()` during a pause returns `.rest(seconds: 0)` and changes nothing.
- `quit()`. Finalize a waiting attempt and set the status to `quit`. `next()` then returns `.finished`.

**Tests (`RunnerControlTests`):**

```swift
func testSelfGradeArrivesOneAttemptLate() {
    var m = Make.motif("technique", pool: Make.onePhrase(), timeBase: m120)
    m.progression = CheckedRamp(settings: Settings(values: ["span": .number(4), "step": .number(4), "passesToAdvance": .number(1)]))
    let r = Make.runner([m])
    func play() -> AttemptPlan? {
        while true {
            switch r.next() {
            case .attempt(let p): r.finishAttempt(Make.played(60, at: 0), responseTimeMs: nil); return p
            case .finished: return nil
            default: continue
            }
        }
    }
    XCTAssertEqual(play()?.value, 120)
    XCTAssertEqual(r.attempts.count, 0)                                   // attempt 1 waits for a tap
    r.selfGrade(.pass)                                                    // grades attempt 1
    XCTAssertEqual(play()?.value, 120)                                    // the decision comes one attempt late
    r.selfGrade(.pass)                                                    // grades attempt 2, played at 120
    XCTAssertEqual(play()?.value, 124)
    r.selfGrade(.pass)                                                    // grades attempt 3, played at 124
    XCTAssertEqual(play()?.value, 124)
    XCTAssertNil(play())
    XCTAssertEqual(r.attempts.map { $0.result.verdict }, [.pass, .pass, .pass, nil])
    XCTAssertEqual(r.attempts.map { $0.plan.value }, [120, 120, 124, 124])
    XCTAssertEqual(r.laps.count, 1); XCTAssertEqual(r.laps[0].attempts, 4)
    XCTAssertEqual(r.laps[0].highestClean, 124); XCTAssertTrue(r.laps[0].succeeded)
}
func testATapDuringTheRestGradesTheLastAttempt() {
    let chords = Pool(targets: [.chord(Chord(root: 0, quality: q("maj"), inversion: 0)), .chord(Chord(root: 7, quality: q("maj"), inversion: 0))],
                      transposition: [], inversions: false)
    let r = Make.runner([Make.motif("chordChanges", pool: chords, timeBase: m120, laps: 2)])
    XCTAssertEqual(r.next(), .countIn(seconds: 2))
    guard case .attempt(let first) = r.next() else { return XCTFail() }
    XCTAssertEqual(first.listenSeconds, 4)
    r.finishAttempt(Make.played(60, at: 0), responseTimeMs: nil)
    XCTAssertEqual(r.next(), .rest(seconds: 2))
    r.selfGrade(.fail); r.selfGrade(.pass)                                // the second tap replaces the first
    guard case .attempt = r.next() else { return XCTFail() }
    XCTAssertEqual(r.attempts.map { $0.result.verdict }, [.pass])
    r.finishAttempt(Make.played(60, at: 0), responseTimeMs: nil)
    XCTAssertEqual(r.next(), .finished)
    XCTAssertEqual(r.attempts.map { $0.result.verdict }, [.pass, nil])
}
func testATapWithNothingWaitingIsIgnored() {                              // Review Focus 5
    let r = Make.runner([Make.motif("noteQuiz", pool: Make.notes([0]))])
    r.selfGrade(.pass)
    _ = r.next(); r.selfGrade(.pass)
    r.finishAttempt(Make.played(48, at: 0), responseTimeMs: nil)
    r.selfGrade(.fail)
    XCTAssertEqual(r.attempts.map { $0.result.verdict }, [.pass])         // the detector verdict stays
}
func testPauseVoidsTheAttemptAndResumesWithACountIn() {
    let r = Make.runner([Make.ordered(Make.motif("phrase", pool: Make.onePhrase(), timeBase: m120, laps: 2))])
    _ = r.next()
    guard case .attempt(let plan) = r.next() else { return XCTFail() }
    r.pause()
    XCTAssertEqual(r.status, .paused); XCTAssertTrue(r.wasPaused)
    XCTAssertEqual(r.next(), .rest(seconds: 0))
    r.finishAttempt(Make.played(60, at: 0), responseTimeMs: nil)          // the attempt is void
    XCTAssertEqual(r.attempts.count, 0)
    XCTAssertTrue(r.resume())
    XCTAssertEqual(r.next(), .countIn(seconds: 2))
    XCTAssertEqual(r.next(), .attempt(plan))
    r.finishAttempt(Make.played(60, at: 0), responseTimeMs: nil)
    XCTAssertEqual(segments(r, answer: Make.played(60, at: 0)), ["attempt", "finished"])
    XCTAssertEqual(r.attempts.count, 2)
}
func testAPauseDoesNotCountForADuration() {
    var m = Make.motif("noteQuiz", pool: Make.notes([0]))
    m.endCondition = PracticeModel.Duration(settings: Settings(values: ["seconds": .number(10)]))
    let clock = ManualClock(); let r = Make.runner([m], clock: clock)
    _ = r.next(); clock.advance(5); r.finishAttempt(Make.played(48, at: 0), responseTimeMs: nil)
    XCTAssertEqual(r.next(), .rest(seconds: 0.5))
    r.pause(); clock.advance(600); XCTAssertTrue(r.resume())
    guard case .attempt = r.next() else { return XCTFail() }               // 5 seconds have passed, not 605
}
func testResumeAfterTheLimitEndsAsAQuit() {
    let clock = ManualClock(); let r = Make.runner([Make.motif("noteQuiz", pool: Make.notes([0]))], clock: clock)
    _ = r.next(); r.pause(); clock.advance(1801)
    XCTAssertFalse(r.resume())
    XCTAssertEqual(r.status, .quit); XCTAssertEqual(r.next(), .finished)
}
func testQuit() {
    let r = Make.runner([Make.motif("noteQuiz", pool: Make.notes([0]))])
    _ = r.next(); r.quit()
    XCTAssertEqual(r.status, .quit); XCTAssertEqual(r.next(), .finished); XCTAssertFalse(r.resume())
}
```

---

### Task 12: Run summary, scores, and gap drift

**Files:**
- Create: `Packages/PracticeEngine/Sources/PracticeEngine/RunSummary.swift`, `Tests/PracticeEngineTests/RunSummaryTests.swift`
- Modify: `Packages/PracticeEngine/Sources/PracticeEngine/RoutineRunner.swift`

**Interfaces — Consumes:** Task 11, `RhythmGrid` (Task 3), `Transport.barSeconds` (Task 7).

**Interfaces — Produces:**

```swift
public struct RunSummary: Equatable, Sendable {
    public let status: RunStatus
    public let wasPaused: Bool
    public let everyAttemptCounted: Bool
    public let streakEligible: Bool
    public let score: Double?                  // nil for a run that paused or did not finish
    public let slotScores: [Double?]           // one per slot. nil = the motif earns no points.
    public let motifsWithoutPoints: Int
    public init(...)
}
public enum RunScore {
    public static func lapScore(attempts: [AttemptEvent], lap: LapEvent, goalRamp: Bool) -> Double
}
public enum GapDrift {
    public static func bpm(errorsMs: [Double], timesMs: [Double], tempo: Double, minimumNotes: Int) -> Double?
}
public func summary() -> RunSummary            // on RoutineRunner
```

**Rules.**

- `lapScore` receives the attempts of one lap: the events whose plan has the slot index, the routine lap, and the motif lap of the `LapEvent`.
  - Not a goal ramp: the sum over the attempts that are not extra of `score × value ÷ base`. A nil score counts as 0.
  - A goal ramp: 0 for an extra lap. Otherwise the value is `lap.highestClean`, or the base of the first attempt if it is nil. The raw score is the highest score among the attempts at that value, or 0 with none. The result is `raw × value ÷ base`.
- A slot is a goal ramp if its progression requires `.verdict`.
- `slotScores`: for a slot whose evaluator earns points, the sum of its lap scores over the whole run. Otherwise nil.
- `score`: the sum of the non-nil slot scores. It is nil if the run paused or the status is not `finished`.
- `everyAttemptCounted`: every `AttemptEvent` has `counted` true. `streakEligible`: the status is `finished` and every attempt counted. A skipped motif does not block the streak.
- `motifsWithoutPoints`: the number of slots whose evaluator earns no points.
- `GapDrift.bpm`. With fewer than `minimumNotes` pairs, or with all times equal, the result is nil. Otherwise fit a straight line through the errors against the times by least squares. With the slope `s` in ms of error per ms of time, the result is `tempo ÷ (1 + s) − tempo`. A positive number means that the user sped up.
- **The runner fills `gapDriftBpm`.** In `finishAttempt`, for a metered time base with `gapStartBar` more than 0 and a phrase target: the gap starts at `(gapStartBar − 1) × barSeconds × 1000` ms and lasts `gapBars` bars. Take each measurement that has a target index and a timing error, and whose target time `t` from the `RhythmGrid` obeys `gap start ≤ t < gap end`. Call `GapDrift.bpm` with those errors, those target times, the tempo of the attempt, and `settings.gapMinimumNotes`. In every other case the value is nil.

**Tests (`RunSummaryTests`).** `clean` is `Make.played(60, at: 0)`, which scores 20 on the one-note phrase. `late` is `Make.played(60, at: 85)`, which scores 15 and fails.

```swift
func testGoalRampScore() {
    var m = Make.motif("phrase", pool: Make.onePhrase(), timeBase: .metered(tempo: 100, beatsPerBar: 4, beatUnit: 4))
    m.progression = CheckedRamp(settings: Settings(values: ["span": .number(8), "step": .number(4),
                                                            "passesToAdvance": .number(1), "triesPerValue": .number(2)]))
    let r = Make.runner([m])
    let answers = [clean, clean, late, late, clean, late]                 // 100, 104, 108, 108, 104, 108
    var i = 0
    loop: while true {
        switch r.next() {
        case .attempt: r.finishAttempt(answers[i], responseTimeMs: nil); i += 1
        case .finished: break loop
        default: continue
        }
    }
    XCTAssertEqual(r.attempts.map { $0.plan.value }, [100, 104, 108, 108, 104, 108])
    XCTAssertEqual(r.attempts.map { $0.result.score }, [20, 20, 15, 15, 20, 15])
    XCTAssertEqual(r.laps[0].highestClean, 104); XCTAssertFalse(r.laps[0].succeeded)
    let s = r.summary()
    XCTAssertEqual(s.score ?? 0, 20.8, accuracy: 1e-9)                    // 20 x 104 / 100
    XCTAssertEqual(s.slotScores.count, 1); XCTAssertTrue(s.streakEligible)
}
func testScheduleScoreUsesTheTempoRatio() {
    var m = Make.motif("phrase", pool: Make.onePhrase(), timeBase: .metered(tempo: 100, beatsPerBar: 4, beatUnit: 4))
    m.progression = ScheduledRamp(settings: Settings(values: ["span": .number(8), "step": .number(4)]))
    let r = Make.runner([m]); _ = segments(r, answer: clean)
    XCTAssertEqual(r.summary().score ?? 0, 62.4, accuracy: 1e-9)          // 20 + 20.8 + 21.6
}
func testExtrasAndMotifsWithoutPoints() {
    let quiz = Make.motif("noteQuiz", pool: Make.notes([0]))
    let drill = Make.motif("technique", pool: Make.onePhrase(), timeBase: m120)
    let r = Make.runner([quiz, drill])
    _ = r.next(); r.more(); r.finishAttempt(Make.played(48, at: 0), responseTimeMs: nil)
    _ = segments(r, answer: Make.played(48, at: 0))
    let s = r.summary()
    XCTAssertEqual(r.attempts.count, 4)                                   // 3 quiz attempts, 1 drill attempt
    XCTAssertEqual(s.slotScores, [20, nil])                               // the two extra attempts earn nothing
    XCTAssertEqual(s.score, 20); XCTAssertEqual(s.motifsWithoutPoints, 1)
    XCTAssertTrue(s.everyAttemptCounted); XCTAssertTrue(s.streakEligible); XCTAssertEqual(s.status, .finished)
}
func testPausedQuitAndUncountedRuns() {
    let paused = Make.runner([Make.motif("noteQuiz", pool: Make.notes([0]))])
    _ = paused.next(); paused.pause(); _ = paused.resume(); _ = segments(paused, answer: Make.played(48, at: 0))
    XCTAssertNil(paused.summary().score); XCTAssertTrue(paused.summary().streakEligible); XCTAssertTrue(paused.summary().wasPaused)
    let quit = Make.runner([Make.motif("noteQuiz", pool: Make.notes([0]))])
    _ = quit.next(); quit.quit()
    XCTAssertNil(quit.summary().score); XCTAssertFalse(quit.summary().streakEligible)
    let silent = Make.runner([Make.motif("noteQuiz", pool: Make.notes([0]))])
    _ = segments(silent, answer: .notes([]))
    XCTAssertFalse(silent.summary().everyAttemptCounted); XCTAssertFalse(silent.summary().streakEligible)
    XCTAssertEqual(silent.summary().score, 0)
}
func testGapDrift() {
    let times = (0..<8).map { Double($0) * 500 }
    let errors = times.map { -0.02 * $0 }                                 // the user gets earlier and earlier
    XCTAssertEqual(GapDrift.bpm(errorsMs: errors, timesMs: times, tempo: 120, minimumNotes: 8) ?? 0, 2.44898, accuracy: 1e-4)
    XCTAssertNil(GapDrift.bpm(errorsMs: Array(errors.prefix(7)), timesMs: Array(times.prefix(7)), tempo: 120, minimumNotes: 8))
    XCTAssertNil(GapDrift.bpm(errorsMs: [1, 2], timesMs: [5, 5], tempo: 120, minimumNotes: 2))
    XCTAssertEqual(GapDrift.bpm(errorsMs: [3, 3, 3], timesMs: [0, 500, 1000], tempo: 120, minimumNotes: 3) ?? 9, 0, accuracy: 1e-9)
}
func testTheRunnerReportsTheGapDrift() {
    func n(_ beat: Double) -> PhraseNote { PhraseNote(pitch: Pitch(midi: 60), startBeat: beat, lengthBeats: 0.5, position: nil, pinned: false) }
    let pool = Pool(targets: [.phrase(Phrase(notes: (0..<16).map { n(Double($0) * 0.5) }))], transposition: [], inversions: false)   // 2 bars of eighth notes
    let gap = TimeBase.metered(tempo: 120, beatsPerBar: 4, beatUnit: 4, options: Settings(values: ["gapStartBar": .number(2), "gapBars": .number(1)]))
    let r = Make.runner([Make.motif("phrase", pool: pool, timeBase: gap)])
    _ = r.next(); _ = r.next()
    let played = (0..<16).map { i -> PlayedNote in
        let target = Double(i) * 250
        let error = i < 8 ? 0 : -0.02 * (target - 2000)                   // the drift starts at the gap
        return PlayedNote(pitch: Pitch(midi: 60), centsError: 0, onsetMs: target + error, endMs: nil)
    }
    r.finishAttempt(.notes(played), responseTimeMs: nil)
    XCTAssertEqual(r.attempts[0].gapDriftBpm ?? 0, 2.44898, accuracy: 1e-4)
    let plain = Make.runner([Make.motif("phrase", pool: pool, timeBase: m120)])
    _ = plain.next(); _ = plain.next(); plain.finishAttempt(.notes(played), responseTimeMs: nil)
    XCTAssertNil(plain.attempts[0].gapDriftBpm)
}
```

---

## Not in This Plan

- **The harmonic context of the main spec.** A chord progression inside one motif, behind targets of another kind, needs a new field in `PracticeModel`. No plan owns it yet. `ImprovEvaluator` reads the chord from a chord target only.
- **The duration part, the dynamics part, and the pitch contour.** The design keeps them at 0 points until `DetectorKit` can measure them.
- **Calibration, latency compensation, and the Bluetooth tap test.** They need the audio code of Plan 4.
- **The continuous transition between two tempos.** It is an advanced option of the main spec. The count-in is always discrete here.
- **The random phrase generator of the sight-reading addition.**
- **Listen back and automatic review.** The host keeps the last take. Plan 4 owns it.
- **The real-time loop.** Plan 4 writes the object that calls `next()`, plays the cues, starts and stops the detector, and applies the guard time.
- **Timing consistency and improv trend metrics.** Plan 3 computes them from the stored measurements.
